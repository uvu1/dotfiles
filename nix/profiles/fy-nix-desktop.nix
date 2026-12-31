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
  # Set volume once per Spotify process, not on each track or playback change.
  systemd.user.services.spotify-start-volume = {
    Unit = {
      Description = "Set Spotify volume to 25% on startup";
      PartOf = [ "graphical-session.target" ];
    };
    Service = {
      Restart = "on-failure";
      ExecStart = toString (pkgs.writeShellScript "spotify-start-volume" ''
        set -o pipefail
        export LC_ALL=C
        name=org.mpris.MediaPlayer2.spotify
        path=/org/mpris/MediaPlayer2
        ${pkgs.coreutils}/bin/stdbuf -oL ${lib.getExe' pkgs.glib "gdbus"} monitor \
          --session --dest "$name" --object-path "$path" |
        while IFS= read -r line; do
          [[ $line == "The name $name is owned by :"* ]] || continue
          owner=''${line##* }
          for attempt in {1..10}; do
            ${pkgs.systemd}/bin/busctl --user --timeout=1s set-property \
              "$owner" "$path" org.mpris.MediaPlayer2.Player Volume d 0.25 && break
            ${pkgs.coreutils}/bin/sleep 0.3
          done
        done
      '');
    };
    Install.WantedBy = [ "graphical-session.target" ];
  };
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
    (stdenvNoCC.mkDerivation rec {
      pname = "tailmux";
      version = "2.2.0";
      src = fetchurl {
        url = "https://github.com/growlyx/tailmux/releases/download/v${version}/tailmux_${version}_linux_amd64.tar.gz";
        sha256 = "1f0760aa53c80941861c1f3fa232cca777fad7f688b06dc50e4d482e25d8f8d3";
      };
      sourceRoot = ".";
      installPhase = ''install -Dm755 tailmux "$out/bin/tailmux"'';
    })
  ];
  home.username = "uvu1";
  home.homeDirectory = "/home/uvu1";
}
