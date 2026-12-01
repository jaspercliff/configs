return {
  --实时渲染markdown
  require("plugins.markdown.render-markdown"),
  -- 浏览器渲染 eg：mermaid
  require("plugins.markdown.live-preview"),
  -- paste image in asstes
  require("plugins.markdown.img-clip"),
  -- buffer 内嵌渲染图片（kitty graphics protocol）
  require("plugins.markdown.image"),
  -- 1. 输完自动是2.  无序列表也是一样
  require("plugins.markdown.bullets"),
  require("plugins.markdown.plantuml"),
}
