-- Agent Wall's status marks: while the wall is up, each pane's label says what its program last told Rex it's doing
-- (Rex's Program Status, OSC 7501, which Claude Code and Codex report by themselves):
--   ⏳ name                  working (· 40% when it reports how far along it is)
--   🔵 name · question · 2m  blocked, waiting on you: on what, when the program says, and for how long
--   ✅ name                  done, until you click into the pane
--   🔴 name                  error
--   name                     idle, or nothing reported
-- and the wall's tab counts who's waiting ("4 agents · 🔵 1 waiting"), so it shows from any other tab.
-- Rex marks tabs this way, but a tab holds one program; on the wall one tab holds them all, so the marks go on the
-- panes. Labels are plain text, so the color comes from emoji.
-- bin/rex-wall starts this with `rex do` when it tiles the tabs, and stops it before it puts them back:
--   rex do -s SESSION wall-status.lua state=~/.local/state/rex-wall/<session>.json

local TERMINAL = "com.superlogical.terminal"
local RANK = { blocked = 5, error = 4, done = 3, working = 2, idle = 1 }
local MARK = { blocked = "🔵", error = "🔴", done = "✅", working = "⏳" }
local KINDS = { permission = true, question = true, auth = true }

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

local shown = {}    -- block_id -> the label last set, so nothing is set twice
local states = {}   -- block_id -> the state its label shows
local waiting = {}  -- block_id -> os.time() it started waiting on you
local seen = {}     -- block_id -> true once you've clicked into a pane whose program is done
local focused       -- the wall's focused pane: you're looking at it, so its done needs no ✅
local wall_name, wall_shown

local function look()
  local view = rex.session.view{}
  for _, w in ipairs(view and view.windows or {}) do
    if w.window_id == wall then return w.focused_block_id, w.label end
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

-- The wall's tab: its own name, and how many are waiting on you when any are.
local function count()
  local n = 0
  for b in pairs(names) do if states[b] == "blocked" then n = n + 1 end end
  local label = wall_name and (n > 0 and string.format("%s · %s %d waiting", wall_name, MARK.blocked, n) or wall_name)
  if label and label ~= wall_shown then
    rex.session.set_window_label{ window_id = wall, label = label }
    wall_shown = label
  end
end

local function paint(block_id, rec)
  local name = names[block_id]
  if name == nil then return end
  if rec == nil then rec = status(block_id) end
  local state = rec and rec.state
  if state ~= "done" then seen[block_id] = nil elseif block_id == focused then seen[block_id] = true end
  if state == "done" and seen[block_id] then state = nil end
  if state == "blocked" then waiting[block_id] = waiting[block_id] or os.time() else waiting[block_id] = nil end
  states[block_id] = state

  local parts = { name }
  if MARK[state] then
    parts[1] = MARK[state] .. " " .. name
    if state == "blocked" and KINDS[rec.kind] then parts[#parts + 1] = rec.kind end
    if (state == "working" or state == "blocked") and type(rec.progress) == "number" and rec.progress <= 100 then
      parts[#parts + 1] = rec.progress .. "%"
    end
    local mins = waiting[block_id] and math.floor((os.time() - waiting[block_id]) / 60) or 0
    if mins >= 1 then parts[#parts + 1] = mins .. "m" end
  end
  local label = table.concat(parts, " · ")
  if shown[block_id] ~= label then
    rex.session.set_block_label{ block_id = block_id, label = label }
    shown[block_id] = label
  end
  count()
end

focused, wall_name = look()
for block_id in pairs(names) do paint(block_id) end

rex.on("terminal.program_status_changed", function(ctx) paint(ctx.block_id) end)
rex.on("terminal.program_status_removed", function(ctx) paint(ctx.block_id) end)
rex.on("block_closed", function(_, ev)
  names[ev.block_id], states[ev.block_id], waiting[ev.block_id] = nil, nil, nil
  count()
end)

-- How long each one has waited, kept current.
rex.every(30, function()
  for b in pairs(waiting) do paint(b) end
end)

-- Clicking into a done pane is seeing it: its ✅ goes. Focus changes arrive as layout changes, often in bursts.
local pending
rex.on("session_view_changed", function()
  if pending then pending:cancel() end
  pending = rex.after(0.3, function()
    focused = look()
    if focused and states[focused] == "done" then paint(focused) end
  end)
end)

-- The wall's tab closed by hand: nothing left to mark.
rex.on("window_closed", function(_, ev)
  if ev.window_id == wall then rex.stop(0) end
end)
