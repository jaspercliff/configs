-- 修复 clangd 不启动的问题：
-- LazyVim 的 lsp config 逻辑中，clangd 在 mason 注册表里（mason_all 包含它），
-- 因此 use_mason = true，LazyVim 不会调用 vim.lsp.enable("clangd")，
-- 而是交给 mason-lspconfig 的 automatic_enable 自动启用。
-- 但本机使用系统自带的 /usr/bin/clangd，mason 中没有 clangd 包，
-- automatic_enable 检测不到包就不会启用 server，导致 LSP 永远不启动、无任何提示。
--
-- 解决：显式设置 mason = false，强制走 vim.lsp.enable(server) 路径，
-- 直接用系统 clangd，不依赖 mason 包。

local CLANGD_SERVER = "clangd"

return {
  "neovim/nvim-lspconfig",
  opts = {
    servers = {
      [CLANGD_SERVER] = {
        mason = false,
      },
    },
  },
}
