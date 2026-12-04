-- every look, a wild mouse and wild clicking: nothing it draws is ever not a number, and nothing errors
dofile("tests/env.lua")
local bad
local function chk(...) for i = 1, select("#", ...) do local v = select(i, ...); if type(v) == "number" and (v ~= v or v == math.huge or v == -math.huge) then bad = "not a number" end end end
__methods.SetVertexOffset = function(s, i, x, y) chk(x, y) end
__methods.SetPoint = function(s, p, rel, rp, x, y) chk(x, y) end
__methods.SetSize = function(s, w, h) chk(w, h); if w and h and (w <= 0 or h <= 0) then bad = "empty size" end end
__methods.SetTexCoord = function(s, ...) chk(...) end
__methods.SetVertexColor = function(s, r, g, b, a) chk(r, g, b, a); if a and (a < -0.0001 or a > 1.0001) then bad = "alpha " .. a end end
local seed = 99
local function rnd() seed = (seed * 1103515245 + 12345) % 2147483648; return seed / 2147483648 end
local x, y, down = 400, 300, false
function GetCursorPosition() return math.floor(x + 0.5), math.floor(y + 0.5) end
function IsMouseButtonDown(b) return b == "LeftButton" and down end
AureliaCursorDB = nil; LOAD("."); LOGIN()
local host = AureliaCursorFrame
for _, key in ipairs(NS.order) do
  for _, scale in ipairs({ 0.5, 1, 2 }) do
    NS.GetDB().scale = scale; NS.SetLook(key)
    local vx, vy, left = 0, 0, 0
    for frame = 1, 2500 do
      local dt = (frame % 7 == 0) and 0.05 or (frame % 3 == 0) and 0.004 or 0.0166
      left = left - dt
      if left <= 0 then left = rnd(); vx, vy = (rnd() - 0.5) * 3000 * rnd(), (rnd() - 0.5) * 3000 * rnd() end
      x, y = math.max(0, math.min(1920, x + vx * dt)), math.max(0, math.min(1080, y + vy * dt))
      if rnd() < 0.08 then down = not down end
      host._scripts.OnUpdate(host, dt)
      assert(not bad, key .. " at scale " .. scale .. ": " .. tostring(bad) .. ", frame " .. frame)
    end
  end
end
-- steady frame rates: the trail's clock then ticks exactly on a frame now and then (0.12 drew one frame of nonsense there)
for _, key in ipairs(NS.order) do
  for _, fps in ipairs({ 30, 60, 144 }) do
    NS.GetDB().scale = 1; NS.SetLook(key)
    local tt = 0
    for frame = 1, fps * 12 do
      tt = tt + 1 / fps
      x, y = 700 + 500 * math.sin(tt * 2.1), 500 + 300 * math.cos(tt * 1.3)
      down = (frame % 90 < 4)
      host._scripts.OnUpdate(host, 1 / fps)
      assert(not bad, key .. " at " .. fps .. " fps: " .. tostring(bad) .. ", frame " .. frame)
    end
  end
end
io.write("T7 ok\n")
