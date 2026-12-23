{ pkgs, lib, wsl, ... }:
let
  aliases = import ./aliases.nix // lib.optionalAttrs wsl { op = "op.exe"; };
  zshScripts = [ "completion" "ghq" "history" "zoxide" ];
  toml = pkgs.formats.toml { };
in
{
  imports = [ ../mise ];

  home.file.".zshrc".source = ./.zshrc;
  xdg.configFile = {
    "zsh/aliases.zsh".text = lib.concatStrings (lib.mapAttrsToList
      (name: command: "alias ${name}=${lib.escapeShellArg command}\n") aliases);
    # Sheldon uses table order for startup (WSL PATH, mise, dotflow, then deferred plugins).
    "sheldon/plugins.toml".text = import ./sheldon.nix { inherit lib zshScripts; };
    "starship.toml".source = toml.generate "starship.toml" (import ../starship/default.nix);
  } // lib.listToAttrs (map (name:
    lib.nameValuePair "zsh/${name}.zsh" { source = ./. + "/${name}.zsh"; }
  ) zshScripts);
}
