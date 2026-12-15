"""Regression tests for preserving local Codex configuration during sync."""

import importlib.util
import json
import os
import subprocess
import tempfile
from pathlib import Path
import sys
import tomllib
import unittest

sys.dont_write_bytecode = True
spec = importlib.util.spec_from_file_location('sync_ai_config', Path(__file__).resolve().parents[1] / 'nix/tools/ai/sync-ai-config.py')
sync = importlib.util.module_from_spec(spec)
spec.loader.exec_module(sync)
SOURCE = '''# managed defaults
model = "managed"
tui.notification_method = "bel"
tui.status_line = [
  "git-branch",
  "context-remaining",
]
'''


class SyncTests(unittest.TestCase):
    def verify(self, target):
        result = sync.synchronize(SOURCE, target)
        before, after = map(tomllib.loads, (target, result))
        owned = dict(sync.leaves(tomllib.loads(SOURCE)))
        self.assertEqual(sync.without_managed(before, owned), sync.without_managed(after, owned))
        self.assertEqual(sync.synchronize(SOURCE, result), result)
        return result

    def test_new_config(self):
        self.verify('')

    def test_local_settings_inside_markers(self):
        result = self.verify(f'''{sync.BEGIN}
model = "old"
tui.screen_reader_detection_done = true
[projects."/example"]
trust_level = "trusted"
[model_providers.example]
name = "Example"
[mcp_servers.example]
command = "example"
{sync.END}
''')
        self.assertGreater(result.index('[projects.'), result.index(sync.END))

    def test_tui_table_after_other_tables(self):
        self.verify('''[notice]
hide_warning = true
[tui]
notification_method = "auto"
status_line = [
  "thread-name",
]
screen_reader_detection_done = true
''')

    def test_multiline_strings_and_array_tables(self):
        self.verify(f'''custom = """
{sync.END}
[not_a_table]
"""
[[local_array]]
value = "first"
[[local_array]]
value = "second"
''')

    def test_work_sync_preserves_workplace_settings(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            claude, codex = root / '.claude', root / '.codex'
            claude.mkdir()
            codex.mkdir()
            existing_hook = {'hooks': [{'type': 'command', 'command': 'work-hook'}]}
            settings = {'permissions': {'allow': []}, 'model': 'work', 'hooks': {'SessionStart': [existing_hook]}}
            target = claude / 'settings.json'
            target.write_text(json.dumps(settings))
            (codex / 'config.toml').write_text('model = "work"\n')
            env = dict(os.environ, CLAUDE_CONFIG_DIR=str(claude), CODEX_HOME=str(codex))
            command = [sys.executable, sync.__file__, '--work']
            subprocess.run([*command, '--dry-run'], env=env, check=True, capture_output=True)
            self.assertEqual(json.loads(target.read_text()), settings)
            for _ in range(2):
                subprocess.run(command, env=env, check=True)
            actual = json.loads(target.read_text())
            self.assertEqual(actual['permissions'], settings['permissions'])
            self.assertEqual(actual['model'], 'work')
            self.assertEqual(actual['statusLine']['command'], 'python3 ~/.config/ccstatusline/status.py')
            self.assertEqual(actual['hooks']['SessionStart'][0], existing_hook)
            self.assertEqual(len(actual['hooks']['SessionStart']), 2)
            self.assertNotIn('enabledPlugins', actual)
            defaults = tomllib.loads((codex / 'config.toml').read_text())
            self.assertEqual(set(defaults), {'model', 'features', 'tui'})
            self.assertEqual(defaults['model'], 'work')
            self.assertEqual(defaults['features'], {'hooks': True})

    def test_invalid_toml_rejected(self):
        with self.assertRaises(ValueError):
            sync.synchronize(SOURCE, 'model = [')

    def test_unsafe_inline_table_rejected(self):
        with self.assertRaises(ValueError):
            sync.synchronize(SOURCE, 'tui = {notification_method="auto", local=true}')

    def test_source_table_headers_rejected(self):
        with self.assertRaises(ValueError):
            sync.synchronize('[tui]\nnotification_method="bel"', '')


if __name__ == '__main__':
    unittest.main()
