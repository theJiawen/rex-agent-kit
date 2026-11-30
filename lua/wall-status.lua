-- Agent Wall's status marks: while the wall is up, each pane's label says what its program last told Rex it's doing
-- (Rex's Program Status, OSC 7501, which Claude Code and Codex report by themselves):
--   ◐ name             working
--   ● name · question  blocked, waiting on you (permission, question or auth, when the program says which)
--   ✓ name             done, until you click into the pane
--   ✕ name             error
--   name               idle, or nothing reported
-- Rex marks tabs this way, but a tab holds one program; on the wall one tab holds them all, so the marks go on the panes.
-- bin/rex-wall starts this with `rex do` when it tiles the tabs, and stops it before it puts them back:
--   rex do -s SESSION wall-status.lua state=~/.local/state/rex-wall/<session>.json

local TERMINAL = "com.superlogical.terminal"
local RANK = { blocked = 5, error = 4, done = 3, working = 2, idle = 1 }
local MARK = { blocked = "●", error = "✕", done = "✓", working = "◐" }

local f = assert(io.open(rex.args.state), "wall-status: no state file " .. tostring(rex.args.state))
local saved = rex.json.decode(f:read("*a"))
f:close()
local wall = saved.wall_window_id

-- What each pane is called on the wall: its tab's name when it was alone in its tab, else its own label.
local names = {}
for _, w in ipairs(saved.windows) do
  for _, b in ipairs(w.blocks) do
    names[b.block_id] = (#w.blocks == 1 and w.label) or b.label or ""
  end
end

local shown = {}  -- block_id -> the label last set, so nothing is set twice
local seen = {}   -- block_id -> true once you've clicked into a pane whose program is done
local focused     -- the wall's focused pane: you're looking at it, so its done needs no ✓

local function find_focus()
  local view = rex.session.view{}
  for _, w in ipairs(view and view.windows or {}) do
    if w.window_id == wall then return w.focused_block_id end
  end
end

-- The record that matters most: a program can be idle at its prompt while one of its workers is blocked.
local function status(block_id)
  local r = rex.block.call(TERMINAL, "program_status", { block_id = block_id })
  local top
  for _, rec in ipairs(r and r.records or {}) do
    if RANK[rec.state] and (top == nil or RANK[rec.state] > RANK[top.state]) then top = rec end
  end
  return top
end

local function paint(block_id)
  local name = names[block_id]
  if name == nil then return end
  local rec = status(block_id)
  local state = rec and rec.state
  if state ~= "done" then seen[block_id] = nil elseif block_id == focused then seen[block_id] = true end
  local label = name
  if MARK[state] and not (state == "done" and seen[block_id]) then
    label = MARK[state] .. " " .. name
    local kind = rec.kind
    if state == "blocked" and (kind == "permission" or kind == "question" or kind == "auth") then
      label = label .. " · " .. kind
    end
  end
  if shown[block_id] ~= label then
    rex.session.set_block_label{ block_id = block_id, label = label }
    shown[block_id] = label
  end
end

focused = find_focus()
for block_id in pairs(names) do paint(block_id) end

rex.on("terminal.program_status_changed", function(ctx) paint(ctx.block_id) end)
rex.on("terminal.program_status_removed", function(ctx) paint(ctx.block_id) end)
rex.on("block_closed", function(_, ev) names[ev.block_id] = nil end)

-- Clicking into a done pane is seeing it: its ✓ goes. Focus changes arrive as layout changes, often in bursts.
local pending
rex.on("session_view_changed", function()
  if pending then pending:cancel() end
  pending = rex.after(0.3, function()
    focused = find_focus()
    if focused and shown[focused] and shown[focused]:sub(1, #MARK.done) == MARK.done then paint(focused) end
  end)
end)

-- The wall's tab closed by hand: nothing left to mark.
rex.on("window_closed", function(_, ev)
  if ev.window_id == wall then rex.stop(0) end
end)
