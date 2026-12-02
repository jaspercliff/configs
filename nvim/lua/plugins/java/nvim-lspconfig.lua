local GRADLE_LS = "gradle_ls"
local GRADLE_FILETYPES = { "groovy", "gradle" }
local GRADLE_ROOT_MARKERS = {
  "settings.gradle.kts",
  "settings.gradle",
  "build.gradle.kts",
  "build.gradle",
}
local GRADLE_WRAPPER_SETTING = "gradleWrapperEnabled"

return {
  "neovim/nvim-lspconfig",
  opts = {
    -- make sure mason installs the server
    servers = {
      jdtls = {},
      [GRADLE_LS] = {
        filetypes = GRADLE_FILETYPES,
        root_markers = GRADLE_ROOT_MARKERS,
        init_options = { settings = { [GRADLE_WRAPPER_SETTING] = true } },
      },
    },
    setup = {
      jdtls = function()
        return true -- avoid duplicate servers
        -- 启用 Java LSP（jdtls），但禁止 lspconfig 自动启动，避免重复 LSP 冲突，让 LazyVim 用专用方式管理 Java
      end,
    },
  },
}
