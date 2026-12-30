{ config, pkgs, lib, ... }:
let
  desktops = map toString (lib.range 1 9);
  lockAssets = pkgs.writeShellScript "plasma-lock-assets" ''
    export PATH=${lib.makeBinPath [ pkgs.systemd pkgs.curl pkgs.kdePackages.kconfig pkgs.kdePackages.libkscreen ]}
    exec ${pkgs.python3.withPackages (p: [ p.pillow ])}/bin/python3 -I ${./lock-assets.py} "$@"
  '';
  session = [ "graphical-session.target" ];
  wallpaperConfig = "${config.xdg.configHome}/plasma-org.kde.plasma.desktop-appletsrc";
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
  imports = [ ./sky.nix ];
  home.packages = [ noctalia ];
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
  # Let Plasma exit normally instead of killing the whole logind scope,
  # which can prevent the display manager from showing the greeter again.
  # An explicit actions list replaces all five defaults.
  xdg.configFile."noctalia-plasma/noctalia/session.toml".text = ''
    [[shell.session.actions]]
    action = "lock"
    shortcut = "1"

    [[shell.session.actions]]
    action = "logout"
    shortcut = "2"
    command = "${pkgs.systemd}/bin/busctl --user call org.kde.Shutdown /Shutdown org.kde.Shutdown logout"

    [[shell.session.actions]]
    action = "lock_and_suspend"
    shortcut = "3"

    [[shell.session.actions]]
    action = "reboot"
    shortcut = "4"

    [[shell.session.actions]]
    action = "shutdown"
    shortcut = "5"
    variant = "destructive"
  '';

  xdg.configFile."noctalia-plasma/noctalia/desktop.toml".text = ''
    [shell]
    font_family = "Inter"

    [theme]
    source = "custom"
    custom_palette = "WezSky"
    mode = "dark"

    [bar.default]
    enabled = true
    position = "top"
    background_opacity = 0.62
    compositor_blur = true
    thickness = 40
    scale = 1.2
    font_scale = 1.0
    padding = 18
    widget_spacing = 8
    margin_ends = 100
    start = ["launcher", "workspaces", "active_window"]
    center = ["media"]
    end = ["tray", "clipboard", "network", "volume", "notifications", "control-center", "clock"]

    [widget.launcher]
    custom_image = "${pkgs.nixos-icons}/share/icons/hicolor/scalable/apps/nix-snowflake.svg"
    custom_image_colorize = false

    [widget.workspaces]
    style = "regular"
    hide_when_empty = false
    show_labels = false
    show_icons = false
    pill_scale = 0.65
    active_pill_size = 1.0
    inactive_pill_size = 1.0
    focused_color = "primary"
    occupied_color = "on_surface"
    empty_color = "outline_variant"

    [widget.active_window]
    display = "icon_and_text"
    show_empty_label = false
    max_length = 128

    [widget.media]
    hide_when_no_media = false
    hide_when_idle = false
    hide_album_art = false
    hide_artist = false
    artist_first = false
    title_scroll = "none"
    max_length = 232

    [widget.clock]
    format = "{:%a, %b %-d  %H:%M}"

    [widget.tray]
    drawer = true
    pinned = []
    hidden = []

    [widget.network]
    show_label = false

    [widget.volume]
    show_label = false

    [dock]
    enabled = true
    position = "bottom"
    background_opacity = 0.62
    compositor_blur = true
    smart_auto_hide = true
    reserve_space = false

    [lockscreen]
    enabled = false
  '';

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
  xdg.dataFile."kwin/scripts/workshop-background/metadata.json".text = builtins.toJSON {
    KPlugin = { Id = "workshop-background"; Name = "Show Workshop background"; Version = "1.0"; };
    X-Plasma-API = "javascript";
    KPackageStructure = "KWin/Script";
  };
  xdg.dataFile."kwin/scripts/workshop-background/contents/code/main.js".text = ''
    // Noctalia's full-output surface (layer 1) covers the engine (layer 0).
    function syncBackground(removed) {
      const windows = workspace.windowList().filter(w => w !== removed);
      const playing = windows.some(w => w.resourceClass === 'linux-wallpaperengine'
        && w.layer === 0 && w.output.name === 'DP-2');
      for (const w of windows) {
        if (w.resourceClass !== 'noctalia' || w.layer !== 1) continue;
        const g = w.output.geometry;
        if (w.width === g.width && w.height === g.height)
          w.opacity = playing && w.output.name === 'DP-2' ? 0 : 1;
      }
    }
    function watch(w) {
      if (['noctalia', 'linux-wallpaperengine'].includes(w.resourceClass)) {
        w.frameGeometryChanged.connect(() => syncBackground());
        w.outputChanged.connect(() => syncBackground());
      }
    }
    workspace.windowList().forEach(watch);
    workspace.windowAdded.connect(w => { watch(w); syncBackground(); });
    workspace.windowRemoved.connect(w => syncBackground(w));
    syncBackground();
  '';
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
      Plugins."workshop-backgroundEnabled" = true;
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
