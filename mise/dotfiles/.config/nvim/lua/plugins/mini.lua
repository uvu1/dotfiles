return {
  {
    "nvim-mini/mini.pairs",
    event = "InsertEnter",
    config = function()
      local pairs = require("mini.pairs")
      pairs.setup()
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
