-- 1.2.7: no scattered giant cursor while the game loads, and never stuck away from the mouse.
-- 1.2.5 set the effect frames' scale only when they were made, so a screen scale still settling
-- after loading left the effect at the old scale until a tooltip put it right. 1.2.6 re-scaled
-- only on a scale change, in level order (carrier before its parent host), and hid the effect
-- while "warming up": the carrier kept a scale worked out against the host's old scale and was
-- never re-scaled again -- stuck away from the mouse for good. Now every effect frame is
-- re-scaled every frame, parent first, with no hidden warm-up.
dofile("tests/env.lua")
local DIR = DIR or "."
local SCALE = 0.64
UIParent.GetEffectiveScale = function() return SCALE end
AureliaCursorDB = nil; LOAD(DIR); LOGIN()
local host = AureliaCursorFrame
host._w, host._h = 1366, 768
NS.SetLook("hunter")
local function tick() host._scripts.OnUpdate(host, 1 / 60) end
for _ = 1, 10 do tick() end
assert(host:GetAlpha() > 0, "shown at once, not hidden while a scale settles")
assert(host._aureliaScale == 0.64, "effect frames carry the screen scale")
SCALE = 0.8
tick()
assert(host._aureliaScale == 0.8, "a changed screen scale is taken over at once")
for _ = 1, 30 do tick() end
assert(host:GetAlpha() > 0 and host._aureliaScale == 0.8, "and stays shown at the new scale")
local ev = EVENT_FRAME()
ev._scripts.OnEvent(ev, "PLAYER_ENTERING_WORLD")
tick(); tick()
assert(host._aureliaScale == 0.8, "right scale after a loading screen")
for _ = 1, 30 do tick() end
assert(host:GetAlpha() > 0, "shown after a loading screen, no warm-up")
io.write("T24 ok\n")
