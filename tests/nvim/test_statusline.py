import json
import shutil
import unittest

from support import CONFIG, ConfigurationTests, LAZY


class StatuslineTests(ConfigurationTests):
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
