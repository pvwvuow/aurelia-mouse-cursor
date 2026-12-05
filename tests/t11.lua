-- 0.16: fewer game calls for the same picture, and the effect is drawn above everything
-- 1.2.2: a picture that only moves is moved by its middle (one call); one whose form keeps changing, and every piece
-- of a trail, is pinned to the screen and only its corners are moved
-- 1.2.3: the pieces that belong to the cursor ride on a carrier that is put on the mouse once a frame; the first piece
-- of a trail is stretched to the mouse on the frames the look is not drawn on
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

-- 1. the Hunter's sight never turns. Its dot and its arrowheads belong to the cursor: they ride on the carrier, which
-- is put on the mouse once a frame. The dot itself is then not moved at all, an arrowhead only when it spreads.
NS.SetLook("hunter"); run(120)
run(120)
local H = NS.looks.hunter
local car = NS.fx.carrier
local function named(file) local t = {}; for _, tx in ipairs(H.textures) do if tx._file and tx._file:find(file, 1, true) then t[#t + 1] = tx end end return t end
local dot = named("\\dot.tga")[1]
local d = per[dot] or {}
local cc = per[car] or {}
assert(car and (cc.SetPoint or 0) >= 100 and placing(cc) == cc.SetPoint, "the carrier is put on the mouse every frame, and that is all: " .. tostring(cc.SetPoint) .. " " .. placing(cc))
local cat = rawget(car, "_at")
assert(cat[1] == "CENTER" and cat[2] == host and cat[3] == "BOTTOMLEFT" and math.abs(cat[4] - NS.fx.cx) < 0.05 and math.abs(cat[5] - NS.fx.cy) < 0.05,
  "it sits on the cursor: " .. cat[4] .. "," .. cat[5] .. " / " .. NS.fx.cx .. "," .. NS.fx.cy)
assert(dot and dot._shown and placing(d) == 0, "the dot rides on it: nothing is asked for the dot itself: " .. placing(d))
local at = rawget(dot, "_at")
assert(at[1] == "CENTER" and at[2] == car and at[3] == "CENTER" and math.abs(at[4]) < 0.05 and math.abs(at[5]) < 0.05,
  "the dot hangs in the middle of the carrier: " .. tostring(at[4]) .. "," .. tostring(at[5]))
local heads = named("\\hunt_chev.tga")
assert(#heads == 4, "four arrowheads")
for _, a in ipairs(heads) do
  local c = per[a] or {}
  assert(a._shown and rawget(a, "_at")[2] == car and (c.SetVertexOffset or 0) == 0 and (c.SetSize or 0) == 0 and (c.ClearAllPoints or 0) == 0,
    "an arrowhead keeps its angle and rides on the carrier: " .. tostring(c.SetPoint) .. " " .. tostring(c.SetVertexOffset) .. " " .. tostring(c.SetSize))
end
assert((n.ClearAllPoints or 0) <= 2, "settled: the pictures keep their way: " .. tostring(n.ClearAllPoints))
local fast = placing(n)
SlashCmdList.AURELIACURSOR("draw box"); run(120)
local box = placing(n)
assert(fast < box * 0.4, "far fewer game calls than a new place, size and corners every time: " .. fast .. " against " .. box)
SlashCmdList.AURELIACURSOR("draw fast"); run(10)
d = per[dot] or {}
assert((d.ClearAllPoints or 0) == 1 and (d.SetPoint or 0) >= 1 and rawget(dot, "_at")[1] == "CENTER" and rawget(dot, "_at")[2] == car, "back from box: on the carrier again")
-- 1.2.3: at 144 frames a second the look is drawn on every second frame, but its own pieces are at the mouse on every one
local function run144(frames) n, per = {}, {}; for i = 1, frames do now = now + 1 / 144; host._scripts.OnUpdate(host, 1 / 144) end end
local drawn, hup = 0, H.Update
H.Update = function(...) drawn = drawn + 1; return hup(...) end
run144(300); drawn = 0; run144(144)
assert(drawn >= 68 and drawn <= 76, "at 144 frames a second: about 60 drawings a second: " .. drawn)
cc = per[car] or {}
assert((cc.SetPoint or 0) >= 110, "the carrier is on the mouse on every frame all the same: " .. tostring(cc.SetPoint))
assert(placing(per[dot] or {}) == 0, "and the dot with it, for nothing: " .. placing(per[dot] or {}))
H.Update = hup
run(30)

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
-- 1.2.3: on the frames the look is not drawn on, the first piece of the trail is stretched to the mouse all the same
do
  local B = NS.looks.blood
  local bdrawn, bup = 0, B.Update
  B.Update = function(...) bdrawn = bdrawn + 1; return bup(...) end
  local seenTrail, late = 0, 0
  for i = 1, 144 * 3 do
    now = now + 1 / 144; host._scripts.OnUpdate(host, 1 / 144)
    if i > 144 and tr.shown > 0 then
      seenTrail = seenTrail + 1
      local cat2 = rawget(car, "_at")
      if math.abs(tr.x[0] - cat2[4]) > 0.05 or math.abs(tr.y[0] - cat2[5]) > 0.05 then late = late + 1 end
    end
  end
  B.Update = bup
  assert(bdrawn >= 200 and bdrawn <= 230, "Blood at 144 frames a second: drawn on every second frame: " .. bdrawn)
  assert(seenTrail >= 150 and late == 0, "the trail starts at the mouse on every frame: " .. late .. " of " .. seenTrail .. " late")
  run(30)
end
-- a pinned corner is measured from the screen's corners: upper left of a piece is (x, y - height of the screen)
-- (1.2.3: the size of the screen is asked for four times a second, not on every frame)
host._h = 1000; offs = {}; run(20)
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
assert(n.SetPoint > 60 * 20 and n.SetSize == n.SetPoint, "box: a place and a size every time: " .. tostring(n.SetPoint) .. " " .. tostring(n.SetSize))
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
