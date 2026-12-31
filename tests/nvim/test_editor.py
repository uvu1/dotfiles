import json

from support import CONFIG, ConfigurationTests, EDITOR_INIT


class EditorTests(ConfigurationTests):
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
