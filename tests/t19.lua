-- 1.1.0: catch up with the mouse, the star where the cursor comes back after a camera turn, shake to find, the nap
-- while the cursor is off, and that the three new settings are kept like every other one
local DIR = "."
local mx, my, looking, combat = 600, 400, false, false
local reads = 0
local function boot(db)
  ABSENT = nil
  dofile("tests/env.lua")
  function UnitClass() return "Hunter", "HUNTER" end
  function UnitAffectingCombat() return combat end
  function IsMouselooking() return looking end
  function GetCursorPosition() reads = reads + 1; return mx, my end
  __methods.SetPoint = function(s, ...) local t = rawget(s, "_points") or {}; rawset(s, "_points", t); t[#t + 1] = { ... } end
  __methods.ClearAllPoints = function(s) rawset(s, "_points", {}) end
  AureliaCursorSettings = nil; AureliaCursorMinimapButton = nil
  AureliaCursorDB = db; LOAD(DIR); LOGIN()
  return NS.GetDB(), AureliaCursorFrame
end
local function tick(host, n, dt) for i = 1, n do host._scripts.OnUpdate(host, dt or 1 / 60) end end
local function fire(event)
  for i = 1, #ALL do
    local f = ALL[i]
    if rawget(f, "_events") and f._events[event] and f._scripts.OnEvent then f._scripts.OnEvent(f, event) end
  end
end
local n = 0
local function ok(c, msg) assert(c, msg); n = n + 1 end

-- 1. catch up: on the move the cursor is drawn ahead by 3/4 of the last frame's step, at rest exactly on the mouse
local DB, host = boot(nil)
ok(DB.lead == true and DB.markReturn == true and DB.shakeFind == true, "the three new settings start on")
NS.SetLook("hunter"); tick(host, 60)
for i = 1, 30 do mx = mx + 8; tick(host, 1) end
ok(math.abs(NS.fx.cx - (mx + 6)) < 0.01 and math.abs(NS.fx.cy - my) < 0.01, "ahead by 6 of a step of 8: " .. NS.fx.cx - mx)
tick(host, 2)
ok(NS.fx.cx == mx and NS.fx.cy == my, "the mouse stopped: exactly on it")
mx = mx + 400; tick(host, 1)
ok(NS.fx.cx == mx, "a jump (a new screen, the mouse let go far away) is not pushed further")
DB.lead = false
for i = 1, 10 do mx = mx - 8; tick(host, 1) end
ok(NS.fx.cx == mx, "catch up off: exactly on the mouse while it moves")
DB.lead = true

-- 2. the star where the cursor comes back
local function markFrame()
  for i = #ALL, 1, -1 do
    local f = ALL[i]
    if rawget(f, "_points") then
      for _, p in ipairs(f._points) do if p[1] == "CENTER" and p[3] == "BOTTOMLEFT" and p[2] == UIParent then return f end end
    end
  end
end
mx, my = 500, 300; tick(host, 10)
looking = true; tick(host, 6)                    -- a tenth of a second: a right click, not a camera turn
local m = markFrame()
ok(not (m and m._shown), "a quick right click shows no star")
looking = false; tick(host, 10)
looking = true; mx, my = 960, 540; tick(host, 30)    -- the game may move the hidden mouse while the camera turns
m = markFrame()
ok(m and m._shown, "half a second of turning: the star is up")
local p = m._points[#m._points]
ok(p[4] == 500 and p[5] == 300, "at the place the cursor was when the turn began: " .. tostring(p[4]) .. "," .. tostring(p[5]))
ok(m._alpha > 0.5, "and it is seen: " .. m._alpha)
looking = false; mx, my = 500, 300; tick(host, 40)
ok(not m._shown, "let go: the star is gone")
DB.markReturn = false; looking = true; tick(host, 40)
ok(not m._shown, "switched off: no star")
looking = false; DB.markReturn = true; tick(host, 30)

-- 3. shake to find
local base = NS.fx.scale
ok(base == DB.scale, "no swell at rest")
for i = 1, 3 do mx = mx + 3; tick(host, 4); mx = mx - 3; tick(host, 4) end   -- a little wobble is not a shake
ok(NS.fx.scale == DB.scale, "a small wobble does not swell it")
local swelled, ringSeen = 0, false
for k = 1, 6 do
  for i = 1, 6 do mx = mx + ((k % 2 == 1) and 12 or -12); tick(host, 1); swelled = math.max(swelled, NS.fx.scale) end
end
for i = 1, 20 do tick(host, 1); swelled = math.max(swelled, NS.fx.scale) end
ok(swelled > DB.scale * 1.5, "a quick shake swells the cursor: " .. swelled)
tick(host, 120)
ok(NS.fx.scale == DB.scale, "and it settles again")
DB.shakeFind = false; swelled = 0
for k = 1, 8 do for i = 1, 6 do mx = mx + ((k % 2 == 1) and 12 or -12); tick(host, 1); swelled = math.max(swelled, NS.fx.scale) end end
ok(swelled == DB.scale, "switched off: no swell")
DB.shakeFind = true

-- 4. the nap: switched off, the mouse is read five times a second, not sixty; combat and the window wake it
tick(host, 60)
DB.enabled = false; tick(host, 60)               -- fades out first
reads = 0; tick(host, 60)
ok(reads >= 4 and reads <= 6, "switched off: about five looks a second, not sixty: " .. reads)
DB.enabled = true; DB.combatOnly = true; tick(host, 30)
reads = 0; tick(host, 60)
ok(reads <= 6, "only in combat, out of combat: napping too: " .. reads)
combat = true; fire("PLAYER_REGEN_DISABLED"); reads = 0; tick(host, 1)
ok(reads == 1, "combat wakes it at once")
tick(host, 40)
ok(host._alpha > 0.9, "and the cursor is back")
reads = 0; tick(host, 60)
ok(reads == 60, "awake: every frame")
combat = false; DB.combatOnly = false

-- 5. the three settings are kept through a restart, and Reset puts them back
DB.lead, DB.markReturn, DB.shakeFind = false, false, false
local saved = DB
DB, host = boot(saved)
ok(DB.lead == false and DB.markReturn == false and DB.shakeFind == false, "kept through a restart")
NS.ResetAll()
ok(DB.lead == true and DB.markReturn == true and DB.shakeFind == true, "reset: on again")
-- a wrong kind of value (an old or damaged file) gets the starting value
DB, host = boot({ lead = "yes", markReturn = 3, shakeFind = {} })
ok(DB.lead == true and DB.markReturn == true and DB.shakeFind == true, "a damaged value is mended")

-- 6. the slash commands
SlashCmdList.AURELIACURSOR("lead off"); ok(DB.lead == false, "/mca lead off")
SlashCmdList.AURELIACURSOR("mark off"); ok(DB.markReturn == false, "/mca mark off")
SlashCmdList.AURELIACURSOR("shake off"); ok(DB.shakeFind == false, "/mca shake off")
SlashCmdList.AURELIACURSOR("shake on"); SlashCmdList.AURELIACURSOR("shake test")
NS.SetLook("paladin"); tick(host, 30)
ok(NS.fx.scale > DB.scale, "/mca shake test swells it")
io.write("T19 ", n, " ok\n")
