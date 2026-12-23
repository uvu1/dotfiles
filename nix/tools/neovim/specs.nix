{ lib, nixvim, pins }:
let
  # Keep lazy's load triggers on both hosts. An empty opts table means "call setup()".
  toLua = nixvim.lua.toLua' { removeEmptyAttrValues = false; };
  modules = [
    "blink" "colorscheme" "conform" "diffview" "gitsigns" "leetcode"
    "lsp" "lualine" "mini" "nvim-lint" "snacks" "task-review"
    "treesitter" "treesitter-textobjects"
  ] ++ lib.optional (pins ? "cord.nvim") "cord";
  key = lhs: rhs: desc: { __unkeyed-1 = lhs; __unkeyed-2 = rhs; inherit desc; };
  flash = lhs: mode: method: desc:
    key lhs (nixvim.mkRaw ''function() require("flash").${method}() end'') desc // { inherit mode; };
  popup = row: height: {
    relative = "editor";
    position = { inherit row; col = "50%"; };
    size = { inherit height; width = 70; };
    border.padding = [ 0 1 ];
  };
  settings = lib.optionalAttrs (pins ? "vim-wakatime") {
    "vim-wakatime".lazy = false;
  } // lib.optionalAttrs (pins ? "pi.nvim") {
    "pi.nvim" = {
      cmd = [ "PiAsk" "PiAskSelection" "PiCancel" "PiToggleSession" "PiLog" ];
      opts = { thinking = "low"; context.diagnostics.enabled = true; };
    };
  } // {
    "flash.nvim" = {
      event = "VeryLazy";
      opts = {};
      keys = [
        (flash "s" [ "n" "x" "o" ] "jump" "Flash")
        (flash "S" [ "n" "x" "o" ] "treesitter" "Flash Treesitter")
        (flash "r" "o" "remote" "Remote Flash")
        (flash "R" [ "o" "x" ] "treesitter_search" "Treesitter Search")
        (flash "<c-s>" "c" "toggle" "Toggle Flash Search")
      ];
    };
    "nvim-surround" = {
      event = "VeryLazy";
      keys = [ ((key "gS" "<Plug>(nvim-surround-visual)" "Add surrounding pair") // { mode = "x"; }) ];
    };
    "mini.splitjoin" = {
      keys = [ (key "<leader>ts" (nixvim.mkRaw ''function() require("mini.splitjoin").toggle() end'') "Toggle split/join") ];
      opts.mappings.toggle = "";
    };
    "noice.nvim" = {
      event = "VeryLazy";
      dependencies = [ pins."nui.nvim".repo pins."snacks.nvim".repo ];
      opts = {
        lsp.signature.enabled = false;
        cmdline.view = "cmdline_popup";
        presets = {
          bottom_search = false;
          command_palette = false;
          long_message_to_split = false;
          lsp_doc_border = false;
        };
        views = {
          cmdline_popup = popup "25%" "auto";
          cmdline_popupmenu = popup "31%" 10;
        };
      };
    };
    "which-key.nvim" = {
      event = "VeryLazy";
      keys = [
        (key "<leader>?" (nixvim.mkRaw ''function() require("which-key").show({ global = false }) end'') "Buffer local Keymaps(which-key)")
      ];
      opts.spec = lib.mapAttrsToList (prefix: group: { __unkeyed-1 = "<leader>${prefix}"; inherit group; }) {
        f = "Find"; m = "Remote"; g = "Goto/LSP"; s = "Symbols";
        d = "Git/Diff"; c = "Code"; a = "AI"; u = "UI";
      };
    };
    "ts-comments.nvim" = { opts = {}; event = "VeryLazy"; };
    "rainbow-delimiters.nvim" = {
      event = [ "BufReadPost" "BufNewFile" ]; dependencies = [ pins."nvim-treesitter".repo ];
    };
    "nvim-treesitter-context" = {
      event = "BufReadPost"; dependencies = [ pins."nvim-treesitter".repo ];
      opts = { max_lines = 3; mode = "cursor"; };
    };
  };
  spec = lib.mapAttrsToList (name: options: { __unkeyed-1 = pins.${name}.repo; } // options) settings;
in
{
  inherit modules;
  lua = ''
    local specs = ${toLua spec}
    for _, module in ipairs(${toLua modules}) do
      local plugin = require("plugins." .. module)
      table.insert(specs, plugin)
    end
    return specs
  '';
}
