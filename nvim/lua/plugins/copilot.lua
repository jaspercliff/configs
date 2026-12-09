-- GitHub Copilot 由 LazyVim 官方 extra `lazyvim.plugins.extras.ai.copilot` 启用：
-- 补全建议经 blink-copilot 进入 blink.cmp 菜单（<CR> / <C-y> 接受）。
--
-- extra 默认在插件安装时执行 `:Copilot auth`，该命令需要浏览器完成设备码登录，
-- 会阻塞无人值守的 `:Lazy sync`。这里关闭自动认证，改为首次使用时手动执行一次。
return {
  {
    "zbirenbaum/copilot.lua",
    build = false,
  },
}
