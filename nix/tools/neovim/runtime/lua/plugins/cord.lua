return {
  "vyfor/cord.nvim",
  tag = "v2.3.29",
  event = "UIEnter",
  cond = not require("config.environment").remote and (vim.fn.has("mac") == 1 or vim.fn.has("wsl") == 1),
  opts = function()
    local server = vim.fn.exepath("cord")
    if server == "" then
      return { enabled = false }
    end
    local pipe_paths
    if vim.fn.has("wsl") == 1 then
      local runtime = vim.env.XDG_RUNTIME_DIR or ("/run/user/" .. vim.uv.getuid())
      pipe_paths = { runtime .. "/discord-relay/discord-ipc-0" }
    end
    return {
      display = { view = "editor" },
      idle = { enabled = false },
      timestamp = { enabled = false },
      text = {
        default = "",
        workspace = function()
          return vim.fn.fnamemodify(vim.fn.getcwd(), ":t")
        end,
      },
      advanced = {
        server = { executable_path = vim.fs.dirname(vim.fs.dirname(server)), auto_update = false },
        discord = {
          pipe_paths = pipe_paths,
          reconnect = { enabled = true },
        },
      },
      hooks = {
        ready = function(manager)
          vim.api.nvim_create_autocmd({ "DirChanged", "WinEnter" }, {
            group = vim.api.nvim_create_augroup("CordWorkingDirectory", { clear = true }),
            callback = function()
              manager:queue_update(true)
            end,
          })
        end,
      },
    }
  end,
}
