local BACKEND = "kitty"
local PROCESSOR = "magick_cli"
local MARKDOWN_FILETYPES = { "markdown" }
local IMAGE_FILE_PATTERNS = { "*.png", "*.jpg", "*.jpeg", "*.gif", "*.webp", "*.avif" }
local MAX_WIDTH_WINDOW_PERCENTAGE = 80
local MAX_HEIGHT_WINDOW_PERCENTAGE = 50

local RENDER_MERMAID_KEY = "<leader>mr"
local RENDER_ALL_MERMAID_KEY = "<leader>mR"
local CLEAR_MERMAID_KEY = "<leader>mC"
local RENDER_MERMAID_COMMAND = "<cmd>MermaidRender<cr>"
local RENDER_ALL_MERMAID_COMMAND = "<cmd>MermaidRenderAll<cr>"
local CLEAR_MERMAID_COMMAND = "<cmd>MermaidClear<cr>"
local TERM_PROGRAM_ENV = "TERM_PROGRAM"
local APPLE_TERMINAL = "Apple_Terminal"
local UNSUPPORTED_TERMINAL_MESSAGE = "[image] Terminal.app 不支持图形协议，请使用 Kitty / WezTerm / Ghostty"

return {
  "3rd/image.nvim",
  event = "VeryLazy",
  opts = {
    backend = BACKEND,
    processor = PROCESSOR,
    integrations = {
      markdown = {
        enabled = true,
        clear_in_insert_mode = false,
        download_remote_images = true,
        -- 图片直接内嵌在当前缓冲区，而不是只在光标处弹窗预览
        only_render_image_at_cursor = false,
        floating_windows = false,
        filetypes = MARKDOWN_FILETYPES,
      },
    },
    max_width_window_percentage = MAX_WIDTH_WINDOW_PERCENTAGE,
    max_height_window_percentage = MAX_HEIGHT_WINDOW_PERCENTAGE,
    -- 直接打开图片文件时也当作图片渲染
    hijack_file_patterns = IMAGE_FILE_PATTERNS,
  },
  -- Kitty / WezTerm / Ghostty 都实现了 Kitty graphics protocol，Terminal.app 不支持
  keys = {
    { RENDER_MERMAID_KEY, RENDER_MERMAID_COMMAND, desc = "渲染光标处 Mermaid 图" },
    { RENDER_ALL_MERMAID_KEY, RENDER_ALL_MERMAID_COMMAND, desc = "渲染全部 Mermaid 图" },
    { CLEAR_MERMAID_KEY, CLEAR_MERMAID_COMMAND, desc = "清除 Mermaid 图" },
  },
  config = function(_, opts)
    if vim.env[TERM_PROGRAM_ENV] == APPLE_TERMINAL then
      vim.notify(UNSUPPORTED_TERMINAL_MESSAGE, vim.log.levels.WARN)
    end
    require("image").setup(opts)
    require("plugins.markdown.mermaid-inline").setup()
  end,
}
