-- 浏览器端 Markdown 实时预览。
-- 在插件生成的 HTML 中内联注入 plantuml-preview.js，
-- 让 ```plantuml 代码块与内置 mermaid 一样直接渲染成图片。
-- 静态资源目录属于插件目录，升级会被覆盖，所以脚本内联而不落盘到插件。

local PLANTUML_PLUGIN_NAME = "plantuml.nvim"
local PLANTUML_SPEC_MODULE = "plugins.markdown.plantuml"
local PLANTUML_MODULE = "plantuml"
local TEMPLATE_MODULE = "livepreview.template"
local LIVE_PREVIEW_MODULE = "livepreview"
local LAZY_MODULE = "lazy"

local JS_FILENAME = "plantuml-preview.js"
local BODY_END_TAG = "</body>"
local LOCAL_SERVER_URL_TEMPLATE = "http://127.0.0.1:%d"
local PUBLIC_SERVER_URL = "http://www.plantuml.com/plantuml"
local SCRIPT_TEMPLATE = "<script>window.LIVEPREVIEW_PLANTUML_SERVER=%s;</script><script>%s</script>"
local JS_READ_ERROR_TEMPLATE = "[live-preview] 无法读取 %s：%s"
local PLANTUML_START_ERROR_TEMPLATE = "[live-preview] 启动 PlantUML 服务失败：%s"

local START_KEY = "<leader>mp"
local CLOSE_KEY = "<leader>mc"
local START_KEY_DESC = "开启 Markdown 实时预览（含 PlantUML）"
local CLOSE_KEY_DESC = "关闭 Markdown 实时预览"
local START_COMMAND = "LivePreview start"
local CLOSE_COMMAND = "LivePreview close"

local PORT = 5678

-- 单一数据源：直接读 plantuml.nvim 的 spec，避免两处重复写端口
local function plantuml_server_url()
  local ok, spec = pcall(require, PLANTUML_SPEC_MODULE)
  if not ok or type(spec) ~= "table" or not spec.opts then
    return PUBLIC_SERVER_URL
  end
  local opts = spec.opts
  if opts.use_docker then
    return string.format(LOCAL_SERVER_URL_TEMPLATE, opts.docker_port)
  end
  return opts.plantuml_server_url or PUBLIC_SERVER_URL
end

local function read_inline_script()
  local source = debug.getinfo(1, "S").source:sub(2)
  local path = vim.fs.joinpath(vim.fn.fnamemodify(source, ":h"), JS_FILENAME)
  local ok, lines_or_err = pcall(vim.fn.readfile, path)
  if not ok then
    vim.notify(string.format(JS_READ_ERROR_TEMPLATE, path, tostring(lines_or_err)), vim.log.levels.ERROR)
    return nil
  end
  return table.concat(lines_or_err, "\n")
end

-- toHTML 内部通过 M.md2html 动态查表，覆盖该函数即可影响首次页面与后续刷新
local function inject_plantuml_script()
  local script = read_inline_script()
  if not script then return end

  local template = require(TEMPLATE_MODULE)
  local original_md2html = template.md2html
  local tag = string.format(SCRIPT_TEMPLATE, vim.json.encode(plantuml_server_url()), script)

  template.md2html = function(md)
    local html = original_md2html(md)
    -- 用函数形式做替换，避免脚本内容里的 % 被当成 gsub 转义符
    return (html:gsub(BODY_END_TAG, function()
      return tag .. BODY_END_TAG
    end))
  end
end

-- 图片由 plantuml.nvim 管理的 docker 容器提供，预览前先把它拉起来
local function ensure_plantuml_server()
  local ok, err = pcall(function()
    require(LAZY_MODULE).load({ plugins = { PLANTUML_PLUGIN_NAME } })
    require(PLANTUML_MODULE).start()
  end)
  if not ok then
    vim.notify(string.format(PLANTUML_START_ERROR_TEMPLATE, tostring(err)), vim.log.levels.WARN)
  end
end

local function start_preview()
  ensure_plantuml_server()
  vim.cmd(START_COMMAND)
end

return {
  "brianhuster/live-preview.nvim",
  dependencies = {
    "folke/snacks.nvim",
  },
  keys = {
    { START_KEY, start_preview, desc = START_KEY_DESC },
    { CLOSE_KEY, "<cmd>" .. CLOSE_COMMAND .. "<cr>", desc = CLOSE_KEY_DESC },
  },
  opts = {
    port = PORT,
  },
  config = function(_, opts)
    require(LIVE_PREVIEW_MODULE).setup(opts)
    inject_plantuml_script()
  end,
}
