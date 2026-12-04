-- the smooth strip of the paladin look: every corner it draws is a real number, whatever the mouse does and
-- whichever way this client can shade a piece
local function run(mode)
  dofile("tests/env.lua")
  function UnitClass() return "Paladin", "PALADIN" end
  local bad, calls, order = nil, { new = 0, old = 0, flat = 0 }, true
  local function chk(...) for i = 1, select("#", ...) do local v = select(i, ...); if type(v) == "number" and (v ~= v or v == math.huge or v == -math.huge) then bad = "not a number" end end end
  __methods.SetVertexOffset = function(s, i, x, y) chk(x, y) end
  __methods.SetPoint = function(s, p, rel, rp, x, y) chk(x, y) end
  __methods.SetSize = function(s, w, h) chk(w, h); if w <= 0 or h <= 0 then bad = "empty size" end end
  __methods.SetTexCoord = function(s, ...) chk(...) end
  __methods.SetVertexColor = function(s, r, g, b, a) chk(r, g, b, a); calls.flat = calls.flat + 1 end
  CreateColor = nil
  __methods.SetGradient = function() error("this client has no SetGradient") end
  __methods.SetGradientAlpha = function() error("this client has no SetGradientAlpha") end
  if mode == "new" then
    function CreateColor(r, g, b, a) return { r = r, g = g, b = b, a = a, SetRGBA = function(c, r2, g2, b2, a2) c.r, c.g, c.b, c.a = r2, g2, b2, a2 end } end
    __methods.SetGradient = function(s, o, lo, hi)
      assert(o == "VERTICAL" and type(lo) == "table" and type(hi) == "table"); chk(lo.r, lo.g, lo.b, lo.a, hi.r, hi.g, hi.b, hi.a)
      if lo.a < 0 or lo.a > 1.0001 or hi.a < 0 or hi.a > 1.0001 then bad = "alpha out of range" end
      calls.new = calls.new + 1
    end
  elseif mode == "old" then
    __methods.SetGradientAlpha = function(s, o, ...) assert(o == "VERTICAL" and select("#", ...) == 8); chk(...); calls.old = calls.old + 1 end
  end
  -- a mouse in whole pixels: rests, crawls, shakes, flicks, turns back on itself, circles in place, jumps across the screen
  local now, seed = 0, 12345
  local function rnd() seed = (seed * 1103515245 + 12345) % 2147483648; return seed / 2147483648 end
  local x, y, vx, vy, phase, left = 400, 300, 0, 0, 0, 0
  function GetCursorPosition()
    return math.floor(x + 0.5), math.floor(y + 0.5)
  end
  AureliaCursorDB = nil; LOAD("."); LOGIN()
  assert(NS.ActiveLook().key == "paladin")
  local host = AureliaCursorFrame
  for frame = 1, 6000 do
    local dt = (frame % 7 == 0) and 0.05 or (frame % 3 == 0) and 0.004 or 0.0166       -- hitches and very fast frames too
    now = now + dt
    left = left - dt
    if left <= 0 then phase, left = math.floor(rnd() * 7), 0.2 + rnd() * 1.2; vx, vy = (rnd() - 0.5) * 3000, (rnd() - 0.5) * 3000 end
    if phase == 0 then                                         -- rest
    elseif phase == 1 then x, y = x + vx * dt * 0.02, y + vy * dt * 0.02      -- crawl
    elseif phase == 2 then x, y = x + (rnd() - 0.5) * 4, y + (rnd() - 0.5) * 4        -- shake in place
    elseif phase == 3 then x, y = x + vx * dt, y + vy * dt                    -- flick
    elseif phase == 4 then x = x + ((frame % 6 < 3) and 40 or -40)            -- straight back over itself
    elseif phase == 5 then x, y = x + 12 * math.cos(now * 40), y + 12 * math.sin(now * 40)   -- tiny fast circles
    else if frame % 20 == 0 then x, y = rnd() * 1900, rnd() * 1000 end end     -- jumps
    x, y = math.max(0, math.min(1920, x)), math.max(0, math.min(1080, y))
    host._scripts.OnUpdate(host, dt)
    assert(not bad, mode .. ": " .. tostring(bad) .. " at frame " .. frame)
  end
  local g = NS.fx.gradients()
  if mode == "new" then assert(g == 1 and calls.new > 1000 and calls.old == 0, "shades with SetGradient")
  elseif mode == "old" then assert(g == 2 and calls.old > 1000 and calls.new == 0, "shades with SetGradientAlpha")
  else assert(g == false and calls.flat > 1000, "falls back to one colour per piece") end
  -- the look can be left and come back to
  NS.SetLook("fire"); FRAME_TICKS(50); NS.SetLook("paladin"); FRAME_TICKS(50)
  assert(not bad)
end
run("new"); run("old"); run("none")
io.write("T5 ok\n")
