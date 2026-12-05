-- 1.2.1: a part that is switched off is not worked out at all (not just hidden), and switched on again it starts
-- from nothing: no trail along the path it missed, no particles that kept flying while it was off
local DIR = "."
dofile("tests/env.lua")
local now, mx, my = 0, 600, 400
function GetCursorPosition() return mx, my end
AureliaCursorDB = nil; LOAD(DIR); LOGIN()
local host = AureliaCursorFrame
local fx = NS.fx
local work = 0                          -- drawing calls made for pictures that are switched off
for k, f in pairs(fx) do
  if type(f) == "function" and k ~= "new" and k ~= "part" and k ~= "newTrail" then
    fx[k] = function(tx, ...) if type(tx) == "table" and tx.off then work = work + 1 end return f(tx, ...) end
  end
end
local ev = EVENT_FRAME()
local function click() ev._scripts.OnEvent(ev, "GLOBAL_MOUSE_DOWN", "LeftButton"); ev._scripts.OnEvent(ev, "GLOBAL_MOUSE_UP", "LeftButton") end
local function run(n, still)
  for i = 1, n do
    now = now + 1 / 60
    if not still then mx, my = math.floor(600 + 300 * math.sin(now * 2.1) + 0.5), math.floor(400 + 200 * math.cos(now * 1.6) + 0.5) end
    host._scripts.OnUpdate(host, 1 / 60)
    if i % 45 == 0 then click() end
  end
end
local n = 0
local function ok(c, msg) assert(c, msg); n = n + 1 end
local keys = {} for k in pairs(NS.looks) do keys[#keys + 1] = k end table.sort(keys)
for _, key in ipairs(keys) do
  local l = NS.looks[key]
  NS.SetLook(key); run(90)
  -- everything off: next to no work is done for what is off
  for _, p in ipairs(l.parts) do NS.SetPart(key, p[1], false) end
  run(60); work = 0; run(300)
  ok(work / 300 <= 12, key .. ": all parts off, still worked on: " .. string.format("%.1f", work / 300) .. " a frame")
  for _, p in ipairs(l.parts) do NS.SetPart(key, p[1], true) end
  -- a trail switched on again starts at the cursor: not along the path it missed
  for _, tr in ipairs(l.trails or {}) do
    NS.SetPart(key, tr.part, false); run(120)
    NS.SetPart(key, tr.part, true)
    run(1)
    ok((tr.len or 0) < 30, key .. ": trail on again: " .. string.format("%.0f", tr.len or 0) .. " long after one frame")
    run(60)
    ok((tr.len or 0) > 10, key .. ": and then it grows as before: " .. string.format("%.0f", tr.len or 0))
  end
end
-- particles: nothing that kept flying while the part was off is there when it comes back (Monk's mist, Paladin's motes)
for _, c in ipairs({ { "monk", "mist" }, { "paladin", "motes" }, { "druid", "falls" }, { "fire", "embers" } }) do
  local key, part = c[1], c[2]
  local l = NS.looks[key]
  NS.SetLook(key); run(120)
  local function shown() local s = 0; for _, tx in ipairs(l.textures) do if tx.part == part and tx._shown then s = s + 1 end end; return s end
  local before = 0; for i = 1, 30 do run(1); before = math.max(before, shown()) end
  ok(before > 0, key .. " " .. part .. ": drawn while on")
  NS.SetPart(key, part, false); run(120)
  NS.SetPart(key, part, true)
  ok(shown() == 0, key .. " " .. part .. ": nothing left over at the moment it is switched on: " .. shown())
  run(1)
  ok(shown() <= 3, key .. " " .. part .. ": one frame later only what was just made: " .. shown())
end
io.write("T21 ", n, " ok\n")
