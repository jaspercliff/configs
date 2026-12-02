-- Options are automatically loaded before lazy.nvim startup
-- Default options that are always set: https://github.com/LazyVim/LazyVim/blob/main/lua/lazyvim/config/options.lua
-- Add any additional options here

-- option.lua 不需要安装插件就能生效的内置功能。类似VS Code 的 settings.json 文件
--
-- 开启绝对行号
-- vim.opt.number = true

-- 开启相对行号 (行号随着光标跳动)
-- vim.opt.relativenumber = true

vim.opt.updatetime = 1000 -- 将停顿时间改为 1 秒

-- Gradle Kotlin DSL 交给 gradle_ls，而不是当作普通 kotlin 源码。
local GRADLE_KTS_PATTERN = ".*%.gradle%.kts"
local GRADLE_FILETYPE = "gradle"
vim.filetype.add({ pattern = { [GRADLE_KTS_PATTERN] = GRADLE_FILETYPE } })
