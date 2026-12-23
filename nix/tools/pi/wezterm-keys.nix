{ lib, wsl, ... }:
{
  # Windows WezTerm sends ESC CR (Alt+Enter) for Shift+Enter, including over SSH.
  home.file.".pi/agent/keybindings.json".text = builtins.toJSON ({
    "tui.input.newLine" = [ "shift+enter" "ctrl+j" "alt+enter" ];
  } // lib.optionalAttrs (!wsl) {
    "app.message.followUp" = [ "alt+shift+enter" ];
  });
}
