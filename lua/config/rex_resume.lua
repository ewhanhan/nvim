-- === REX RESUME ===
-- Keep a session file per Neovim and tell Rex to reopen it after a restart.
-- https://www.superlogical.com/rex/docs/build/program-resume

local token = vim.env.OSC7577_TOKEN
vim.env.OSC7577_TOKEN = nil -- child programs must not report as this Neovim
if not token then
  return
end

-- SYNC(rex-nvim-sessions): ~/.config/rex/init.lua trusts only this directory.
local dir = vim.fn.stdpath('state') .. '/sessions/rex'
local group = vim.api.nvim_create_augroup('rex_resume', { clear = true })
local timer = assert(vim.uv.new_timer())
local file, reported

local function report()
  local argv = vim.tbl_map(vim.base64.encode, { 'nvim', '-S', file })
  -- This process is Neovim's server. The terminal runs its parent, the TUI.
  local body = ('pid=%d:time=%d:argv=%s'):format(
    vim.uv.os_getppid(),
    os.time(),
    table.concat(argv, ',')
  )
  -- selene: allow(incorrect_standard_library_use)
  io.stderr:write(
    '\27]7577;',
    body,
    ':mac=',
    vim.fn.sha256(body .. ':' .. token),
    '\27\\'
  )
  reported = true
end

local function has_file()
  for _, buf in ipairs(vim.api.nvim_list_bufs()) do
    if
      vim.bo[buf].buflisted
      and vim.bo[buf].buftype == ''
      and vim.api.nvim_buf_get_name(buf) ~= ''
    then
      return true
    end
  end
  return false
end

local function save()
  if vim.v.exiting ~= vim.NIL or not has_file() then
    return
  end
  local previous = vim.v.this_session
  vim.cmd('silent! mksession! ' .. vim.fn.fnameescape(file))
  vim.v.this_session = previous
  if not reported and vim.uv.fs_stat(file) then
    report()
  end
end

vim.api.nvim_create_autocmd('VimEnter', {
  group = group,
  callback = function()
    if #vim.api.nvim_list_uis() == 0 then
      return
    end
    vim.fn.mkdir(dir, 'p')
    for name in vim.fs.dir(dir) do
      local path = dir .. '/' .. name
      local stat = vim.uv.fs_stat(path)
      if stat and os.time() - stat.mtime.sec > 30 * 86400 then
        vim.uv.fs_unlink(path)
      end
    end
    -- A resumed Neovim keeps its file. Others get a new one.
    local current = vim.v.this_session
    file = vim.startswith(current, dir .. '/') and current
      or ('%s/%d-%d.vim'):format(dir, os.time(), vim.uv.os_getpid())
    vim.api.nvim_create_autocmd({
      'BufEnter',
      'BufWritePost',
      'WinNew',
      'WinClosed',
      'TabClosed',
      'DirChanged',
      'CursorHold',
    }, {
      group = group,
      callback = function()
        timer:start(500, 0, vim.schedule_wrap(save))
      end,
    })
    timer:start(500, 0, vim.schedule_wrap(save))
  end,
})
