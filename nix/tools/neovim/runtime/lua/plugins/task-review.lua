local task = require("lib.ai_task")

return {
  {
    "georgeguimaraes/review.nvim",
    dependencies = {
      {
        "esmuellert/codediff.nvim",
        build = "bash build.sh",
        opts = { explorer = { open_on_empty = true } },
        init = function()
          -- Build the diff library from the pinned source; use polling without the optional watcher.
          vim.env.VSCODE_DIFF_NO_AUTO_INSTALL = "1"
          vim.env.CODEDIFF_WATCHER_NO_AUTO_INSTALL = "1"
        end,
      },
      "MunifTanjim/nui.nvim",
    },
    init = function()
      if vim.env.HERDR_ENV == "1" then
        vim.keymap.set("x", "<leader>as", function()
          local lines = vim.fn.getregion(vim.fn.getpos("v"), vim.fn.getpos("."), { type = vim.fn.mode() })
          task.paste(table.concat(lines, "\n"))
        end, { desc = "Share selection with AI" })
        vim.keymap.set("n", "<leader>ab", task.share_file, { desc = "Share file with AI" })
        vim.keymap.set("n", "<leader>ap", task.pick_target, { desc = "Pick AI pane" })
      end
      vim.api.nvim_create_user_command("AITask", function(opts)
        if #opts.fargs == 0 then
          return task.prompt_start()
        end
        assert(#opts.fargs == 2, "使い方: :AITask {claude|codex|opencode} {新規ブランチ名}")
        task.start(unpack(opts.fargs))
      end, { nargs = "*" })
    end,
    opts = {
      export = { clear_on_close = false, clipboard = false },
      keymaps = {
        send_sidekick = false,
        readonly_toggle_reviewed = "<leader>aa",
        toggle_reviewed = "<leader>aa",
      },
    },
    keys = {
      { "<leader>dv", task.toggle_review, desc = "Toggle review tab" },
      { "<leader>av", task.send_review, desc = "Paste review into task AI" },
    },
  },
}
