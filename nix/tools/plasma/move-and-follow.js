// Keep a reference to the original window: moving it can change focus.
for (let n = 1; n <= 9; n++) {
    registerShortcut(`MoveAndFollow${n}`, `Move window and follow to desktop ${n}`, `Meta+Shift+${n}`, () => {
        const win = workspace.activeWindow;
        const target = workspace.desktops[n - 1];
        if (!win || !target || !win.normalWindow) return;
        const screen = workspace.activeScreen;
        win.desktops = [target];
        workspace.setCurrentDesktopForScreen(target, screen);
        workspace.activeWindow = win;
    });
}
