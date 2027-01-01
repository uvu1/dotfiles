{ config, pkgs, lib, ... }:
let
  desktops = map toString (lib.range 1 9);
  # Retain the Plasma trial's state without importing Noctalia 4's JSON.
  # Noctalia 5.8 lacks process labels.
  barShell = pkgs.noctalia.overrideAttrs (old: {
    patches = (old.patches or [ ]) ++ [ ./kwin-process-name.patch ./noctalia-bar.patch ];
  });
  noctalia = pkgs.writeShellScriptBin "noctalia-plasma" ''
    export NOCTALIA_CONFIG_HOME=${lib.escapeShellArg "${config.xdg.configHome}/noctalia-plasma"}
    export NOCTALIA_STATE_HOME=${lib.escapeShellArg "${config.xdg.stateHome}/noctalia-plasma"}
    export NOCTALIA_DATA_HOME=${lib.escapeShellArg "${config.xdg.dataHome}/noctalia-plasma"}
    exec ${lib.getExe barShell} "$@"
  '';
in
{
  imports = [ ./sky.nix ./lock-screen.nix ./noctalia.nix ];
  home.packages = [ noctalia ];

  # KWin starts Fcitx with a Wayland input-method socket, not as a second app.
  xdg.configFile."autostart/org.fcitx.Fcitx5.desktop".text = ''
    [Desktop Entry]
    Type=Application
    Name=Fcitx 5
    Hidden=true
  '';
  # KWin's built-in Window to Desktop does not follow the moved window.
  xdg.dataFile."kwin/scripts/move-and-follow/metadata.json".text = builtins.toJSON {
    KPlugin = { Id = "move-and-follow"; Name = "Move window and follow"; Version = "1.0"; };
    X-Plasma-API = "javascript";
    KPackageStructure = "KWin/Script";
  };
  xdg.dataFile."kwin/scripts/move-and-follow/contents/code/main.js".source = ./move-and-follow.js;
  programs.plasma = {
    fonts = let ui = { family = "Inter"; pointSize = 10; }; in {
      general = ui;
      menu = ui;
      toolbar = ui;
      windowTitle = ui;
      small = ui // { pointSize = 8; };
    };
    enable = true;
    overrideConfig = false;
    workspace = {
      enableMiddleClickPaste = false;
      iconTheme = "WhiteSur";
      windowDecorations = { library = "org.kde.klassy"; theme = "Klassy"; };
    };
    input = {
      keyboard = { repeatDelay = 180; repeatRate = 60; };
      mice = [
        {
          name = "Logitech USB Receiver";
          vendorId = "046d";
          productId = "c54d";
          acceleration = -0.20;
          accelerationProfile = "none";
        }
      ];
    };
    kwin.titlebarButtons = {
      left = [ "close" "minimize" "maximize" ];
      right = [ ];
    };
    kscreenlocker = {
      autoLock = true;
      lockOnResume = true;
      appearance.alwaysShowClock = true;
    };
    configFile."kscreenlockerrc".Greeter.WallpaperPlugin = "org.kde.image";
    configFile."spectaclerc" = {
      General = { autoSaveImage = true; clipboardGroup = 1; }; # PostScreenshotCopyImage
      ImageSave.imageSaveLocation = "file://${config.home.homeDirectory}/Pictures/Screenshots";
    };
    spectacle.shortcuts = {
      launch = "Print";
      captureRectangularRegion = [ "Meta+Shift+S" "Meta+Shift+Print" ];
    };
    # Change count and layout without replacing KWin's existing desktop UUIDs.
    configFile."kwinrc" = {
      Wayland.InputMethod = "/run/current-system/sw/share/applications/org.fcitx.Fcitx5.desktop";
      Desktops = { Number = 9; Rows = 1; };
      Windows.PerOutputVirtualDesktops = true;
      # ElectricNone: disable the pointer corner, not the Overview effect.
      "Effect-overview".BorderActivate = 9;
      Plugins."move-and-followEnabled" = true;
    };
    shortcuts = {
      kwin = {
        "Switch to Screen to the Left" = "Alt+H";
        "Switch to Screen to the Right" = "Alt+L";
        "Window One Screen to the Left" = "Alt+Shift+H";
        "Window One Screen to the Right" = "Alt+Shift+L";
        "Window Quick Tile Left" = [ ];
        "Window Quick Tile Right" = [ ];
        "Switch One Desktop to the Left" = [ "Meta+H" "Meta+Left" ];
        "Switch One Desktop to the Right" = [ "Meta+L" "Meta+Right" ];
        "Walk Through Windows" = "Alt+Tab";
        "Walk Through Windows (Reverse)" = "Alt+Shift+Tab";
        Overview = "Meta+Tab";
      } // lib.listToAttrs (map (n: lib.nameValuePair "Switch to Desktop ${n}" "Meta+${n}") desktops)
        # US XKB consumes Shift on the number row, e.g. Shift+2 becomes @.
        // lib.listToAttrs (lib.imap1 (n: symbol:
          lib.nameValuePair "MoveAndFollow${toString n}" [ "Meta+${symbol}" "Meta+Shift+${toString n}" ]
        ) (lib.stringToCharacters "!@#$%^&*("));
      plasmashell = {
        "show-on-mouse-pos" = "Meta+V";
      } // lib.listToAttrs (map (n: lib.nameValuePair "activate task manager entry ${n}" [ ]) desktops);
      ksmserver."Lock Session" = [ "Meta+Ctrl+L" "Screensaver" ];
      org_kde_powerdevil.powerProfile = "Battery";
      "services/org.kde.dolphin.desktop"._launch = "Meta+E";
      "services/org.kde.plasma.emojier.desktop"._launch = "Meta+.";
      "services/org.kde.krunner.desktop"._launch = [ "Alt+F2" "Search" ];
    };
    hotkeys.commands = {
      noctalia-launcher = { key = "Meta+Space"; command = "${noctalia}/bin/noctalia-plasma msg panel-toggle launcher"; };
      wezterm = { key = "Meta+Return"; command = "${pkgs.wezterm}/bin/wezterm start"; };
      zen = { key = "Meta+B"; command = config.home.sessionVariables.BROWSER; };
      onepassword-quick-access = { key = "Ctrl+Alt+Space"; command = "/run/current-system/sw/bin/1password --quick-access"; };
    };

    # Keep plasmashell for the desktop, but remove its panels once Noctalia is up.
    startup.desktopScript.noctalia-panels = {
      runAlways = false;
      preCommands = ''
        layout="$HOME/.config/plasma-org.kde.plasma.desktop-appletsrc"
        backup="$HOME/.local/state/plasma-manager/panels-before-noctalia"
        if [ ! -e "$backup" ]; then
          install -Dm600 "$layout" "$backup" || exit 1
        fi
        for attempt in $(seq 1 30); do
          ${noctalia}/bin/noctalia-plasma msg status >/dev/null 2>&1 && break
          sleep 1
        done
        ${noctalia}/bin/noctalia-plasma msg status >/dev/null || exit 1
      '';
      text = ''
        panels().forEach(function (panel) { panel.remove(); });
      '';
    };
  };
  xdg.configFile."autostart/noctalia-plasma.desktop".text = ''
    [Desktop Entry]
    Type=Application
    Name=Noctalia (Plasma)
    Exec=${noctalia}/bin/noctalia-plasma
    OnlyShowIn=KDE;
    Terminal=false
  '';
}
