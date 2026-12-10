-- for WSL
if require("config.environment").remote then
  -- OSC52 writes reach the local TUI. Paste with the terminal's normal paste
  -- shortcut; querying OSC52 is unsupported by some terminals and can block.
  local clipboard = { {}, "v" }
  local function copy(register)
    local write = require("vim.ui.clipboard.osc52").copy(register)
    return function(lines, regtype)
      clipboard = { lines, regtype }
      write(lines)
    end
  end
  local function paste()
    return clipboard
  end
  vim.g.clipboard = {
    name = "Remote OSC52",
    copy = {
      ["+"] = copy("+"),
      ["*"] = copy("*"),
    },
    paste = {
      ["+"] = paste,
      ["*"] = paste,
    },
  }
elseif vim.fn.has("wsl") == 1 then
  if vim.fn.executable("wl-copy") == 0 then
    print("wl-copy is not installed, clipboard integration will not work")
  else
    vim.g.clipboard = {
      name = "wl-clipboard(wsl)",
      copy = {
        ["+"] = "wl-copy --foreground --type text/plain",
        ["*"] = "wl-copy --foreground --primary --type text/plain",
      },
      paste = {
        ["+"] = function()
          return vim.fn.systemlist('wl-paste --no-newline|sed -e "s/\r$//"', { "" }, 1)
        end,
        ["*"] = function()
          return vim.fn.systemlist('wl-paste --no-newline --primary|sed -e "s/\r$//"', { "" }, 1)
        end,
      },
      cache_enabled = true,
    }
  end
end

-- LSP / formatter の実体は nix profile にあり、デスクトップランチャ等から起動しても
-- そこは PATH に載る。ここで補うのは mise がグローバルに宣言している分（dotflow と
-- vendor CLI）だけで、シェルを経由しない起動でもそれらを解決できるようにする。
-- append にして、既に載っている具体パスの解決を優先させる。
do
  local shims = vim.fs.joinpath(vim.uv.os_homedir(), ".local/share/mise/shims")
  if vim.uv.fs_stat(shims) and not vim.env.PATH:find(shims, 1, true) then
    vim.env.PATH = vim.env.PATH .. ":" .. shims
  end
end
