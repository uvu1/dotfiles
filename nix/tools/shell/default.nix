{ pkgs, lib, wsl, ... }:
let
  aliases = {
    edit = "nvim"; code = "nvim"; vim = "nvim";
    ga = "git add"; gaa = "git add ."; gst = "git status"; gcm = "git commit -m";
    gpl = "git pull"; gps = "git push";
    bat = "bat --style=plain --color=always --paging=always";
    fd = "fd --color=always --hidden --exclude .git";
    rg = "rg --color=always";
    ls = "eza --icons --group-directories-first --color=always";
  } // lib.optionalAttrs wsl { op = "op.exe"; };
  zshScripts = [ "completion" "ghq" "history" "zoxide" ];
  toml = pkgs.formats.toml { };
in
{
  home.file.".zshrc".source = ./.zshrc;
  xdg.configFile = {
    "zsh/aliases.zsh".text = lib.concatStrings (lib.mapAttrsToList
      (name: command: "alias ${name}=${lib.escapeShellArg command}\n") aliases);
    # Sheldon uses table order for startup (WSL PATH, mise, dotflow, then deferred plugins).
    "sheldon/plugins.toml".text = import ./sheldon.nix { inherit lib; };
    "mise/config.toml".source = toml.generate "mise.toml" (import ../mise/default.nix);
    "starship.toml".source = toml.generate "starship.toml" (import ../starship/default.nix);
  } // lib.genAttrs (map (name: "zsh/${name}.zsh") zshScripts)
    (name: { source = ./. + "/${builtins.baseNameOf name}"; });
}
