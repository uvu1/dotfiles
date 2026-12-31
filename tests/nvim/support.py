"""Offline configuration checks; no SSH, tool installation, or active-state writes."""

import json
import os
import shutil
import signal
import subprocess
import tempfile
import unittest
from contextlib import suppress
from pathlib import Path

CONFIG_HOME = Path(os.environ.get("XDG_CONFIG_HOME", Path.home() / ".config"))
CONFIG = Path(os.environ.get("NVIM_TEST_CONFIG", CONFIG_HOME / "nvim")).absolute()
NVIM = os.environ.get("NVIM_TEST_BIN") or shutil.which("nvim")
plugins = os.environ.get("NVIM_TEST_LAZY")
if NVIM and not plugins:
    plugins = subprocess.check_output(
        [NVIM, "--headless", "-u", "NONE", "-i", "NONE", "-n",
         "+lua io.write(vim.env.DOTFILES_NVIM_PLUGINS or '')", "+qa"],
        text=True,
    ).strip()
LAZY = Path(plugins or Path.home() / ".local/share/nvim/lazy").absolute()
# Exercise Nixvim's generated registrations without starting the plugin manager.
EDITOR_INIT = (
    'package.loaded["config.lazy"]=true; package.loaded["config.keymaps"]=true; '
    'dofile(' + json.dumps(str(CONFIG / "init.lua")) + '); '
)


@unittest.skipUnless(NVIM, "Neovim is required")
class ConfigurationTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory(prefix="nvim-config-")
        self.root = Path(self.tmp.name)
        self.env = dict(os.environ)
        for key in ("SSH_CONNECTION", "SSH_TTY", "NVIM_APPNAME", "NVIM_REMOTE_DEV", "__MISE_ORIG_PATH",
                    "VIRTUAL_ENV", "DOTFILES_NVIM_PROJECT_PLUGINS", "NVIM"):
            self.env.pop(key, None)
        self.env.update(
            HOME=str(self.root),
            PWD=str(self.root),
            TMPDIR=str(self.root),
            XDG_CONFIG_HOME=str(self.root / "config"),
            XDG_DATA_HOME=str(self.root / "data"),
            XDG_STATE_HOME=str(self.root / "state"),
            XDG_CACHE_HOME=str(self.root / "cache"),
            MISE_GLOBAL_CONFIG_FILE=str(self.root / "mise.toml"),
            MISE_AUTO_INSTALL="0",
            MISE_EXEC_AUTO_INSTALL="0",
            CLAUDE_CONFIG_DIR=str(self.root / "claude"),
        )
        (self.root / "mise.toml").write_text("")

    def tearDown(self):
        self.tmp.cleanup()

    def run_lua(self, script, *, environment=None):
        path = self.root / "check.lua"
        path.write_text(
            "vim.opt.rtp:prepend(" + json.dumps(str(CONFIG)) + ")\n"
            + "local ok, err = xpcall(function()\n" + script
            + "\nend, debug.traceback)\n"
            + "for _, c in ipairs(vim.lsp.get_clients()) do c:stop(1000) end\n"
            + "vim.wait(2000, function() return #vim.lsp.get_clients() == 0 end)\n"
            + "if not ok then io.stderr:write(err); vim.cmd('cquit 1') end\n"
            + "vim.cmd('qa!')\n"
        )
        with subprocess.Popen(
            [NVIM, "--headless", "-u", "NONE", "-i", "NONE", "-n", "-l", str(path)],
            env=self.env | (environment or {}), cwd=self.root, start_new_session=True,
            stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True,
        ) as nvim:
            try:
                _, stderr = nvim.communicate(timeout=30)
            finally:
                # Also reap helpers on a timeout or crash, without touching user sessions.
                with suppress(ProcessLookupError):
                    os.killpg(nvim.pid, signal.SIGKILL)
        self.assertEqual(nvim.returncode, 0, stderr)
        self.assertNotIn("Error", stderr)
