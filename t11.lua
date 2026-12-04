-- 0.16: fewer game calls for the same picture, and the effect is drawn above everything
dofile("tests/env.lua")
local DIR = DIR or "."
local n = {}
local function count(name, also) return function(s, ...) n[name] = (n[name] or 0) + 1; if also then also(s, ...) end end end
local level, strata = {}, {}
__methods.SetFrameLevel = function(s, l) if l > (MAXLEVEL or 10000) then error("too high") end; level[s] = l end
__methods.SetFrameStrata = function(s, x) strata[s] = x end
__methods.SetPoint = count("SetPoint")
__methods.SetSize = count("SetSize", function(s, w, h) s._w, s._h = w, h end)
__methods.ClearAllPoints = count("ClearAllPoints")
__methods.SetAllPoints = count("SetAllPoints")
local offs = {}
__methods.SetTexture = function(s, f) s._file = f end
__methods.SetVertexOffset = count("SetVertexOffset", function(s, i, x, y) offs[s] = offs[s] or {}; offs[s][i] = { x, y } end)
local rawShow, rawHide = __methods.Show, __methods.Hide
__methods.Show = count("Show", rawShow); __methods.Hide = count("Hide", rawHide)
local now = 0
function GetCursorPosition() return math.floor(600 + 300 * math.sin(now * 3) + 0.5), math.floor(400 + 200 * math.cos(now * 2) + 0.5) end
UIParent._w, UIParent._h = 1366, 768
AureliaCursorDB = nil; LOAD(DIR); LOGIN()
local host = AureliaCursorFrame
host._w, host._h = 1366, 768
local function run(frames) n = {}; for i = 1, frames do now = now + 1 / 60; host._scripts.OnUpdate(host, 1 / 60) end end

-- above tooltips and help windows: the top strata and its highest level
assert(strata[host] == "TOOLTIP" and level[host] == 10000, "level " .. tostring(level[host]))

NS.SetLook("blood"); run(120)
-- the fast way: no new place or size for a picture once it is pinned, and no Show for one that is shown
run(120)
assert((n.SetPoint or 0) == 0 and (n.SetSize or 0) == 0, "no place or size calls: " .. tostring(n.SetPoint) .. " " .. tostring(n.SetSize))
assert((n.ClearAllPoints or 0) == (n.SetAllPoints or 0) and (n.SetAllPoints or 0) < 60, "a picture is pinned once, when it is first used")
assert(n.SetVertexOffset > 120 * 40, "the corners are what moves")
assert((n.Show or 0) + (n.Hide or 0) < 120 * 12, "Show and Hide only when something changes: " .. ((n.Show or 0) + (n.Hide or 0)))
-- the corners are measured from the screen's corners: upper left of a picture is (x, y - height of the screen)
host._h = 1000; run(2)
local dot
for tx, o in pairs(offs) do if tx._file and tx._file:find("dot.tga", 1, true) and tx._shown then dot = o end end
local cx, cy = GetCursorPosition()
assert(dot and math.abs((dot[1][2] + 1000) - (dot[2][2])) < 40 and math.abs(dot[2][2] - cy) < 20, "the click point follows a new screen size")
host._h = 768
-- the older way, on request, and back
SlashCmdList.AURELIACURSOR("draw box"); assert(NS.GetDB().draw == "box"); run(60)
assert(n.SetPoint > 60 * 40 and n.SetSize == n.SetPoint, "box: a place and a size every time")
SlashCmdList.AURELIACURSOR("draw fast"); run(3)
assert(n.SetAllPoints > 20, "pinned again"); run(60)
assert((n.SetPoint or 0) == 0 and (n.SetAllPoints or 0) < 30)
-- a hidden look costs next to nothing
function IsMouselooking() return true end
run(60); run(60)
local total = 0; for _, v in pairs(n) do total = total + v end
assert(total == 0, "nothing is asked of the game while the look is away: " .. total)
function IsMouselooking() return false end
-- kept through a reload
AureliaCursorDB.draw = "box"; LOAD(DIR); LOGIN(); host = AureliaCursorFrame; host._w, host._h = 1366, 768
NS.SetLook("fire"); run(30); assert(n.SetPoint > 100)
-- a game version whose frames do not go that high
MAXLEVEL = 129; level = {}
AureliaCursorDB = nil; LOAD(DIR); LOGIN(); assert(level[AureliaCursorFrame] == 129, "level " .. tostring(level[AureliaCursorFrame]))
io.write("T11 ok\n")
