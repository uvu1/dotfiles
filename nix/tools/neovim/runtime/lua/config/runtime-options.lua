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
