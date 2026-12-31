import json
import subprocess
import unittest

from support import ConfigurationTests, LAZY


class ReviewTests(ConfigurationTests):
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
