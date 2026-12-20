local M = {}
local agents = { "codex", "claude", "pi" }

local function run(argv, cwd)
  local result = vim.system(argv, { cwd = cwd, text = true }):wait()
  if result.code ~= 0 then
    error(vim.trim(result.stderr ~= "" and result.stderr or result.stdout), 0)
  end
  return vim.trim(result.stdout)
end

local function herdr(...)
  local output = run({ "herdr", ... })
  return output ~= "" and vim.json.decode(output).result or nil
end

function M.toggle_review()
  local api = vim.api
  local get_session = require("codediff").get_session
  local current = api.nvim_get_current_tabpage()

  if get_session(current) then
    local editor = vim.t.dotfiles_review_editor
    if not editor or not api.nvim_tabpage_is_valid(editor) then
      editor = vim.fn.win_getid(1, vim.fn.tabpagenr("#"))
      editor = editor ~= 0 and api.nvim_win_get_tabpage(editor) or nil
    end
    if not editor or editor == current or get_session(editor) then
      editor = vim.iter(api.nvim_list_tabpages()):find(function(tab)
        return not get_session(tab)
      end)
    end
    if editor then
      vim.t[editor].dotfiles_review_tab = current
      vim.t.dotfiles_review_editor = editor
      api.nvim_set_current_tabpage(editor)
    end
    return
  end

  local root = run({ "git", "rev-parse", "--show-toplevel" })
  local review = vim.t.dotfiles_review_tab
  local session = review and api.nvim_tabpage_is_valid(review) and get_session(review)
  if session and session.git_root == root then
    vim.t[review].dotfiles_review_editor = current
    api.nvim_set_current_tabpage(review)
    return
  end

  if vim.system({ "git", "rev-parse", "--verify", "HEAD" }, { cwd = root }):wait().code ~= 0 then
    return require("review").open()
  end
  vim.cmd.CodeDiff({ args = { "--repo", root, "HEAD" } })
end

local selected = {}

local function candidates(root)
  local matches = {}
  for _, agent in ipairs(herdr("agent", "list").agents) do
    if
      agent.tab_id == vim.env.HERDR_TAB_ID
      and agent.pane_id ~= vim.env.HERDR_PANE_ID
      and vim.tbl_contains(agents, agent.agent)
    then
      local cwd = type(agent.foreground_cwd) == "string" and agent.foreground_cwd or agent.cwd
      if type(cwd) == "string" then
        local ok, other = pcall(run, { "git", "rev-parse", "--show-toplevel" }, cwd)
        if ok and vim.uv.fs_realpath(other) == root then
          table.insert(matches, agent)
        end
      end
    end
  end
  return matches
end

local function with_target(text)
  if not vim.env.HERDR_TAB_ID then
    return vim.notify("Herdr タブ内で共有してください", vim.log.levels.WARN)
  end
  local ok, path = pcall(run, { "git", "rev-parse", "--show-toplevel" })
  if not ok then
    return vim.notify("共有する Git worktree を開いてください", vim.log.levels.WARN)
  end
  local root = vim.uv.fs_realpath(path)
  local matches = candidates(root)
  local function use(agent)
    selected[root] = agent.pane_id
    if not text then
      vim.notify("AI の送信先: " .. agent.agent .. " (" .. agent.pane_id .. ")")
    elseif agent.agent_status == "blocked" then
      vim.notify("AI ペインで確認待ちです", vim.log.levels.WARN)
    else
      herdr("pane", "send-text", agent.pane_id, "\27[200~" .. text .. "\27[201~")
    end
  end

  if #matches == 0 then
    selected[root] = nil
    return vim.notify("同じ Herdr タブ・worktree に AI が見つかりません", vim.log.levels.WARN)
  elseif #matches == 1 then
    return use(matches[1])
  end
  for _, agent in ipairs(matches) do
    if text and agent.pane_id == selected[root] then
      return use(agent)
    end
  end
  vim.ui.select(matches, {
    prompt = "送信先の AI",
    format_item = function(agent)
      return ("%s (%s)"):format(agent.agent, agent.pane_id)
    end,
  }, function(choice)
    if not choice then
      return
    end
    -- The picker can stay open while a CLI exits or changes panes.
    for _, agent in ipairs(candidates(root)) do
      if agent.pane_id == choice.pane_id and agent.agent == choice.agent then
        return use(agent)
      end
    end
    vim.notify("選択した AI は終了しました。送信先を選び直してください", vim.log.levels.WARN)
  end)
end

function M.pick_target()
  with_target(nil)
end

function M.paste(text)
  assert(not text:find("[%z\1-\8\11-\31\127]"), "制御文字を含むテキストは転送できません")
  with_target(text)
end

function M.share_file()
  local path = vim.api.nvim_buf_get_name(0)
  if vim.bo.filetype == "snacks_picker_list" then
    path = nil
    for _, picker in ipairs(Snacks.picker.get({ tab = true })) do
      if picker:is_focused() then
        local item = picker:current()
        path = item and item.file and Snacks.picker.util.path(item)
        break
      end
    end
  elseif vim.startswith(path, "codediff://") then
    local file = require("review.hooks").get_cursor_position()
    path = file and vim.fs.joinpath(run({ "git", "rev-parse", "--show-toplevel" }), file)
  elseif vim.bo.buftype ~= "" then
    path = nil
  end
  if not path or path == "" or vim.fn.isdirectory(path) == 1 then
    return vim.notify("共有するファイルを選んでください", vim.log.levels.WARN)
  end
  M.paste(path)
end

local function send_approval(root)
  local codediff = require("codediff")
  local tab = vim.api.nvim_get_current_tabpage()
  if not codediff.get_session(tab) then
    tab = vim.t.dotfiles_review_tab or tab
  end
  local explorer = require("review.hooks").get_explorer(tab)
  if not explorer or explorer.data.git_root ~= root then
    return vim.notify("先に Space d v でレビューを開いてください", vim.log.levels.WARN)
  end

  local files = codediff.get_files(tab)
  if #files == 0 then
    return vim.notify("レビュー対象のファイルがありません", vim.log.levels.WARN)
  end
  local reviewed = require("review.reviewed")
  local checked_paths = {}
  for _, file in ipairs(files) do
    if not reviewed.is_reviewed(explorer, file) then
      return vim.notify("未確認のファイルがあります", vim.log.levels.WARN)
    end
    checked_paths[file.path] = true
    if file.old_path then
      checked_paths[file.old_path] = true
    end
  end

  local revision = vim.system({ "git", "rev-parse", "--verify", "HEAD^{commit}" }, { cwd = root }):wait()
  local commit = revision.code == 0 and vim.trim(revision.stdout) or nil
  if
    explorer.data.base_revision ~= commit
    or (explorer.data.target_revision and explorer.data.target_revision ~= "WORKING")
  then
    return vim.notify("Space d v で作業ツリーのレビューを開き直してください", vim.log.levels.WARN)
  end

  -- CodeDiff updates its file list asynchronously. Check for files added since the last refresh.
  local diff = { "git", "diff", "--name-only", "--no-renames", "-z" }
  local commands = {
    commit and vim.list_extend(vim.deepcopy(diff), { commit, "--" }) or diff,
    { "git", "ls-files", "--others", "--exclude-standard", "-z" },
  }
  if not commit then
    commands[#commands + 1] = vim.list_extend(vim.deepcopy(diff), { "--cached", "--" })
  end
  for _, command in ipairs(commands) do
    local result = vim.system(command, { cwd = root }):wait()
    if result.code ~= 0 then
      return vim.notify("レビュー対象の変更を確認できませんでした", vim.log.levels.WARN)
    end
    for path in vim.gsplit(result.stdout, "\0", { plain = true, trimempty = true }) do
      if not checked_paths[path] then
        codediff.refresh(tab)
        return vim.notify("未確認のファイルがあります", vim.log.levels.WARN)
      end
    end
  end
  M.paste("レビューOKです。今回レビューした変更をコミットして大丈夫です。")
end

function M.send_review()
  local root = run({ "git", "rev-parse", "--show-toplevel" })
  local store = require("review.store")
  store.load()
  if store.count() == 0 then
    return send_approval(root)
  end
  local parts = { require("review.export").generate_markdown() }
  for i, comment in ipairs(store.get_all()) do
    if comment.line > 0 then
      local lines
      if comment.side == "old" then
        local result = vim.system({ "git", "show", "HEAD:" .. comment.file }, { cwd = root }):wait()
        lines = result.code == 0 and vim.split(result.stdout, "\n", { plain = true }) or {}
      else
        local path = vim.fs.joinpath(root, comment.file)
        local real = vim.uv.fs_realpath(path)
        local stat = real and vim.uv.fs_stat(real)
        lines = stat
            and stat.type == "file"
            and vim.fs.relpath(root, real)
            and vim.fn.readfile(real, "", comment.line_end or comment.line)
          or {}
      end
      local excerpt = vim.list_slice(lines, comment.line, comment.line_end or comment.line)
      if #excerpt > 0 then
        parts[#parts + 1] = ("#%d\n%s"):format(i, table.concat(excerpt, "\n"))
      end
    end
  end
  M.paste(table.concat(parts, "\n\n"))
end

return M
