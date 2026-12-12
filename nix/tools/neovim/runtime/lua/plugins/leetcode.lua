return {
  {
    "kawre/leetcode.nvim",
    lazy = vim.fn.argv(0, -1) ~= "leetcode.nvim",
    cmd = "Leet",
    dependencies = { "folke/snacks.nvim", "nvim-lua/plenary.nvim", "MunifTanjim/nui.nvim" },
    opts = {
      arg = "leetcode.nvim",
      hooks = {
        enter = {
          function()
            require("lib.arai60").setup()
          end,
        },
        question_enter = {
          function(q)
            require("lib.arai60").enter(q)
          end,
        },
      },
    },
  },
}
