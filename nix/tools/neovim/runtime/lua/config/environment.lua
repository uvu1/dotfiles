local M = {}

-- 標準 :connect ssh:// は NVIM_APPNAME=nvim-remote で起動する。
-- 通常の ssh + nvim にも同じ端末・依存コマンドの扱いを適用する。
M.remote = vim.env.NVIM_APPNAME == "nvim-remote"
  or (vim.env.SSH_CONNECTION or "") ~= ""
  or (vim.env.SSH_TTY or "") ~= ""

local tools = {}

-- SSH先でのみ使うmise定義から、shimではなく固定版の実体を取得する。
-- 起動時のインストール・trust・プロジェクト設定の変更は行わない。
function M.tool(name)
  if not M.remote or vim.fn.executable("mise") == 0 then
    return nil
  end
  if tools[name] == nil then
    local result = vim
      .system({ "mise", "-C", vim.fn.stdpath("config") .. "/tools", "which", name }, {
        text = true,
        env = { MISE_AUTO_INSTALL = "0", MISE_EXEC_AUTO_INSTALL = "0" },
      })
      :wait(5000)
    local path = vim.trim(result.stdout or "")
    tools[name] = result.code == 0 and vim.fn.executable(path) == 1 and path or false
  end
  return tools[name] or nil
end

function M.node_env()
  local node = M.tool("node")
  return node and { PATH = vim.fs.dirname(node) .. ":" .. vim.env.PATH } or nil
end

function M.spec()
  local spec = vim.g.dotfiles_nixvim and vim.deepcopy(require("nixvim-specs")) or { { import = "plugins" } }
  -- direnv / nix develop で許可したシェルの起動時だけ追加する。
  -- プロジェクト内の Lua や任意のパスは直接読み込まない。
  local plugins = vim.env.DOTFILES_NVIM_PROJECT_PLUGINS
  if plugins and vim.env.DOTFILES_NVIM_PLUGINS and not M.remote then
    for path in plugins:gmatch("[^:]+") do
      local dir = vim.uv.fs_realpath(path)
      if dir and dir:match("^/nix/store/[%w]+%-[^/]+$") and vim.fn.isdirectory(dir) == 1 then
        spec[#spec + 1] = { dir = dir, lazy = false }
      end
    end
  end
  local profile = vim.fn.expand("~/.config/dotfiles/mac-profile")
  if
    vim.g.dotfiles_work_mac
    or (vim.fn.filereadable(profile) == 1 and vim.fn.readfile(profile, "", 1)[1] == "macos-work")
  then
    spec[#spec + 1] = { "wakatime/vim-wakatime", enabled = false }
    spec[#spec + 1] = { "vyfor/cord.nvim", enabled = false }
  end
  return spec
end

return M
