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

-- gradle 是自定义 filetype：Neovim 没有对应 ftplugin，ts-comments 的语言表里也没有它，
-- 因此 'commentstring' 默认为空，在 *.gradle.kts 里按 gc 会被 mini.comment 拒绝并报
-- "Option 'commentstring' is empty."。这里按 Kotlin/Groovy DSL 的行注释补齐，
-- 不影响 gradle_ls 依靠 GRADLE_FILETYPE 挂载。
local GRADLE_COMMENTSTRING = "// %s"
local FILETYPE_EVENT = "FileType"
local GRADLE_FILETYPE_GROUP = "jasper_gradle_filetype"

vim.api.nvim_create_autocmd(FILETYPE_EVENT, {
  group = vim.api.nvim_create_augroup(GRADLE_FILETYPE_GROUP, { clear = true }),
  pattern = GRADLE_FILETYPE,
  callback = function()
    vim.bo.commentstring = GRADLE_COMMENTSTRING
  end,
})
