-- the trail's clock ticking exactly on a frame: from a fresh start, at 60 frames a second, a 0.7 second trail
-- of 28 pieces hits it at 0.2333 s. 0.13 drew one frame of nonsense there (the root of a number a hair under zero).
local DIR = DIR or "."
dofile("tests/env.lua")
local bad
local function chk(...) for i = 1, select("#", ...) do local v = select(i, ...); if type(v) == "number" and (v ~= v or v == math.huge or v == -math.huge) then bad = true end end end
__methods.SetVertexOffset = function(s, i, x, y) chk(x, y) end
local now = 0
function GetCursorPosition() return math.floor(200 + 400 * now + 0.5), math.floor(300 + 60 * math.sin(now * 5) + 0.5) end
AureliaCursorDB = nil; LOAD(DIR); LOGIN()
local host = AureliaCursorFrame
local hits = 0
for _, key in ipairs({ "magefrost", "fire", "blood", "paladin", "frost" }) do
  NS.SetLook(key)
  for frame = 1, 600 do
    now = now + 1 / 60
    host._scripts.OnUpdate(host, 1 / 60)
    if bad then hits = hits + 1; bad = nil end
  end
end
if EXPECT_BAD then assert(hits > 0, "the old code should fail here") else assert(hits == 0, "frames with a number that is no number: " .. hits) end
io.write("T8 ok\n")
