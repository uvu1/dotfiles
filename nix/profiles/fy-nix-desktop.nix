{ inputs, lib, osConfig, pkgs, ... }:
let
  zen = inputs.zen-browser.packages.${pkgs.stdenv.hostPlatform.system}.twilight;
in
{
  imports = [
    (import ../common/home.nix { isPersonal = true; })
    ../tools/wezterm
    ../tools/plasma
    ../tools/streamdeck
    ../tools/onepassword/kwallet.nix
  ];
  dotfiles.onePassword.systemCommand = "${osConfig.security.wrapperDir}/op";
  home.sessionVariables.BROWSER = lib.getExe zen;

  # Zen's LD_LIBRARY_PATH pulls newer libraries into Slack on slack:// activation.
  # Keep the desktop ID and upstream flags, including the URL placeholder.
  xdg.dataFile."applications/slack.desktop".source = pkgs.runCommand "slack.desktop" { } ''
    substitute ${pkgs.slack}/share/applications/slack.desktop "$out" \
      --replace-fail 'Exec=${pkgs.slack}/bin/slack' 'Exec=${pkgs.coreutils}/bin/env -u LD_LIBRARY_PATH ${pkgs.slack}/bin/slack'
  '';
  home.packages = with pkgs; [
    zen
    wezterm
    discord-canary
    kdePackages.kleopatra
    obsidian
    slack
    spotify
    zoom-us
    tailscale
  ];
  home.username = "uvu1";
  home.homeDirectory = "/home/uvu1";
}
