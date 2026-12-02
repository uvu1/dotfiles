"""Choose a swap target in a Herdr popup, using the tab's actual pane geometry."""

import curses
import json
import os
import subprocess


def neighbor(rects, selected, key):
    axis, cross, size, span = (
        ("x", "y", "width", "height") if key in "hl" else ("y", "x", "height", "width")
    )
    current = rects[selected]
    candidates = []
    for pane, rect in rects.items():
        if key in "lj":
            gap = rect[axis] - (current[axis] + current[size])
        else:
            gap = current[axis] - (rect[axis] + rect[size])
        overlap = min(current[cross] + current[span], rect[cross] + rect[span]) - max(
            current[cross], rect[cross]
        )
        if gap >= 0 and overlap > 0:
            candidates.append((gap, -overlap, rect[cross], pane))
    return min(candidates)[-1] if candidates else selected


def choose(screen, rects, area, source):
    curses.set_escdelay(25)
    selected = source
    while True:
        screen.erase()
        rows, cols = screen.getmaxyx()
        # Leave the bottom-right terminal cell free so curses never wraps there.
        screen.addnstr(0, 0, "h/j/k/l: select   Enter: swap   Esc: cancel", cols - 1)
        for pane, rect in rects.items():
            left = (rect["x"] - area["x"]) * (cols - 1) // area["width"]
            top = 1 + (rect["y"] - area["y"]) * (rows - 1) // area["height"]
            width = max(1, rect["width"] * (cols - 1) // area["width"])
            height = max(1, rect["height"] * (rows - 1) // area["height"])
            if left >= cols - 1 or top >= rows:
                continue
            style = curses.A_REVERSE if pane == selected else curses.A_NORMAL
            for y in range(height):
                edge = y in (0, height - 1)
                line = "-" * width if edge else ("|" + " " * (width - 2) + "|")[:width]
                screen.addnstr(top + y, left, line, width, style)
            screen.addnstr(top + height // 2, left, pane.center(width), width, style)
        screen.refresh()
        key = screen.getch()
        if key == 27 or key == 3:
            return None
        if key in (10, 13, curses.KEY_ENTER):
            return selected
        if key in (ord("h"), ord("j"), ord("k"), ord("l")):
            selected = neighbor(rects, selected, chr(key))


def main():
    herdr = os.environ.get("HERDR_BIN_PATH") or "herdr"
    source = os.environ["HERDR_ACTIVE_PANE_ID"]
    output = subprocess.check_output([herdr, "pane", "layout", "--pane", source])
    layout = json.loads(output)["result"]["layout"]
    rects = {pane["pane_id"]: pane["rect"] for pane in layout["panes"]}
    if source not in rects or len(rects) < 2:
        return
    if len(rects) == 2:
        target = next(pane for pane in rects if pane != source)
    else:
        target = curses.wrapper(choose, rects, layout["area"], source)
    if target and target != source:
        subprocess.run(
            [herdr, "pane", "swap", "--source-pane", source, "--target-pane", target],
            check=True,
            stdout=subprocess.DEVNULL,
        )


if __name__ == "__main__":
    main()
