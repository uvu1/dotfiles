"""Exercise the upgrade CLI against disposable copies, with no external commands."""

import base64
import contextlib
import io
import json
import os
import runpy
import shutil
import subprocess
import tarfile
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[1]
SHA256 = "sha256-" + base64.b64encode(b"x" * 32).decode()
SHA512 = "sha512-" + base64.b64encode(b"y" * 64).decode()


class UpgradeTest(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)
        for path in (
            "scripts/upgrade",
            "flake.nix",
            "nix/tools/neovim/plugins.json",
            "nix/tools/ai/agent-browser.json",
            "nix/tools/ai/ccstatusline-package.nix",
            "nix/tools/pi/package.json",
            "nix/tools/pi/packages.nix",
            "nix/tools/wakatime/default.nix",
            "nix/tools/discord/default.nix",
            "nix/tools/discord/wsl-relay.nix",
        ):
            (self.root / path).parent.mkdir(parents=True, exist_ok=True)
            shutil.copy(ROOT / path, self.root / path)
        self.addCleanup(os.chdir, Path.cwd())
        self.main = runpy.run_path(str(self.root / "scripts/upgrade"))["main"]
        self.calls = []
        self.fail = None
        self.enterContext(patch.dict(os.environ, MAKE="/custom/make"))
        self.enterContext(patch.dict(self.main.__globals__, run=self.run_command))
        self.system = self.enterContext(patch("platform.system", return_value="Linux"))
        self.enterContext(contextlib.redirect_stdout(io.StringIO()))

    def run_command(self, *args, cwd=None, capture=False):
        self.calls.append(args)
        if args[:2] == self.fail:
            raise subprocess.CalledProcessError(1, args)
        if args[0] == "curl":
            return json.dumps({"tag_name": "v9.8.7", "version": "9.8.7", "dist": {"integrity": SHA512}})
        if args[:2] == ("nix", "eval"):
            return "/mock/herdr"
        if args[:2] == ("git", "apply"):
            self.assertEqual(cwd, "/mock/herdr")
        if args[:2] == ("nix", "run"):
            self.assertIn("nixpkgs#prefetch-npm-deps", args)
            self.assertTrue(args[-1].is_file())
            return SHA256
        if args[0] == "npm":
            for flag in (
                "--ignore-scripts",
                "--legacy-peer-deps",
                "--package-lock-only",
                "--registry=https://registry.npmjs.org",
            ):
                self.assertIn(flag, args)
            manifest = json.loads((Path(cwd) / "package.json").read_text())
            (Path(cwd) / "package-lock.json").write_text(json.dumps({"packages": {"": manifest}}))
        if capture:
            return json.dumps({"hash": SHA256, "locked": {"rev": "a" * 40}, "storePath": "wakatime.tgz"})

    def wakatime_archive(self, flags):
        with tarfile.open(self.root / "wakatime.tgz", "w:gz") as tar:
            for name, text in (
                ("heartbeat.ts", flags),
                ("index.ts", "const piVersion = getPackageVersion('@earendil-works/pi-coding-agent');"),
            ):
                member = tarfile.TarInfo("package/src/" + name)
                member.size = len(text)
                tar.addfile(member, io.BytesIO(text.encode()))

    def test_all_linux(self):
        self.wakatime_archive(
            "'--entity' '--entity-type' '--plugin' '--sync-ai-disabled' '--project-folder' "
            "'--is-unsaved-entity' '--write' '--category' '--ai-line-changes'"
        )
        self.main(["all"])
        self.assertEqual(self.calls[-1], ("/custom/make", "check"))
        self.assertFalse(any(call[0] == "brew" for call in self.calls))
        self.assertEqual(
            [call[3:] for call in self.calls if call[:3] == ("nix", "flake", "update")],
            [
                (
                    "nixpkgs",
                    "nixpkgs-unstable",
                    "nixvim",
                    "home-manager",
                    "nix-darwin",
                    "nix-homebrew",
                    "disko",
                    "plasma-manager",
                    "nixos-wsl",
                    "zen-browser",
                ),
                ("neovim-nightly-overlay",),
                ("pi",),
                ("herdr",),
            ],
        )
        lock = json.loads((ROOT / "flake.lock").read_text())
        updated = [name for call in self.calls if call[:3] == ("nix", "flake", "update") for name in call[3:]]
        self.assertCountEqual(updated, lock["nodes"][lock["root"]]["inputs"].keys())
        self.assertIn("herdr/v9.8.7", Path("flake.nix").read_text())
        self.assertEqual(
            [call[-1].name for call in self.calls if call[:3] == ("git", "apply", "--check")],
            ["follow-input.patch", "forward-ports.patch"],
        )
        tools = Path("nix/tools")
        pins = json.loads((tools / "neovim/plugins.json").read_text())
        for pin in pins.values():
            self.assertEqual((pin["rev"], pin["hash"]), ("a" * 40, SHA256))
        self.assertTrue(any(call[-1] == "github:vyfor/cord.nvim/v9.8.7" for call in self.calls))
        for name, count in (("default.nix", 2), ("wsl-relay.nix", 1)):
            text = (tools / "discord" / name).read_text()
            self.assertEqual(text.count("9.8.7"), 2)
            self.assertEqual(text.count("78" * 32), count)
        for file in ("pi/package.json", "pi/package-lock.json"):
            self.assertIn("9.8.7", (tools / file).read_text())
        self.assertIn(SHA256, (tools / "pi/packages.nix").read_text())
        self.assertTrue(any(call[:3] == ("nix", "build", "--no-link") for call in self.calls))
        for file in ("wakatime/default.nix", "ai/ccstatusline-package.nix"):
            self.assertIn(SHA512, (tools / file).read_text())
        browser = json.loads((tools / "ai/agent-browser.json").read_text())
        self.assertEqual(browser["version"], "9.8.7")
        self.assertEqual(browser["assets"], {"linux-x64": SHA256, "darwin-arm64": SHA256})
        self.assertEqual(browser["sourceHash"], SHA256)

    def test_multiple_targets_check_once_before_brew(self):
        self.system.return_value = "Darwin"
        self.main(["brew", "nix", "nix"])
        self.assertEqual(self.calls[1:], [("/custom/make", "check"), ("brew", "update"), ("brew", "upgrade")])

    def test_check_failure_blocks_brew(self):
        self.system.return_value = "Darwin"
        self.fail = ("/custom/make", "check")
        with self.assertRaises(subprocess.CalledProcessError):
            self.main(["brew"])
        self.assertEqual(self.calls, [self.fail])

    def test_reject_before_updates(self):
        with contextlib.redirect_stderr(io.StringIO()):
            for args in ([], ["all", "pi"], ["nix", "bad"], ["nix", "brew"]):
                with self.assertRaises(SystemExit):
                    self.main(args)
        self.assertEqual(self.calls, [])

    def test_failed_patch_stops_before_validation(self):
        self.fail = ("git", "apply")
        with self.assertRaises(subprocess.CalledProcessError):
            self.main(["herdr"])
        self.assertEqual(self.calls[-1][:2], self.fail)

    def test_incompatible_heartbeat_fails(self):
        self.wakatime_archive("'--unexpected'")
        with self.assertRaisesRegex(ValueError, "heartbeat"):
            self.main(["pi"])
        self.assertNotIn("9.8.7", Path("nix/tools/wakatime/default.nix").read_text())


if __name__ == "__main__":
    unittest.main()
