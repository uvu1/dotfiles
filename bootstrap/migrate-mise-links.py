#!/usr/bin/env python3
"""Back up links created by the former mise profiles before the first Nix switch."""
import argparse
import json
from pathlib import Path
import subprocess
import tempfile

repo = Path(__file__).resolve().parents[1]
home = Path.home()
parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument('--apply', action='store_true', help='move matching links into a fresh backup directory')
parser.add_argument('--generation', type=Path, help='built Home Manager generation to compare the old Git template')
args = parser.parse_args()

links = json.loads(Path(__file__).with_name('legacy-mise-links.json').read_text())
matched = []
for target, source in links.items():
    path = Path(target).expanduser()
    sources = source if isinstance(source, list) else [source]
    if path.is_symlink() and path.resolve() in {(repo / 'mise' / item).resolve() for item in sources}:
        matched.append(path)

def git_entries(path, includes=False):
    proc = subprocess.run(
        ['git', 'config', '--file', path, '--includes' if includes else '--no-includes', '--null', '--list'],
        capture_output=True,
    )
    if proc.returncode:
        return None
    return sorted(value for value in proc.stdout.split(b'\0') if value)


if args.generation:
    files = args.generation / 'home-files'
    if not files.is_dir():
        parser.error('--generation must point to a built Home Manager generation')
    new_git = files / '.config/git/config'
    old_git = home / '.gitconfig'
    # Work Git belongs to the workplace. On personal systems only retire an exact
    # match, including the old template variant which included git-common.conf.
    if new_git.is_file() and old_git.is_file() and not old_git.is_symlink():
        new = git_entries(new_git)
        old = git_entries(old_git)
        common = home / '.config/dotfiles/git-common.conf'
        include = b'include.path\n~/.config/dotfiles/git-common.conf'
        if old and include in old and common in matched:
            if all(not line.startswith(b'include') or line == include for line in old):
                if common.exists():
                    expanded = git_entries(old_git, includes=True)
                else:
                    # The legacy repository file has already been retired.
                    expanded = old + [b'init.defaultbranch\nmain', b'ghq.root\n~/repo',
                                      b'core.pager\ndelta', b'core.editor\nnvim']
                old = sorted(line for line in expanded if line != include) if expanded else None
        if new and new == old:
            matched.append(old_git)
        else:
            print('Keeping ~/.gitconfig with local differences (takes precedence over Nix defaults).')

if matched and args.apply:
    backup_root = home / '.local/state/dotfiles'
    backup_root.mkdir(mode=0o700, parents=True, exist_ok=True)
    backup = Path(tempfile.mkdtemp(prefix='mise-backup-', dir=backup_root))
    print(f'Backup: {backup}')
for path in matched:
    print(path)
    if args.apply:
        saved = backup / path.relative_to(home)
        saved.parent.mkdir(parents=True, exist_ok=True)
        path.rename(saved)
