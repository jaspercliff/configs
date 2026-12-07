-- ============================================================================
-- nvim-dap：Java 的 DAP 配置
-- ============================================================================
--
-- Java 的 adapter（dap.adapters.java）由 nvim-jdtls 的 setup_dap() 注册
-- （LazyVim Java extra 在 LspAttach 时调用），此处只负责预置 configuration：
--   1. launch：由 <leader>dc 按需为当前 main 类生成（见 config/java.lua）
--   2. attach：连接本地 5005（JDWP），配合 <leader>da 做 HotSwap

local DAP_JAVA = "java"
local REQUEST_ATTACH = "attach"
local ATTACH_NAME = "Debug (Attach) - Remote"
local JDWP_HOST = "127.0.0.1"
local JDWP_PORT = 5005

return {
  "mfussenegger/nvim-dap",
  config = function()
    local dap = require("dap")

    -- 远程/本地 attach 配置（<leader>dr 以 --debug-jvm 启动后再 attach）
    dap.configurations[DAP_JAVA] = {
      {
        type = DAP_JAVA,
        request = REQUEST_ATTACH,
        name = ATTACH_NAME,
        hostName = JDWP_HOST,
        port = JDWP_PORT,
      },
    }
  end,
}
