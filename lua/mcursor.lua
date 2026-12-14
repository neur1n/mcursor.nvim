-- Copyright (c) 2026 neur1n
-- mcursor.nvim is licensed under Mulan PSL v2.
-- You can use this software according to the terms and conditions of the Mulan
-- PSL v2.
-- You may obtain a copy of Mulan PSL v2 at:
--          http://license.coscl.org.cn/MulanPSL2
-- THIS SOFTWARE IS PROVIDED ON AN "AS IS" BASIS, WITHOUT WARRANTIES OF ANY
-- KIND, EITHER EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO
-- NON-INFRINGEMENT, MERCHANTABILITY OR FIT FOR A PARTICULAR PURPOSE.
-- See the Mulan PSL v2 for more details.

local M = {}

local ns = vim.api.nvim_create_namespace("nvim.multicursor")
local match_ns = vim.api.nvim_create_namespace("mcursor.nvim.matches")

local esc = vim.keycode("<Esc>")
local clear = vim.keycode("<C-l>")

local default = {
  select = "<M-d>",
  select_all = "<M-a>",
  next = "n",
  prev = "N",
  skip = "<M-s>",
}

local mapping = {}
local indicator = {}
local statusline = '%#MCursorMode# MCURSOR%{&follow ? " FOLLOW" : ""} %* %f %=%l:%c '
local session

local function define_highlight()
  local dark = vim.o.background == "dark"

  vim.api.nvim_set_hl(0, "MCursorMatch", {
    default = true,
    bg = dark and "NvimDarkGreen" or "NvimLightGreen",
  })

  vim.api.nvim_set_hl(0, "MCursorMatchFollow", {
    default = true,
    bg = dark and "NvimDarkYellow" or "NvimLightYellow",
  })

  local warning = vim.api.nvim_get_hl(0, {name = "WarningMsg", link = false})
  if warning.bg or warning.reverse then
    vim.api.nvim_set_hl(0, "MCursorMode", {default = true, link = "WarningMsg"})
  else
    vim.api.nvim_set_hl(0, "MCursorMode", {
      default = true,
      bg = warning.fg or "NvimLightYellow",
      fg = dark and "NvimDarkGrey1" or "NvimLightGrey1",
      ctermbg = warning.ctermfg or 11,
      ctermfg = dark and 0 or 15,
      bold = true,
    })
  end
end

-- Derive highlights from native cursor positions on each redraw, including
-- movements made by 'follow'. No separate list of visited matches is needed.
local function highlight_matches(_, _, buf, top, bot)
  if not session or session.buf ~= buf then
    return
  end

  local pattern = vim.fn.getreg("/")
  if pattern == "" then
    return
  end
  local hl = vim.bo[buf].follow and "MCursorMatchFollow" or "MCursorMatch"

  local last_row, line
  for _, mark in ipairs(vim.api.nvim_buf_get_extmarks(buf, ns, {top, 0}, {bot, -1}, {})) do
    local row = mark[2]
    local col = mark[3]

    if row ~= last_row then
      line = vim.api.nvim_buf_get_lines(buf, row, row + 1, false)[1]
      last_row = row
    end

    -- The count argument preserves word boundaries before the start column.
    local ok, match = pcall(vim.fn.matchstrpos, line, pattern, col, 1)
    if not ok then
      return
    end
    if match[2] == col and match[3] > col then
      vim.api.nvim_buf_set_extmark(buf, match_ns, row, col, {
        end_col = match[3],
        hl_group = hl,
        priority = vim.hl.priorities.user,
        ephemeral = true,
      })
    end
  end
end

-- Search commands re-enable global match highlighting, even when a search
-- fails with 'nowrapscan'. Hide it without touching 'hlsearch' or @/.
local function place(cmd)
  local ok, err = pcall(vim.cmd.normal, {cmd, bang = true})

  vim.cmd.nohlsearch()

  if not ok then
    vim.api.nvim_echo({{err:gsub("^Vim:", ""), "ErrorMsg"}}, true, {err = true})
  end

  return ok
end

local function restore_statusline()
  if session and session.statusline and vim.wo[0][0].statusline == statusline then
    vim.wo[0][0].statusline = session.statusline
  end
end

local function set_statusline()
  -- A new split may already have inherited our override.
  if indicator.statusline and M.is_active() and vim.wo[0][0].statusline ~= statusline then
    session.statusline = vim.wo[0][0].statusline
    vim.wo[0][0].statusline = statusline
  end
end

local function show_mode()
  vim.cmd.redrawstatus()

  if indicator.cmdline then
    local mode = M.mode()
    local label = mode == "mcursor-follow" and "MCURSOR FOLLOW" or "MCURSOR"
    local text = mode and ("-- " .. label .. " --") or "Exited MCURSOR"
    vim.api.nvim_echo({{text, "MCursorMode"}}, false, {})
  end
end

local function finish(key)
  if not session then
    return
  end

  vim.on_key(nil, session.listener)
  restore_statusline()

  for lhs, saved in pairs(session.saved) do
    local current = vim.fn.maparg(lhs, "n", false, true)
    if current.callback == saved.callback then
      vim.keymap.del("n", lhs, {buf = session.buf})
      if saved.previous.buffer == 1 then
        vim.fn.mapset("n", false, saved.previous)
      end
    end
  end
  session = nil

  -- Invalidate painted rows even when <Esc> leaves every cursor in place.
  if vim.v.hlsearch == 0 then
    vim.cmd.nohlsearch()
  end
  if key == clear and indicator.cmdline then
    -- CTRL-L clears the message area after the key listener runs.
    vim.schedule(function()
      if not session then
        show_mode()
      end
    end)
  else
    show_mode()
  end
end

local function start()
  if M.is_active() then
    return
  end

  session = {
    buf = vim.api.nvim_get_current_buf(),
    last_search = vim.fn.getreg("/"),
    saved = {},
  }

  for _, name in ipairs({"next", "prev", "skip"}) do
    local lhs = mapping[name]
    if lhs then
      session.saved[lhs] = {previous = vim.fn.maparg(lhs, "n", false, true), callback = M[name]}
      vim.keymap.set("n", lhs, M[name], {buf = session.buf, desc = "MCursor: " .. name})
    end
  end

  -- Escape in Insert, Visual, Operator-pending or Cmdline belongs to Neovim.
  session.listener = vim.on_key(function(key)
    if (key == esc or key == clear) and vim.fn.mode(1) == "n" then
      finish(key)
    end
  end)
  set_statusline()
  show_mode()
end

local function visual_pattern()
  local a, b = vim.fn.getpos("v"), vim.fn.getpos(".")
  if a[2] ~= b[2] then
    return
  end

  local text = vim.fn.getregion(a, b)[1]
  if text and text ~= "" then
    vim.cmd.normal({vim.keycode("<Esc>`<"), bang = true})
    return [[\V]] .. vim.fn.escape(text, [[\]])
  end
end

local function word_pattern()
  local word = vim.fn.expand("<cword>")
  if word == "" then
    return
  end

  -- Like *, use 'iskeyword' and 'ignorecase', but not 'smartcase'.
  local literal = vim.fn.escape(word, [[\]])
  if vim.fn.match(word, [[^\k]]) == 0 then
    literal = [[\<]] .. literal .. [[\>]]
  end

  local pattern = (vim.o.ignorecase and [[\c]] or "") .. [[\V]] .. literal
  local line = vim.fn.line(".")
  local pos = vim.fn.searchpos(pattern, "bcnW", line)

  if pos[1] == 0 or pos[2] + #word <= vim.fn.col(".") then
    -- <cword> may have found a word after whitespace.
    pos = vim.fn.searchpos(pattern, "cnW", line)
  end

  if pos[1] ~= 0 then
    vim.fn.cursor(pos)
    return pattern
  end
end

---Whether Extended Multicursor mode is active in this buffer.
function M.is_active()
  return session ~= nil and session.buf == vim.api.nvim_get_current_buf()
end

---@return "mcursor"|"mcursor-follow"|nil
function M.mode()
  if M.is_active() then
    return vim.bo.follow and "mcursor-follow" or "mcursor"
  end

  return nil
end

---Repeat the search, adding rather than toggling at the destination.
function M.next()
  if M.is_active() then
    place("n1Q")
  end
end

---Repeat the search in the opposite direction.
function M.prev()
  if M.is_active() then
    place("N1Q")
  end
end

---Place a cursor at the match start and stay in Normal mode.
function M.select()
  local pattern
  if vim.fn.mode() == "v" then
    pattern = visual_pattern()
  elseif vim.fn.mode() == "n" then
    if M.is_active() then
      return M.next()
    end
    pattern = word_pattern()
  end
  if pattern then
    vim.fn.setreg("/", pattern)
    if place("1Q") then
      start()
    end
  end
end

---Use native zq* for words and zqgn for literal Visual text.
function M.select_all()
  local cmd
  if vim.fn.mode() == "v" then
    local pattern = visual_pattern()
    if not pattern then
      return
    end
    vim.fn.setreg("/", pattern)
    cmd = "zqgn"
  elseif vim.fn.mode() == "n" and vim.fn.expand("<cword>") ~= "" then
    cmd = "zq*"
  else
    return
  end

  if place(cmd) then
    start()
  end
end

---@param opts? {mapping?: false|table<string, string|false>, indicator?: false|{cmdline?: boolean, statusline?: boolean}}
function M.setup(opts)
  assert(vim.fn.has("nvim-0.13") == 1, "mcursor.nvim requires Neovim 0.13 or newer")

  finish()

  opts = opts or {}
  local keys = opts.mapping
  local new = keys == false and {} or vim.tbl_extend("force", default, keys or {})
  for _, name in ipairs({"select", "select_all"}) do
    local old = mapping[name]
    for _, mode in ipairs({"n", "x"}) do
      if old and vim.fn.maparg(old, mode, false, true).callback == M[name] then
        vim.keymap.del(mode, old)
      end
    end
    if new[name] then
      vim.keymap.set({"n", "x"}, new[name], M[name], {desc = "MCursor: " .. name})
    end
  end
  mapping = new

  indicator = opts.indicator == false and {} or vim.tbl_extend("force", {
    cmdline = true,
    statusline = false,
  }, opts.indicator or {})

  local group = vim.api.nvim_create_augroup("mcursor.nvim", {clear = true})
  define_highlight()
  vim.api.nvim_create_autocmd("ColorScheme", {group = group, callback = define_highlight})
  vim.api.nvim_set_decoration_provider(match_ns, {on_win = highlight_matches})

  -- Changing @/ without moving (e.g. :let @/=...) may not repaint any rows.
  vim.api.nvim_create_autocmd("SafeState", {
    group = group,
    callback = function()
      local pattern = session and vim.fn.getreg("/")
      if session and session.last_search ~= pattern then
        session.last_search = pattern
        vim.cmd("redraw!")
      end
    end,
  })
  vim.api.nvim_create_autocmd("OptionSet", {
    group = group,
    pattern = "follow",
    callback = function()
      -- q= can change the style without moving any cursor.
      if M.is_active() then
        vim.cmd("redraw!")
        show_mode()
      end
    end,
  })

  if indicator.statusline then
    vim.api.nvim_create_autocmd("WinLeave", {group = group, callback = restore_statusline})
    vim.api.nvim_create_autocmd("WinEnter", {group = group, callback = set_statusline})
  end

  vim.api.nvim_create_autocmd("BufLeave", {group = group, callback = finish})
end

---Skip this position and mark the next match, wrapping forward.
function M.skip()
  if not M.is_active() then
    return
  end

  if vim.fn.getreg("/") == "" then
    return
  end

  -- Reuse the last search, including *'s exemption from 'smartcase'.
  -- Edits or a failed search can leave no valid destination.
  local ok, target = pcall(vim.fn.searchpos, "", "wn")
  if not ok or target[1] == 0 then
    return
  end
  vim.cmd.normal({"2Q", bang = true})

  -- A lone match wraps back onto itself. Do not add it back.
  if target[1] ~= vim.fn.line(".") or target[2] ~= vim.fn.col(".") then
    vim.fn.cursor(target)
    place("1Q")
  end
end

return M
