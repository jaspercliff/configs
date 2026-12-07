-- ============================================================================
-- nvim-lspconfig：jdtls 去重 + gradle_ls（Gradle / Kotlin DSL）
-- ============================================================================

local JDTLS = "jdtls"
local GRADLE_LS = "gradle_ls"
local GRADLE_FILETYPES = { "groovy", "gradle" }
local GRADLE_ROOT_MARKERS = {
  "settings.gradle.kts",
  "settings.gradle",
  "build.gradle.kts",
  "build.gradle",
}
local GRADLE_WRAPPER_SETTING = "gradleWrapperEnabled"

-- Mason 的 gradle-language-server 默认启动脚本用 `java -jar gradle-language-server.jar`，
-- 但该 jar 没有 Main-Class（报 "no main manifest attribute"），gradle_ls 会秒退（exit 1）。
-- 官方分发里的 gradle-server 脚本拼好了正确的 classpath + 主类，用它启动。
local GRADLE_SERVER = vim.fn.stdpath("data")
  .. "/mason/packages/gradle-language-server/extension/lib/gradle-server"

return {
  "neovim/nvim-lspconfig",
  opts = {
    servers = {
      [JDTLS] = {},
      [GRADLE_LS] = {
        -- 与 clangd 同理：Mason 已装时 LazyVim 不调用 vim.lsp.enable()，
        -- 改由 mason-lspconfig 的 automatic_enable 启用，会用默认 cmd
        -- （java -jar gradle-language-server.jar，无 Main-Class 秒退）覆盖
        -- 上面的 GRADLE_SERVER。mason = false 强制走 vim.lsp.enable(server)。
        mason = false,
        cmd = { GRADLE_SERVER },
        filetypes = GRADLE_FILETYPES,
        root_markers = GRADLE_ROOT_MARKERS,
        -- vscode-gradle 期望 settings 里有这个字段，缺了会告警
        init_options = {
          settings = { [GRADLE_WRAPPER_SETTING] = true },
        },
      },
    },
    setup = {
      -- 阻止 lspconfig 重复启动 jdtls（jdtls 由 nvim-jdtls 单独管理）
      [JDTLS] = function()
        return true
      end,
    },
  },
}
