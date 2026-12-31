import json
import shutil
import subprocess
import unittest

from support import CONFIG, ConfigurationTests, EDITOR_INIT, LAZY


class ToolingTests(ConfigurationTests):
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
