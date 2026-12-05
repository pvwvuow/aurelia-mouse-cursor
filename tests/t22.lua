-- 1.2.3: a picture is put on the screen in one of two ways: by its middle and its size (as in 1.2.2), or by its four
-- corners, pinned to the screen or to the carrier. Which of the two is the cheaper one differs between game versions,
-- so it is measured when the game starts. Both ways must give the very same picture, for every look.
local DIR = DIR or "."
local st, clock
local price = { point = 0, size = 0, off = 0 }
local host, car, ev
local mx, my, down, asked = 600, 400, false, 0
local function boot(seed, force, noClock)
  dofile("tests/env.lua")
  st, clock, down, asked = {}, 0, false, 0
  local function S(s) local t = st[s]; if not t then t = { off = {}, w = 0, h = 0, n = 0 }; st[s] = t end return t end
  local rawPoint, rawSize, rawClear, rawAll, rawOff = __methods.SetPoint, __methods.SetSize, __methods.ClearAllPoints, __methods.SetAllPoints, __methods.SetVertexOffset
  __methods.SetPoint = function(s, p, rel, rp, x, y)
    local t = S(s)
    if t.all then t.bad = "a place given to a picture that is pinned" end
    t.pt = { p = p, rel = rel, rp = rp, x = x or 0, y = y or 0 }
    t.n = t.n + 1; clock = clock + price.point
    if rawPoint then return rawPoint(s, p, rel, rp, x, y) end
  end
  __methods.SetSize = function(s, w, h)
    local t = S(s); t.w, t.h = w, h; s._w, s._h = w, h
    t.n = t.n + 1; clock = clock + price.size
    if rawSize then return rawSize(s, w, h) end
  end
  __methods.ClearAllPoints = function(s)
    local t = S(s); t.pt, t.all = nil, nil
    if rawClear then return rawClear(s) end
  end
  __methods.SetAllPoints = function(s, rel)
    local t = S(s)
    if t.pt then t.bad = "pinned without letting go of its place first" end
    t.all = rel or "parent"
    if rawAll then return rawAll(s, rel) end
  end
  __methods.SetVertexOffset = function(s, i, x, y)
    S(s).off[i] = { x, y }; clock = clock + price.off
    if rawOff then return rawOff(s, i, x, y) end
  end
  if noClock then debugprofilestop = nil else function debugprofilestop() return clock end end
  function GetCursorPosition() return mx, my end
  function IsMouseButtonDown(b) asked = asked + 1; return b == "LeftButton" and down end
  UIParent._w, UIParent._h = 1366, 768
  math.randomseed(seed)
  AureliaCursorDB = nil; LOAD(DIR); LOGIN()
  host = AureliaCursorFrame; host._w, host._h = 1366, 768
  car, ev = NS.fx.carrier, EVENT_FRAME()
  if force then SlashCmdList.AURELIACURSOR("test place " .. force) end
end
local function said(cmd, word)
  PRINTED = {}; SlashCmdList.AURELIACURSOR(cmd)
  for _, l in ipairs(PRINTED) do if l:find(word, 1, true) then return l end end
end

-- 1. what is measured decides
price = { point = 0.002, size = 0.002, off = 0.0002 }; boot(1)
assert(NS.fx.pin == true, "corners are the cheap way in this game: every picture is put by its corners")
local line = said("status", "placing: ")
assert(line and line:find("by their corners", 1, true) and line:find("4.00", 1, true) and line:find("0.80", 1, true), "status tells it: " .. tostring(line))
price = { point = 0.3, size = 0.3, off = 0.3 }; boot(1)
assert(NS.fx.pin == false, "a place and a size are the cheap way in this game: as in 1.2.2")
line = said("status", "placing: ")
assert(line and line:find("by their middle", 1, true), "status tells it: " .. tostring(line))
line = said("test place corners", "placing: "); assert(NS.fx.pin == true and line:find("by their corners", 1, true), "by hand: corners")
line = said("test place middle", "placing: "); assert(NS.fx.pin == false and line:find("by their middle", 1, true), "by hand: middle")
SlashCmdList.AURELIACURSOR("test place corners"); SlashCmdList.AURELIACURSOR("test place auto"); assert(NS.fx.pin == false, "measured again")
price = { point = 2, size = 2, off = 2 }; boot(1); assert(NS.fx.pin == false, "four corners that cost as much as four places: by the middle")
price = { point = 0, size = 0, off = 0 }; boot(1); assert(NS.fx.pin == false, "a clock that does not move: by the middle")
boot(1, nil, true)
assert(NS.fx.pin == false, "a game that cannot measure: by the middle")
line = said("status", "placing: "); assert(line and line:find("could not be measured", 1, true), tostring(line))

-- 2. the same picture either way. Where every shown picture of a look really is on the screen is worked out from what
-- the game was asked (its place or what it is pinned to, its size, its four corners), on the same mouse path (a wide
-- swing, a rest, clicks, a long hold; at 144 frames a second and then at 60), with the same dice.
price = { point = 0, size = 0, off = 0 }
local function frame(i, dt)
  if i < 200 or i > 260 then
    mx = math.floor(683 + 380 * math.sin(i / 23) + 120 * math.sin(i / 7.3) + 0.5)
    my = math.floor(384 + 230 * math.cos(i / 31) + 80 * math.sin(i / 5.1) + 0.5)
  end
  if i == 60 or i == 130 or i == 300 then down = true; ev._scripts.OnEvent(ev, "GLOBAL_MOUSE_DOWN", "LeftButton") end
  if i == 61 or i == 133 or i == 390 then down = false; ev._scripts.OnEvent(ev, "GLOBAL_MOUSE_UP", "LeftButton") end
  host._scripts.OnUpdate(host, dt)
end
local function snap(look, key, i)
  local W, H = NS.fx.W, NS.fx.H
  local c = st[car].pt
  assert(c and c.p == "CENTER" and c.rel == host and c.rp == "BOTTOMLEFT", "the carrier hangs on the screen")
  local out = {}
  for k, tx in ipairs(look.textures) do
    local t = st[tx]
    if tx._shown and not (t and (t.all or t.pt)) then
      out[k] = 0                                     -- shown before it was first placed (a mote just thrown): nothing to see yet
    elseif tx._shown then
      assert(not t.bad, key .. ": picture " .. k .. ": " .. tostring(t.bad))
      local l, b, r, top
      if t.all then
        if t.all == host then l, b, r, top = 0, 0, W, H
        elseif t.all == car then
          assert(math.abs(st[car].w - W) < 0.01 and math.abs(st[car].h - H) < 0.01, "the carrier is as big as the screen")
          l, b = c.x - W / 2, c.y - H / 2; r, top = l + W, b + H
        else error(key .. ": picture " .. k .. " is pinned to something else") end
      else
        local p = t.pt
        assert(p and p.p == "CENTER", key .. ": picture " .. k .. " has no place (frame " .. i .. ")")
        local x, y = p.x, p.y
        if p.rel == car then assert(p.rp == "CENTER"); x, y = x + c.x, y + c.y
        else assert(p.rel == host and p.rp == "BOTTOMLEFT", key .. ": picture " .. k .. " hangs on something else") end
        l, r, b, top = x - t.w / 2, x + t.w / 2, y - t.h / 2, y + t.h / 2
      end
      local o = t.off
      local function ox(n) return o[n] and o[n][1] or 0 end
      local function oy(n) return o[n] and o[n][2] or 0 end
      out[k] = { l + ox(1), top + oy(1), l + ox(2), b + oy(2), r + ox(3), top + oy(3), r + ox(4), b + oy(4) }
    else
      out[k] = false
    end
  end
  return out
end
local function play(key, force)
  boot(7, force)
  NS.SetLook(key)
  local look = NS.looks[key]
  assert(NS.fx.pin == (force == "corners"))
  local shots = {}
  for i = 1, 520 do
    frame(i, i <= 300 and 1 / 144 or 1 / 60)
    if i > 12 and i % 3 == 0 then shots[#shots + 1] = snap(look, key, i) end
    if i == 40 then for _, tx in ipairs(look.textures) do if st[tx] then st[tx].n = 0 end end end
  end
  local placed = 0
  for _, tx in ipairs(look.textures) do if st[tx] then placed = placed + st[tx].n end end
  return shots, placed, #look.textures
end
boot(1)
local order = {}
for _, k in ipairs(NS.order) do order[#order + 1] = k end
assert(#order == 17, "17 looks")
local worstAll, middleCalls, seenAll = 0, 0, 0
for _, key in ipairs(order) do
  local a, na, count = play(key, nil)
  local b, nb = play(key, "corners")
  assert(#a == #b and #a > 100)
  local worst, seen = 0, 0
  for s = 1, #a do
    for k = 1, count do
      local p, q = a[s][k], b[s][k]
      assert(type(p) == type(q), key .. ": picture " .. k .. " is shown in one of the two ways only (shot " .. s .. ")")
      if type(p) == "table" then
        seen = seen + 1
        for i = 1, 8 do
          local d = math.abs(p[i] - q[i])
          if d > worst then worst = d end
          assert(d < 0.12, string.format("%s: picture %d, shot %d: corner at %.3f by its middle, at %.3f by its corners", key, k, s, p[i], q[i]))
        end
      end
    end
  end
  assert(seen > 300, key .. ": pictures were on the screen: " .. seen)
  assert(nb == 0, key .. ": put by their corners, no picture is given a place or a size: " .. nb)
  middleCalls, seenAll = middleCalls + na, seenAll + seen
  if worst > worstAll then worstAll = worst end
end
assert(middleCalls > 5000, "by their middle they are given places and sizes: " .. middleCalls)
io.write(string.format("T22 same picture either way: %d pictures compared, furthest apart %.3f; %d places and sizes by the middle, none by the corners\n", seenAll, worstAll, middleCalls))

-- 3. a game that tells of its mouse buttons itself is asked for them on every eighth frame only, and that still puts
-- right a button whose letting go it did not tell of
boot(3)
for i = 1, 40 do frame(1000 + i, 1 / 60) end
assert(asked >= 80, "before the game has told of a button it is asked on every frame: " .. asked)
down = true; ev._scripts.OnEvent(ev, "GLOBAL_MOUSE_DOWN", "LeftButton")
asked = 0
for i = 1, 80 do frame(1100 + i, 1 / 60) end
assert(asked >= 16 and asked <= 30, "then on every eighth frame: " .. asked)
assert(NS.ButtonReport():find("held now: 1", 1, true), "the button is held: " .. NS.ButtonReport())
down = false                                         -- let go, and the game does not tell
for i = 1, 10 do frame(1200 + i, 1 / 60) end
assert(NS.ButtonReport():find("held now: 0", 1, true), "found out within ten frames: " .. NS.ButtonReport())
io.write("T22 ok\n")
