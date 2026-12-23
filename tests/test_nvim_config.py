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

    def test_project_plugins_only_load_local_store_outputs(self):
        self.run_lua(r'''
            local env = require('config.environment')
            vim.g.dotfiles_nixvim = true
            package.loaded['nixvim-specs'] = { { 'base' } }
            vim.env.DOTFILES_NVIM_PLUGINS = '/nix/store/base'
            vim.env.DOTFILES_NVIM_PROJECT_PLUGINS = nil
            assert(#env.spec() == 1)
            local a, b = '/nix/store/abc-alpha', '/nix/store/def-beta'
            vim.uv.fs_realpath = function(path) return path end
            vim.fn.isdirectory = function() return 1 end
            vim.env.DOTFILES_NVIM_PROJECT_PLUGINS = a .. ':/tmp/plugin::' .. b
            local spec = env.spec()
            assert(#spec == 3 and spec[2].dir == a and spec[3].dir == b)
            assert(spec[2].lazy == false and #package.loaded['nixvim-specs'] == 1)
            env.remote = true
            assert(#env.spec() == 1)
            env.remote = false
            vim.env.DOTFILES_NVIM_PLUGINS = nil
            assert(#env.spec() == 1)
        ''')

    def test_local_and_ssh_profiles(self):
        for environment, remote in (
            ({}, False),
            ({"NVIM_APPNAME": "nvim-remote"}, True),
            ({"SSH_CONNECTION": "test connection"}, True),
            ({"SSH_TTY": "/dev/pts/test"}, True),
        ):
            with self.subTest(environment=environment):
                self.run_lua(
                    'local e = require("config.environment"); assert(e.remote == '
                    + str(remote).lower()
                    + '); require("config.runtime-options"); '
                    + ('assert(vim.g.clipboard.name == "Remote OSC52")' if remote else ''),
                    environment=environment,
                )

    def test_herdr_discovers_and_switches_running_agents(self):
        subprocess.run(["git", "init", "-q", str(self.root)], env=self.env, check=True)
        self.run_lua(r"""
            vim.cmd.cd(vim.env.HOME)
            local task = require("lib.ai_task")
            assert(not task.start and not task.prompt_start)
            local agents, writes, picks = {}, {}, 0
            local system = vim.system
            vim.system = function(argv, opts)
              if argv[1] ~= "herdr" then return system(argv, opts) end
              local out = ""
              if argv[2] == "agent" then
                out = vim.json.encode({result = {agents = agents}})
              else
                assert(argv[2] == "pane" and argv[3] == "send-text")
                assert(argv[5] == "\27[200~code\27[201~")
                table.insert(writes, argv[4])
              end
              return {wait = function() return {code=0, stdout=out} end}
            end
            local function agent(name, id, tab, cwd)
              return {agent=name, pane_id=id, tab_id=tab, cwd=cwd or vim.env.HOME}
            end
            local choice = 2
            vim.ui.select = function(items, _, callback)
              picks = picks + 1
              callback(items[choice])
            end
            local one = agent("claude", "p1", "t")
            local two = agent("pi", "p2", "t")
            agents = {agent("claude", "p3", "other"), agent("pi", "p4", "t", "/"), agent("other", "p5", "t")}
            task.paste("code")
            assert(#writes == 0)
            table.insert(agents, one)
            table.insert(agents, two)
            task.paste("code")
            task.paste("code")
            assert(picks == 1)
            choice = 1
            task.pick_target()
            task.paste("code")
            agents = {two}
            task.paste("code")
            two.agent_status = "blocked"
            task.paste("code")
            assert(vim.deep_equal(writes, {"p2", "p2", "p1", "p2"}))
        """, environment={"HERDR_ENV": "1", "HERDR_TAB_ID": "t", "HERDR_PANE_ID": "editor"})

    @unittest.skipUnless((LAZY / "review.nvim").is_dir(), "installed review.nvim is required")
    def test_review_drafts_survive_restart_and_are_worktree_local(self):
        repo = self.root / "source"
        other = self.root / "second"
        subprocess.run(["git", "init", "-q", str(repo)], env=self.env, check=True)
        subprocess.run(["git", "-C", str(repo), "-c", "user.name=test", "-c",
                        "user.email=test@invalid", "-c", "commit.gpgsign=false", "commit",
                        "-q", "--allow-empty", "-m", "fixture"], env=self.env, check=True)
        subprocess.run(["git", "-C", str(repo), "worktree", "add", "-q", "-b", "second",
                        str(other)], env=self.env, check=True)
        setup = (
            'vim.opt.rtp:prepend(' + json.dumps(str(LAZY / "review.nvim")) + '); '
            'vim.cmd.cd(vim.env.TEST_WORKTREE); '
            'local spec=require("plugins.task-review")[1]; require("review").setup(spec.opts); '
            'local store=require("review.store"); store.load(); '
        )
        self.run_lua(setup + 'store.add("example", 1, "issue", "keep this", nil, "old"); '
                     'vim.cmd.tabnew(); require("review").close()',
                     environment={"TEST_WORKTREE": str(repo)})
        self.run_lua(setup + 'assert(store.count()==0)', environment={"TEST_WORKTREE": str(other)})
        self.run_lua(setup + 'assert(store.count()==1); '
                     'assert(require("review.export").generate_markdown():find("example:~1", 1, true))',
                     environment={"TEST_WORKTREE": str(repo), "SSH_CONNECTION": "fixture"})

    @unittest.skipUnless(all((LAZY / plugin).is_dir() for plugin in ("codediff.nvim", "review.nvim")),
                         "installed codediff.nvim and review.nvim are required")
    def test_review_keys_toggle_the_diff_and_send_review_results(self):
        repo = self.root / "project"
        repo.mkdir()
        changed = repo / "example.txt"
        second = repo / "second.txt"
        for file in (changed, second):
            file.write_text("before\n")
        for args in (
            ["init", "-q"],
            ["add", changed.name, second.name],
            ["-c", "user.name=test", "-c", "user.email=test@invalid", "-c", "commit.gpgsign=false",
             "commit", "-qm", "fixture"],
        ):
            subprocess.run(["git", *args], cwd=repo, env=self.env, check=True)
        for file in (changed, second):
            file.write_text("after\n")

        self.run_lua(r"""
            vim.cmd.cd(vim.env.TEST_WORKTREE)
            vim.cmd.edit("example.txt")
            vim.opt.rtp:prepend(vim.env.TEST_CODEDIFF)
            vim.opt.rtp:prepend(vim.env.TEST_REVIEW)
            vim.g.mapleader = " "
            local spec = require("plugins.task-review")[1]
            local plugin = spec.dependencies[1]
            plugin.init()
            vim.cmd.runtime("plugin/codediff.lua")
            local codediff = require("codediff")
            codediff.setup(plugin.opts)
            require("review").setup(spec.opts)
            for _, key in ipairs(spec.keys) do
              vim.keymap.set("n", key[1], key[2])
            end
            local messages = {}
            require("lib.ai_task").paste = function(message) table.insert(messages, message) end
            local function toggle()
              vim.api.nvim_feedkeys(" dv", "mx", false)
            end
            local function focus_diff(path)
              assert(vim.wait(3000, function()
                local modified = codediff.get_session().modified
                if modified.path ~= path or not modified.winid then return false end
                vim.api.nvim_set_current_win(modified.winid)
                return vim.fn.maparg("<Space>aa", "n", false, true).buffer == 1
              end))
            end

            local editor = vim.api.nvim_get_current_tabpage()
            toggle()
            assert(vim.wait(3000, function() return codediff.get_session() ~= nil end))
            local review = vim.api.nvim_get_current_tabpage()
            assert(review ~= editor)
            toggle()
            assert(vim.api.nvim_get_current_tabpage() == editor)
            toggle()
            assert(vim.api.nvim_get_current_tabpage() == review)
            assert(#vim.api.nvim_list_tabpages() == 2)

            assert(codediff.select_file("example.txt"))
            focus_diff("example.txt")
            vim.api.nvim_feedkeys(" aa", "mx", false)
            focus_diff("second.txt")
            local explorer = require("review.hooks").get_explorer(review)
            local files = codediff.get_files(review)
            local first = vim.iter(files):find(function(file) return file.path == "example.txt" end)
            assert(require("review.reviewed").is_reviewed(explorer, first))

            vim.api.nvim_feedkeys(" av", "mx", false)
            assert(#messages == 0)

            vim.api.nvim_feedkeys(" aa", "mx", false)
            vim.api.nvim_feedkeys(" av", "mx", false)
            assert(#messages == 1 and messages[1]:find("レビューOK", 1, true))

            vim.fn.writefile({ "new change" }, "untracked.txt")
            vim.api.nvim_feedkeys(" av", "mx", false)
            assert(#messages == 1)

            local store = require("review.store")
            store.add("example.txt", 1, "issue", "Fix this line", nil, "new")
            vim.api.nvim_feedkeys(" av", "mx", false)
            assert(#messages == 2 and messages[2]:find("Fix this line", 1, true))

            vim.cmd.tabclose()
            toggle()
            assert(vim.wait(3000, function() return codediff.get_session() ~= nil end))
            assert(vim.api.nvim_get_current_tabpage() ~= review)
        """, environment={"TEST_CODEDIFF": str(LAZY / "codediff.nvim"),
                          "TEST_REVIEW": str(LAZY / "review.nvim"),
                          "TEST_WORKTREE": str(repo)})

    def test_project_mise_is_available_over_ssh(self):
        self.run_lua(
            'vim.fn.executable = function(name) return name == "mise" and 1 or 0 end; '
            'local m = require("lib.mise"); assert(m.available()); '
            'assert(vim.deep_equal(m.argv({"gopls"}, "/project"), '
            '{"mise", "x", "-C", "/project", "--", "gopls"}))',
            environment={"SSH_CONNECTION": "test connection"},
        )

    def test_project_config_stops_at_nearest_manifest(self):
        self.run_lua(r'''
            local project = require("lib.project")
            local dir = vim.env.HOME .. "/repo"
            vim.fn.mkdir(dir .. "/app/src", "p")
            vim.fn.writefile({'{"devDependencies":{"@biomejs/biome":"1"}}'}, dir .. "/package.json")
            assert(not project.uses_biome(0))
            vim.api.nvim_buf_set_name(0, dir .. "/app/src/main.ts")
            assert(project.uses_biome(0))
            vim.fn.writefile({"{}"}, dir .. "/app/package.json")
            assert(not project.uses_biome(0))
            vim.fn.writefile({"{}"}, dir .. "/app/biome.jsonc")
            assert(project.uses_biome(0))
        ''')

    def test_linter_wraps_bundle_with_and_without_mise(self):
        self.run_lua(r'''
            local mise = require("lib.mise")
            local linter = {cmd = "haml-lint", args = {"--json"}}
            mise.available = function() return false end
            assert(mise.linter(linter, "/app", false) == linter)
            local direct = mise.linter(linter, "/app", true)
            assert(direct.cmd == "bundle" and vim.deep_equal(direct.args, {"exec", "haml-lint", "--json"}))
            mise.available = function() return true end
            local wrapped = mise.linter(linter, "/app", true)
            assert(wrapped.cmd == "mise")
            assert(vim.deep_equal(wrapped.args, {"x", "-C", "/app", "--", "bundle", "exec", "haml-lint", "--json"}))
            assert(wrapped.env.HOME == vim.env.HOME and wrapped.env.MISE_EXEC_AUTO_INSTALL == "0")
            assert(vim.deep_equal(linter.args, {"--json"}))
        ''')

    def test_treesitter_only_installs_generated_languages_on_equipped_ssh_host(self):
        self.run_lua(EDITOR_INIT + r'''
            local setup = require("plugins.treesitter")[1].config
            local installed
            package.loaded["nvim-treesitter"] = {install = function(langs) installed = langs end}
            vim.fn.executable = function() return 1 end
            vim.env.DOTFILES_NVIM_PARSERS = "/nix/store/parsers"
            setup()
            assert(not installed)
            vim.env.DOTFILES_NVIM_PARSERS = nil
            for _, missing in ipairs({"cc", "tree-sitter"}) do
              vim.fn.executable = function(name) return name == missing and 0 or 1 end
              setup()
              assert(not installed)
            end
            vim.fn.executable = function() return 1 end
            setup()
            assert(installed and vim.deep_equal(installed, vim.g.dotfiles_ts_languages))
        ''', environment={"NVIM_APPNAME": "nvim-remote"})

    @unittest.skipUnless((LAZY / "blink.cmp").is_dir(), "installed blink.cmp is required")
    def test_completion_without_cargo_or_native_library(self):
        self.run_lua(
            'vim.opt.rtp:append(' + json.dumps(str(LAZY / "blink.lib")) + '); '
            'vim.opt.rtp:append(' + json.dumps(str(LAZY / "blink.cmp")) + '); '
            'local executable = vim.fn.executable; '
            'vim.fn.executable = function(name) if name == "cargo" then return 0 end return executable(name) end; '
            'local spec = dofile(' + json.dumps(str(CONFIG / "lua/plugins/blink.lua")) + ')[1]; '
            'spec.build(); local cmp = require("blink.cmp"); '
            'cmp.library_available = function() return false end; cmp.setup(spec.opts); '
            'assert(cmp.is_enabled())',
        )

    def test_node_server_uses_editor_node_with_project_mise(self):
        self.run_lua(
            'vim.fn.executable = function() return 1 end; '
            'vim.system = function(argv) return {wait = function() '
            'return {code=0, stdout="/editor/bin/" .. argv[#argv]} end} end; '
            'local captured; vim.lsp.rpc.start = function(argv, _, options) captured=argv; return {} end; '
            'require("lib.mise").lsp_cmd({"basedpyright-langserver", "--stdio"}, {node=true})({}, '
            '{root_dir=' + json.dumps(str(self.root)) + '}); '
            'assert(vim.deep_equal(captured, {"mise", "x", "-C", '
            + json.dumps(str(self.root))
            + ', "node@path:/editor", "--", "/editor/bin/basedpyright-langserver", "--stdio"}))',
            environment={"NVIM_APPNAME": "nvim-remote"},
        )

    @unittest.skipUnless(shutil.which("mise") and shutil.which("node"), "mise and Node are required")
    def test_project_shell_wrapper_uses_pinned_node(self):
        old_node = self.root / "old-node/bin/node"
        old_node.parent.mkdir(parents=True)
        old_node.write_text("#!/bin/sh\nprintf WRONG_PROJECT_NODE\\n\n")
        old_node.chmod(0o755)
        (self.root / "mise.toml").write_text(
            '[tools]\nnode = "path:' + str(old_node.parent.parent) + '"\n'
        )
        wrapper = self.root / "node_modules/.bin/typescript-language-server"
        wrapper.parent.mkdir(parents=True)
        wrapper.write_text("#!/bin/sh\nexec node -p process.version\n")
        wrapper.chmod(0o755)
        node = shutil.which("node")
        version = subprocess.check_output([node, "-p", "process.version"], text=True).strip()
        self.run_lua(
            'require("config.environment").tool = function(name) '
            'if name == "node" then return ' + json.dumps(node) + ' end end; '
            'vim.lsp.rpc.start = function(argv, _, opts) '
            'local result = vim.system(argv, {cwd=opts.cwd, env=opts.env, text=true}):wait(10000); '
            'assert(result.code == 0, result.stderr); '
            'assert(vim.trim(result.stdout) == ' + json.dumps(version) + ', result.stdout); return {} end; '
            'require("lib.mise").lsp_cmd({"typescript-language-server", "--stdio"}, '
            '{node=true, local_bin="node_modules/.bin"})({}, {root_dir=' + json.dumps(str(self.root)) + '})',
            environment={"NVIM_APPNAME": "nvim-remote", "MISE_TRUSTED_CONFIG_PATHS": str(self.root), "MISE_OFFLINE": "1"},
        )

    def test_directory_selection_navigates_and_updates_explorer(self):
        folder = self.root / "work space" / "nested"
        folder.mkdir(parents=True)
        (self.root / "not-a-directory").write_text("test")
        (self.root / "shortcut").symlink_to(folder, target_is_directory=True)
        (self.root / "broken").symlink_to(self.root / "missing")
        self.run_lua(
            'vim.api.nvim_set_current_dir(' + json.dumps(str(self.root)) + '); '
            'local current; local refreshed=false; local focused=false; '
            'package.loaded["snacks"]={picker={get=function() return {{ '
            'set_cwd=function(_, dir) current=dir end, '
            'find=function() refreshed=true end, focus=function() focused=true end}} end}}; '
            'local choices={"work space/", "nested/", "このフォルダを使う"}; '
            'vim.ui.select=function(items, opts, callback) '
            'local choice=table.remove(choices,1); local selected; '
            'for _, item in ipairs(items) do '
            'assert(item.label ~= "not-a-directory/" and item.label ~= "broken/"); '
            'if item.label == choice then selected=item end end; '
            'assert(selected, choice); callback(selected) end; '
            'require("lib.explorer").choose_directory(); '
            'assert(vim.fn.getcwd() == ' + json.dumps(str(folder)) + '); '
            'assert(current == vim.fn.getcwd() and refreshed and focused); assert(#choices == 0)',
        )

    def test_cancel_directory_selection_preserves_cwd(self):
        self.run_lua(
            'local before=vim.fn.getcwd(); local calls=0; '
            'vim.ui.select=function(items, opts, callback) calls=calls+1; callback(nil) end; '
            'package.loaded["snacks"]={picker={get=function() error("must preserve windows on cancel") end}}; '
            'require("lib.explorer").choose_directory(); '
            'assert(vim.fn.getcwd()==before and calls==1)',
        )

    def test_directory_prompt_only_on_new_native_ssh_session(self):
        for appname in ("nvim", "nvim-remote"):
            with self.subTest(appname=appname):
                expected = "true" if appname == "nvim-remote" else "false"
                self.run_lua(
                    EDITOR_INIT + 'local picked, opened=0,0; '
                    'package.loaded["lib.explorer"]={ '
                    'choose_directory=function() picked=picked+1 end, '
                    'focus_or_open=function() opened=opened+1 end}; '
                    'vim.api.nvim_exec_autocmds("VimEnter", {modeline=false}); vim.wait(20); '
                    'assert((picked==1) == ' + expected + '); '
                    'assert(picked+opened==1); '
                    'vim.api.nvim_exec_autocmds("UIEnter", {modeline=false}); vim.wait(20); '
                    'assert(picked+opened==1)',
                    environment={"NVIM_APPNAME": appname},
                )

    @unittest.skipUnless((LAZY / "lazy.nvim").is_dir(), "installed plugins are required")
    def test_full_startup_and_early_completion_capabilities(self):
        for appname in ("nvim", "nvim-remote"):
            with self.subTest(appname=appname):
                config = self.root / "config" / appname
                config.parent.mkdir(exist_ok=True)
                config.symlink_to(CONFIG)
                data = self.root / "data" / appname
                data.mkdir(parents=True)
                # lazy.nvim only counts real directories as installed on a non-Nix host.
                for plugin in LAZY.iterdir():
                    if plugin.is_dir():
                        dest = data / "lazy" / plugin.name
                        dest.mkdir(parents=True)
                        for entry in plugin.iterdir():
                            (dest / entry.name).symlink_to(entry)
                # Give LuaLS a real workspace boundary, never /tmp or the caller's repo.
                project = self.root / appname
                project.mkdir()
                (project / ".luarc.json").write_text("{}")
                source = project / "example.lua"
                source.write_text("local value = 1\nprint(value)\n")
                self.run_lua(
                    'vim.go.loadplugins=true; local errors = {}; vim.notify = function(msg, level) '
                    'if level == vim.log.levels.ERROR then errors[#errors+1]=tostring(msg) end end; '
                    'vim.opt.rtp:prepend(' + json.dumps(str(LAZY / "lazy.nvim")) + '); '
                    'local lazy = require("lazy"); local setup = lazy.setup; lazy.setup = function(opts) '
                    'opts.install.missing=false; opts.readme={enabled=false}; return setup(opts) end; '
                    'local executable = vim.fn.executable; vim.fn.executable = function(name) '
                    'if name == "cc" or name == "tree-sitter" then return 0 end return executable(name) end; '
                    'local environment = require("config.environment"); if environment.remote then '
                    'vim.env.DOTFILES_NVIM_PLUGINS=nil; vim.env.DOTFILES_NVIM_PARSERS=nil; '
                    'environment.tool = function(name) return "/editor/bin/" .. name end end; '
                    'dofile(' + json.dumps(str(CONFIG / "init.lua")) + '); vim.wait(500); '
                    'if vim.fn.executable("lua-language-server") == 1 then '
                    'vim.lsp.config("lua_ls", {detached=false}); '
                    'vim.cmd.edit(' + json.dumps(str(source)) + '); '
                    'assert(vim.wait(10000, function() '
                    'for _, c in ipairs(vim.lsp.get_clients({bufnr=0})) do '
                    'if c.name == "lua_ls" and c.initialized then return true end end return false end), '
                    '"lua_ls did not initialize"); '
                    'local client = vim.lsp.get_clients({bufnr=0, name="lua_ls"})[1]; '
                    'assert(client.root_dir == vim.fs.dirname(vim.api.nvim_buf_get_name(0))); '
                    'assert(client.config.detached == false); vim.wait(300); end; '
                    'assert(#errors == 0, table.concat(errors, "\\n")); '
                    'assert(vim.lsp.config["*"].capabilities.textDocument.completion.completionItem.snippetSupport); '
                    'assert(vim.fn.exists(":RemoteDevConnect") == 0); '
                    'assert(vim.fn.exists(":RemoteSSHFSConnect") == 0); '
                    'assert(vim.fn.maparg("<Space>mc", "n") == ":connect ssh://"); '
                    'assert(vim.fn.maparg("<C-h>", "t") == "<Cmd>wincmd h<CR>"); '
                    'assert(vim.fn.maparg("<Space>ff", "n") ~= ""); '
                    'local plugins=require("lazy.core.config").plugins; '
                    'assert(plugins["flash.nvim"].opts and vim.fn.maparg("S", "x") ~= ""); '
                    'assert(plugins["noice.nvim"].opts.cmdline.view == "cmdline_popup"); '
                    'assert(plugins["mini.splitjoin"].opts.mappings.toggle == ""); '
                    'assert(vim.g.nvim_surround_no_visual_mappings and vim.fn.maparg("gS", "x") ~= ""); '
                    'for _, name in ipairs({"aerial.nvim","claudecode.nvim","nvim-ufo","toggleterm.nvim","tiny-inline-diagnostic.nvim","promise-async","neotest","nvim-dap","overseer.nvim"}) do '
                    'assert(plugins[name]==nil, name); end; '
                    'assert(vim.diagnostic.config().virtual_text and not vim.diagnostic.config().virtual_lines); '
                    'for _, key in ipairs({"aa","ac","ad","af","ar","at","aC","am"}) do '
                    'assert(vim.fn.maparg("<Space>" .. key,"n")==""); end; '
                    'assert(vim.fn.exists(":AITask") == 0); '
                    'assert(vim.fn.maparg("<Space>tt","n")~=""); '
                    'local toggled=false; Snacks.terminal.toggle=function(cmd, opts) '
                    'assert(vim.deep_equal(cmd, {"tmux"}) and opts.win.position=="bottom" and opts.win.height==0.2); '
                    'toggled=true end; vim.api.nvim_feedkeys(" tt", "mx", false); assert(toggled); '
                    'for _, buf in ipairs(vim.api.nvim_list_bufs()) do '
                    'assert(vim.bo[buf].buftype~="terminal", "embedded terminal was created"); end; '
                    'if environment.remote then '
                    'local lock = vim.fn.stdpath("state") .. "/lazy-lock.json"; '
                    'assert(vim.deep_equal(vim.fn.readfile(lock), '
                    'vim.fn.readfile(vim.fn.stdpath("config") .. "/lazy-lock.json"))); '
                    'local start = vim.lsp.rpc.start; local captured; '
                    'vim.lsp.rpc.start=function(argv) captured=argv; return {} end; '
                    'for _, name in ipairs({"cssls", "eslint", "html", "jsonls", "tailwindcss", "ts_ls", "yamlls"}) do '
                    'vim.lsp.config[name].cmd({}, {root_dir=' + json.dumps(str(self.root)) + '}); '
                    'assert(captured[1] == "mise" and captured[5] == "node@path:/editor", name); end; '
                    'vim.lsp.rpc.start=start; '
                    'assert(vim.lsp.config.ts_ls.init_options.tsserver.path == nil); '
                    'assert(vim.lsp.config.ts_ls.init_options.tsserver.fallbackPath == "/editor/lib/tsserver.js"); end',
                    environment={"NVIM_APPNAME": appname},
                )

    def test_statusline_project_diagnostics_and_empty_metadata(self):
        for name in ("project", "project-other"):
            (self.root / name / ".git").mkdir(parents=True)
        self.run_lua(
            'local root=' + json.dumps(str(self.root)) + r''';
local buffers={}
for i, name in ipairs({"project/a.txt", "project/b.txt", "project-other/c.txt"}) do
  local b=vim.fn.bufadd(root .. "/" .. name); vim.fn.bufload(b); buffers[i]=b
end
local ns=vim.api.nvim_create_namespace("test")
vim.diagnostic.set(ns,buffers[1],{{lnum=0,col=0,message="a",severity=vim.diagnostic.severity.ERROR}})
vim.diagnostic.set(ns,buffers[2],{{lnum=0,col=0,message="b",severity=vim.diagnostic.severity.ERROR}})
vim.diagnostic.set(ns,buffers[3],{{lnum=0,col=0,message="c",severity=vim.diagnostic.severity.WARN}})
vim.api.nvim_set_current_buf(buffers[1])
local editor=require("statusline.editor")
assert(editor.diagnostics():find("2",1,true),editor.diagnostics())
assert(not editor.diagnostics():find("1",1,true),editor.diagnostics())
assert(editor.language("") == "text")
assert(editor.encoding("") == vim.o.encoding:upper())
vim.api.nvim_buf_set_lines(buffers[1],0,-1,false,{"あa"})
vim.api.nvim_win_set_cursor(0,{1,3})
assert(editor.position() == "Ln1, Col4")
vim.api.nvim_set_current_buf(buffers[3])
assert(editor.diagnostics():find("1",1,true),editor.diagnostics())
assert(not editor.diagnostics():find("2",1,true),editor.diagnostics())
''')

    @unittest.skipUnless(shutil.which("mise"), "mise is required")
    def test_runtime_versions_follow_projects_and_invalidate(self):
        for index, version in enumerate(("v20.1.0", "v22.2.0", "v24.3.0")):
            binary = self.root / f"runtime{index}/bin/node"
            binary.parent.mkdir(parents=True)
            binary.write_text("#!/bin/sh\nprintf '%s\\n' '" + version + "'\n")
            binary.chmod(0o755)
        for index in range(2):
            project = self.root / f"project{index}"
            project.mkdir()
            (project / "mise.toml").write_text(
                '[tools]\nnode = "path:' + str(self.root / f"runtime{index}") + '"\n'
            )
        self.run_lua(
            'local root=' + json.dumps(str(self.root)) + r''';
local original_path=vim.env.PATH
vim.env.__MISE_ORIG_PATH=original_path
vim.env.PATH=root .. "/runtime0/bin:" .. original_path
local a=vim.fn.bufadd(root .. "/project0/a.js")
local b=vim.fn.bufadd(root .. "/project1/b.js")
local runtime=require("statusline.runtime")
runtime.setup()
runtime.version("javascript",a);runtime.version("javascript",b)
assert(vim.wait(10000,function()
  return runtime.version("javascript",a)=="v20.1.0" and runtime.version("javascript",b)=="v22.2.0"
end), "project runtime selection failed")
vim.fn.writefile({'[tools]', 'node = "path:' .. root .. '/runtime2"'},root .. "/project1/mise.toml")
vim.api.nvim_exec_autocmds("BufWritePost",{pattern=root .. "/project1/mise.toml"})
assert(vim.wait(10000,function() return runtime.version("javascript",b)=="v24.3.0" end), "stale runtime cache")
assert(vim.wait(10000,function() return runtime.version("javascript",a)=="v20.1.0" end))
''', environment={"MISE_TRUSTED_CONFIG_PATHS": str(self.root), "MISE_OFFLINE": "1"})

    def test_runtime_deduplicates_queries_and_discards_old_results(self):
        self.run_lua(r'''
local pending={}
vim.system=function(argv,opts,callback)
  assert(opts.env.MISE_EXEC_AUTO_INSTALL == "0")
  assert(opts.env.MISE_NOT_FOUND_AUTO_INSTALL == "0")
  pending[#pending+1]=callback
end
local runtime=require("statusline.runtime")
runtime.version("python");runtime.version("python")
assert(#pending==1)
runtime.clear()
runtime.version("python")
assert(#pending==2)
pending[2]({code=0,stdout="Python 3.14.0"});vim.wait(10)
pending[1]({code=0,stdout="Python 3.9.0"});vim.wait(10)
assert(runtime.version("python")=="3.14.0")
''')

    def test_auto_save_writes_files_and_reports_failure(self):
        self.run_lua(
            EDITOR_INIT + 'local root=' + json.dumps(str(self.root)) + r''';
assert(vim.o.autowriteall)
vim.cmd.edit(root .. "/saved.txt")
vim.api.nvim_buf_set_lines(0,0,-1,false,{"saved"})
vim.api.nvim_exec_autocmds("FocusLost",{modeline=false})
assert(vim.fn.readfile(root .. "/saved.txt")[1]=="saved")
assert(not vim.bo.modified)
vim.cmd.edit(root .. "/missing/directory/file.txt")
vim.api.nvim_buf_set_lines(0,0,-1,false,{"keep me"})
local failure
vim.notify=function(message,level) if level==vim.log.levels.ERROR then failure=message end end
vim.api.nvim_exec_autocmds("FocusLost",{modeline=false})
assert(failure and failure:find("自動保存に失敗",1,true))
assert(vim.bo.modified)
''')

    @unittest.skipUnless((LAZY / "lualine.nvim").is_dir(), "installed lualine is required")
    def test_statusline_renders_metadata_in_each_window(self):
        self.run_lua(
            'vim.opt.rtp:append(' + json.dumps(str(LAZY / "lualine.nvim")) + '); '
            'vim.opt.rtp:append(' + json.dumps(str(LAZY / "mini.icons")) + '); '
            'local config=' + json.dumps(str(CONFIG)) + r''';
require("mini.icons").setup();require("mini.icons").mock_nvim_web_devicons()
vim.o.columns=240
local a=vim.api.nvim_get_current_buf()
vim.api.nvim_buf_set_name(a,vim.env.HOME .. "/a.lua")
vim.bo[a].filetype="lua";vim.bo[a].expandtab=true;vim.bo[a].shiftwidth=2
local win_a=vim.api.nvim_get_current_win()
vim.cmd.vsplit()
local win_b=vim.api.nvim_get_current_win()
local b=vim.api.nvim_create_buf(true,false)
vim.api.nvim_win_set_buf(win_b,b)
vim.api.nvim_buf_set_name(b,vim.env.HOME .. "/b.py")
vim.bo[b].filetype="python"
package.loaded["statusline.runtime"]={setup=function() end,os_info=function() return "TEST_OS" end,
version=function(_,buf) return buf==a and "VERSION_A" or "VERSION_B" end}
dofile(config .. "/lua/plugins/lualine.lua")[1].config()
local function render(win)
  return vim.api.nvim_win_call(win,function()
    return vim.api.nvim_eval_statusline(require("lualine").statusline(),{winid=win,maxwidth=240}).str
  end)
end
local left=render(win_a);local right=render(win_b)
assert(left:find("VERSION_A",1,true) and not left:find("VERSION_B",1,true),left)
assert(right:find("VERSION_B",1,true) and not right:find("VERSION_A",1,true),right)
for _, text in ipairs({"TEST_OS","Space 2","UTF-8","LF","Ln1, Col1"}) do
  assert(left:find(text,1,true),text .. ": " .. left)
end
assert(left:match("%d%d:%d%d"),left)
''')

    def test_runtime_display_uses_project_and_activated_python_venvs(self):
        for name, version in (("project-a", "3.12.1"), ("project-b", "3.13.2"), ("activated", "3.14.3")):
            root = self.root / name
            binary = root / ".venv/bin/python"
            binary.parent.mkdir(parents=True)
            binary.write_text("#!/bin/sh\nprintf '%s\\n' 'Python " + version + "'\n")
            binary.chmod(0o755)
            (root / "pyproject.toml").write_text("")
        self.run_lua(r'''
local root=vim.env.HOME
local a=vim.fn.bufadd(root .. "/project-a/main.py")
local b=vim.fn.bufadd(root .. "/project-b/main.py")
local runtime=require("statusline.runtime")
assert(vim.wait(5000,function()
  return runtime.version("python",a)=="3.12.1" and runtime.version("python",b)=="3.13.2"
end))
vim.env.VIRTUAL_ENV=root .. "/activated/.venv"
assert(vim.wait(5000,function()
  return runtime.version("python",a)=="3.14.3" and runtime.version("python",b)=="3.14.3"
end), "activated venv was ignored or cached version leaked")
''')

    def test_native_folds_use_treesitter_or_indent_without_a_parser(self):
        self.run_lua(
            EDITOR_INIT + r'''
vim.api.nvim_buf_set_lines(0,0,-1,false,{"local function sample()", "  return true", "end"})
vim.bo.filetype="lua"
assert(vim.wo.foldmethod=="expr", "Lua parser folding unavailable")
assert(vim.wo.foldexpr=="v:lua.vim.treesitter.foldexpr()")
vim.bo.filetype="test_language_without_parser"
assert(vim.wo.foldmethod=="indent", "missing parser must fall back to indent")
assert(vim.fn.maparg("zR","n")=="" and vim.fn.maparg("zM","n")=="")
''')

    def test_auto_format_skips_large_and_special_buffers(self):
        (self.root / "small.lua").write_text("local x=1\n")
        (self.root / "large.lua").write_bytes(b" " * (1024 * 1024 + 1))
        self.run_lua(
            'local format=dofile(' + json.dumps(str(CONFIG / "lua/plugins/conform.lua")) + r''')[1].opts.format_on_save
local small=vim.fn.bufadd(vim.env.HOME .. "/small.lua")
local large=vim.fn.bufadd(vim.env.HOME .. "/large.lua")
vim.fn.bufload(small);vim.fn.bufload(large)
assert(format(small).timeout_ms==1000)
assert(format(large)==nil, "large files must not be formatted automatically")
local unnamed=vim.api.nvim_create_buf(true,false)
assert(format(unnamed)==nil)
local special=vim.api.nvim_create_buf(false,true)
vim.api.nvim_buf_set_name(special,"special.lua")
vim.bo[special].filetype="lua"
assert(format(special)==nil)
''')

    @unittest.skipUnless((LAZY / "leetcode.nvim").is_dir(), "installed leetcode.nvim is required")
    def test_arai60_records_steps_streak_and_commits(self):
        vault, repo = self.root / "vault", self.root / "arai60"
        (vault / "_config/templates").mkdir(parents=True)
        (vault / "_config/templates/Arai60.md").write_text(
            '---\ndate: "{{date}}"\nurl: {{url}}\ncategory: {{category}}\ndifficulty: {{difficulty}}\n'
            "status: {{status}}\nstreak: 0\nsolve:\nrefine:\nrepeat:\ncode: {{code}}\n---\n# % solve\n"
        )
        (vault / "list.md").write_text("## HashMap\n\n- [Two Sum](https://leetcode.com/problems/two-sum/)\n")
        subprocess.run(["git", "init", "-q", str(repo)], env=self.env, check=True)
        self.run_lua(
            "local vault, repo = " + json.dumps(str(vault)) + ", " + json.dumps(str(repo)) + "\n"
            + "for _, name in ipairs({ 'leetcode.nvim', 'plenary.nvim', 'nui.nvim' }) do vim.opt.rtp:append("
            + json.dumps(str(LAZY)) + " .. '/' .. name) end\n"
            + r'''
vim.fn.mkdir(vim.fn.stdpath("data"), "p")
vim.fn.mkdir(vim.fn.stdpath("cache"), "p")
local config = require("leetcode.config")
config.apply({})
config.setup()
local interpreter = require("leetcode.api.interpreter")
local result
interpreter.run = function(_, _, _, callback) callback(result) end
local arai60 = require("lib.arai60")
arai60.setup({ repo = repo, repo_url = "https://example.com/arai60", vault = vault, list = "list.md", open_memo = "none" })
local Question = require("leetcode-ui.question")
local q = { q = { frontend_id = 1, title_slug = "two-sum", difficulty = "Easy" }, lang = "cpp", bufnr = -1,
  snippet = function() return "snippet" end }
local dir, memo = repo .. "/1.two-sum/", vault .. "/projects/arai60/1.two-sum.md"
local function open()
  local path, existed = Question.path(q)
  assert(path == dir .. "work.cpp" and existed == false)
end
local function field(key)
  for _, line in ipairs(vim.fn.readfile(memo)) do
    local value = line:match("^" .. key .. ":%s*(.-)$")
    if value then return value end
  end
end
local function commits()
  return vim.system({ "git", "-C", repo, "log", "--format=%s" }, { text = true }):wait().stdout
end
local function submit(code, success, id)
  local before = commits()
  vim.fn.writefile({ code }, dir .. "work.cpp")
  result = { _ = { success = success, submission = true }, submission_id = id }
  interpreter.run(true, q, "", function() end)
  vim.wait(20)
  assert(not success or vim.wait(5000, function() return commits() ~= before end), "AC must be committed")
end

assert(arai60.prepare({ q = { title_slug = "other" }, lang = "cpp" }) == nil)
open()
assert(field("status") == "solve" and field("category") == "HashMap" and field("difficulty") == "Easy")
assert(field("code") == "https://example.com/arai60/tree/main/1.two-sum")
vim.fn.writefile({ "half" }, dir .. "work.cpp")
open()
assert(vim.fn.readfile(dir .. "work.cpp")[1] == "half", "unfinished code must be resumed")
submit("ac1", true, "11")
assert(vim.fn.readfile(dir .. "solve.cpp")[1] == "ac1")
assert(field("solve") == "https://leetcode.com/submissions/detail/11/")
assert(commits():find("1.two-sum: solveをAC", 1, true))
open()
assert(field("status") == "refine" and vim.fn.readfile(dir .. "work.cpp")[1] == "snippet")
submit("ac2", true, "12")
open()
assert(field("status") == "repeat")
submit("wa", false, "13")
submit("ac3", true, "14")
assert(field("streak") == "0", "a session with a failed first submit must not count")
for streak = 1, 3 do
  open()
  submit("ac" .. streak, true, tostring(20 + streak))
  assert(field("streak") == tostring(streak))
end
assert(field("status") == "done" and field("repeat") == "https://leetcode.com/submissions/detail/23/")
open()
assert(field("status") == "repeat" and field("streak") == "0")
''',
            environment={"GIT_AUTHOR_NAME": "t", "GIT_AUTHOR_EMAIL": "t@example.com",
                         "GIT_COMMITTER_NAME": "t", "GIT_COMMITTER_EMAIL": "t@example.com"},
        )


if __name__ == "__main__":
    unittest.main()
