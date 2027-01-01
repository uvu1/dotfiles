"""Merge the Nix-owned Pi defaults without copying local state into the store."""

import json
import os
import tempfile
from pathlib import Path


def package_name(source):
    if source.startswith('npm:'):
        return source[4:].split('@', 1)[0] if not source.startswith('npm:@') else '@' + source[5:].split('@', 1)[0]
    if source.startswith('./nix-packages/') or ('/mise/installs/npm-' in source and '/node_modules/' in source):
        return source.removeprefix('./nix-packages/').split('/node_modules/')[-1]
    if source.endswith('/local/pi-subs-usage-0.2.2'):
        return 'pi-subs-usage'
    return None


def merge(settings, defaults):
    paths = {package_name(path): path for path in defaults['packages']}
    managed = paths.copy()
    local = []
    for entry in settings.get('packages', []):
        source = entry if isinstance(entry, str) else entry['source']
        name = package_name(source)
        if name not in paths:
            # Drop obsolete Nix entries, not unrelated local packages.
            if not source.startswith('./nix-packages/'):
                local.append(entry)
        elif isinstance(entry, dict) and name != '@czottmann/pi-automode':
            # Keep local resource filters when replacing the package source.
            managed[name] = {**entry, 'source': paths[name]}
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
