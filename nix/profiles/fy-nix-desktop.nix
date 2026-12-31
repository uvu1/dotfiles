{ inputs, lib, osConfig, pkgs, ... }:
let
  zen = inputs.zen-browser.packages.${pkgs.stdenv.hostPlatform.system}.twilight;
in
{
  imports = [
    (import ../common/home.nix { isPersonal = true; })
    ../tools/git/signing.nix
    ../tools/takumi-guard
    ../tools/ssh
    ../tools/discord
    ../tools/wezterm
    ../tools/plasma
    ../tools/spark
    ../tools/streamdeck
    ../tools/onepassword/kwallet.nix
    ../tools/plasma/login-layout.nix
    ../tools/obs
    ../tools/slack
    ../tools/spotify
    ../tools/wallpaper-engine
  ];
  dotfiles.herdr.devPorts.enable = true;
  programs.git.settings.gpg.ssh.program = "${osConfig.programs._1password-gui.package}/bin/op-ssh-sign";
  dotfiles.onePassword.systemCommand = "${osConfig.security.wrapperDir}/op";
  home.sessionVariables.BROWSER = lib.getExe zen;

  home.packages = with pkgs; [
    zen
    firefox-devedition
    wezterm
    discord-canary
    kdePackages.kleopatra
    obsidian
    zoom-us
    tailscale
    (callPackage ../tools/tailmux/package.nix { })
  ];
  home.username = "uvu1";
  home.homeDirectory = "/home/uvu1";
}
