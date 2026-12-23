{ pkgs, ... }:
let
  browserBridge = mode: name: pkgs.writeShellScriptBin name ''
    exec ${pkgs.python3}/bin/python3 ${./browser-bridge.py} ${mode} "$@"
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
  home.packages = [
    wslviewLink
    (browserBridge "open" "xdg-open")
    (browserBridge "open" "open")
    (browserBridge "serve" "dev-browser-serve")
  ];
}
