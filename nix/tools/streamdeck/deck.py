"""Seed OpenDeck's editable MK.2 profile and provide its Run Command actions."""
import argparse
import json
import os
from pathlib import Path
import re
import subprocess
import sys

MEDIA = ('playerctl', '--player=playerctld')
SINK = '@DEFAULT_AUDIO_SINK@'
DELL = ('ddcutil', '--mfg=DEL', '--model=AW2725Q')
INPUTS = {0x0F: 'DP', 0x11: 'HDMI 1'}
STARTER = 'com.amansprojects.starterpack.sdPlugin'
# Zero-based positions, left to right. The command names remain stable if moved.
KEYS = {
    2: ('VOL +', '+', 'louder'),
    5: ('DP', '▣', 'dp'),
    6: ('PREV', 'Ⅰ◀', 'previous'),
    7: ('PLAY', '▶ Ⅱ', 'play-pause'),
    8: ('NEXT', '▶Ⅰ', 'next'),
    10: ('HDMI 1', '▣', 'hdmi1'),
    11: ('MUTE', 'MIC', 'mute'),
    12: ('VOL −', '−', 'quieter'),
    13: ('DEAFEN', 'SPK', 'deafen'),
}


def kde_call(path, interface, method, *args):
    result = subprocess.check_output([
        'busctl', '--user', '--json=short', 'call', 'org.kde.kglobalaccel',
        path, interface, method, *args,
    ], text=True, timeout=3)
    if method != 'invokeShortcut':
        return json.loads(result)['data'][0]


def discord_shortcut(letter):
    # Qt::ControlModifier | AltModifier | ShiftModifier, plus the letter.
    key = 0x0E000000 | ord(letter)
    root = ('/kglobalaccel', 'org.kde.KGlobalAccel')
    matches = kde_call(*root, 'getGlobalShortcutsByKey', 'i', str(key))
    if len(matches) != 1 or 'discord' not in matches[0][2].lower():
        raise ValueError(f'No unique Discord binding for Ctrl+Alt+Shift+{letter}')
    action, _, component = matches[0][:3]
    path = kde_call(*root, 'getComponent', 's', component)
    kde_call(path, 'org.kde.kglobalaccel.Component', 'invokeShortcut', 's', action)


def dell_input():
    output = subprocess.check_output((*DELL, '--terse', 'getvcp', '60'), text=True, timeout=12)
    match = re.search(r'^VCP 60 SNC (?:x00 )?x([0-9a-fA-F]{2})\s*$', output, re.MULTILINE)
    if not match or int(match[1], 16) not in INPUTS:
        raise ValueError('Dell input is not DP or HDMI 1; not switching')
    return int(match[1], 16)


def press(action):
    if action in ('mute', 'deafen'):
        discord_shortcut('M' if action == 'mute' else 'D')
    elif action in ('louder', 'quieter'):
        delta = '5%+' if action == 'louder' else '5%-'
        subprocess.run(('wpctl', 'set-volume', '-l', '1.0', SINK, delta), check=True, timeout=3)
    elif action in ('dp', 'hdmi1', 'toggle'):
        if action == 'toggle':
            action = 'hdmi1' if dell_input() == 0x0F else 'dp'
        target = '0x0f' if action == 'dp' else '0x11'
        subprocess.run((*DELL, '--noverify', 'setvcp', '60', target), check=True, timeout=12)
    else:
        subprocess.run((*MEDIA, action), check=True, timeout=3)


def icon(key):
    from PIL import Image, ImageDraw, ImageFont
    label, symbol, _ = KEYS[key]
    color = '#b7a0ff' if key in (5, 10) else '#62e2c4' if key in (6, 7, 8) else '#88bcff'
    if key in (11, 13):
        color = '#ff91ab'
    im = Image.new('RGB', (288, 288), '#080c14')
    pen = ImageDraw.Draw(im)
    pen.rounded_rectangle((6, 6, 281, 281), 48, fill='#151e2c', outline=color, width=4)
    for text, y, size in ((symbol, 112, 76 if key in (11, 13) else 110), (label, 218, 34)):
        font = ImageFont.truetype(os.environ['DECK_FONT'], size)
        pen.text((144, y), text, fill=color, anchor='mm', font=font)
    return im.resize((72, 72), Image.Resampling.LANCZOS)


def devices(usb=Path('/sys/bus/usb/devices')):
    # OpenDeck uses the USB serial in the profile path. Resolve it locally only.
    for dev in usb.iterdir():
        try:
            if (dev / 'idVendor').read_text().strip() != '0fd9' or (dev / 'idProduct').read_text().strip() != '0080':
                continue
            serial = (dev / 'serial').read_text().strip()
            if re.fullmatch(r'[a-zA-Z0-9_-]+', serial):
                yield 'sd-' + serial
        except OSError:
            continue


def seed(root, device):
    profile = root / 'profiles' / device / 'Default.json'
    if profile.exists():
        return  # Never replace GUI edits or an existing OpenDeck setup.
    profile.parent.mkdir(parents=True, exist_ok=True)
    icons = root / 'desktop-icons'
    icons.mkdir(exist_ok=True)
    keys = [None] * 15
    plugin = f'plugins/{STARTER}'
    stock = f'{plugin}/icons/runCommand.png'
    for key, (_, _, command) in KEYS.items():
        image = icons / f'{command}.png'
        if not image.exists():
            icon(key).save(image)
        keys[key] = {
            'action': {
                'name': 'Run Command', 'uuid': 'com.amansprojects.starterpack.runcommand',
                'plugin': STARTER, 'icon': stock, 'states': [{'image': stock}],
                'property_inspector': f'{plugin}/propertyInspector/runCommand.html',
            },
            'context': f'Keypad.{key}.0', 'current_state': 0,
            'states': [{'image': stock, 'image_override': str(image.relative_to(root)), 'show': False}],
            'settings': {'down': f'desktop-deck {command}'},
        }
    with profile.open('x') as out:
        json.dump({'keys': keys, 'sliders': [], 'infobars': []}, out, indent=2)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('action', choices=['init', 'status', 'toggle', 'preview', *(v[2] for v in KEYS.values())])
    parser.add_argument('version', nargs='?')
    args = parser.parse_args()
    if args.action == 'init':
        os.umask(0o077)
        root = Path(os.environ.get('XDG_CONFIG_HOME', Path.home() / '.config')) / 'opendeck'
        root.mkdir(parents=True, exist_ok=True)
        settings = root / 'settings.json'
        if not settings.exists() and args.version:
            with settings.open('x') as out:
                json.dump({'version': args.version, 'statistics': False, 'updatecheck': False}, out)
        for device in devices():
            seed(root, device)
    elif args.action == 'status':
        print('Stream Deck MK.2:', 'detected' if any(devices()) else 'not detected', flush=True)
        print('Dell AW2725Q:', INPUTS[dell_input()])
    elif args.action == 'preview':
        from PIL import Image
        preview = Image.new('RGB', (416, 252), '#06080c')
        for i in range(15):
            preview.paste(icon(i) if i in KEYS else Image.new('RGB', (72, 72), '#0f1319'),
                          (8 + i % 5 * 82, 8 + i // 5 * 82))
        preview.save(sys.stdout.buffer, format='PNG')
    else:
        press(args.action)


if __name__ == '__main__':
    try:
        main()
    except (ValueError, subprocess.SubprocessError) as exc:
        sys.exit(str(exc))
