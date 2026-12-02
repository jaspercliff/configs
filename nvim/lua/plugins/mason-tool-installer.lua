return {
  "WhoIsSethDaniel/mason-tool-installer.nvim",
  dependencies = { "mason-org/mason.nvim" },
  opts = {
    ensure_installed = {
      "lemminx", -- xml lsp
      "google-java-format",
      "java-debug-adapter", --java dap
      "java-test",
      "rust-analyzer",
      -- clangd / codelldb 由 LazyVim 的 clangd extra 自动安装，
      -- 在此重复声明会与 mason-lspconfig 的 ensure_installed 并发冲突
      "clang-format", -- c/c++ formatter
      "clang-tidy", -- c/c++ linter
    },
  },
}
