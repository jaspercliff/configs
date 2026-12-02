-- 修复 LazyVim 的 ensure_installed 重复项导致的并发安装冲突：
-- clangd extra 与 rust extra 都会把 codelldb 加入 ensure_installed，
-- lsp refresh 遍历时对同一包调用两次 install()，
-- 触发 mason-core "Package is already installing." 报错。
-- 这里在 mason.nvim 的 config 执行前对列表去重（opts_extend 合并之后）。

return {
  "mason-org/mason.nvim",
  opts = function(_, opts)
    local seen = {}
    local deduped = {}
    for _, tool in ipairs(opts.ensure_installed or {}) do
      if not seen[tool] then
        seen[tool] = true
        deduped[#deduped + 1] = tool
      end
    end
    opts.ensure_installed = deduped
    return opts
  end,
}
