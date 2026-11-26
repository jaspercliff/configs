-- Mermaid 代码块 -> mmdc 渲染为 PNG -> image.nvim 内嵌显示
-- 依赖：图形协议终端（Kitty / WezTerm / Ghostty）、image.nvim、mmdc

local MMDC_BIN = "mmdc"
local MARKDOWN_LANGUAGE = "markdown"
local BLOCK_CAPTURE = "block"
local CONTENT_CAPTURE = "content"
local MERMAID_QUERY = [[
(fenced_code_block
  (info_string (language) @language)
  (code_fence_content) @content
  (#eq? @language "mermaid")) @block
]]
local MERMAID_EXTENSION = "mmd"
local PNG_EXTENSION = "png"
local PUPPETEER_CONFIG_EXTENSION = "json"
local DOT = "."
local ZERO = 0
local ONE = 1

local INPUT_FLAG = "-i"
local OUTPUT_FLAG = "-o"
local BACKGROUND_FLAG = "-b"
local BACKGROUND_COLOR = "white"
local SCALE_FLAG = "-s"
local SCALE_FACTOR = "2"
local PUPPETEER_CONFIG_FLAG = "-p"
-- 受限环境（容器 / 沙箱）下 Chrome 需要关闭自身沙箱
local PUPPETEER_ARGS = {
  "--no-sandbox",
  "--disable-setuid-sandbox",
  "--disable-dev-shm-usage",
}

local IMAGE_NAMESPACE = "mermaid"
local IMAGE_ID_TEMPLATE = "mermaid:%d:%d"
local IMAGE_X = ZERO
local IMAGE_Y_OFFSET = ZERO

local AUGROUP_NAME = "mermaid_inline"
local RENDER_COMMAND = "MermaidRender"
local RENDER_ALL_COMMAND = "MermaidRenderAll"
local CLEAR_COMMAND = "MermaidClear"

local NOT_IN_BLOCK_MESSAGE = "[mermaid] 光标不在 mermaid 代码块中"
local MMDC_MISSING_MESSAGE = "[mermaid] 未找到 mmdc，请先安装 @mermaid-js/mermaid-cli"
local RENDER_FAILED_TEMPLATE = "[mermaid] 渲染失败: %s"
local RENDER_DONE_MESSAGE = "[mermaid] 渲染完成"

local M = {}

local function get_content_lines(buf, content_node)
  local start_row = content_node:start()
  local end_row, end_col = content_node:end_()
  if end_col == ZERO then end_row = end_row - ONE end
  return vim.api.nvim_buf_get_lines(buf, start_row, end_row + ONE, false)
end

local function get_mermaid_blocks(buf)
  local parser = vim.treesitter.get_parser(buf, MARKDOWN_LANGUAGE)
  if not parser then return {} end

  local query = vim.treesitter.query.parse(MARKDOWN_LANGUAGE, MERMAID_QUERY)
  local tree = parser:parse()[ONE]
  if not tree then return {} end

  local collected = {}
  local current_block
  for capture_id, node in query:iter_captures(tree:root(), buf) do
    local capture_name = query.captures[capture_id]

    if capture_name == BLOCK_CAPTURE then
      local start_row, _, end_row = node:range()
      current_block = { start_row = start_row, end_row = end_row }
      table.insert(collected, current_block)
    elseif capture_name == CONTENT_CAPTURE and current_block then
      current_block.lines = get_content_lines(buf, node)
    end
  end

  local blocks = {}
  for _, block in ipairs(collected) do
    if block.lines then table.insert(blocks, block) end
  end
  table.sort(blocks, function(left, right) return left.start_row < right.start_row end)
  return blocks
end

local function clear_buffer_images(buf)
  local image_api = require("image")
  for _, image in ipairs(image_api.get_images({ buffer = buf, namespace = IMAGE_NAMESPACE })) do
    image_api.clear(image.id)
  end
end

local function render_block(buf, win, block)
  if vim.fn.executable(MMDC_BIN) ~= ONE then
    vim.notify(MMDC_MISSING_MESSAGE, vim.log.levels.ERROR)
    return
  end

  local base_path = vim.fn.tempname()
  local input_path = base_path .. DOT .. MERMAID_EXTENSION
  local output_path = base_path .. DOT .. PNG_EXTENSION
  local puppeteer_config_path = base_path .. DOT .. PUPPETEER_CONFIG_EXTENSION
  vim.fn.writefile(block.lines, input_path)
  vim.fn.writefile({ vim.json.encode({ args = PUPPETEER_ARGS }) }, puppeteer_config_path)

  local image_id = string.format(IMAGE_ID_TEMPLATE, buf, block.start_row)
  local image_api = require("image")
  image_api.clear(image_id)

  vim.system({
    MMDC_BIN,
    INPUT_FLAG,
    input_path,
    OUTPUT_FLAG,
    output_path,
    BACKGROUND_FLAG,
    BACKGROUND_COLOR,
    SCALE_FLAG,
    SCALE_FACTOR,
    PUPPETEER_CONFIG_FLAG,
    puppeteer_config_path,
  }, { text = true }, function(result)
    vim.schedule(function()
      if result.code ~= ZERO then
        local error_message = result.stderr ~= "" and result.stderr or result.stdout
        vim.notify(string.format(RENDER_FAILED_TEMPLATE, error_message), vim.log.levels.ERROR)
        return
      end

      if not vim.api.nvim_buf_is_valid(buf) or not vim.api.nvim_win_is_valid(win) then return end

      local image = image_api.from_file(output_path, {
        id = image_id,
        window = win,
        buffer = buf,
        with_virtual_padding = true,
        namespace = IMAGE_NAMESPACE,
      })
      if not image then return end

      image:render({ x = IMAGE_X, y = block.start_row + IMAGE_Y_OFFSET })
      vim.notify(RENDER_DONE_MESSAGE, vim.log.levels.INFO)
    end)
  end)
end

local function render_at_cursor()
  local win = vim.api.nvim_get_current_win()
  local buf = vim.api.nvim_win_get_buf(win)
  local cursor_row = vim.api.nvim_win_get_cursor(win)[ONE] - ONE

  for _, block in ipairs(get_mermaid_blocks(buf)) do
    if cursor_row >= block.start_row and cursor_row <= block.end_row then
      render_block(buf, win, block)
      return
    end
  end

  vim.notify(NOT_IN_BLOCK_MESSAGE, vim.log.levels.WARN)
end

local function render_all()
  local win = vim.api.nvim_get_current_win()
  local buf = vim.api.nvim_win_get_buf(win)
  for _, block in ipairs(get_mermaid_blocks(buf)) do
    render_block(buf, win, block)
  end
end

function M.setup()
  local group = vim.api.nvim_create_augroup(AUGROUP_NAME, { clear = true })
  vim.api.nvim_create_autocmd("BufWipeout", {
    group = group,
    callback = function(args) clear_buffer_images(args.buf) end,
  })

  vim.api.nvim_create_user_command(RENDER_COMMAND, render_at_cursor, {})
  vim.api.nvim_create_user_command(RENDER_ALL_COMMAND, render_all, {})
  vim.api.nvim_create_user_command(CLEAR_COMMAND, function()
    clear_buffer_images(vim.api.nvim_get_current_buf())
  end, {})
end

return M
