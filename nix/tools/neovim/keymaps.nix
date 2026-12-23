let
  bind = mode: key: action: desc: {
    inherit mode key action;
    options = { inherit desc; silent = true; };
  };
  normal = bind "n";
  window = direction: name:
    bind [ "n" "t" ] "<C-${direction}>" "<Cmd>wincmd ${direction}<CR>" "move to ${name} window";
  picker = key: source: desc:
    normal "<leader>${key}" { __raw = ''function() require("snacks").picker.${source}() end''; } desc;
in
[
  (window "h" "left")
  (window "l" "right")
  (window "j" "lower")
  (window "k" "upper")
  # WezTerm sends CSI u to distinguish Alt+[ / Alt+] from CSI / OSC.
  (normal "<M-[>" "<Cmd>bprevious<CR>" "previous buffer")
  (normal "<M-]>" "<Cmd>bnext<CR>" "next buffer")
  (normal "<Esc>" "<cmd>nohlsearch<CR>" "Clear search highlights")
  (normal "<leader>mc" ":connect ssh://" "Connect over SSH")
  (normal "<leader>mr" "<cmd>connect<cr>" "Select server or SSH host")
  (normal "<leader>mp" { __raw = ''require("lib.explorer").choose_directory''; } "Choose working directory")

  (picker "gd" "lsp_definitions" "Go to definitions")
  (picker "gr" "lsp_references" "Go to references")
  (picker "gi" "lsp_implementations" "Go to implementations")
  (picker "gy" "lsp_type_definitions" "Go to type definitions")
  (normal "<leader>grn" { __raw = "vim.lsp.buf.rename"; } "Rename symbol")
  (picker "gci" "lsp_incoming_calls" "Incoming calls")
  (picker "gco" "lsp_outgoing_calls" "Outgoing calls")
  (picker "ss" "lsp_symbols" "File symbols")
  (picker "sS" "lsp_workspace_symbols" "Workspace symbols")
  (picker "ff" "files" "Find files")
  (picker "fg" "grep" "Grep")
  (picker "fb" "buffers" "Buffers")
  (picker "fr" "recent" "Recent files")
  (picker "fd" "diagnostics" "Diagnostics")
  (picker "fD" "diagnostics_buffer" "Buffer diagnostics")
]
