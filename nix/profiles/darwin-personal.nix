{ config, ... }:
{
  imports = [
    (import ../common/darwin.nix {
      username = "uvu1";
      isPersonal = true;
      homeModules = [
        ../tools/git/signing.nix
        ../tools/takumi-guard
        ../tools/ssh
        ../tools/discord
        { dotfiles.herdr.devPorts.enable = true; }
      ];
    })
  ];

  networking = {
    hostName = "fy-mbp";
    localHostName = config.networking.hostName;
    computerName = config.networking.hostName;
  };

  system.defaults = {
    # Scroll Reverser: マウスのみ反転。GUI での変更は次回 switch で宣言値に戻る。
    CustomUserPreferences."com.pilotmoon.scroll-reverser" = {
      InvertScrollingOn = true;
      ReverseTrackpad = false;
    };
  };

  # The official app owns the personal tailnet. Configure additional
  # tailnets interactively with tailmux setup, outside the Nix store.
  homebrew.taps = [ "growlyx/tap" ];
  homebrew.brews = [ "growlyx/tap/tailmux" ];
  homebrew.casks = [
    "1password"
    "adobe-creative-cloud"
    "discord@canary"
    "hiddenbar"
    "microsoft-office"
    "obsidian"
    "raycast"
    "readdle-spark"
    "scroll-reverser"
    "slack"
    "spotify"
    "tailscale-app"
    "zoom"
  ];
}
