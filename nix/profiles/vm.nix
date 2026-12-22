{ config, pkgs, unstable, ... }:
let
  browserBridge = mode: name: pkgs.writeShellScriptBin name ''
    exec ${pkgs.python3}/bin/python3 ${../tools/herdr/browser-bridge.py} ${mode} "$@"
  '';
  # dev で CLI が指定した URL を Herdr のクライアント側で開けるようにする。
  wslviewLink = pkgs.writeShellScriptBin "wslview" ''
    case "''${1:-}" in
      *[[:space:][:cntrl:]]*) ;;
      http://?*|https://?*)
        if [ "$#" -eq 1 ]; then
          if [ -t 1 ]; then
            printf '\033]8;;%s\033\\%s\033]8;;\033\\\n' "$1" "$1"
          else
            printf '%s\n' "$1"
          fi
          exit "$?"
        fi
        ;;
    esac
    printf '%s\n' 'Usage: wslview <http(s) URL>' >&2
    exit 2
  '';
in
{
  imports = [ ../common/home.nix ../tools/wakatime ];
  _module.args.wsl = false;
  programs.herdrFollowInput.enable = true;
  # Only the op subprocess receives the service account token.
  _module.args.devOp = pkgs.writeShellScript "dev-op" ''
    tokenFile="$HOME/.config/op/dev-apikeys.token"
    [[ -s "$tokenFile" ]] || exit 1
    OP_SERVICE_ACCOUNT_TOKEN=$(<"$tokenFile") || exit 1
    [[ "$OP_SERVICE_ACCOUNT_TOKEN" == ops_* ]] || exit 1
    export OP_SERVICE_ACCOUNT_TOKEN
    exec ${unstable._1password-cli}/bin/op "$@"
  '';
  home.username = "uvu1";
  home.homeDirectory = "/home/${config.home.username}";

  home.packages = [
    wslviewLink
    (browserBridge "open" "xdg-open")
    (browserBridge "open" "open")
    (browserBridge "serve" "dev-browser-serve")
  ];

  # WSL WezTerm sends Shift+Enter as ESC CR even when Pi runs over SSH.
  home.file.".pi/agent/keybindings.json".text = builtins.toJSON {
    "tui.input.newLine" = [ "shift+enter" "ctrl+j" "alt+enter" ];
    "app.message.followUp" = [ "alt+shift+enter" ];
  };
}
