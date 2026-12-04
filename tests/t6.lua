-- clicks, holding a button, and the cursor setting
local function boot(opts)
  dofile("tests/env.lua")
  function UnitClass() return "Paladin", "PALADIN" end
  DOWNS = {}
  if opts.poll then function IsMouseButtonDown(b) return DOWNS[b] or false end else IsMouseButtonDown = nil end
  CVARS = opts.cvars or {}
  C_CVar = { GetCVar = function(n) return CVARS[n] end, SetCVar = function(n, v) if CVARS[n] == nil then error("no such cvar") end; CVARS[n] = v end }
  CURSOR = "unset"
  function SetCursor(c) CURSOR = c end
  AureliaCursorDB = nil; LOAD("."); LOGIN()
  local ev = EVENT_FRAME()
  local got = {}
  for k, l in pairs(NS.looks) do
    local real = l.Click
    assert(real, k .. " answers clicks")
    l.Click = function(fx, p) got[#got + 1] = p; return real(fx, p) end
  end
  return ev, got
end
local function fire(ev, e, b) if ev._events[e] then ev._scripts.OnEvent(ev, e, b) end end

-- 1. events only (no polling): one click = one answer, also a click shorter than a frame
local ev, got = boot({ poll = false })
assert(ev._events.GLOBAL_MOUSE_DOWN and ev._events.GLOBAL_MOUSE_UP, "listens for the buttons")
FRAME_TICKS(30)
fire(ev, "GLOBAL_MOUSE_DOWN", "LeftButton"); fire(ev, "GLOBAL_MOUSE_UP", "LeftButton")
FRAME_TICKS(1); assert(#got == 1 and got[1] == 1, "one click, one answer")
FRAME_TICKS(60); assert(#got == 1, "and only one")
fire(ev, "GLOBAL_MOUSE_DOWN", "MiddleButton"); FRAME_TICKS(2); assert(#got == 1, "only the left and right buttons count")
assert(LAST() == nil or not tostring(LAST()):find("rror"), "no error printed")

-- 2. polling and events together: still one answer per click
ev, got = boot({ poll = true })
FRAME_TICKS(30)
DOWNS.LeftButton = true; fire(ev, "GLOBAL_MOUSE_DOWN", "LeftButton"); FRAME_TICKS(3)
DOWNS.LeftButton = false; fire(ev, "GLOBAL_MOUSE_UP", "LeftButton"); FRAME_TICKS(3)
assert(#got == 1, "not counted twice: " .. #got)
-- polling alone
DOWNS.RightButton = true; FRAME_TICKS(2); DOWNS.RightButton = false; FRAME_TICKS(2)
assert(#got == 2, "seen by asking alone")
-- a lost 'up' event does not leave the button held for ever
fire(ev, "GLOBAL_MOUSE_DOWN", "LeftButton"); FRAME_TICKS(5)
assert(NS.fx.charge < 0.2, "asking the game wins over a lost event: " .. NS.fx.charge)

-- 3. holding: the charge fills, and letting go answers once more, stronger
ev, got = boot({ poll = true })
FRAME_TICKS(30)
DOWNS.LeftButton = true; FRAME_TICKS(80)
assert(#got == 1 and NS.fx.charge == 1, "held: full charge")
DOWNS.LeftButton = false; FRAME_TICKS(2)
assert(#got == 2 and got[2] == 1.5, "let go: a stronger answer")
FRAME_TICKS(40); assert(NS.fx.charge == 0 and #got == 2, "and the charge is gone")
-- a short click does not give the stronger answer
DOWNS.LeftButton = true; FRAME_TICKS(5); DOWNS.LeftButton = false; FRAME_TICKS(40)
assert(#got == 3, "a short click answers once")

-- 4. switched off: nothing, and nothing saved up for later
NS.GetDB().clicks = false
DOWNS.LeftButton = true; FRAME_TICKS(80); DOWNS.LeftButton = false; FRAME_TICKS(5)
assert(#got == 3 and NS.fx.charge == 0, "clicks off")
NS.GetDB().clicks = true; FRAME_TICKS(5); assert(#got == 3, "nothing saved up")
SlashCmdList.AURELIACURSOR("clicks off"); assert(NS.GetDB().clicks == false)
SlashCmdList.AURELIACURSOR("clicks on"); assert(NS.GetDB().clicks == true)

-- 5. while the look is hidden (turning the camera with the right button held) nothing is answered when it comes back late
local looking = false
function IsMouselooking() return looking end
looking = true; DOWNS.RightButton = true; FRAME_TICKS(120); DOWNS.RightButton = false; looking = false; FRAME_TICKS(30)
assert(#got == 3, "a camera turn is not a click: " .. #got)
-- but a quick right click (the look is away for a few frames only) is
looking = true; DOWNS.RightButton = true; FRAME_TICKS(4); DOWNS.RightButton = false; looking = false; FRAME_TICKS(30)
assert(#got == 4, "a quick right click is answered: " .. #got)

-- 6. every look survives a storm of clicks
for _, key in ipairs(NS.order) do
  NS.SetLook(key); FRAME_TICKS(20)
  for i = 1, 300 do DOWNS.LeftButton = (i % 3 == 0); FRAME_TICKS(1) end
  DOWNS.LeftButton = true; FRAME_TICKS(70); DOWNS.LeftButton = false; FRAME_TICKS(60)
end
-- with the game's own effects on, a click is still safe
NS.SetLook("unholy"); NS.Cfg("unholy").live = true; NS.SetSlotModel("unholy", 1, 240902); FRAME_TICKS(5)
DOWNS.LeftButton = true; FRAME_TICKS(3); DOWNS.LeftButton = false; FRAME_TICKS(30)
NS.SetLook("blood"); NS.Cfg("blood").live = true; NS.SetSlotModel("blood", 1, 240902); FRAME_TICKS(5)
local n = #got
DOWNS.LeftButton = true; FRAME_TICKS(3); DOWNS.LeftButton = false; FRAME_TICKS(30)
assert(#got == n, "Blood has no part next to the game's effects: no answer")

-- 7. the arrow: the picture, and the game's cursor setting
ev, got = boot({ poll = true, cvars = { gxCursor = "1" } })
NS.GetDB().hideArrow = true; FRAME_TICKS(3)
assert(CURSOR == "Interface\\AddOns\\MouseCursorAurelia\\Textures\\nocursor.tga", "the empty picture: " .. tostring(CURSOR))
local f = assert(io.open("./Textures/nocursor.tga", "rb")); local d = f:read("a"); f:close()
assert(#d == 18 + 32 * 32 * 4 and d:byte(3) == 2 and d:byte(13) == 32 and d:byte(15) == 32 and d:byte(17) == 32, "32 by 32, 32 bit, not compressed")
local some, most = 0, 0
for i = 0, 32 * 32 - 1 do local a = d:byte(18 + i * 4 + 4); if a > 0 then some = some + 1; most = math.max(most, a) end end
assert(some == 4 and most <= 8, "not clear through and through, yet nothing to see")
assert(NS.SoftCursor() == true and NS.GetDB().softAuto == "changed", "0.17: switched off by itself while the arrow is hidden")
SlashCmdList.AURELIACURSOR("arrow hard"); assert(CVARS.gxCursor == "1")
SlashCmdList.AURELIACURSOR("arrow soft"); assert(CVARS.gxCursor == "0" and NS.SoftCursor() == true)
SlashCmdList.AURELIACURSOR("arrow hard"); assert(CVARS.gxCursor == "1")
NS.GetDB().hideArrow = false; FRAME_TICKS(2); assert(CURSOR == nil, "the arrow is given back")
SlashCmdList.AURELIACURSOR(""); assert(AureliaCursorSettings:IsShown())
-- a client with the other name, and one with no such setting at all
ev = boot({ poll = true, cvars = { hardwareCursor = "1" } })
assert(NS.SetSoftCursor(true) and CVARS.hardwareCursor == "0")
ev = boot({ poll = true, cvars = {} })
assert(NS.SoftCursor() == nil and NS.SetSoftCursor(true) == false)
SlashCmdList.AURELIACURSOR("arrow soft"); assert(LAST():find("no hardware cursor setting"))
SlashCmdList.AURELIACURSOR(""); SlashCmdList.AURELIACURSOR("status")
C_CVar = nil; GetCVar = nil
assert(NS.SoftCursor() == nil)
io.write("T6 ok\n")
