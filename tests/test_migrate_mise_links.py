"""The first Nix switch must work after updating past the old dotfiles tree."""
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]


class MigrationTests(unittest.TestCase):
    def test_preview_and_backup_after_old_sources_are_gone(self):
        with tempfile.TemporaryDirectory() as tmp:
            home = Path(tmp)
            env = dict(os.environ, HOME=tmp)
            managed = home / ".zshrc"
            managed.symlink_to(ROOT / "mise/dotfiles/.zshrc")
            foreign = home / ".config/nvim"
            foreign.parent.mkdir()
            foreign.symlink_to(home / "my-editor")
            common = home / ".config/dotfiles/git-common.conf"
            common.parent.mkdir()
            common.symlink_to(ROOT / "mise/dotfiles/git-common.conf")
            old_git = home / ".gitconfig"
            include = '[include]\npath = ~/.config/dotfiles/git-common.conf\n'
            old_git.write_text(include + '[user]\nname = local\n')
            generation = home / "generation"
            new_git = generation / "home-files/.config/git/config"
            new_git.parent.mkdir(parents=True)
            new_git.write_text('[init]\ndefaultBranch = main\n[ghq]\nroot = ~/repo\n'
                               '[core]\npager = delta\neditor = nvim\n')
            cmd = [sys.executable, ROOT / "bootstrap/migrate-mise-links.py", "--generation", generation]
            def run(*args):
                return subprocess.check_output([*cmd, *args], env=env, text=True)
            self.assertIn('Keeping ~/.gitconfig', run())
            self.assertTrue(managed.is_symlink())
            old_git.write_text(include)
            self.assertIn(str(old_git), run('--apply'))
            self.assertFalse(old_git.exists())
            self.assertFalse(managed.is_symlink())
            self.assertTrue(foreign.is_symlink())
            backup, = (home / '.local/state/dotfiles').glob('mise-backup-*')
            self.assertTrue((backup / '.zshrc').is_symlink())
            self.assertEqual((backup / '.gitconfig').read_text(), include)
            self.assertEqual(run('--apply'), '')


if __name__ == '__main__':
    unittest.main()
