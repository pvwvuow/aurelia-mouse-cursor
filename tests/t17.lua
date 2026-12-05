-- 0.28: parts of a cursor can be switched off one by one; what is off is never drawn and costs nothing; it is saved
dofile("tests/env.lua")
local now, down = 0, false
function GetCursorPosition() local q = now; return math.floor(600 + 400 * math.sin(q * 2.3) + 0.5), math.floor(400 + 250 * math.cos(q * 1.7) + 0.5) end
function IsMouseButtonDown(b) return b == "LeftButton" and down end
AureliaCursorDB = nil; LOAD("."); LOGIN()
local host = AureliaCursorFrame
local fr = 0
local function run(n) for i = 1, n do fr = fr + 1; now = now + 1 / 60; down = (fr % 40) < 3 or (fr % 300) > 200; host._scripts.OnUpdate(host, 1 / 60) end end
local function shownByPart(l)
  local c = {}
  for _, tx in ipairs(l.textures) do if tx.on then local p = tx.part or "-"; c[p] = (c[p] or 0) + 1 end end
  return c
end
local total = 0
for _, key in ipairs(NS.order) do
  local l = NS.looks[key]
  assert(type(l.parts) == "table" and #l.parts >= 3 and #l.parts <= 7, key .. ": three to seven parts")
  NS.SetLook(key); run(30)
  local names, seen = {}, {}
  for _, tx in ipairs(l.textures) do if tx.part then seen[tx.part] = (seen[tx.part] or 0) + 1 end end
  for _, tr in ipairs(l.trails) do if tr.part then seen[tr.part] = (seen[tr.part] or 0) + 1 end end
  local logic = { shaman = { arcs = true, bolt = true }, warlock = { tendrils = true } }
  for _, p in ipairs(l.parts) do
    assert(type(p[1]) == "string" and type(p[2]) == "string" and #p[2] <= 34, key .. ": a part has a key and a short name: " .. tostring(p[2]))
    assert(not names[p[1]], key .. ": no part twice"); names[p[1]] = true
    assert(seen[p[1]] or (logic[key] and logic[key][p[1]]), key .. ": part " .. p[1] .. " has pictures")
  end
  for p in pairs(seen) do assert(names[p], key .. ": pictures of a part that is not listed: " .. p) end
  -- everything on: every listed part is seen at some time
  local ever = {}
  for _ = 1, 30 do run(40); for p in pairs(shownByPart(l)) do ever[p] = true end end
  for _, p in ipairs(l.parts) do assert(ever[p[1]] or (logic[key] and logic[key][p[1]]), key .. ": part " .. p[1] .. " is never shown") end
  assert(ever["-"] or (key == "warrior" and ever.blade), key .. ": something is always there (the click point)")
  -- each part off alone: it is never shown, the others still are
  for _, p in ipairs(l.parts) do
    NS.SetPart(key, p[1], false)
    assert(not NS.PartOn(key, p[1]) and AureliaCursorDB.off[key][p[1]] == true, "saved")
    local ev = {}
    for _ = 1, 20 do run(40); for q in pairs(shownByPart(l)) do ev[q] = true end end
    assert(not ev[p[1]], key .. ": part " .. p[1] .. " is off and still drawn")
    assert(ev["-"] or (key == "warrior" and ev.blade), key .. ": the click point is still there without " .. p[1])
    NS.SetPart(key, p[1], true)
    assert(NS.PartOn(key, p[1]) and (AureliaCursorDB.off[key] == nil or AureliaCursorDB.off[key][p[1]] == nil), "back on")
    total = total + 1
  end
  -- all off: only what belongs to no part is left, and nothing errors
  for _, p in ipairs(l.parts) do NS.SetPart(key, p[1], false) end
  run(400)
  local c = shownByPart(l); local n = 0
  for q, v in pairs(c) do if q ~= "-" then error(key .. ": " .. q .. " drawn with all parts off") end n = n + v end
  assert(n >= 1 and n <= 12, key .. ": all off leaves the click point and a little light: " .. n)
  for _, p in ipairs(l.parts) do NS.SetPart(key, p[1], true) end
end
-- fewer game calls with parts off
local calls = 0
local raw = __methods.SetVertexOffset
__methods.SetVertexOffset = function(...) calls = calls + 1; return raw(...) end
-- 1.2.0 keeps the game's method on each picture: hand them the counting one
for _, l in pairs(NS.looks) do for _, tx in ipairs(l.textures or {}) do tx.rawCorner = nil end end
NS.SetLook("paladin"); run(120); calls = 0; run(300); local full = calls
NS.SetPart("paladin", "wing", false); NS.SetPart("paladin", "trail", false); NS.SetPart("paladin", "motes", false)
run(120); calls = 0; run(300); local less = calls
assert(less < full * 0.6, "parts that are off cost nothing: " .. full .. " -> " .. less)
-- the reset brings every part back
NS.ResetAll(); assert(next(AureliaCursorDB.off) == nil and NS.PartOn("paladin", "wing"))
io.write("T17 ok (" .. total .. " parts)\n")
