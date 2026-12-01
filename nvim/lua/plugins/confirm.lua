local xml_formatter = vim.fn.stdpath("data") .. "/xml-formatter/node_modules"

local CLANG_FORMAT = "clang-format"
local GOOGLE_JAVA_FORMAT = "google-java-format"
local JQ = "jq"
local XML_SAFE = "xml_safe"

return {
  "stevearc/conform.nvim",
  opts = {
    formatters_by_ft = {
      c = { CLANG_FORMAT },
      cpp = { CLANG_FORMAT },
      java = { GOOGLE_JAVA_FORMAT },
      json = { JQ },
      xml = { XML_SAFE },
    },
    formatters = {
      [CLANG_FORMAT] = {
        -- 系统/brew 安装的 clang-format，读取项目根目录的 .clang-format
        command = CLANG_FORMAT,
      },
      [GOOGLE_JAVA_FORMAT] = {
        -- IDEA 默认：4 空格缩进 + 右边距 120
        prepend_args = { "--aosp", "--max-line-length=120" },
      },
      xml_safe = {
        command = "node",
        env = { NODE_NO_WARNINGS = "1" },
        args = {
          vim.fn.stdpath("config") .. "/formatters/xml.cjs",
          xml_formatter .. "/@xml-tools/parser/lib/api.js",
        },
      },
    },
  },
}
