"""Test Make entry points without network access, sudo or activation."""
import os
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


class Commands(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.cwd = Path(tmp.name)
        shutil.copy(ROOT / 'Makefile', self.cwd)
        (self.cwd / 'scripts').mkdir()
        for name in ['profile', 'update']:
            shutil.copy(ROOT / 'scripts' / name, self.cwd / 'scripts')
        profile = self.cwd / 'scripts/profile'
        profile.write_text(profile.read_text().replace('/etc/NIXOS', './NIXOS'))
        (self.cwd / 'NIXOS').touch()
        self.env = dict(os.environ, PATH=f"{self.cwd}:{os.environ['PATH']}")
        for name in ('MAKEFLAGS', 'MFLAGS', 'MAKELEVEL'):
            self.env.pop(name, None)
        self.stub('uname', 'case "$1" in -sm) echo "$OS";; -r) echo "$KERNEL";; -n) echo "$HOST";; esac')
        self.stub('id', 'echo "$ACCOUNT"')
        self.stub('ssh-keygen', 'exit "${KEY_RC-0}"')
        self.stub('git', '''case "$1" in
          symbolic-ref) echo "${BRANCH-master}";; remote) echo "${ORIGIN-git@github.com:uvu1/dotfiles.git}";;
          status) echo "${DIRTY-}";; pull) echo "$*" >> log; exit "${PULL_RC-0}";; *) exit 2;; esac''')
        for cmd in ('sudo', 'home-manager', 'scripts/upgrade'):
            self.stub(cmd, 'echo "${0##*/} $*" >> log')

    def stub(self, name, body):
        script = self.cwd / name
        script.write_text('#!/bin/sh\n' + body + '\n')
        script.chmod(0o755)

    def invoke(self, goals, success=True, **env):
        log = self.cwd / 'log'
        log.unlink(missing_ok=True)
        base = {'OS': 'Linux x86_64', 'ACCOUNT': 'uvu1', 'KERNEL': 'microsoft-standard-WSL2'}
        result = subprocess.run(['make', *goals.split()], cwd=self.cwd, env=self.env | base | env,
                                capture_output=True, text=True, timeout=10, check=False)
        self.assertEqual(result.returncode == 0, success, result.stderr)
        return log.read_text().splitlines() if log.exists() else []

    def test_profiles(self):
        for user, target in [('user', 'work-mac'), ('uvu1', 'uvu1-mac')]:
            self.assertEqual(self.invoke('apply', ACCOUNT=user, OS='Darwin arm64'),
                             ['sudo darwin-rebuild switch --flake .#' + target])
        self.assertEqual(self.invoke('apply'), ['sudo nixos-rebuild switch --flake .#nixos-wsl'])
        (self.cwd / 'NIXOS').unlink()
        self.assertEqual(self.invoke('apply', False), [])
        for host in ('native-desktop', 'fy-nix-desktop'):
            self.assertEqual(self.invoke('apply', KERNEL='linux', HOST=host),
                             ['sudo nixos-rebuild switch --flake .#fy-nix-desktop'])
        for host in ('home-dev', 'fy-dev'):
            self.assertEqual(self.invoke('apply', KERNEL='linux', HOST=host),
                             ['sudo nixos-rebuild switch --flake .#home-dev'])
        self.assertEqual(self.invoke('apply', False, KERNEL='linux', HOST='home-dev', KEY_RC='1'), [])
        self.assertEqual(self.invoke('apply', False, KERNEL='linux', HOST='other'), [])
        self.assertEqual(self.invoke('apply', False, ACCOUNT='root'), [])

    def test_update_guards(self):
        for env in ({'BRANCH': 'other'}, {'ORIGIN': 'other'}, {'DIRTY': '?? test'}):
            self.assertEqual(self.invoke('update', False, **env), [])
        pull = 'pull --ff-only origin master'
        self.assertEqual(self.invoke('update', False, PULL_RC='1'), [pull])
        self.assertEqual(self.invoke('update'), [pull, 'sudo nixos-rebuild switch --flake .#nixos-wsl'])

    def test_upgrade(self):
        self.assertEqual(self.invoke('upgrade'), [])
        self.assertEqual(self.invoke('upgrade all'), ['upgrade all'])
        self.assertEqual(self.invoke('upgrade nix pi'), ['upgrade nix pi'])
        for args in ['upgrade all nix', 'upgrade unknown', 'upgrade apply', 'apply upgrade', 'nix']:
            self.assertEqual(self.invoke(args, False), [])


if __name__ == '__main__':
    unittest.main()
