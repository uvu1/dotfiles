local M = {}

local mise = require("lib.mise")

local VENV_DIRS = { ".venv", "venv" }

--- python を起動する argv。有効化済み venv → プロジェクト直下の venv →
--- mise 経由の順に解決する。
--- @param dir string|nil プロジェクトルート
--- @return string[]
function M.argv(dir)
  local venvs = {}

  -- 有効化済みの venv が最優先。direnv や `source .venv/bin/activate` の下で
  -- nvim を起動した場合はそれが唯一の正解。
  if vim.env.VIRTUAL_ENV then
    table.insert(venvs, vim.env.VIRTUAL_ENV)
  end

  if dir then
    for _, name in ipairs(VENV_DIRS) do
      table.insert(venvs, vim.fs.joinpath(dir, name))
    end
  end

  for _, venv in ipairs(venvs) do
    local exe = vim.fs.joinpath(venv, "bin", "python")
    if vim.fn.executable(exe) == 1 then
      return { exe }
    end
  end

  return mise.argv({ "python" }, mise.dir(dir))
end

return M
