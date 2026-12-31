import json
import unittest

from support import CONFIG, ConfigurationTests, LAZY


class StartupTests(ConfigurationTests):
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
