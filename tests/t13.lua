-- 0.17: the measured cost of a frame; over the budget the trails take fewer points, back in full when it is low again
-- 1.2.2: the budget is 1% of a frame (0.167 ms at 60 frames a second), back in full below a third of it
dofile("tests/env.lua")
local MS, n, base = 0.1, 0, 0
function debugprofilestop()                        -- before and after every frame: the second one is MS later
  n = n + 1
  if n % 2 == 1 then base = base + 20; return base end
  return base + MS
end
local now = 0
function GetCursorPosition() return math.floor(600 + 400 * math.sin(now * 2.3) + 0.5), math.floor(400 + 250 * math.cos(now * 1.7) + 0.5) end
AureliaCursorDB = nil; LOAD("."); LOGIN(); n = 0
local host = AureliaCursorFrame
local function run(sec, ms)
  MS = ms
  for i = 1, math.floor(sec * 60) do now = now + 1 / 60; host._scripts.OnUpdate(host, 1 / 60) end
end
NS.SetLook("fire")
run(1.5, 0.1); assert(not NS.fx.lean)
SlashCmdList.AURELIACURSOR("status")
local found
for _, l in ipairs(PRINTED) do if l:find("cost: ") then found = l end end
assert(found and found:find("ms a frame") and found:find("of the frame", 1, true), tostring(found))
run(3.5, 0.9); assert(NS.fx.lean, "over the budget: fewer points")
run(5, 0.05); assert(NS.fx.lean, "not back at once")
run(7, 0.05); assert(not NS.fx.lean, "back in full when it stays low")
-- /mca profile: five seconds, then one line on where the time went; the look and its trails are their own again
local upd, tupd = NS.ActiveLook().Update, rawget(NS.fx.Trail, "Update")
SlashCmdList.AURELIACURSOR("profile")
run(6, 0.05)
local prof
for _, l in ipairs(PRINTED) do if l:find("profile: ") and l:find("ms each", 1, true) then prof = l end end
assert(prof and prof:find("of the frame", 1, true), "profile reported: " .. tostring(prof))
assert(NS.ActiveLook().Update == upd and rawget(NS.fx.Trail, "Update") == tupd, "profile leaves the look as it was")
-- the Paladin marks its parts: the profile says what each of them costs
NS.SetLook("paladin"); run(1, 0.05)
SlashCmdList.AURELIACURSOR("profile"); run(6, 0.05)
local parts
for _, l in ipairs(PRINTED) do if l:find("look's parts", 1, true) then parts = l end end
assert(parts and parts:find("motes", 1, true) and parts:find("ribbon", 1, true) and parts:find("wings", 1, true), "the Paladin's parts are timed: " .. tostring(parts))
io.write("T13 ok\n")
