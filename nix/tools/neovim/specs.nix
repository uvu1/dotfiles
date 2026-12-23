{ lib, pins }:
let
  # Lua modules below implement callbacks, project discovery and custom UI.
  modules = [
    "blink" "colorscheme" "conform" "diffview" "flash" "gitsigns" "leetcode"
    "lsp" "lualine" "mini" "noice" "nvim-lint" "snacks" "surround" "task-review"
    "treesitter" "treesitter-textobjects" "whichkey"
  ] ++ lib.optional (pins ? "cord.nvim") "cord";
  settings = lib.optionalAttrs (pins ? "vim-wakatime") {
    "vim-wakatime".lazy = false;
  } // lib.optionalAttrs (pins ? "pi.nvim") {
    "pi.nvim" = {
      cmd = [ "PiAsk" "PiAskSelection" "PiCancel" "PiToggleSession" "PiLog" ];
      opts = { thinking = "low"; context.diagnostics.enabled = true; };
    };
  } // {
    "ts-comments.nvim" = { opts = {}; event = "VeryLazy"; };
    "rainbow-delimiters.nvim" = {
      event = [ "BufReadPost" "BufNewFile" ]; dependencies = [ pins."nvim-treesitter".repo ];
    };
    "nvim-treesitter-context" = {
      event = "BufReadPost"; dependencies = [ pins."nvim-treesitter".repo ];
      opts = { max_lines = 3; mode = "cursor"; };
    };
  };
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
