-- PlantUML：.puml 文件实时预览 + Markdown 中 ```plantuml 代码块独立预览。
-- 浏览器预览复用 plantuml-server 容器；md 内联渲染见 live-preview.lua。

local PLANTUML_MODULE = "plantuml"
local FILETYPE_PLANTUML = "plantuml"
local FILETYPE_MARKDOWN = "markdown"

local FILE_EXTENSIONS = {
  puml = FILETYPE_PLANTUML,
  pu = FILETYPE_PLANTUML,
  plantuml = FILETYPE_PLANTUML,
}

local AUTO_LAUNCH_BROWSER_NEVER = "never"
local DOCKER_IMAGE = "plantuml/plantuml-server:jetty"
local HTTP_PORT = 8764
local DOCKER_PORT = 18080
local DEBOUNCE_MS = 300
local AUGROUP_NAME = "PlantUMLiveEdit"

local FENCE_OPEN_PATTERN = "^%s*```%s*([%w_%-]+)"
local FENCE_CLOSE_PATTERN = "^%s*```%s*$"
local PLANTUML_LANGS = { plantuml = true, puml = true }

local BROWSER_KEY = "<leader>mP"
local BROWSER_KEY_DESC = "PlantUML Browser Preview"
local NOT_IN_BLOCK_MESSAGE = "[plantuml] 光标不在 plantuml 代码块中"

-- 取光标所在的 ```plantuml / ```puml 代码块内容（不依赖 treesitter）
local function current_plantuml_block()
  local buf = vim.api.nvim_get_current_buf()
  local cursor_row = vim.api.nvim_win_get_cursor(0)[1]
  local lines = vim.api.nvim_buf_get_lines(buf, 0, -1, false)

  local open_row
  for row = cursor_row, 1, -1 do
    local line = lines[row]
    local lang = line:match(FENCE_OPEN_PATTERN)
    if lang then
      if not PLANTUML_LANGS[lang:lower()] then return nil end
      open_row = row
      break
    end
    -- 先碰到闭栅栏说明光标不在 plantuml 块内
    if line:match(FENCE_CLOSE_PATTERN) then return nil end
  end
  if not open_row then return nil end

  for row = open_row + 1, #lines do
    if lines[row]:match(FENCE_CLOSE_PATTERN) then
      local block = {}
      for content_row = open_row + 1, row - 1 do
        block[#block + 1] = lines[content_row]
      end
      return block
    end
  end
  return nil
end

-- update_diagram() 读的是当前 buffer，用 buf_call 把 scratch buffer 设为临时上下文，
-- 这样既不切窗口、也不污染 buffer 列表
local function preview_markdown_block(plantuml)
  local block = current_plantuml_block()
  if not block or #block == 0 then
    vim.notify(NOT_IN_BLOCK_MESSAGE, vim.log.levels.WARN)
    return
  end

  local scratch = vim.api.nvim_create_buf(false, true)
  vim.api.nvim_buf_set_lines(scratch, 0, -1, false, block)
  vim.api.nvim_buf_call(scratch, function()
    plantuml.start()
    plantuml.update_diagram()
    plantuml.open_browser()
  end)
  vim.api.nvim_buf_delete(scratch, { force = true })
end

local function preview_current()
  local plantuml = require(PLANTUML_MODULE)
  if vim.bo.filetype == FILETYPE_MARKDOWN then
    preview_markdown_block(plantuml)
    return
  end
  plantuml.start()
  plantuml.update_diagram()
  plantuml.open_browser()
end

return {
  "charlesnicholson/plantuml.nvim",
  -- md 里也要能加载插件，才能用 <leader>mP 预览代码块 / 由 live-preview 复用容器
  ft = { FILETYPE_PLANTUML, FILETYPE_MARKDOWN },

  init = function()
    vim.filetype.add({ extension = FILE_EXTENSIONS })
  end,

  opts = {
    auto_start = false,
    auto_update = true,
    http_port = HTTP_PORT,
    auto_launch_browser = AUTO_LAUNCH_BROWSER_NEVER,
    use_docker = true,
    docker_image = DOCKER_IMAGE,
    docker_port = DOCKER_PORT,
    docker_remove_on_stop = false,
  },

  config = function(_, opts)
    require(PLANTUML_MODULE).setup(opts)

    local update_timer
    vim.api.nvim_create_autocmd({ "TextChanged", "TextChangedI" }, {
      group = vim.api.nvim_create_augroup(AUGROUP_NAME, { clear = true }),
      callback = function()
        if vim.bo.filetype ~= FILETYPE_PLANTUML then
          return
        end
        if update_timer and not update_timer:is_closing() then
          update_timer:stop()
          update_timer:close()
        end
        update_timer = vim.defer_fn(function()
          update_timer = nil
          require(PLANTUML_MODULE).update_diagram()
        end, DEBOUNCE_MS)
      end,
    })
  end,

  keys = {
    {
      BROWSER_KEY,
      preview_current,
      desc = BROWSER_KEY_DESC,
    },
  },
}
