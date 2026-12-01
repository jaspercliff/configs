local function explorer_expand_dir(picker, item)
  if not item or not item.dir then
    vim.notify("请把光标放在要展开的文件夹上", vim.log.levels.WARN)
    return
  end

  local Tree = require("snacks.explorer.tree")
  local Actions = require("snacks.explorer.actions")
  local root = Tree:find(item.file)
  local filter = Tree:filter({
    hidden = picker.opts.hidden,
    ignored = picker.opts.ignored,
    exclude = picker.opts.exclude,
    include = picker.opts.include,
  })
  local visited = {}

  local function expand(node)
    if not node.dir then
      return
    end
    local realpath = vim.uv.fs_realpath(node.path) or node.path
    if visited[realpath] then
      return
    end
    visited[realpath] = true
    node.open = true
    Tree:expand(node)
    for _, child in pairs(node.children) do
      if child.dir and filter(child) then
        expand(child)
      end
    end
  end

  expand(root)
  Actions.update(picker, { target = item.file, refresh = true })
end

return {
  "folke/snacks.nvim",
  opts = function(_, opts)
    -- 先保留你原来的 dashboard 配置
    opts.dashboard = opts.dashboard or {}
    opts.dashboard.sections = {
      {
        section = "terminal",
        cmd = "echo \"Hello! Today is $(date '+%A, %B %d')\nTime: $(date '+%H:%M')\" | cowsay -r",
        height = 12,
        padding = 1,
        indent = 2,
        ttl = 0,
      },
      { section = "keys", gap = 1, padding = 1 },
      { icon = "󰔄 ", key = "L", desc = "LeetCode", action = ":Leet" },
      { section = "startup" },
    }

    -- explorer 里的 java-helper 快捷键
    opts.picker = opts.picker or {}
    opts.picker.sources = opts.picker.sources or {}
    opts.picker.sources.explorer = opts.picker.sources.explorer or {}

    local patch = require("java-helper.integrations.snacks_explorer").patch({
      -- 可选：java-helper 的配置
      author = "jasper",
      since_format = "%Y-%m-%d %H:%M:%S",
      sub_package = "com.jasper",
    }, {
      key = "J", -- explorer 列表里按 N 创建
      init_key = "M",
    })

    opts.picker.sources.explorer = vim.tbl_deep_extend("force", opts.picker.sources.explorer, patch, {
      actions = {
        explorer_expand_dir = explorer_expand_dir,
      },
      win = {
        list = {
          keys = {
            L = "explorer_expand_dir",
            Z = "explorer_close_all",
          },
        },
      },
    })
  end,
  keys = {
    {
      "<leader>gD",
      function()
        -- 尝试对比上游分支 (upstream)，如果没有上游则对比 main
        Snacks.picker.git_diff({
          base = "@{u}", -- @{u} 代表当前分支跟踪的远程分支，比写死 "origin" 更智能
          group = true,
        })
      end,
      desc = "Git Diff (Upstream)",
    },
    -- 禁用默认的 Git Diff (hunks) 映射 使用diffview的
    { "<leader>gd", false },
  },
}
