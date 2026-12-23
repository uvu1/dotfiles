local M = {}

-- 引数なし起動時はExplorerを開く。標準SSHの新規セッションは先に作業場所を選ぶ。
function M.open_explorer()
  if vim.fn.argc() > 0 then
    return
  end

  vim.schedule(function()
    local explorer = require("lib.explorer")
    if vim.env.NVIM_APPNAME == "nvim-remote" then
      explorer.choose_directory()
    else
      explorer.focus_or_open({ enter = true })
    end
  end)
end

function M.save(args)
  local buf = args.buf
  if
    not require("lib.buffer").is_file(buf)
    or not vim.bo[buf].modifiable
    or not vim.bo[buf].modified
    or vim.bo[buf].readonly
  then
    return
  end

  local ok, err = pcall(vim.api.nvim_buf_call, buf, function()
    vim.cmd("silent update")
  end)
  if not ok then
    vim.notify("自動保存に失敗しました: " .. tostring(err), vim.log.levels.ERROR)
  end
end

function M.start_treesitter(args)
  if vim.bo[args.buf].buftype ~= "" then
    return
  end
  local lang = vim.treesitter.language.get_lang(args.match) or args.match
  -- SSH先ではパーサの非同期インストールがまだ終わっていない場合がある。
  local started = pcall(vim.treesitter.start, args.buf, lang)
  vim.api.nvim_buf_call(args.buf, function()
    vim.wo.foldmethod = started and "expr" or "indent"
  end)
end

return M
