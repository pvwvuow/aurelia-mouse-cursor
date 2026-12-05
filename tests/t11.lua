-- 0.16: fewer game calls for the same picture, and the effect is drawn above everything
-- 1.2.2: a picture that only moves is moved by its middle (one call); one whose form keeps changing, and every piece
-- of a trail, is pinned to the screen and only its corners are moved
dofile("tests/env.lua")
local DIR = DIR or "."
local n, per = {}, {}
local function count(name, also)
  return function(s, ...)
    n[name] = (n[name] or 0) + 1
    local p = per[s]; if not p then p = {}; per[s] = p end
    p[name] = (p[name] or 0) + 1
    if also then also(s, ...) end
  end
end
local level, strata = {}, {}
__methods.SetFrameLevel = function(s, l) if l > (MAXLEVEL or 10000) then error("too high") end; level[s] = l end
__methods.SetFrameStrata = function(s, x) strata[s] = x end
__methods.SetPoint = count("SetPoint", function(s, p, rel, rp, x, y) rawset(s, "_at", { p, rel, rp, x, y }) end)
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
local function run(frames) n, per = {}, {}; for i = 1, frames do now = now + 1 / 60; host._scripts.OnUpdate(host, 1 / 60) end end
local PLACE = { "SetPoint", "SetSize", "SetVertexOffset", "ClearAllPoints", "SetAllPoints" }
local function placing(t) local s = 0; for _, k in ipairs(PLACE) do s = s + (t[k] or 0) end return s end

-- above tooltips and help windows: the top strata and its highest level
assert(strata[host] == "TOOLTIP" and level[host] == 10000, "level " .. tostring(level[host]))

-- 1. the Hunter's sight never turns: its dot and its arrowheads are moved by their middle, one call each a frame
NS.SetLook("hunter"); run(120)
run(120)
local H = NS.looks.hunter
local function named(file) local t = {}; for _, tx in ipairs(H.textures) do if tx._file and tx._file:find(file, 1, true) then t[#t + 1] = tx end end return t end
local dot = named("\\dot.tga")[1]
local d = per[dot] or {}
assert(dot and dot._shown and (d.SetPoint or 0) >= 100, "the dot is moved every frame: " .. tostring(d.SetPoint))
assert((d.SetVertexOffset or 0) == 0 and (d.SetSize or 0) == 0 and (d.ClearAllPoints or 0) == 0 and (d.SetAllPoints or 0) == 0,
  "and nothing else is asked for it: " .. placing(d) - (d.SetPoint or 0))
local at = rawget(dot, "_at")
assert(at[1] == "CENTER" and at[2] == host and at[3] == "BOTTOMLEFT" and math.abs(at[4] - NS.fx.cx) < 0.05 and math.abs(at[5] - NS.fx.cy) < 0.05,
  "it sits on the cursor: " .. at[4] .. "," .. at[5] .. " / " .. NS.fx.cx .. "," .. NS.fx.cy)
local heads = named("\\hunt_chev.tga")
assert(#heads == 4, "four arrowheads")
for _, a in ipairs(heads) do
  local c = per[a] or {}
  assert(a._shown and (c.SetPoint or 0) >= 100 and (c.SetVertexOffset or 0) == 0 and (c.SetSize or 0) == 0,
    "an arrowhead keeps its angle: moved by its middle only: " .. tostring(c.SetPoint) .. " " .. tostring(c.SetVertexOffset) .. " " .. tostring(c.SetSize))
end
assert((n.ClearAllPoints or 0) <= 2, "settled: the pictures keep their way: " .. tostring(n.ClearAllPoints))
local fast = placing(n)
SlashCmdList.AURELIACURSOR("draw box"); run(120)
local box = placing(n)
assert(fast < box * 0.4, "far fewer game calls than a new place, size and corners every time: " .. fast .. " against " .. box)
SlashCmdList.AURELIACURSOR("draw fast"); run(10)
d = per[dot] or {}
assert((d.ClearAllPoints or 0) == 1 and (d.SetPoint or 0) >= 8 and rawget(dot, "_at")[1] == "CENTER", "back from box: anchored by its middle again")

-- 2. Blood: its trail is pinned, the corners are what moves there
NS.SetLook("blood"); run(120)
run(120)
assert((n.ClearAllPoints or 0) < 120, "a picture seldom changes its way: " .. tostring(n.ClearAllPoints))
local tr = NS.looks.blood.trails[1]
local pinned = 0
for i = 1, tr.c.segs do if tr.under[i].pinned or tr.over[i].pinned then pinned = pinned + 1 end end
assert(pinned >= 4, "the trail's pieces are pinned to the screen: " .. pinned)
assert((n.SetVertexOffset or 0) > 120 * 10, "and their corners are what moves: " .. tostring(n.SetVertexOffset))
assert((n.Show or 0) + (n.Hide or 0) < 120 * 12, "Show and Hide only when something changes: " .. ((n.Show or 0) + (n.Hide or 0)))
-- a pinned corner is measured from the screen's corners: upper left of a piece is (x, y - height of the screen)
host._h = 1000; offs = {}; run(2)
local seen = 0
for i = 1, tr.c.segs do
  for _, tx in ipairs({ tr.under[i], tr.over[i] }) do
    local o = offs[tx]
    if tx._shown and o and o[1] and o[2] then
      assert(math.abs((o[1][2] + 1000) - o[2][2]) < 80, "a pinned piece follows a new screen size: " .. o[1][2] .. " " .. o[2][2])
      seen = seen + 1
    end
  end
end
assert(seen > 0, "pieces were drawn after the screen changed size")
host._h = 768
-- the older way, on request, and back
SlashCmdList.AURELIACURSOR("draw box"); assert(NS.GetDB().draw == "box"); run(60)
assert(n.SetPoint > 60 * 40 and n.SetSize == n.SetPoint, "box: a place and a size every time")
SlashCmdList.AURELIACURSOR("draw fast"); run(3)
assert((n.SetAllPoints or 0) > 0, "pinned again"); run(60)
assert((n.SetAllPoints or 0) < 30, "and it settles: " .. tostring(n.SetAllPoints))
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
