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
  ];
  dotfiles.herdr.devPorts.enable = true;
  programs.git.settings.gpg.ssh.program = "${osConfig.programs._1password-gui.package}/bin/op-ssh-sign";
  dotfiles.onePassword.systemCommand = "${osConfig.security.wrapperDir}/op";
  home.sessionVariables.BROWSER = lib.getExe zen;

  # Zen's LD_LIBRARY_PATH pulls newer libraries into Slack on slack:// activation.
  # Keep the desktop ID and upstream flags, including the URL placeholder.
  xdg.dataFile."applications/slack.desktop".source = pkgs.runCommand "slack.desktop" { } ''
    substitute ${pkgs.slack}/share/applications/slack.desktop "$out" \
      --replace-fail 'Exec=${pkgs.slack}/bin/slack' 'Exec=${pkgs.coreutils}/bin/env -u LD_LIBRARY_PATH ${pkgs.slack}/bin/slack'
  '';
  systemd.user.services.wallpaper-engine = {
    Unit = {
      Description = "Workshop wallpaper on DP-2";
      PartOf = [ "graphical-session.target" ];
      After = [ "graphical-session.target" "xdg-desktop-autostart.target" ];
      ConditionPathExists = "%h/.config/wallpaper-engine.env";
    };
    Service = {
      EnvironmentFile = "%h/.config/wallpaper-engine.env";
      ExecStart = "${lib.getExe pkgs.linux-wallpaperengine} --fps 30 --silent --screen-root DP-2 --bg \${WORKSHOP_ID}";
    };
  };
  # Plasma and the engine share KWin's desktop layer. Map the engine last.
  systemd.user.timers.wallpaper-engine = {
    Unit = {
      Description = "Wait for Plasma desktop surfaces before starting the wallpaper";
      PartOf = [ "graphical-session.target" ];
    };
    Timer = { OnActiveSec = "8s"; AccuracySec = "1s"; };
    Install.WantedBy = [ "graphical-session.target" ];
  };
  home.packages = with pkgs; [
    linux-wallpaperengine
    zen
    firefox-devedition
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
