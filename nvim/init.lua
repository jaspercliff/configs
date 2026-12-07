-- LSP 跳转时序修复需在 LSP handler 注册前生效
require("config.jdt-lsp-fix")

-- CSS 类名导航：只按 filetype 注册 buffer-local 映射，不占用全局 LSP keymap
require("config.css-nav").setup()

-- bootstrap lazy.nvim, LazyVim and your plugins
require("config.lazy")

-- 可选：设置 SPRING_LS_JAR 后接入 Spring Boot Language Server
require("config.spring-ls")

require("config.snippets")

vim.o.guifont = "JetBrains Mono:h12"
vim.opt.linespace = 3

vim.o.exrc = true
vim.o.secure = true

vim.o.background = "dark"
