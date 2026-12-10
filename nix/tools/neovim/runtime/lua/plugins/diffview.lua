return {
  {
    "sindrets/diffview.nvim",
    cmd = {
      "DiffviewOpen",
      "DiffviewClose",
      "DiffviewToggleFiles",
      "DiffviewFocusFiles",
      "DiffviewRefresh",
      "DiffviewFileHistory",
    },
    opts = {
      enhanced_diff_hl = true,
      view = {
        merge_tool = {
          layout = "diff3_mixed",
          disable_diagnostics = true,
        },
      },
    },
    keys = {
      {
        "<leader>dd",
        function()
          if require("diffview.lib").get_current_view() then
            vim.cmd.DiffviewClose()
          else
            vim.cmd.DiffviewOpen()
          end
        end,
        desc = "Toggle Diffview",
      },
      { "<leader>dm", "<cmd>DiffviewOpen origin/HEAD...HEAD<cr>", desc = "Diff against merge base (Diffview)" },
      { "<leader>dh", "<cmd>DiffviewFileHistory<cr>", desc = "Repository history (Diffview)" },
      { "<leader>df", "<cmd>DiffviewFileHistory %<cr>", desc = "Current file history (Diffview)" },
      { "<leader>dt", "<cmd>DiffviewToggleFiles<cr>", desc = "Toggle file panel (Diffview)" },
    },
  },
}
