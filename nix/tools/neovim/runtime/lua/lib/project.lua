-- プロジェクトルート方向の設定ファイル探索。conform / nvim-lint の双方が
-- 「この buffer はどのツールの設定下にいるか」を同じ基準で判断するために使う。
local M = {}

-- 最寄りの設定だけを見る。親プロジェクトの宣言は引き継がない。
local function find_config(bufnr, names)
  local path = vim.api.nvim_buf_get_name(bufnr)
  if path == "" then
    return nil
  end

  return vim.fs.find(names, {
    path = vim.fs.dirname(path),
    upward = true,
    type = "file",
    stop = vim.uv.os_homedir(),
  })[1]
end

function M.root_has(bufnr, names)
  return find_config(bufnr, names) ~= nil
end

--- True if a file named `names` at or above the buffer's directory contains
--- `pattern` (plain substring). Used for `package.json` style declarations.
--- @param bufnr integer
--- @param names string[]
--- @param pattern string
--- @return boolean
function M.root_file_contains(bufnr, names, pattern)
  local file = find_config(bufnr, names)
  if not file then
    return false
  end

  local ok, lines = pcall(vim.fn.readfile, file)
  return ok and vim.iter(lines):any(function(line)
    return line:find(pattern, 1, true) ~= nil
  end)
end

--- True if the buffer belongs to a project configured for biome.
--- nvim-lspconfig の `lsp/biome.lua` と同じ判定（設定ファイル、または
--- package.json の biomejs 宣言）に揃えている。LSP・formatter・linter で
--- biome の適用範囲が食い違わないようにするのが目的。
--- @param bufnr integer
--- @return boolean
function M.uses_biome(bufnr)
  return M.root_has(bufnr, { "biome.json", "biome.jsonc" })
    or M.root_file_contains(bufnr, { "package.json", "package.json5" }, "biomejs")
end

--- True if `dir` の Gemfile.lock が `gem` を含む。bundle exec 経由で起動すべきか
--- の判定に使う。gem 系ツールはインストール時の ruby に紐づくため、プロジェクト
--- の bundle にあるならそちらを使う方が確実。
--- bufnr ではなく dir を取るのは、LSP の cmd と nvim-lint の wrap_linter が
--- どちらも root ディレクトリしか持たないため。
--- @param dir string
--- @param gem string
--- @return boolean
function M.bundles(dir, gem)
  local ok, lines = pcall(vim.fn.readfile, vim.fs.joinpath(dir, "Gemfile.lock"))
  if not ok then
    return false
  end

  local pattern = "^%s+" .. vim.pesc(gem) .. "%s"
  return vim.iter(lines):any(function(line)
    return line:match(pattern) ~= nil
  end)
end

--- True if the buffer belongs to a project configured for prettier.
--- @param bufnr integer
--- @return boolean
function M.uses_prettier(bufnr)
  return M.root_has(bufnr, {
    "prettier.config.js",
    "prettier.config.mjs",
    "prettier.config.cjs",
    ".prettierrc",
    ".prettierrc.json",
    ".prettierrc.js",
    ".prettierrc.cjs",
    ".prettierrc.mjs",
    ".prettierrc.yaml",
    ".prettierrc.yml",
    ".prettierrc.toml",
  })
end

return M
