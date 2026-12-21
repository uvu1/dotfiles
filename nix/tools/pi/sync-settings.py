"""Merge the Nix-owned Pi defaults without copying local state into the store."""

import json
import os
import tempfile
from pathlib import Path


def merge(settings, defaults):
    managed = {Path(path).name: path for path in defaults['packages']}
    local = []
    for entry in settings.get('packages', []):
        source = entry if isinstance(entry, str) else entry['source']
        if source.startswith('npm:'):
            name = source[4:].split('@', 1)[0]
        elif source.startswith('./nix-packages/'):
            name = Path(source).name
            if name not in managed:
                continue  # A previously managed package was removed.
        elif '/mise/installs/npm-' in source and '/node_modules/' in source:
            name = Path(source).name
        elif source.endswith('/local/pi-subs-usage-0.2.2'):
            name = 'pi-subs-usage'
        else:
            name = None
        if name not in managed:
            local.append(entry)
        elif isinstance(entry, dict):
            # Keep local resource filters when replacing the package source.
            managed[name] = {**entry, 'source': f'./nix-packages/{name}'}
    return {**settings, **defaults, 'packages': [*managed.values(), *local]}


def main():
    agent = Path.home() / '.pi/agent'
    path = agent / 'settings.json'
    if path.is_symlink():
        raise SystemExit(f'Refusing to replace symlink: {path}')
    current = json.loads(path.read_text()) if path.exists() else {}
    updated = merge(current, json.loads((agent / 'nix-defaults.json').read_text()))
    if current == updated:
        return
    with tempfile.NamedTemporaryFile(mode='w', dir=agent, delete=False) as tmp:
        json.dump(updated, tmp, ensure_ascii=False, indent=2)
        tmp.write('\n')
    os.replace(tmp.name, path)


if __name__ == '__main__':
    main()
