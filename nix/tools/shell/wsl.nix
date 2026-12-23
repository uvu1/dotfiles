wslCommands:
{ lib, pkgs, ... }:
let
  wrapper = name: target: lib.nameValuePair ".local/bin/${name}" {
    executable = true;
    text = ''
      #!/bin/sh
      exec "${target}" "$@"
    '';
  };
in
{
  home.file = lib.mapAttrs' wrapper wslCommands // {
    # Herdr の Ctrl+クリックは Linux クライアントで xdg-open を呼ぶ。
    ".local/bin/xdg-open" = {
      executable = true;
      text = ''
        #!/bin/sh
        if [ "$#" -ne 1 ]; then
          printf '%s\n' 'Usage: xdg-open <http(s) URL>' >&2
          exit 2
        fi
        printf '%s' "$1" | "${wslCommands."powershell.exe"}" -NoProfile -NonInteractive -Command '
          $ErrorActionPreference = "Stop"
          $url = [Console]::In.ReadToEnd()
          if ($url -cnotmatch "\Ahttps?://[^\s\p{Cc}]+\z") { exit 2 }
          Start-Process -FilePath $url
        '
      '';
    };

    # wslu is archived. Reuse the same validated HTTP(S) opener as Herdr.
    ".local/bin/wslview" = {
      executable = true;
      text = ''
        #!/bin/sh
        exec "$HOME/.local/bin/xdg-open" "$@"
      '';
    };

    # programs.zsh 未使用で hm-session-vars.sh が読まれないため .zshenv で設定する。
    # C.UTF-8 は Nix と Arch 両方の glibc に組み込み。Arch は LOCALE_ARCHIVE を
    # 無視するが、名前付きロケールを要求する Nix ツール向けには残す。
    ".zshenv".text = ''
      export LOCALE_ARCHIVE="${pkgs.glibcLocales}/lib/locale/locale-archive"
      export LANG=C.UTF-8
      export BROWSER=wslview
    '';
  };
}
