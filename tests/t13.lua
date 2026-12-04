-- 0.17: the measured cost of a frame; over the budget the trails take fewer points, back in full when it is low again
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
assert(found and found:find("ms a frame"), tostring(found))
run(3.5, 0.9); assert(NS.fx.lean, "over the budget: fewer points")
run(5, 0.1); assert(NS.fx.lean, "not back at once")
run(7, 0.1); assert(not NS.fx.lean, "back in full when it stays low")
io.write("T13 ok\n")
