registerShortcut("Save OBS Replay", "Save OBS Replay", "Alt+Shift+R", () => {
  callDBus("org.freedesktop.systemd1", "/org/freedesktop/systemd1",
    "org.freedesktop.systemd1.Manager", "StartUnit", "obs-save-replay.service", "replace");
});
