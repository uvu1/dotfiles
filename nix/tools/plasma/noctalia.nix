{ config, pkgs, lib, ... }:
{
  # Let Plasma exit normally instead of killing the whole logind scope,
  # which can prevent the display manager from showing the greeter again.
  # Plasma locks on resume. Noctalia hides lock_and_suspend when its locker is disabled.
  xdg.configFile."noctalia-plasma/noctalia/session.toml".text = ''
    [[shell.session.actions]]
    action = "lock"
    shortcut = "1"

    [[shell.session.actions]]
    action = "logout"
    shortcut = "2"
    command = "${pkgs.systemd}/bin/busctl --user call org.kde.Shutdown /Shutdown org.kde.Shutdown logout"

    [[shell.session.actions]]
    action = "suspend"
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
}
