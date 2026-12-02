return {
  --  require 在lua： 加载某个lua模块 并返回它的结果
  require("plugins.java.nvim-treesitter"),
  require("plugins.java.nvim-dap-view"),
  require("plugins.java.nvim-dap"),
  require("plugins.java.nvim-lspconfig"),
  -- nvim-jdtls 的 settings/Gradle 自动刷新都在这个子模块里，必须显式引入：
  -- lazy.nvim 的目录导入不会递归加载 plugins/java/ 下的文件。
  require("plugins.java.nvim-jdtls"),
  require("plugins.java.java-helper"),
}
