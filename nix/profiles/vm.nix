{ config, ... }:
{
  imports = [
    (import ../common/home.nix { isPersonal = true; })
    ../tools/git/signing.nix
    ../tools/herdr/vm-browser.nix
    ../tools/pi/wezterm-keys.nix
    ../tools/takumi-guard
  ];

  home.username = "uvu1";
  home.homeDirectory = "/home/${config.home.username}";

  dotfiles.herdr.followInput.enable = true;
  dotfiles.onePassword.serviceAccount.enable = true;
}
