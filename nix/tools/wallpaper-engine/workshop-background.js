// Noctalia's full-output surface (layer 1) covers the engine (layer 0).
function syncBackground(removed) {
  const windows = workspace.windowList().filter(w => w !== removed);
  const playing = windows.some(w => w.resourceClass === 'linux-wallpaperengine'
    && w.layer === 0 && w.output.name === outputName);
  for (const w of windows) {
    if (w.resourceClass !== 'noctalia' || w.layer !== 1) continue;
    const g = w.output.geometry;
    if (w.width === g.width && w.height === g.height)
      w.opacity = playing && w.output.name === outputName ? 0 : 1;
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
