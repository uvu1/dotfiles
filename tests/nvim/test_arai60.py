import json
import subprocess
import unittest

from support import ConfigurationTests, LAZY


class Arai60Tests(ConfigurationTests):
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
