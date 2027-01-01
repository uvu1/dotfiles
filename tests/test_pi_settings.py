"""Check the built Pi packages and activation in an isolated home."""
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile


PI = Path(__file__).resolve().parents[1] / 'nix/tools/pi'


def check(agent, home):
    expected = json.loads((PI / 'package.json').read_text())['dependencies']
    target = home / '.pi/agent'
    target.mkdir(parents=True)
    (target / 'nix-defaults.json').symlink_to((agent / 'nix-defaults.json').resolve())
    settings = target / 'settings.json'

    def sync():
        subprocess.run([sys.executable, PI / 'sync-settings.py'], env=dict(os.environ, HOME=str(home)), check=True)
        return json.loads(settings.read_text())

    defaults = sync()
    assert settings.stat().st_mode & 0o777 == 0o600
    assert defaults['enableInstallTelemetry'] is False
    assert defaults['defaultTools'] == ['read', 'grep', 'find', 'ls', 'edit', 'write', 'bash']
    assert set(defaults['packages']) == {f'./nix-packages/{name}' for name in expected}
    for source in defaults['packages']:
        manifest = json.loads((agent / source / 'package.json').read_text())
        assert manifest['version'] == expected[source.removeprefix('./nix-packages/')]

    local = {'source': './extra', 'extensions': []}
    settings.write_text(json.dumps({'theme': 'local', 'packages': [
        '/home/test/.local/share/mise/installs/npm-pi-subagents/old/node_modules/pi-subagents',
        '/home/test/.pi/agent/local/pi-subs-usage-0.2.2', './nix-packages/obsolete',
        './nix-packages/pi-scheduler', './nix-packages/pi-processes',
        'npm:pi-scheduler@0.3.2', {'source': 'npm:pi-processes', 'skills': []},
        {'source': 'npm:@czottmann/pi-automode@1.18.0', 'extensions': []},
        {'source': 'npm:pi-web-access@0.49.0', 'skills': []}, local,
    ]}))
    merged = sync()
    assert merged['theme'] == 'local'
    assert merged['packages'][-1] == local
    assert './nix-packages/@czottmann/pi-automode' in merged['packages']
    assert merged['packages'][-3:] == ['npm:pi-scheduler@0.3.2', {'source': 'npm:pi-processes', 'skills': []}, local]
    assert len(merged['packages']) == len(expected) + 3
    assert {'source': './nix-packages/pi-web-access', 'skills': []} in merged['packages']
    before = settings.stat().st_ino
    assert sync() == merged and settings.stat().st_ino == before


if __name__ == '__main__':
    with tempfile.TemporaryDirectory() as tmp:
        check(Path(sys.argv[1]), Path(tmp))
