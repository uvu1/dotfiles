local managed = vim.env.DOTFILES_NVIM_PLUGINS
local lockfile
local portable_pins
if vim.g.dotfiles_nixvim then
  lockfile = vim.fs.joinpath(vim.fn.stdpath("state"), "lazy-lock.json")
  if not managed then
    -- :connect copies read-only Nix store files. Keep lazy's mutable lock in state.
    local pins = vim.fn.readfile(vim.fs.joinpath(vim.fn.stdpath("config"), "lazy-lock.json"))
    portable_pins = vim.json.decode(table.concat(pins, "\n"))
    if vim.fn.filereadable(lockfile) == 0 or not vim.deep_equal(vim.fn.readfile(lockfile), pins) then
      vim.fn.mkdir(vim.fs.dirname(lockfile), "p")
      local tmp = lockfile .. "." .. vim.fn.getpid()
      assert(vim.fn.writefile(pins, tmp) == 0)
      assert(vim.uv.fs_rename(tmp, lockfile))
    end
  end
end
local root = managed or (vim.fn.stdpath("data") .. "/lazy")
local lazypath = root .. "/lazy.nvim"
if not managed and not vim.uv.fs_stat(lazypath) then
  local lazyrepo = "https://github.com/folke/lazy.nvim.git"
  local out = vim.fn.system({ "git", "clone", "--filter=blob:none", "--branch=stable", lazyrepo, lazypath })
  if vim.v.shell_error == 0 and portable_pins then
    out = vim.fn.system({ "git", "-C", lazypath, "checkout", "--detach", portable_pins["lazy.nvim"].commit })
  end
  if vim.v.shell_error ~= 0 then
    vim.api.nvim_echo({
      { "Failed to clone lazy.nvim:\n", "ErrorMsg" },
      { out, "WarningMsg" },
      { "\nPress any key to exit..." },
    }, true, {})
    vim.fn.getchar()
    os.exit(1)
  end
end
vim.opt.rtp:prepend(lazypath)

require("lazy").setup({
  spec = require("config.environment").spec(),
  dev = managed and { path = managed, patterns = { "github.com" }, fallback = false } or nil,
  lockfile = lockfile,
  defaults = { lazy = true, version = false },
  install = { missing = not managed, colorscheme = { "kawaii-theme" } },
  checker = { enabled = false },
  change_detection = { enabled = true, notify = false },
  performance = {
    rtp = {
      paths = vim.env.DOTFILES_NVIM_PARSERS and { vim.env.DOTFILES_NVIM_PARSERS } or {},
      disabled_plugins = {
        "gzip",
        "tarPlugin",
        "tohtml",
        "tutor",
        "zipPlugin",
        "netrwPlugin",
      },
    },
  },
})
