-- CSS 类名双向导航：纯配置实现，不依赖额外插件。
--
-- 作用域隔离（重要）：
--   只在模板文件（tsx/jsx/html/vue ...）和 CSS 类文件上注册 buffer-local 映射，
--   其它 filetype（Java 及所有其它 LSP）完全走 LazyVim 默认的 gd / gr。
--   双重保险：注册阶段按 FileType 收窄 + 调用阶段再判一次 filetype，
--   即使映射因旧会话残留 / LspAttach 覆盖被误注册到 Java 上，
--   M.definition / M.references 也会直接回退原生 LSP，绝不执行 CSS 搜索。
--
-- gd：仅 SOURCE_FILETYPES，在类名上跳到 CSS 定义（找不到回退 LSP definition）
-- gr：仅 CSS_FILETYPES，在类名上查模板里的使用位置（找不到回退 LSP references）

local M = {}

local CSS_FILETYPES = { "css", "scss", "less", "sass" }
local SOURCE_FILETYPES = { "typescriptreact", "javascriptreact", "html", "vue", "svelte", "astro" }
local CSS_EXTENSIONS = { "css", "scss", "less", "sass" }
local SOURCE_EXTENSIONS = { "html", "htm", "jsx", "tsx", "vue", "svelte", "astro" }
local ROOT_MARKERS = { "package.json", ".git" }
local EXCLUDED_GLOBS = { "!node_modules/**", "!dist/**", "!build/**" }

local DEFINITION_TITLE = "CSS class definitions"
local REFERENCES_TITLE = "CSS class usages"
local CLASS_ATTRIBUTE = "class"
local SELECTOR_PREFIX = "."
local WORD_CHAR = "[%w_-]"

local DEFINITION_KEY = "gd"
local REFERENCES_KEY = "gr"
local DEFINITION_DESC = "Goto CSS class definition"
local REFERENCES_DESC = "Find CSS class usages"
local AUGROUP_NAME = "jasper_css_nav"
local FILETYPE_EVENT = "FileType"
local NORMAL_MODE = "n"

local function add_glob_args(args, extensions)
  for _, extension in ipairs(extensions) do
    table.insert(args, "--glob")
    table.insert(args, "*." .. extension)
  end
  for _, glob in ipairs(EXCLUDED_GLOBS) do
    table.insert(args, "--glob")
    table.insert(args, glob)
  end
end

local function parse_vimgrep(stdout, root)
  local items = {}
  for line in vim.gsplit(stdout, "\n") do
    local filename, lnum, col, text = line:match("^(.-):(%d+):(%d+):(.*)$")
    if filename then
      -- rg 输出的是相对它自己 cwd 的路径，这里转成绝对路径
      local absolute = filename:match("^/") and filename or vim.fs.joinpath(root, filename)
      table.insert(items, {
        filename = vim.fs.normalize(absolute),
        lnum = tonumber(lnum),
        col = tonumber(col),
        text = text,
      })
    end
  end
  return items
end

local function run_rg(pattern, extensions)
  local root = vim.fs.root(0, ROOT_MARKERS) or vim.fn.getcwd()
  local args = { "rg", "--vimgrep", "--color", "never", "--no-messages", "--fixed-strings" }
  add_glob_args(args, extensions)
  table.insert(args, "--")
  table.insert(args, pattern)
  table.insert(args, ".")

  local result = vim.system(args, { cwd = root, text = true }):wait()
  -- rg 的退出码 1 表示没有匹配，不算错误
  if result.code > 1 then
    return {}
  end
  return parse_vimgrep(result.stdout, root)
end

local function class_under_cursor()
  local line = vim.api.nvim_get_current_line()
  local col = vim.api.nvim_win_get_cursor(0)[2] + 1
  local start_col = col
  local end_col = col

  -- 不依赖 iskeyword，手工按类名字符集向两侧扩展
  while start_col > 1 and line:sub(start_col - 1, start_col - 1):match(WORD_CHAR) do
    start_col = start_col - 1
  end
  while end_col <= #line and line:sub(end_col + 1, end_col + 1):match(WORD_CHAR) do
    end_col = end_col + 1
  end

  local word = line:sub(start_col, end_col)
  if word == "" then
    return nil
  end
  return word
end

local function is_boundary(char)
  return char == "" or not char:match(WORD_CHAR)
end

local function has_token(text, token)
  local from = 1
  while true do
    local start_pos, end_pos = text:find(token, from, true)
    if not start_pos then
      return false
    end
    local prev = text:sub(start_pos - 1, start_pos - 1)
    local next = text:sub(end_pos + 1, end_pos + 1)
    if is_boundary(prev) and is_boundary(next) then
      return true
    end
    from = end_pos + 1
  end
end

local function open_results(items, title, jump_on_single)
  if #items == 0 then
    return false
  end
  if jump_on_single and #items == 1 then
    local item = items[1]
    vim.cmd("edit " .. vim.fn.fnameescape(item.filename))
    vim.api.nvim_win_set_cursor(0, { item.lnum, item.col - 1 })
    return true
  end
  vim.fn.setqflist({}, " ", { title = title, items = items })
  vim.cmd("copen")
  return true
end

-- buffer id 0 在 nvim_buf_is_valid 里恒为 false，统一归一化成真实 buffer id，
-- 避免 is_* 判断在传入 0（当前 buffer 的惯用写法）时误判。
local function current_buf()
  return vim.api.nvim_get_current_buf()
end

local function normalize_buf(buf)
  if buf == nil or buf == 0 then
    return current_buf()
  end
  return buf
end

local function fallback_definition()
  pcall(vim.lsp.buf.definition)
end

local function fallback_references()
  pcall(vim.lsp.buf.references)
end

function M.definition()
  -- 运行时兜底：非模板 buffer 一律回退原生 LSP，不跑 rg、不写 CSS quickfix。
  if not M.is_source_filetype(current_buf()) then
    fallback_definition()
    return
  end

  local class = class_under_cursor()
  if not class then
    fallback_definition()
    return
  end

  local selector = SELECTOR_PREFIX .. class
  local items = vim.tbl_filter(function(item)
    local next_pos = item.col + #selector
    return is_boundary(item.text:sub(next_pos, next_pos))
  end, run_rg(selector, CSS_EXTENSIONS))

  if not open_results(items, DEFINITION_TITLE .. ": " .. class, true) then
    fallback_definition()
  end
end

function M.references()
  -- 运行时兜底：非 CSS buffer（Java 等）一律回退原生 LSP，
  -- 不跑 rg、不写 "CSS class usages" quickfix。
  if not M.is_css_filetype(current_buf()) then
    fallback_references()
    return
  end

  local class = class_under_cursor()
  if not class then
    fallback_references()
    return
  end

  local items = vim.tbl_filter(function(item)
    return has_token(item.text, class)
  end, run_rg(CLASS_ATTRIBUTE, SOURCE_EXTENSIONS))

  if not open_results(items, REFERENCES_TITLE .. ": " .. class, false) then
    fallback_references()
  end
end

-- 给 plugins/nvim-lsp.lua 的 enabled 回调复用：判断某个 buffer 是否属于本模块接管范围。
function M.is_source_filetype(buf)
  local target = normalize_buf(buf)
  if not vim.api.nvim_buf_is_valid(target) then
    return false
  end
  return vim.list_contains(SOURCE_FILETYPES, vim.bo[target].filetype)
end

function M.is_css_filetype(buf)
  local target = normalize_buf(buf)
  if not vim.api.nvim_buf_is_valid(target) then
    return false
  end
  return vim.list_contains(CSS_FILETYPES, vim.bo[target].filetype)
end

-- 只按 filetype 注册 buffer-local 映射，不进入 LSP keymap 体系。
-- plugins/nvim-lsp.lua 里对应的默认 gd/gr 会用 enabled 让出目标 filetype，
-- 因此 LspAttach 时不会把这里的映射覆盖掉。
function M.setup()
  local group = vim.api.nvim_create_augroup(AUGROUP_NAME, { clear = true })
  local patterns = vim.list_extend(vim.deepcopy(SOURCE_FILETYPES), CSS_FILETYPES)
  vim.api.nvim_create_autocmd(FILETYPE_EVENT, {
    group = group,
    pattern = patterns,
    callback = function(args)
      if M.is_source_filetype(args.buf) then
        vim.keymap.set(NORMAL_MODE, DEFINITION_KEY, M.definition, {
          buffer = args.buf,
          desc = DEFINITION_DESC,
        })
      end
      if M.is_css_filetype(args.buf) then
        vim.keymap.set(NORMAL_MODE, REFERENCES_KEY, M.references, {
          buffer = args.buf,
          desc = REFERENCES_DESC,
          nowait = true,
        })
      end
    end,
  })
end

return M
