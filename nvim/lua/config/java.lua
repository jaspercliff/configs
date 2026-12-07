-- ============================================================================
-- Java 调试辅助：为“当前文件的 main 类”生成 launch 配置并启动调试。
-- ============================================================================
--
-- 设计动机：
--   nvim-jdtls 的 setup_dap_main_class_configs / fetch_main_configs 会遍历
--   workspace 里「所有」main class，逐个调用 vscode.java.resolveClasspath。
--   在 java-lab 这类多模块项目里，独立 toolchain 子项目会触发
--   "Referenced classpath provider does not exist: org.eclipse.buildship..."，
--   刷满一屏且拖慢启动。
--
--   所以 <leader>dc 不走全量扫描，而是：
--     1) vscode.java.resolveMainClass 拿到所有 main 类，
--     2) 按当前文件的 package 声明拼出全限定类名做精确匹配，
--     3) 只为它 resolveClasspath，
--     4) 生成 launch 配置并 dap.run。
--
--   注意第 2 步不能用文件名：一个 Gradle 子项目里可能有多个同名 main 类
--   （cs/design-patterns 就有 3 个 MainDemo），只按文件名会永远选中同一个，
--   叠加 dap.run 对同名 session 的 restart，表现就是「一直跑上次的那个类」。
--
--   简单、可预期、不会刷屏。前提是 jdtls 已正确导入项目（首次可用
--   :JdtWipeDataAndRestart 清缓存重导）。

local M = {}

local JDTLS = "jdtls"
local RESOLVE_MAIN = "vscode.java.resolveMainClass"
local RESOLVE_CP = "vscode.java.resolveClasspath"
local JDTLS_UTIL_MODULE = "jdtls.util"
local DAP_MODULE = "dap"
local DAP_TITLE = "DAP"
local DAP_TYPE_JAVA = "java"
local REQUEST_LAUNCH = "launch"
local CONSOLE_INTEGRATED_TERMINAL = "integratedTerminal"
local LAUNCH_NAME_PREFIX = "Launch "
local FILENAME_NO_EXT = "%:t:r"
local EMPTY_STRING = ""
local DOT_SEPARATOR = "."
local MAIN_CLASS_PATTERN_PREFIX = "%."
local MAIN_CLASS_PATTERN_SUFFIX = "$"
local PACKAGE_DECL_PATTERN = "^%s*package%s+([%w_%.]+)%s*;"
local PACKAGE_SCAN_LINES = 30
local WARN_LEVEL = vim.log.levels.WARN
local INFO_LEVEL = vim.log.levels.INFO
local NO_JDTLS_MESSAGE = "jdtls 尚未连接，等待 LSP 启动后再按 <leader>dc"
local NO_FILENAME_MESSAGE = "当前缓冲区没有文件名"
local NO_MAIN_CLASS_MESSAGE = "未找到 main 类（可能 Gradle 导入尚未完成）"
local NO_CURRENT_MAIN_MESSAGE = "当前类没有 public static void main(String[])"
local AMBIGUOUS_MAIN_MESSAGE = "存在多个同名 main 类且无法用 package 区分，已取消启动"
local NO_CLASSPATH_MESSAGE = "无法解析当前类的 classpath"
local SLOW_HINT_DELAY_MS = 2000
local SLOW_HINT_MESSAGE = "jdtls 仍在导入项目（首次需索引多个 Gradle 子项目），请稍候…"

-- CGLIB 3.3.0 依赖反射调用 ClassLoader.defineClass 生成子类，JDK 17+ 的模块
-- 封装会抛 InaccessibleObjectException，必须显式开放 java.lang。
local CGLIB_ARTIFACT = "cglib"
local CGLIB_PACKAGE_SEGMENT = "%.cglib%."
local CGLIB_IMPORT_PATTERN = "net%.sf%.cglib"
local VM_ARGS_OPEN_JAVA_LANG = "--add-opens=java.base/java.lang=ALL-UNNAMED"

local function jdtls_client()
  local clients = vim.lsp.get_clients({ bufnr = 0, name = JDTLS })
  return clients[1]
end

-- 从当前 buffer 的 package 声明拼出全限定类名，用包名区分同名类。
local function current_fqcn(current_class)
  local lines = vim.api.nvim_buf_get_lines(0, 0, PACKAGE_SCAN_LINES, false)
  for _, line in ipairs(lines) do
    local package_name = line:match(PACKAGE_DECL_PATTERN)
    if package_name then
      return package_name .. DOT_SEPARATOR .. current_class
    end
  end
  return nil
end

-- 优先 FQN 精确匹配；匹配不到才退回文件名匹配，且要求候选唯一。
-- 宁可提示歧义，也不随便挑一个启动。
local function pick_main_class(mainclasses, current_class, fqcn)
  if fqcn then
    for _, mc in ipairs(mainclasses) do
      if type(mc.mainClass) == "string" and mc.mainClass == fqcn then
        return mc, 1
      end
    end
  end

  local pattern = MAIN_CLASS_PATTERN_PREFIX .. vim.pesc(current_class) .. MAIN_CLASS_PATTERN_SUFFIX
  local matched, count = nil, 0
  for _, mc in ipairs(mainclasses) do
    if type(mc.mainClass) == "string" and mc.mainClass:match(pattern) then
      matched = mc
      count = count + 1
    end
  end
  return matched, count
end

local function buffer_references_cglib()
  for _, line in ipairs(vim.api.nvim_buf_get_lines(0, 0, -1, false)) do
    if line:find(CGLIB_IMPORT_PATTERN) then
      return true
    end
  end
  return false
end

-- Gradle 的 tasks.withType<JavaExec> { jvmArgs(...) } 只作用于 Gradle 自己拉起的
-- JVM；<leader>dc 是 java-debug-adapter 直接拉起的 JVM，读不到那份配置。
-- 判定要同时满足：当前 main 类确实和 cglib 有关 + classpath 里真的有 cglib jar。
-- 只看 jar 会误伤同模块的其它 demo（它们共享同一份 runtimeClasspath）。
local function needs_java_lang_open(paths, main_class, references_cglib)
  if not main_class:find(CGLIB_PACKAGE_SEGMENT) and not references_cglib then
    return false
  end

  local class_paths = paths[2]
  if type(class_paths) ~= "table" then
    return false
  end
  for _, path in ipairs(class_paths) do
    if type(path) == "string" and path:find(CGLIB_ARTIFACT, 1, true) then
      return true
    end
  end
  return false
end

-- 为当前 buffer 的 main 类生成 launch 配置并启动
function M.debug_current_class()
  local client = jdtls_client()
  if not client then
    vim.notify(NO_JDTLS_MESSAGE, WARN_LEVEL, { title = DAP_TITLE })
    return
  end

  local current_class = vim.fn.expand(FILENAME_NO_EXT)
  if current_class == EMPTY_STRING then
    vim.notify(NO_FILENAME_MESSAGE, WARN_LEVEL, { title = DAP_TITLE })
    return
  end

  local fqcn = current_fqcn(current_class)
  local references_cglib = buffer_references_cglib()
  local util = require(JDTLS_UTIL_MODULE)
  local bufnr = vim.api.nvim_get_current_buf()

  -- resolveMainClass 要等 jdtls 完成 workspace 导入才会响应；超过 2 秒给一条提示，
  -- 避免用户以为按键没反应。任何响应回来就取消。
  local slow_hint = vim.fn.timer_start(SLOW_HINT_DELAY_MS, function()
    vim.notify(SLOW_HINT_MESSAGE, INFO_LEVEL, { title = DAP_TITLE })
  end)

  util.execute_command({ command = RESOLVE_MAIN }, function(err, mainclasses)
    vim.fn.timer_stop(slow_hint)
    if err or type(mainclasses) ~= "table" or #mainclasses == 0 then
      vim.notify(NO_MAIN_CLASS_MESSAGE, WARN_LEVEL, { title = DAP_TITLE })
      return
    end

    local target, count = pick_main_class(mainclasses, current_class, fqcn)
    if not target then
      vim.notify(
        count > 1 and AMBIGUOUS_MAIN_MESSAGE or NO_CURRENT_MAIN_MESSAGE,
        WARN_LEVEL,
        { title = DAP_TITLE }
      )
      return
    end

    util.execute_command(
      { command = RESOLVE_CP, arguments = { target.mainClass, target.projectName } },
      function(err2, paths)
        if err2 or type(paths) ~= "table" then
          vim.notify(NO_CLASSPATH_MESSAGE, WARN_LEVEL, { title = DAP_TITLE })
          return
        end

        local dap = require(DAP_MODULE)
        -- name 带全限定类名，保证同名类不会与旧 session 重名而触发 dap.restart
        local config = {
          type = DAP_TYPE_JAVA,
          name = LAUNCH_NAME_PREFIX .. target.mainClass,
          request = REQUEST_LAUNCH,
          mainClass = target.mainClass,
          projectName = target.projectName,
          cwd = client.config.root_dir,
          modulePaths = paths[1],
          classPaths = paths[2],
          console = CONSOLE_INTEGRATED_TERMINAL,
        }

        if needs_java_lang_open(paths, target.mainClass, references_cglib) then
          config.vmArgs = VM_ARGS_OPEN_JAVA_LANG
        end

        -- 只替换 launch 项，保留 attach（<leader>da 依赖）等其它配置；
        -- 每次都是全新构造的 config，不累积上一次的 vmArgs / mainClass。
        local kept = {}
        for _, c in ipairs(dap.configurations[DAP_TYPE_JAVA] or {}) do
          if c.request ~= REQUEST_LAUNCH then
            table.insert(kept, c)
          end
        end
        table.insert(kept, 1, config)
        dap.configurations[DAP_TYPE_JAVA] = kept

        dap.run(config)
      end,
      bufnr
    )
  end, bufnr)
end

return M
