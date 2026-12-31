{ config, pkgs, lib, ... }:
let
  lockAssets = pkgs.writeShellScript "plasma-lock-assets" ''
    export PATH=${lib.makeBinPath [ pkgs.systemd pkgs.curl pkgs.kdePackages.kconfig pkgs.kdePackages.libkscreen ]}
    exec ${pkgs.python3.withPackages (p: [ p.pillow ])}/bin/python3 -I ${./lock-assets.py} "$@"
  '';
  session = [ "graphical-session.target" ];
  wallpaperConfig = "${config.xdg.configHome}/plasma-org.kde.plasma.desktop-appletsrc";
in
{
  # KPackage loads the entire shell by directory; keep everything except the
  # lock screen identical to the Plasma version used by this host.
  xdg.dataFile."plasma/shells/org.kde.plasma.desktop".source =
    pkgs.runCommand "plasma-primary-lock-screen" { } ''
      cp -rL ${pkgs.kdePackages.plasma-desktop}/share/plasma/shells/org.kde.plasma.desktop "$out"
      chmod -R u+w "$out"
      ${pkgs.python3}/bin/python3 ${./lock-screen.py} "$out"
    '';
  systemd.user.services.plasma-lock-wallpaper = {
    Unit = {
      Description = "Follow the primary Plasma desktop wallpaper on the lock screen";
      PartOf = session;
      After = [ "plasma-plasmashell.service" ];
    };
    Service = { Type = "oneshot"; ExecStart = "${lockAssets} wallpaper"; };
    Install.WantedBy = session;
  };
  systemd.user.paths.plasma-lock-wallpaper = {
    Unit = { Description = "Watch Plasma desktop wallpaper changes"; PartOf = session; };
    Path.PathChanged = [ wallpaperConfig "${config.xdg.configHome}/kwinoutputconfig.json" ];
    Install.WantedBy = session;
  };
  systemd.user.services.plasma-gravatar = {
    Unit = {
      Description = "Refresh the local KDE avatar at graphical login";
      PartOf = session;
      ConditionPathExists = "${config.xdg.configHome}/gravatar/sha256";
    };
    Service = {
      # Do not hold up the graphical session while waiting for the network.
      Type = "exec";
      ExecStart = "${lockAssets} avatar";
      UMask = "0077";
      RemainAfterExit = true;
    };
    Install.WantedBy = session;
  };
}
