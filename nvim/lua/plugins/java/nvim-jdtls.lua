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

return {
  {
    "mfussenegger/nvim-jdtls",
    opts = function(_, opts)
      -- 关闭 LspAttach 时的全量 main-class 扫描：大项目会逐个 resolveClasspath，
      -- 遇到独立 toolchain（java-basic/newFeature 等）子项目会刷屏 buildship 报错。
      -- 运行/调试改由 <leader>dc 按需解析当前类（见 lua/config/java.lua）。
      opts.dap_main = false

      -- DAP：debug session 中改方法体保存后自动 redefineClasses（HotSwap）。
      -- 只能改方法体；加字段/方法/类需重启或上 JRebel/HotswapAgent。
      opts.dap = opts.dap or {}
      opts.dap.hotcodereplace = "auto"

      -- 测试走 jdtls + java-test（<leader>tt / tr / tT 由 LazyVim Java extra 注册）。
      opts.test = true

      -- ---------------------------------------------------------------------
      -- settings（== vscode-java 的 settings.json，key 一一对应）
      -- ---------------------------------------------------------------------
      opts.settings = opts.settings or {}

      local java_settings = {
        -- Gradle / Maven 导入
        import = {
          gradle = {
            enabled = true,
            -- 关键：使用项目 gradle-wrapper.properties 指定的 Gradle 版本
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

        -- 构建配置变更后自动刷新（无需手动同步）
        configuration = {
          updateBuildConfiguration = "automatic",
        },

        -- 关掉导入期自动下载依赖源码：java-lab 有 98 个 Gradle 子项目、1344 个源文件，
        -- 外网隔离时每个下载 job 都会超时并阻塞 workspace 命令。
        -- 代价：跳进 jar 内 class 时看到反编译结果而非源码；代理恢复后可改回 true。
        eclipse = { downloadSources = false },
        maven = { downloadSources = false },

        -- Inlay Hints：参数名提示
        inlayHints = {
          parameterNames = { enabled = "all" },
        },

        -- CodeLens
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

        -- 结构视图包含方法体内部的 local 声明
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

        -- 自动构建（保存后增量编译，CodeLens / 引用更准确）
        autobuild = { enabled = true },
      }

      opts.settings.java =
        vim.tbl_deep_extend("force", opts.settings.java or {}, java_settings)

      return opts
    end,
  },
}
