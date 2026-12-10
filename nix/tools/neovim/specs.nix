{ lib, pins, workMac }:
let
  # Lua modules below implement callbacks, project discovery and custom UI.
  modules = [
    "blink" "claudecode" "colorscheme" "conform" "diffview" "flash" "gitsigns"
    "lsp" "lualine" "mini" "noice" "nvim-lint" "snacks" "surround" "task-review"
    "treesitter" "treesitter-textobjects" "whichkey"
  ] ++ lib.optional (!workMac) "cord";
  settings = {
    "ts-comments.nvim" = { opts = {}; event = "VeryLazy"; };
    "rainbow-delimiters.nvim" = {
      event = [ "BufReadPost" "BufNewFile" ]; dependencies = [ pins."nvim-treesitter".repo ];
    };
    "nvim-treesitter-context" = {
      event = "BufReadPost"; dependencies = [ pins."nvim-treesitter".repo ];
      opts = { max_lines = 3; mode = "cursor"; };
    };
    "leetcode.nvim" = {
      lazy = lib.generators.mkLuaInline ''vim.fn.argv(0, -1) ~= "leetcode.nvim"'';
      cmd = "Leet";
      dependencies = map (name: pins.${name}.repo) [ "snacks.nvim" "plenary.nvim" "nui.nvim" ];
      opts.arg = "leetcode.nvim";
    };
  } // lib.optionalAttrs (!workMac) { "vim-wakatime".lazy = false; };
  spec = lib.mapAttrsToList (name: options:
    lib.generators.mkLuaInline ''vim.tbl_extend("force", { ${builtins.toJSON pins.${name}.repo} }, ${lib.generators.toLua {} options})''
  ) settings;
in
{
  inherit modules;
  lua = ''
    local specs = ${lib.generators.toLua {} spec}
    for _, module in ipairs(${lib.generators.toLua {} modules}) do
      local plugin = require("plugins." .. module)
      table.insert(specs, plugin)
    end
    return specs
  '';
}
