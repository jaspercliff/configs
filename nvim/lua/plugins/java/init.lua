-- ============================================================================
-- Java 插件目录聚合。
-- lazy.nvim 的目录导入只递归一层：会加载 plugins/*.lua 和带 init.lua 的
-- 一级目录，但不会自动加载 plugins/java/ 下的子文件，所以这里必须逐个 require。
-- 新增该目录下的 spec 文件时，记得在这里补一行。
-- ============================================================================

-- Java 运行时依赖：jdtls（Java LSP，由 nvim-jdtls 管理，避免与 lspconfig 双启）
-- nvim-dap + java-debug-adapter + java-test（调试与测试）
-- LazyVim Java extra 已负责 java-debug-adapter / java-test 的 Mason 安装与 register

return {
  require("plugins.java.nvim-treesitter"),
  require("plugins.java.nvim-dap"),
  require("plugins.java.nvim-lspconfig"),
  require("plugins.java.nvim-jdtls"),
  require("plugins.java.nvim-dap-view"),
  require("plugins.java.java-helper"),
}
