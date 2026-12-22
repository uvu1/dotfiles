{ config, pkgs, unstable, ... }:
let
  winHome = "/mnt/c/Users/${config.home.username}";
  relayArchive = pkgs.fetchurl {
    url = "https://github.com/jstarks/npiperelay/releases/download/v0.1.0/npiperelay_windows_amd64.zip";
    sha256 = "6b9ef61ffd17c03507a9a3d54d815dceb3dae669ac67fc3bf4225d1e764ce5f6";
  };
  relayExe = pkgs.runCommand "npiperelay-0.1.0.exe" {} ''
    ${pkgs.unzip}/bin/unzip -p ${relayArchive} npiperelay.exe > "$out"
    test -s "$out"
  '';
  relayDir = "${winHome}/AppData/Local/dotfiles/npiperelay";
  # WSL の ~/.local/bin に置くラッパ（名前 → 実体）。zsh は Windows の PATH を
  # 外すので（sheldon の wsl-local-bin）、名前で呼ぶ Windows コマンドはここに足す。
  wslCommands = {
    ssh-keygen = "${pkgs.openssh}/bin/ssh-keygen";
    ssh-keyscan = "${pkgs.openssh}/bin/ssh-keyscan";
    "cmd.exe" = "/mnt/c/Windows/System32/cmd.exe";
    "explorer.exe" = "/mnt/c/Windows/explorer.exe";
    "powershell.exe" = "/mnt/c/Windows/System32/WindowsPowerShell/v1.0/powershell.exe";
    "sudo.exe" = "/mnt/c/Windows/System32/sudo.exe";
    "wsl.exe" = "/mnt/c/Windows/System32/wsl.exe";
    "winget.exe" = "${winHome}/AppData/Local/Microsoft/WindowsApps/winget.exe";
    "npiperelay.exe" = "${relayDir}/npiperelay.exe";
    "op.exe" = "${winHome}/AppData/Local/Microsoft/WinGet/Links/op.exe";
  };
in
{
  imports = [ ../common/home.nix ../tools/wakatime ../tools/ssh ../tools/discord ../tools/wezterm ];
  _module.args.wsl = true;
  programs.herdrDevPorts.enable = true;
  home.username = "uvu1";
  home.homeDirectory = "/home/${config.home.username}";

  home.packages = [ unstable.socat unstable.wsl2-ssh-agent ];
  home.file = {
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

    # WSLの日本語文字化け対策。programs.zsh 未使用で hm-session-vars.sh が
    # 読まれないため、zshが最初に読む .zshenv でロケールを明示する。
    # en_US.UTF-8 は Nix パッチ済み glibc しか LOCALE_ARCHIVE から解決できず、
    # システム(Arch)glibc にリンクされた mise 導入ツールや coreutils は
    # LOCALE_ARCHIVE を無視して C にフォールバックし日本語を化けさせる。
    # C.UTF-8 は Nix/システム両方の glibc に組み込みで存在し archive 不要のため、
    # 全プロセスで一貫して UTF-8 になる。LOCALE_ARCHIVE は名前付きロケールを
    # 要求する Nix ツール向けに残す。
    ".zshenv".text = ''
      export LOCALE_ARCHIVE="${pkgs.glibcLocales}/lib/locale/locale-archive"
      export LANG=C.UTF-8
      export BROWSER=wslview
    '';

    # Vault を macOS と同じパスで参照する（nvim の lib/arai60.lua が使う）。
    "repo/github.com/uvu1/obsidian.md".source =
      config.lib.file.mkOutOfStoreSymlink "/mnt/f/repo/github.com/uvu1/obsidian.md";
  } // pkgs.lib.mapAttrs' (name: target:
    pkgs.lib.nameValuePair ".local/bin/${name}" {
      executable = true;
      text = ''
        #!/bin/sh
        exec "${target}" "$@"
      '';
    }) wslCommands;

  home.activation.discordRelay = config.lib.dag.entryAfter [ "writeBoundary" ] ''
    if ! ${pkgs.diffutils}/bin/cmp -s ${relayExe} "${relayDir}/npiperelay.exe"; then
      run ${pkgs.coreutils}/bin/install -Dm755 ${relayExe} "${relayDir}/npiperelay.exe"
    fi
  '';

  systemd.user = {
    services.discord-ipc-relay = {
      Unit.Description = "Relay Discord IPC to the Windows desktop client";
      Service = {
        RuntimeDirectory = "discord-relay";
        RuntimeDirectoryMode = "0700";
        ExecStart = "${unstable.socat}/bin/socat UNIX-LISTEN:%t/discord-relay/discord-ipc-0,fork,mode=0600 'EXEC:${config.home.homeDirectory}/.local/bin/npiperelay.exe //./pipe/discord-ipc-0'";
        Restart = "on-failure";
      };
      Install.WantedBy = [ "default.target" ];
    };
    services.wsl2-ssh-agent = {
      Unit.Description = "Windows OpenSSH agent bridge for Unix SSH";
      Service = {
        ExecStart = "${unstable.wsl2-ssh-agent}/bin/wsl2-ssh-agent --foreground --socket=${config.home.homeDirectory}/.ssh/wsl2-ssh-agent.sock --powershell-path=/mnt/c/Windows/System32/WindowsPowerShell/v1.0/powershell.exe";
        Restart = "on-failure";
        UMask = "0077";
      };
      Install.WantedBy = [ "default.target" ];
    };
  };
}
