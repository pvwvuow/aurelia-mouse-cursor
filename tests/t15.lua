-- 0.26: a cursor that lies still is drawn 30 times a second; a move, a click or a held button wakes it at once.
-- A game that runs slowly is spared. 1.2.3: a spared cursor on the move is drawn about 35 times a second, at any
-- frame rate; its own pieces still follow the mouse on every frame (they ride on the carrier).
local MS, n, base = 0.05, 0, 0
local mx, my, down, EVENTS = 600, 400, false, true
local calls, sum, clicks, host, ev
local function boot(events)
  dofile("tests/env.lua")
  function debugprofilestop() n = n + 1; if n % 2 == 1 then base = base + 20; return base end return base + MS end
  function GetCursorPosition() return mx, my end
  if events then IsMouseButtonDown = nil else function IsMouseButtonDown(b) return b == "LeftButton" and down end end
  AureliaCursorDB = nil; LOAD("."); LOGIN(); n = 0
  host = AureliaCursorFrame; ev = EVENT_FRAME()
  NS.SetLook("blood")
  local l = NS.looks.blood
  local up, click = l.Update, l.Click
  calls, sum, clicks = 0, 0, 0
  l.Update = function(fx, dt) calls = calls + 1; sum = sum + dt; return up(fx, dt) end
  l.Click = function(fx, p) clicks = clicks + 1; return click(fx, p) end
end
local function run(frames, fps) for i = 1, frames do host._scripts.OnUpdate(host, 1 / (fps or 60)) end end
local function count(frames, fps) local c0, s0 = calls, sum; run(frames, fps); return calls - c0, sum - s0 end
local function fire(e, b) ev._scripts.OnEvent(ev, e, b) end
local function status(word)
  PRINTED = {}; SlashCmdList.AURELIACURSOR("status")
  for _, l in ipairs(PRINTED) do if l:find(word, 1, true) then return l end end
end

boot(true)
-- awake at first, and for a while after the mouse stopped
run(30); local c = count(60); assert(c == 60, "the first second and a half: every frame, " .. c)
assert(status("now: "):find("awake"))
-- then at rest: half the frames, and not a moment of time lost
run(60)
local c2, s2 = count(120)
assert(c2 == 60, "at rest, 60 frames a second: every second frame, " .. c2)
assert(math.abs(s2 - 2) < 1e-6, "the two seconds are all there: " .. s2)
assert(status("now: "):find("resting"))
c2, s2 = count(288, 144); assert(c2 >= 56 and c2 <= 62 and math.abs(s2 - 2) < 0.04, "at 144 frames a second too: " .. c2 .. " " .. s2)
c2, s2 = count(60, 30); assert(c2 == 60, "a game at 30 frames a second loses nothing: " .. c2)
c2, s2 = count(40, 20); assert(c2 == 40 and math.abs(s2 - 2) < 1e-6)
-- (those slow seconds switched sparing mode on: twelve good seconds switch it off again, and what follows is about
-- a cursor that is not spared)
run(720); assert(not NS.fx.lean, "sparing mode is over")
-- a move wakes it in that very frame, and it stays awake until what the move started is over
mx = mx + 1; c = count(1); assert(c == 1, "the frame of the move")
c = count(60); assert(c == 60, "still awake a second later: " .. c)
run(30); c = count(60); assert(c == 30, "at rest again: " .. c)
-- a click wakes it in that very frame
fire("GLOBAL_MOUSE_DOWN", "LeftButton"); local k0 = clicks; c = count(1); assert(c == 1 and clicks == k0 + 1, "the click is answered at once")
-- held: awake all the time, however long
c = count(300); assert(c == 300, "a held button: every frame, " .. c)
fire("GLOBAL_MOUSE_UP", "LeftButton"); c = count(60); assert(c == 60, "and for a while after it is let go")
run(60); c = count(60); assert(c == 30)
-- a click between two drawn frames of a resting cursor is not lost
for i = 1, 20 do
  run(90); k0 = clicks
  if i % 2 == 0 then run(1) end                    -- on either kind of frame
  fire("GLOBAL_MOUSE_DOWN", "LeftButton"); fire("GLOBAL_MOUSE_UP", "LeftButton"); run(2)
  assert(clicks == k0 + 1, "click " .. i .. " heard once: " .. (clicks - k0))
end
-- the settings window open: awake, so that what is tried looks its best
run(120); SlashCmdList.AURELIACURSOR(""); c = count(120); assert(c == 120, "window open: " .. c)
SlashCmdList.AURELIACURSOR(""); run(100); c = count(60); assert(c == 30)
-- a hidden cursor costs nothing, resting or not
function IsMouselooking() return true end
run(60); c = count(60); assert(c == 0); function IsMouselooking() return false end
run(10); c = count(30); assert(c == 30, "and it is awake when it comes back")
io.write("T15 rest ok\n")

-- game versions without the button events: the buttons are asked for every frame, so a resting cursor hears a click
-- that is over within one frame
boot(false)
run(200); assert(count(60) == 30)
for i = 1, 20 do
  run(90 + i % 2); local k0 = clicks
  down = true; run(1); down = false; run(2)
  assert(clicks == k0 + 1, "a one-frame click, asked for: " .. (clicks - k0))
end
down = true; run(10); assert(count(120) == 120, "held"); down = false
io.write("T15 asked ok\n")

-- a game that runs slowly is spared, whatever this addon costs
boot(true)
local now = 0
function GetCursorPosition() now = now + 1; return 600 + (now % 50), 400 end      -- always on the move
run(240, 60); assert(not NS.fx.lean and status("cost: "):find("drawn in full"))
run(50, 20); assert(NS.fx.lean, "2.5 seconds at 20 frames a second: sparing"); assert(status("cost: "):find("sparing"))
assert(count(40, 20) == 40, "sparing at 20 frames a second: still every frame")
run(300, 60); assert(NS.fx.lean, "not back at once"); run(500, 60); assert(not NS.fx.lean, "back when the game runs well again")
-- over the budget: about 35 drawings a second, at 144 frames a second and at 60, and no time is lost
MS = 0.9; run(144 * 3, 144); assert(NS.fx.lean)
local c3, s3 = count(144 * 2, 144); assert(c3 == 72, "at 144 frames a second every fourth frame: " .. c3); assert(math.abs(s3 - 2) < 0.02)
MS = 0.9; local c4, s4 = count(120, 60); assert(c4 == 60, "at 60 frames a second every second frame: " .. c4); assert(math.abs(s4 - 2) < 0.02)
assert(status("now: "):find("follow the mouse on every frame", 1, true), "and the status line says that the cursor still follows the mouse")
io.write("T15 ok\n")
