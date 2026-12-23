return {
  {
    "nvim-treesitter/nvim-treesitter",
    branch = "main",
    lazy = false,
    config = function()
      -- SSH先でもNixvimが生成した言語一覧を使う。手元のパーサはNixで供給する。
      if
        not vim.env.DOTFILES_NVIM_PARSERS
        and vim.fn.executable("cc") == 1
        and vim.fn.executable("tree-sitter") == 1
      then
        require("nvim-treesitter").install(vim.g.dotfiles_ts_languages)
      end
    end,
  },
}
