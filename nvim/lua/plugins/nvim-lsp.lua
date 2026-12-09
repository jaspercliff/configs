local CSS_NAV = require("config.css-nav")

local ALL_SERVERS = "*"
local DEFINITION_KEY = "gd"
local REFERENCES_KEY = "gr"
local DEFINITION_METHOD = "definition"
local DEFINITION_DESC = "Goto Definition"
local REFERENCES_DESC = "References"

return {
  {
    "neovim/nvim-lspconfig",
    opts = {
      servers = {
        -- 这里只恢复 LazyVim 默认的 gd / gr（rhs 与默认完全一致），不再挂 css-nav。
        -- enabled 只让出 css-nav 独占的 filetype：模板文件的 gd、CSS 文件的 gr
        -- 由 config/css-nav.lua 的 buffer-local 映射接管，LspAttach 时不会被覆盖。
        -- 其它 filetype（Java 等）完全走默认 LSP 行为；css-nav 另有运行时
        -- filetype 守卫兜底，即使映射被误注册也只会回退原生 LSP，不跑 CSS 搜索。
        [ALL_SERVERS] = {
          keys = {
            {
              DEFINITION_KEY,
              vim.lsp.buf.definition,
              desc = DEFINITION_DESC,
              has = DEFINITION_METHOD,
              enabled = function(buf)
                return not CSS_NAV.is_source_filetype(buf)
              end,
            },
            {
              REFERENCES_KEY,
              vim.lsp.buf.references,
              desc = REFERENCES_DESC,
              nowait = true,
              enabled = function(buf)
                return not CSS_NAV.is_css_filetype(buf)
              end,
            },
          },
        },
        emmet_language_server = {
          filetypes = {
            "css",
            "scss",
            "html",
            "javascriptreact",
            "typescriptreact",
          },
        },
        cssls = {
          settings = {
            css = {
              validate = true,
            },
            scss = {
              validate = true,
            },
            less = {
              validate = true,
            },
          },
        },
        -- logback 等配置的语法无法用 XSD 描述（logback 官方说明），
        -- Lemminx 对无 grammar 的 XML 默认报 hint，这里直接忽略该诊断。
        lemminx = {
          settings = {
            xml = {
              validation = {
                noGrammar = "ignore",
              },
            },
          },
        },
      },
    },
    keys = {
      {
        "<leader>rh",
        function()
          vim.fn.jobstart({
            "open",
            vim.fn.expand("%:p"),
          }, { detach = true })
        end,
        desc = "Open HTML in Browser",
      },
    },
  },
}
