// Match the first main window only, including apps already mapped at startup.
const pending = new Map([
  ["zen-twilight", [displays.primary, 0]],
  ["discord-canary", [displays.primary, 1, 0]],
  ["slack", [displays.primary, 1, 1]],
  ["org.wezfurlong.wezterm", [displays.secondary, 0]],
]);
const timers = new Set();
function place(w) {
  if (!w.normalWindow || w.transient || !pending.has(w.resourceClass)) return;
  const [port, index, half] = pending.get(w.resourceClass);
  const output = workspace.screens.find(s => s.name === port);
  const desktop = workspace.desktops[index];
  if (!output || !desktop) return;
  pending.delete(w.resourceClass);
  workspace.sendClientToScreen(w, output);
  w.desktops = [desktop];
  if (half !== undefined) {
    w.setMaximize(false, false);
    // Wait for the Wayland output change and unmaximize to settle.
    const timer = new QTimer();
    timers.add(timer);
    timer.singleShot = true;
    timer.timeout.connect(() => {
      timers.delete(timer);
      if (!workspace.windowList().includes(w) || w.output !== output) return;
      const area = workspace.clientArea(KWin.MaximizeArea, w);
      const width = area.width / 2;
      w.frameGeometry = { x: area.x + half * width, y: area.y, width, height: area.height };
    });
    timer.start(1000);
  }
}
workspace.windowAdded.connect(place);
workspace.windowList().forEach(place);
const expiry = new QTimer();
expiry.singleShot = true;
expiry.timeout.connect(() => workspace.windowAdded.disconnect(place));
expiry.start(90000);
