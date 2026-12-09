return {
  {
    "keaising/im-select.nvim",
    event = { "InsertEnter", "InsertLeave" },
    opts = {
      -- Normal 模式使用英文
      default_im_select = "com.apple.keylayout.ABC",

      -- macOS 输入法控制工具
      default_command = "macism",

      -- 离开 Insert 自动切换英文
      set_default_events = {
        "InsertLeave",
        "CmdlineLeave",
      },

      -- 进入 Insert 恢复之前的输入法
      set_previous_events = {
        "InsertEnter",
      },

      async_switch_im = true,
    },
  },
}
