"""Update local KDE assets without putting user data into the Nix store."""
import configparser
import io
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile
from urllib.parse import unquote, urlsplit


def primary_output():
    try:
        state = subprocess.check_output(['kscreen-doctor', '-j'], timeout=5)
        names = [out['name'] for out in json.loads(state)['outputs']
                 if out['enabled'] and out['priority'] == 1]
        primary = names[0] if len(names) == 1 else ''
    except (subprocess.SubprocessError, ValueError, KeyError, OSError):
        primary = ''  # Unknown layout: show the standard UI everywhere.
    args = ['--file', 'kscreenlockerrc', '--group', 'Greeter', '--group', 'LnF',
            '--group', 'General', '--key', 'primaryOutputName']
    if subprocess.check_output(['kreadconfig6', *args], text=True).strip() != primary:
        subprocess.run(['kwriteconfig6', *args, primary], check=True)


def wallpaper(config):
    # Plasma containment 0 in screen order is the primary, not necessarily DP-1.
    layout = configparser.RawConfigParser(strict=False, allow_no_value=True)
    layout.read(config / 'plasma-org.kde.plasma.desktop-appletsrc')
    activity = subprocess.check_output([
        'busctl', '--user', '--timeout=3s', 'call', 'org.kde.ActivityManager',
        '/ActivityManager/Activities', 'org.kde.ActivityManager.Activities', 'CurrentActivity',
    ], text=True).strip().removeprefix('s ').strip('"')
    for name in layout.sections():
        group = layout[name]
        if not re.fullmatch(r'Containments\]\[\d+', name) or group.get('lastScreen') != '0':
            continue
        if group.get('activityId') != activity or group.get('wallpaperplugin') != 'org.kde.image':
            continue
        image = layout.get(name + '][Wallpaper][org.kde.image][General', 'Image', fallback='')
        url = urlsplit(image)
        if url.scheme not in ('', 'file') or url.netloc:
            continue
        path = Path(unquote(url.path) if url.scheme else image)
        if not path.is_absolute() or not path.is_file():
            continue
        args = ['--file', 'kscreenlockerrc', '--group', 'Greeter', '--group', 'Wallpaper',
                '--group', 'org.kde.image', '--group', 'General', '--key', 'Image']
        if subprocess.check_output(['kreadconfig6', *args], text=True).strip() != image:
            subprocess.run(['kwriteconfig6', *args, image], check=True)
        return


def avatar(config, data, home):
    from PIL import Image
    digest = (config / 'gravatar/sha256').read_text().strip().lower()
    if not re.fullmatch('[a-f0-9]{64}', digest):
        raise ValueError('Invalid SHA-256')
    # No redirects, no hash in argv, and no replacement on 404 or decoding failure.
    response = subprocess.run([
        'curl', '-q', '--silent', '--fail', '--proto', '=https', '--max-time', '15',
        '--max-filesize', '2097152', '--config', '-',
    ], input=f'url = "https://gravatar.com/avatar/{digest}?s=512&d=404"\n'.encode(),
        stdout=subprocess.PIPE, check=True)
    target = data / 'gravatar/avatar.png'
    face = home / '.face.icon'
    if os.path.lexists(face) and not (face.is_symlink() and face.readlink() == target):
        raise FileExistsError('Unmanaged KDE avatar')
    target.parent.mkdir(mode=0o700, parents=True, exist_ok=True)
    with Image.open(io.BytesIO(response.stdout), formats=['PNG', 'JPEG', 'WEBP']) as img:
        if max(img.size) > 1024:
            raise ValueError('Oversized avatar')
        with tempfile.TemporaryDirectory(dir=target.parent) as tmp:
            output = Path(tmp) / 'avatar.png'
            img.convert('RGBA').save(output, 'PNG')
            output.replace(target)
    if not face.is_symlink():
        face.symlink_to(target)


if __name__ == '__main__':
    home = Path.home()
    config = Path(os.environ.get('XDG_CONFIG_HOME', home / '.config'))
    if sys.argv[1] == 'wallpaper':
        primary_output()
        wallpaper(config)
    elif sys.argv[1] == 'avatar':
        try:
            avatar(config, Path(os.environ.get('XDG_DATA_HOME', home / '.local/share')), home)
        except (ValueError, OSError, subprocess.CalledProcessError):
            sys.exit('Gravatar update skipped: check hash, network and existing .face.icon')
