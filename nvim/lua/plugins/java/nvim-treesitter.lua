local TS_PLUGIN = "nvim-treesitter/nvim-treesitter"

local PARSER_JAVA = "java"
local PARSER_JAVADOC = "javadoc"
local PARSER_COMMENT = "comment"

return {
  TS_PLUGIN,
  opts = {
    ensure_installed = { PARSER_JAVA, PARSER_JAVADOC, PARSER_COMMENT },
  },
}
