"""Apply the same visual-only mask to the preview and the pinned Plasma shell."""
from pathlib import Path
import sys


def insert(path, marker, text):
    source = path.read_text()
    if source.count(marker) != 1:
        sys.exit(f'Unexpected Plasma lock screen layout in {path.name}')
    path.write_text(source.replace(marker, text + marker))


folder = Path(sys.argv[1]) / 'contents/lockscreen'
insert(folder / 'config.xml', '  </group>',
       '    <entry name="primaryOutputName" type="String"/>\n')
# Leave all lock surfaces and KDE authentication intact. Never obscure a view
# that has keyboard focus. Fall back to stock if the chosen output disappears.
insert(folder / 'LockScreen.qml', '    LockScreenUi {', '''    Rectangle {
        anchors.fill: parent
        z: 10000
        color: "black"
        readonly property string primaryName: config.primaryOutputName || ""
        visible: Window.window !== null && !Window.active && Screen.name !== ""
            && primaryName !== "" && Screen.name !== primaryName
            && Qt.application.screens.some(screen => screen.name === primaryName)
    }

''')
