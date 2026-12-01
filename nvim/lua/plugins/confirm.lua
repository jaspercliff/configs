local xml_formatter = vim.fn.stdpath("data") .. "/xml-formatter/node_modules"

return {
  "stevearc/conform.nvim",
  opts = {
    formatters_by_ft = {
      java = { "google-java-format" },
      json = { "jq" },
      xml = { "xml_safe" },
    },
    formatters = {
      ["google-java-format"] = {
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
