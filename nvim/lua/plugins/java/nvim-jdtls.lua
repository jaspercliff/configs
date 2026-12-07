-- ============================================================================
-- jdtls（Java Language Server）配置
-- ============================================================================
--
-- 版本约束（重要）：
--   本机 JDK 是 mise 管理的 liberica-21（Java 21）。
--   jdtls 1.62+ 打包的 Eclipse 平台 bundle 实际要求 Java 25（README 仍写 21），
--   所以把 Mason 的 jdtls 命令固定指向最后一个兼容 Java 21 的 1.61.0：
--     ~/.local/share/nvim/mason/bin/jdtls -> ../../standalone/jdtls-1.61.0/jdtls
--   原 Mason 1.63 链接备份为 jdtls.mason-1.63.bak。
--   若后续切到 JDK 25，可恢复 1.63 软链。
--
-- 作用域（重要）：
--   opts.settings.java 是全局默认值，保持「全功能」，所有 Java 项目一致。
--   只有 HEAVY_PROJECT_NAMES 里的超大项目才通过 opts.jdtls 叠加性能裁剪，
--   避免把「关 CodeLens / 关 autobuild」等改动强加给其它 16 个项目。

-- ============================================================================
-- 常量（避免魔法值）
-- ============================================================================
local DAP_MODULE = "dap"
local JDTLS_DAP_PROVIDER = "jdtls"
local JVM_ARG_XMX = "--jvm-arg=-Xmx4G"
local JDTLS_CMD_SUFFIX = "jdtls"
local UPDATE_BUILD_CONFIG = "interactive"
local INLAY_HINTS_NONE = "none"
local FULL_UPDATE_BUILD_CONFIG = "automatic"
local FULL_INLAY_HINTS = "all"
local HEAVY_PROJECT_NAMES = { "java-lab" }

-- 只对超大项目生效的性能裁剪：普通项目保持全功能。
local PERFORMANCE_TUNING = {
  configuration = { updateBuildConfiguration = UPDATE_BUILD_CONFIG },
  autobuild = { enabled = false },
  implementationsCodeLens = { enabled = false },
  referencesCodeLens = { enabled = false },
  inlayHints = { parameterNames = { enabled = INLAY_HINTS_NONE } },
  symbols = { includeSourceMethodDeclarations = false },
}

local function is_heavy_project(root_dir)
  if type(root_dir) ~= "string" then
    return false
  end
  return vim.list_contains(HEAVY_PROJECT_NAMES, vim.fs.basename(root_dir))
end

return {
  {
    "mfussenegger/nvim-jdtls",
    opts = function(_, opts)
      -- 关闭 LspAttach 时的全量 main-class 扫描：大项目会逐个 resolveClasspath，
      -- 遇到独立 toolchain（java-basic/newFeature 等）子项目会刷屏 buildship 报错。
      -- 运行/调试改由 <leader>dc 按需解析当前类（见 lua/config/java.lua）。
      opts.dap_main = false

      -- dap_main=false 会让 LazyVim 跳过 setup_dap_main_class_configs()，而这个函数
      -- 本来会顺手把 dap.providers.configs["jdtls"] 置 nil（关掉 dap.continue() 的
      -- 自动 main-class 发现）。setup_dap() 仍会注册该 provider，它调用
      -- fetch_main_configs → vscode.java.resolveMainClass（不传 bufnr，全局数 client），
      -- 既触发 "Multiple LSP clients found" 警告，又拖慢启动。
      -- LspAttach 里 setup_dap() 已执行完，这里显式摘掉该 provider。
      -- 这是修 bug，对所有项目都生效，不属于「影响别的项目」的功能变更。
      local prev_on_attach = opts.on_attach
      opts.on_attach = function(args)
        if prev_on_attach then
          prev_on_attach(args)
        end
        local ok, dap = pcall(require, DAP_MODULE)
        if ok and dap.providers and dap.providers.configs then
          dap.providers.configs[JDTLS_DAP_PROVIDER] = nil
        end
      end

      -- 101 个 Gradle 模块 + 561M 索引，默认只有 -Xms1G 且没有 Xmx，
      -- 导入期反复 GC。只在 cmd 仍是 mason 的 jdtls 包装脚本时追加，
      -- 避免破坏自定义的全 java 命令行；Xmx 只是上限，对普通项目无害。
      if type(opts.cmd) == "table"
        and type(opts.cmd[1]) == "string"
        and vim.endswith(opts.cmd[1], JDTLS_CMD_SUFFIX) then
        table.insert(opts.cmd, JVM_ARG_XMX)
      end

      -- DAP：debug session 中改方法体保存后自动 redefineClasses（HotSwap）。
      -- 只能改方法体；加字段/方法/类需重启或上 JRebel/HotswapAgent。
      opts.dap = opts.dap or {}
      opts.dap.hotcodereplace = "auto"

      -- 测试走 jdtls + java-test（<leader>tt / tr / tT 由 LazyVim Java extra 注册）。
      opts.test = true

      -- ---------------------------------------------------------------------
      -- settings（== vscode-java 的 settings.json，key 一一对应）
      -- 全功能默认值；性能裁剪见下方 opts.jdtls
      -- ---------------------------------------------------------------------
      opts.settings = opts.settings or {}

      local java_settings = {
        -- Gradle / Maven 导入
        import = {
          gradle = {
            enabled = true,
            -- 关键：使用项目 gradle-wrapper.properties 指定的 Gradle 版本。
            -- 已知遗留：外网隔离时 Buildship 仍会尝试下载 snapshot 版的
            -- sha256 checksum（lsp.log 17:38 "Cannot download Gradle sha256
            -- checksum: .../distributions-snapshots/..."），offline 只管依赖解析、
            -- 管不了分发校验。彻底消除需开代理，或设 java.import.gradle.home
            -- 并关掉 wrapper；但那会把固定版本强加给其它项目，故保留现状。
            wrapper = { enabled = true },
            -- 外网隔离时 Buildship 会卡在 wrapper checksum / 远程依赖校验；
            -- 本地 Gradle 缓存已齐全，离线导入可跳过这些等待。
            -- 注意：新增依赖若报「offline 无法解析」，临时关掉此项或开代理再导入。
            offline = { enabled = true },
          },
          maven = {
            enabled = true,
            -- 导入期下载依赖源码会启动 DownloadSourcesJob，而 jdtls 会等这些 job
            -- 结束才响应 vscode.java.resolveMainClass；外网不通时就是「按了没反应」。
            downloadSources = false,
          },
        },

        configuration = {
          updateBuildConfiguration = FULL_UPDATE_BUILD_CONFIG,
        },

        -- 关掉导入期自动下载依赖源码：外网隔离时每个下载 job 都会超时并阻塞
        -- workspace 命令。代价：跳进 jar 内 class 时看到反编译结果而非源码。
        eclipse = { downloadSources = false },
        maven = { downloadSources = false },

        inlayHints = {
          parameterNames = { enabled = FULL_INLAY_HINTS },
        },
        implementationsCodeLens = { enabled = true },
        referencesCodeLens = { enabled = true },

        -- 保存时自动整理 import
        saveActions = {
          organizeImports = true,
        },

        signatureHelp = { enabled = true },

        -- 补全：推断方法参数、import 排序
        completion = {
          guessMethodArguments = true,
          importOrder = { "java", "javax", "org", "com" },
        },

        symbols = {
          includeSourceMethodDeclarations = true,
        },

        -- 代码生成风格
        codeGeneration = {
          hashCodeEquals = {
            useInstanceof = true,
            useJava7Objects = true,
          },
          toString = { codeStyle = "STRING_CONCATENATION" },
        },

        autobuild = { enabled = true },
      }

      opts.settings.java =
        vim.tbl_deep_extend("force", opts.settings.java or {}, java_settings)

      -- LazyVim java extra 的 attach_jdtls 用 extend_or_override(config, opts.jdtls)，
      -- 支持函数形式：这里按 root_dir 只对超大项目叠加性能裁剪，其它 Java 项目
      -- 保持上面的全功能设置，完全不受影响。
      -- 用 deepcopy 避免把裁剪项写回全局 opts.settings（多个 jdtls 实例共享该表）。
      opts.jdtls = function(config)
        if is_heavy_project(config.root_dir) then
          config.settings = vim.tbl_deep_extend(
            "force",
            vim.deepcopy(config.settings or {}),
            { java = PERFORMANCE_TUNING }
          )
        end
        return config
      end

      return opts
    end,
  },
}
