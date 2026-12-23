{ config, pkgs, ... }:
let
  winHome = "/mnt/c/Users/${config.home.username}";
  # zsh は Windows の PATH を外すので、名前で呼ぶコマンドはここに足す。
  wslCommands = {
    ssh-keygen = "${pkgs.openssh}/bin/ssh-keygen";
    ssh-keyscan = "${pkgs.openssh}/bin/ssh-keyscan";
    "cmd.exe" = "/mnt/c/Windows/System32/cmd.exe";
    "explorer.exe" = "/mnt/c/Windows/explorer.exe";
    "powershell.exe" = "/mnt/c/Windows/System32/WindowsPowerShell/v1.0/powershell.exe";
    "sudo.exe" = "/mnt/c/Windows/System32/sudo.exe";
    "wsl.exe" = "/mnt/c/Windows/System32/wsl.exe";
    "winget.exe" = "${winHome}/AppData/Local/Microsoft/WindowsApps/winget.exe";
    "npiperelay.exe" = "${winHome}/AppData/Local/dotfiles/npiperelay/npiperelay.exe";
    "op.exe" = "${winHome}/AppData/Local/Microsoft/WinGet/Links/op.exe";
  };
in
{
  imports = [
    (import ../common/home.nix { isPersonal = true; wsl = true; })
    ../tools/git/signing.nix
    ../tools/pi/wezterm-keys.nix
    ../tools/takumi-guard
    ../tools/ssh
    ../tools/discord
    ../tools/wezterm
    (import ../tools/shell/wsl.nix wslCommands)
    (import ../tools/ssh/wsl-agent.nix wslCommands."powershell.exe")
    (import ../tools/discord/wsl-relay.nix wslCommands."npiperelay.exe")
  ];

  home.username = "uvu1";
  home.homeDirectory = "/home/${config.home.username}";
  dotfiles.herdr.devPorts.enable = true;

  # Vault を macOS と同じパスで参照する（nvim の lib/arai60.lua が使う）。
  home.file."repo/github.com/uvu1/obsidian.md".source =
    config.lib.file.mkOutOfStoreSymlink "/mnt/f/repo/github.com/uvu1/obsidian.md";
}
