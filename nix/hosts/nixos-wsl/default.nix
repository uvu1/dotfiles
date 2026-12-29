{ pkgs, ... }:
{
  wsl.enable = true;
  wsl.defaultUser = "uvu1";
  wsl.wslConf.interop.appendWindowsPath = true;
  users.users.uvu1.shell = pkgs.zsh;
  programs.zsh.enable = true;
  programs.nix-ld.enable = true;
  time.timeZone = "Asia/Tokyo";
  nix.settings.experimental-features = [ "nix-command" "flakes" ];
  system.stateVersion = "26.05";
}
