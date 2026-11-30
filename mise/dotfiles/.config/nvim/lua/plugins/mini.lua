return {
  {
    "nvim-mini/mini.pairs",
    event = "InsertEnter",
    config = function()
      local pairs = require("mini.pairs")
      pairs.setup()
      local paren_pattern = pairs.config.mappings[")"].neigh_pattern
      vim.keymap.set("i", ")", function()
        local row, col = unpack(vim.api.nvim_win_get_cursor(0))
        local line = vim.api.nvim_get_current_line()
        if not (vim.g.minipairs_disable or vim.b.minipairs_disable) and line:sub(col + 1):match("^[ \t]*$") then
          local _, close_col = vim.fn.getline(row + 1):find("^[ \t]*%)")
          if close_col then
            return vim.keycode(("<Cmd>call cursor(%d, %d)<CR>"):format(row + 1, close_col + 1))
          end
        end
        return pairs.close("()", paren_pattern)
      end, { expr = true, replace_keycodes = false })
      local angle_brackets = { rust = true, typescript = true, typescriptreact = true }
      vim.keymap.set("i", ">", function()
        return angle_brackets[vim.bo.filetype] and pairs.close("<>", "..") or ">"
      end, { expr = true, replace_keycodes = false })
      vim.keymap.set("i", "<CR>", function()
        return pairs.cr()
      end, { expr = true, replace_keycodes = true })
    end,
  },
  {
    "nvim-mini/mini.icons",
    event = "VeryLazy",
    config = function()
      require("mini.icons").setup()
      MiniIcons.mock_nvim_web_devicons()
    end,
  },
  {
    -- treesj の置き換え。キーは <leader>ts を維持。
    "nvim-mini/mini.splitjoin",
    keys = {
      {
        "<leader>ts",
        function()
          require("mini.splitjoin").toggle()
        end,
        desc = "Toggle split/join",
      },
    },
    opts = {
      -- 既定の gS は無効化し、<leader>ts を上のキーマップで明示的に呼ぶ。
      mappings = { toggle = "" },
    },
  },
}
