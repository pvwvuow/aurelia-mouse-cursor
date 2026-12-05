-- 1.2.0: the on/off switch at the top of the window, the key binding, light on the CPU, the cost line
local DIR = "."
local mx, my = 600, 400
local function boot(db)
  ABSENT = nil
  dofile("tests/env.lua")
  function UnitClass() return "Hunter", "HUNTER" end
  function GetCursorPosition() return mx, my end
  AureliaCursorSettings = nil; AureliaCursorMinimapButton = nil
  AureliaCursorDB = db; LOAD(DIR); LOGIN()
  return NS.GetDB(), AureliaCursorFrame
end
local function tick(host, n, dt) for i = 1, n do host._scripts.OnUpdate(host, dt or 1 / 60) end end
local n = 0
local function ok(c, msg) assert(c, msg); n = n + 1 end
local DB, host = boot(nil)
ok(DB.light == false, "light starts off")
-- the key binding: the names the game shows, and the call it makes
ok(BINDING_HEADER_AURELIACURSOR == "Mouse Cursor: Aurelia" and BINDING_NAME_AURELIACURSOR_TOGGLE and BINDING_NAME_AURELIACURSOR_SETTINGS, "binding names")
local xml = io.open(DIR .. "/Bindings.xml"):read("a")
ok(xml:find('name="AURELIACURSOR_TOGGLE"') and xml:find('AureliaCursor_Binding%("TOGGLE"%)') and xml:find('AureliaCursor_Binding%("SETTINGS"%)'), "Bindings.xml calls them")
AureliaCursor_Binding("TOGGLE"); ok(DB.enabled == false and LAST():find("off"), "the key: off")
AureliaCursor_Binding("TOGGLE"); ok(DB.enabled == true and LAST():find("on"), "the key: on")
-- the switch at the top of the window
AureliaCursor_Binding("SETTINGS")
local win = AureliaCursorSettings
ok(win and win._shown, "the key opens the window")
local power = win.power
ok(power and power.on == true and power.label._text == "Cursor on", "the head switch shows on")
power:Click(); ok(DB.enabled == false and power.label._text == "Cursor off", "click: off")
ok(win.now.line._text:find("switch at the top"), "the window says where to turn it on")
SlashCmdList.AURELIACURSOR("on"); ok(power.on == true and power.label._text == "Cursor on", "/mca on moves the head switch")
local mb = AureliaCursorMinimapButton
mb._scripts.OnClick(mb, "RightButton"); ok(DB.enabled == false and power.on == false, "the minimap button moves it too")
power:Click(); ok(DB.enabled == true, "and back on")
-- 1.2.3: on the move the look is drawn about 60 times a second at 144 fps (its own pieces ride on the carrier and
-- follow the mouse on every frame); light on the CPU: about 35 on the move, about 22 at rest
win:Hide()
NS.SetLook("paladin")
local draws = 0
local upd = NS.ActiveLook().Update
NS.ActiveLook().Update = function(...) draws = draws + 1; return upd(...) end
local function moving(frames) for i = 1, frames do mx = 600 + 300 * math.sin(i / 40); tick(host, 1, 1 / 144) end end
moving(300); draws = 0; moving(144)
local full = draws
DB.light = true; moving(300); draws = 0; moving(144)
local light = draws
ok(full >= 68 and full <= 76 and light >= 33 and light <= 39, "at 144 fps on the move: about 60 a second, light about 35: " .. full .. " -> " .. light)
tick(host, 300, 1 / 144); draws = 0; tick(host, 144, 1 / 144)
ok(draws >= 18 and draws <= 25, "light at rest: about 22 a second: " .. draws)
DB.light = false; moving(300); draws = 0; tick(host, 60, 1 / 60)
draws = 0; moving(60)
-- without light every frame is drawn at 60 fps; with it every second one
local d0 = draws
for i = 1, 120 do mx = 600 + 300 * math.sin(i / 20); tick(host, 1, 1 / 60) end
ok(draws - d0 >= 118, "60 fps: every frame is drawn: " .. (draws - d0))
DB.light = true; d0 = draws
for i = 1, 120 do mx = 600 + 300 * math.sin(i / 20); tick(host, 1, 1 / 60) end
ok(draws - d0 >= 58 and draws - d0 <= 62, "light at 60 fps: every second frame is drawn: " .. (draws - d0))
-- the Paladin's shaft of light can be switched off, and the Druid's Moonfire leaves no rain when it is off
DB.light = false
NS.SetLook("paladin")
local pal = NS.ActiveLook()
local shaft
for _, tx in ipairs(pal.textures) do if tx.part == "shaft" then shaft = tx end end
ok(shaft, "the Paladin has a shaft part")
tick(host, 60); ok(shaft._shown, "the shaft is drawn")
NS.SetPart("paladin", "shaft", false); tick(host, 60); ok(not shaft._shown, "switched off, it is gone")
NS.SetPart("paladin", "shaft", true)
NS.SetLook("druid")
local dru = NS.ActiveLook()
NS.SetPart("druid", "moon", false)
local ev = EVENT_FRAME()
local function strokes() local c = 0; for _, tx in ipairs(dru.textures) do if tx.part == nil and tx._shown and tostring(tx._tfile):find("beam") then c = c + 1 end end; return c end
tick(host, 200)
local before = 0; for i = 1, 30 do tick(host, 1); before = math.max(before, strokes()) end
local after = 0
for k = 1, 3 do
  if ev._scripts.OnEvent then ev._scripts.OnEvent(ev, "GLOBAL_MOUSE_DOWN", "LeftButton"); ev._scripts.OnEvent(ev, "GLOBAL_MOUSE_UP", "LeftButton") end
  for i = 1, 30 do tick(host, 1); after = math.max(after, strokes()) end
end
ok(after <= before, "Moonfire off: a click adds no falling strokes: " .. before .. " -> " .. after)
NS.SetPart("druid", "moon", true)
DB.light = true
local on = 0
for k = 1, 3 do
  ev._scripts.OnEvent(ev, "GLOBAL_MOUSE_DOWN", "LeftButton"); ev._scripts.OnEvent(ev, "GLOBAL_MOUSE_UP", "LeftButton")
  for i = 1, 30 do tick(host, 1); on = math.max(on, strokes()) end
end
ok(on > before, "Moonfire on: the sparks fall again: " .. before .. " -> " .. on)
-- kept and reset
local saved = DB
DB, host = boot(saved)
ok(DB.light == true, "light kept through a restart")
NS.ResetAll(); ok(DB.light == false, "reset: light off again")
SlashCmdList.AURELIACURSOR("light on"); ok(DB.light == true, "/mca light on")
io.write("T20 ", n, " ok\n")
