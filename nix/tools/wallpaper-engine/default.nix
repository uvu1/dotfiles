{ displays, lib, pkgs, ... }:
{
  home.packages = [ pkgs.linux-wallpaperengine ];
  systemd.user.services.wallpaper-engine = {
    Unit = {
      Description = "Workshop wallpaper on ${displays.secondary}";
      PartOf = [ "graphical-session.target" ];
      After = [ "graphical-session.target" "xdg-desktop-autostart.target" ];
      ConditionPathExists = "%h/.config/wallpaper-engine.env";
    };
    Service = {
      EnvironmentFile = "%h/.config/wallpaper-engine.env";
      ExecStart = "${lib.getExe pkgs.linux-wallpaperengine} --fps 30 --silent --screen-root ${displays.secondary} --bg \${WORKSHOP_ID}";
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
  programs.plasma.configFile."kwinrc".Plugins."workshop-backgroundEnabled" = true;
  xdg.dataFile."kwin/scripts/workshop-background/metadata.json".text = builtins.toJSON {
    KPlugin = { Id = "workshop-background"; Name = "Show Workshop background"; Version = "1.0"; };
    X-Plasma-API = "javascript";
    KPackageStructure = "KWin/Script";
  };
  xdg.dataFile."kwin/scripts/workshop-background/contents/code/main.js".text = ''
    const outputName = ${builtins.toJSON displays.secondary};
    ${builtins.readFile ./workshop-background.js}
  '';
}
