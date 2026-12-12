-- leetcode.nvim で解く Arai60 の問題を、step ごとのコードと Vault のメモに記録する。
-- 段階と streak はメモの frontmatter だけに持たせる。work.<ft> が今の段階の保存済み
-- ファイルと同じなら、その段階は AC 済みとみなし、開き直したときに次の段階へ進める。
-- leetcode.nvim には保存先と提出結果の公開フックが無いため、Question.path と
-- interpreter.run を包む（プラグイン更新で壊れたら setup が警告する）。
local M = {}

local home = vim.env.HOME
M.config = {
  repo = home .. "/repo/github.com/uvu1/arai60",
  repo_url = "https://github.com/uvu1/arai60",
  vault = home .. "/repo/github.com/uvu1/obsidian.md",
  memo_dir = "projects/arai60",
  template = "_config/templates/Arai60.md",
  list = "literature/_sources/コーディング面接対策のために解きたいLeetCode 60問.md",
  -- "auto": 問題を開いたらメモも開く / "command": :Arai60Memo のみ / "none": 開かない
  open_memo = "auto",
}

local steps = { "solve", "refine", "repeat" }
local next_step = { solve = "refine", refine = "repeat", ["repeat"] = "repeat", done = "repeat" }
local categories
-- 問題名 → この段階でまだ Submit していないか。再起動を跨いだ再開は新しい回として数える。
local fresh = {}

---done の問題は repeat のコードを書き直す。
local function current(status)
  return status == "done" and "repeat" or status
end

local function vault(path)
  return M.config.vault .. "/" .. path
end

local function memo_path(name)
  return vault(M.config.memo_dir .. "/" .. name .. ".md")
end

local function read(path)
  local ok, lines = pcall(vim.fn.readfile, path)
  return ok and lines or nil
end

---Arai60 リストの slug → 見出し（カテゴリ）。Vault が無ければ nil。
local function arai60()
  if not categories then
    local lines = read(vault(M.config.list))
    if not lines then
      return nil
    end
    local category
    categories = {}
    for _, line in ipairs(lines) do
      category = line:match("^## (.+)$") or category
      local slug = line:match("^%- %[.-%]%(https://leetcode%.com/problems/([%w%-]+)/%)")
      if slug then
        categories[slug] = category
      end
    end
  end
  return categories
end

---@param q lc.ui.Question
local function problem(q)
  local list = arai60()
  if not (list and list[q.q.title_slug] and vim.fn.isdirectory(M.config.repo) == 1) then
    return nil
  end
  local name = ("%s.%s"):format(q.q.frontend_id, q.q.title_slug)
  local dir = M.config.repo .. "/" .. name
  local ft = require("leetcode.utils").get_lang(q.lang).ft
  return {
    name = name,
    dir = dir,
    category = list[q.q.title_slug],
    memo = memo_path(name),
    file = function(step)
      return ("%s/%s.%s"):format(dir, step, ft)
    end,
  }
end

---メモの内容。nvim で開いていればバッファ、そうでなければファイルを読む。
local function memo_lines(path)
  local buf = vim.fn.bufnr(path)
  if buf ~= -1 and vim.api.nvim_buf_is_loaded(buf) then
    vim.cmd.checktime(buf)
    return vim.api.nvim_buf_get_lines(buf, 0, -1, false), buf
  end
  return read(path)
end

local function fields(path)
  local lines = memo_lines(path) or {}
  local res = {}
  for i = 2, #lines do
    if lines[i] == "---" then
      break
    end
    local key, value = lines[i]:match("^([%w_]+):%s*(.-)%s*$")
    if key then
      res[key] = value
    end
  end
  return res
end

local function update(path, values)
  local lines, buf = memo_lines(path)
  if not lines then
    return
  end
  for i = 2, #lines do
    if lines[i] == "---" then
      break
    end
    local key = lines[i]:match("^([%w_]+):")
    if key and values[key] ~= nil then
      local value = tostring(values[key])
      lines[i] = value == "" and key .. ":" or ("%s: %s"):format(key, value)
    end
  end
  if buf then
    vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
    vim.api.nvim_buf_call(buf, function()
      vim.cmd("silent write")
    end)
  else
    vim.fn.writefile(lines, path)
  end
end

---保存済みの段階から始める段階を決める（既存コードの取り込みにも使う）。
local function initial_status(p)
  for _, step in ipairs(steps) do
    if vim.fn.filereadable(p.file(step)) == 0 then
      return step
    end
  end
  return "repeat"
end

---メモの status。空や未知の値なら保存済みのコードから決め直す。
local function status_of(p)
  local status = fields(p.memo).status
  return next_step[status] and status or initial_status(p)
end

local function create_memo(p, q)
  local template = read(vault(M.config.template))
  if not template then
    return vim.notify("Arai60: テンプレートが見つかりません: " .. M.config.template, vim.log.levels.WARN)
  end
  local values = {
    date = os.date("%Y-%m-%d"),
    url = ("https://leetcode.com/problems/%s/"):format(q.q.title_slug),
    category = p.category,
    difficulty = q.q.difficulty,
    status = initial_status(p),
    code = ("%s/tree/main/%s"):format(M.config.repo_url, p.name),
  }
  local text = table.concat(template, "\n"):gsub("{{(%w+)}}", function(key)
    return values[key] or ""
  end)
  vim.fn.mkdir(vim.fs.dirname(p.memo), "p")
  vim.fn.writefile(vim.split(text, "\n"), p.memo)
end

local function same(a, b)
  local x, y = read(a), read(b)
  return x ~= nil and y ~= nil and vim.deep_equal(x, y)
end

---Question.path の置換。Arai60 以外は nil を返して元の処理に任せる。
---@param q lc.ui.Question
function M.prepare(q)
  local p = problem(q)
  if not p then
    return nil
  end
  vim.fn.mkdir(p.dir, "p")
  if vim.fn.filereadable(p.memo) == 0 then
    create_memo(p, q)
  end

  local work = p.file("work")
  local status = status_of(p)
  local finished = same(work, p.file(current(status)))
  if finished then
    update(p.memo, { status = next_step[status], streak = status == "done" and 0 or nil })
  end
  if finished or vim.fn.filereadable(work) == 0 then
    vim.fn.writefile(vim.split(q:snippet(), "\n"), work)
    fresh[p.name] = true
  end
  return work
end

local function git(p, step)
  local repo = M.config.repo
  vim.system({ "git", "-C", repo, "add", "--", p.name }, { text = true }, function(added)
    if added.code ~= 0 then
      return vim.schedule_wrap(vim.notify)(
        "Arai60: git add に失敗しました\n" .. added.stderr,
        vim.log.levels.WARN
      )
    end
    local message = ("%s: %sをAC"):format(p.name, step)
    vim.system({ "git", "-C", repo, "commit", "-q", "-m", message, "--", p.name }, { text = true }, function(res)
      if res.code ~= 0 and not res.stdout:find("nothing to commit", 1, true) then
        vim.schedule_wrap(vim.notify)("Arai60: コミットに失敗しました\n" .. res.stderr, vim.log.levels.WARN)
      end
    end)
  end)
end

---Submit の結果。AC ならコードを今の段階として保存し、提出 URL を記録してコミットする。
---@param q lc.ui.Question
function M.submitted(q, item)
  local p = problem(q)
  if not p then
    return
  end
  local first = fresh[p.name] ~= false
  fresh[p.name] = false
  local status = status_of(p)
  local step = current(status)
  local values = {}

  if item._.success then
    -- 保存時の整形を済ませてから写すので、次に開いたとき work と一致する。
    if vim.api.nvim_buf_is_valid(q.bufnr) then
      pcall(vim.api.nvim_buf_call, q.bufnr, function()
        vim.cmd("silent update")
      end)
    end
    vim.uv.fs_copyfile(p.file("work"), p.file(step))
    values[step] = ("https://leetcode.com/submissions/detail/%s/"):format(item.submission_id)
  end
  if step == "repeat" and first then
    local streak = item._.success and (tonumber(fields(p.memo).streak) or 0) + 1 or 0
    values.streak = streak
    values.status = streak >= 3 and "done" or nil
  end

  update(p.memo, values)
  if item._.success then
    git(p, step)
  end
end

local function open_memo(path, win)
  local buf = vim.fn.bufadd(path)
  local memo = vim.api.nvim_open_win(buf, false, { split = "below", win = win })
  vim.wo[memo].winfixbuf = false
end

---leetcode.nvim の question_enter フック。
---@param q lc.ui.Question
function M.enter(q)
  local p = problem(q)
  if p and M.config.open_memo == "auto" then
    open_memo(p.memo, q.winid)
  end
end

---leetcode.nvim の enter フック。内部モジュールは leetcode.nvim の起動後でないと読めない。
function M.setup(opts)
  M.config = vim.tbl_extend("force", M.config, opts or {})
  if M.installed then
    return
  end
  M.installed = true

  local Question = require("leetcode-ui.question")
  local interpreter = require("leetcode.api.interpreter")
  if
    not (
      type(Question.path) == "function"
      and type(Question.snippet) == "function"
      and type(interpreter.run) == "function"
    )
  then
    return vim.notify("Arai60: leetcode.nvim の内部 API が変わったため無効です", vim.log.levels.WARN)
  end

  local path = Question.path
  function Question:path()
    local work = M.prepare(self)
    if not work then
      return path(self)
    end
    self.file = require("plenary.path"):new(work)
    -- 段階の切替は prepare が行うので、AC 済みの問題でも leetcode.nvim に初期化させない。
    return work, false
  end

  local run = interpreter.run
  interpreter.run = function(submit, q, body, callback)
    return run(submit, q, body, function(item, ...)
      callback(item, ...)
      if submit and item and item._.submission then
        vim.schedule(function()
          M.submitted(q, item)
        end)
      end
    end)
  end

  vim.api.nvim_create_user_command("Arai60Memo", function()
    local dir = vim.fs.dirname(vim.api.nvim_buf_get_name(0))
    if vim.fs.dirname(dir) ~= M.config.repo then
      return vim.notify("Arai60: 問題のコードを開いた状態で実行してください", vim.log.levels.WARN)
    end
    open_memo(memo_path(vim.fs.basename(dir)), 0)
  end, { desc = "Open the Arai60 memo for the current problem" })
end

return M
