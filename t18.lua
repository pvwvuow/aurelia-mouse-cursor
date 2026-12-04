-- saving: what the game writes at logout is read back whole at the next login; an update of the addon keeps everything
local DIR = "."
local CLASS = { "Hunter", "HUNTER" }
local function boot(db, before)
  ABSENT = nil
  dofile("tests/env.lua")
  function UnitClass() return CLASS[1], CLASS[2] end
  function UnitAffectingCombat() return false end
  AureliaCursorSettings = nil; AureliaCursorMinimapButton = nil
  AureliaCursorDB = db; LOAD(DIR)
  if before then before() end
  LOGIN(); FRAME_TICKS(3)
  return NS.GetDB()
end
local function logout()
  for i = 1, #ALL do
    local f = ALL[i]
    if rawget(f, "_events") and f._events.PLAYER_LOGOUT and f._scripts.OnEvent then f._scripts.OnEvent(f, "PLAYER_LOGOUT") end
  end
end
-- the way the game writes a saved table: as Lua source. A number that is not a number comes out as text the game
-- cannot read back, and a function cannot be written at all: both lose the whole file in the real game.
local function write(v, ind)
  local k = type(v)
  if k == "table" then
    local keys = {}
    for key in pairs(v) do keys[#keys + 1] = key end
    table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
    local out = { "{\n" }
    for _, key in ipairs(keys) do
      local ks = type(key) == "number" and ("[" .. key .. "]") or string.format("[%q]", tostring(key))
      out[#out + 1] = ind .. "  " .. ks .. " = " .. write(v[key], ind .. "  ") .. ",\n"
    end
    out[#out + 1] = ind .. "}"
    return table.concat(out)
  elseif k == "string" then return string.format("%q", v)
  elseif k == "number" then
    if v ~= v then return "-nan(ind)" elseif v == math.huge then return "inf" elseif v == -math.huge then return "-inf" end
    if math.type(v) == "integer" then return tostring(v) end
    return string.format("%.17g", v)
  elseif k == "boolean" then return tostring(v)
  else error("the game cannot save a " .. k) end
end
local function save() FRAME_TICKS(5); logout(); return "return " .. write(AureliaCursorDB, "") end
local function read(src) local f = assert(load(src), "the saved file cannot be read back"); return f() end
local function same(a, b, path)
  path = path or "db"
  assert(type(a) == type(b), path .. ": " .. type(a) .. " became " .. type(b))
  if type(a) ~= "table" then assert(a == b, path .. ": " .. tostring(a) .. " became " .. tostring(b)); return end
  for k, v in pairs(a) do same(v, b[k], path .. "." .. tostring(k)) end
  for k in pairs(b) do assert(a[k] ~= nil, path .. "." .. tostring(k) .. " appeared from nowhere") end
end
local function open() if not (AureliaCursorSettings and AureliaCursorSettings:IsShown()) then SlashCmdList.AURELIACURSOR("") end; return AureliaCursorSettings end
local function tile(win, name) for _, t in ipairs(win.tiles) do if t.entry.name == name then return t end end error("no tile " .. name) end
local function rows(win) local r = {} for _, x in ipairs(win.pieces.rows) do if x:IsShown() then r[#r + 1] = x end end return r end

-- 1. a first start: closed and opened again with nothing touched, nothing changes
local DB = boot(nil)
local s0 = save()
DB = boot(read(s0)); local s1 = save()
assert(s0 == s1, "a restart alone changes the saved settings:\n" .. s0 .. "\n" .. s1)
io.write("T18 1 ok\n")

-- 2. every setting the window has is changed, the game is closed, opened: all of it is there, in the file and in the window
DB = boot(nil); local win = open()
local changed = {}
for _, name in ipairs({ "enabled", "hideArrow", "clicks", "combatOnly", "hideInMouselook", "minimap" }) do win.checks[name]:Click() end
win.checks.enabled:Click()                                    -- on again: a cursor that is off shows nothing to check
win.size.slider:SetValue(1.45); win.strength.slider:SetValue(0.55)
-- one part off in every cursor, two in some
for _, t in ipairs(win.tiles) do
  t:Click()
  local n = (#t.entry.looks > 1) and 3 or 1
  for i = 1, n do
    if n > 1 then win.now.vars[i]:Click() end
    local r = rows(win)
    assert(#r >= 1, "parts for " .. NS.GetDB().look)
    r[#r]:Click(); if #r > 3 then r[2]:Click() end
  end
end
tile(win, "Mage"):Click(); win.now.vars[2]:Click()
tile(win, "Death Knight"):Click(); win.now.vars[3]:Click()
tile(win, "Paladin"):Click()
DB.minimapAngle = 37.5; DB.windowPos = { "TOPLEFT", "TOPLEFT", 120, -80 }; DB.arrowLayer = "pass"; DB.arrowPic = "blp"
local offCount = 0
for k, o in pairs(DB.off) do for p in pairs(o) do offCount = offCount + 1 end end
assert(offCount >= 17, "parts switched off: " .. offCount)
local src = save()
local before = read(src)
DB = boot(read(src))
same(before, AureliaCursorDB); same(AureliaCursorDB, before)
assert(DB.look == "paladin" and math.abs(DB.scale - 1.45) < 1e-9 and math.abs(DB.intensity - 0.55) < 1e-9 and DB.hideArrow == false and DB.clicks == false and DB.combatOnly == true
  and DB.hideInMouselook == false and DB.minimapHide == true and DB.minimapAngle == 37.5 and DB.variant.mage == "fire" and DB.variant.dk == "unholy"
  and DB.arrowLayer == "pass" and DB.arrowPic == "blp" and DB.windowPos[3] == 120)
for k, o in pairs(before.off) do for p in pairs(o) do assert(NS.PartOn(k, p) == false, k .. "." .. p .. " came back on") end end
for _, k in ipairs(NS.order) do
  local nOff = 0
  for _, p in ipairs(NS.looks[k].parts) do if not NS.PartOn(k, p[1]) then nOff = nOff + 1 end end
  assert(nOff >= 1 and nOff < #NS.looks[k].parts + 1, k)
  for _, p in ipairs(NS.looks[k].parts) do assert((NS.looks[k].off[p[1]] == true) == (not NS.PartOn(k, p[1])), "the cursor itself knows: " .. k .. "." .. p[1]) end
end
win = open()
assert(win.size.value._text == "145%" and win.strength.value._text == "55%" and tile(win, "Paladin").on)
assert(not win.checks.hideArrow.on and not win.checks.clicks.on and win.checks.combatOnly.on and not win.checks.hideInMouselook.on and not win.checks.minimap.on)
local r = rows(win); assert(not r[#r].on and not r[2].on and r[1].on)
tile(win, "Mage"):Click(); assert(DB.look == "fire"); tile(win, "Death Knight"):Click(); assert(DB.look == "unholy")
assert(not AureliaCursorMinimapButton:IsShown())
local p1, _, _, x, y = win:GetPoint(1); assert(p1 == "TOPLEFT" and x == 120 and y == -80)
io.write("T18 2 ok (" .. offCount .. " parts off kept)\n")

-- 3. five more restarts: the file never changes by itself and never grows
tile(win, "Paladin"):Click()
local a = save()
for i = 1, 5 do DB = boot(read(a)); FRAME_TICKS(50); open(); local b = save(); assert(a == b, "restart " .. i .. " changed the file"); a = b end
io.write("T18 3 ok\n")

-- 4. another character of the same account: the same settings
CLASS = { "Shaman", "SHAMAN" }
DB = boot(read(a)); assert(DB.look == "paladin" and math.abs(DB.scale - 1.45) < 1e-9 and NS.ActiveLook().key == "paladin")
DB.look = "auto"; NS.Refresh(); assert(NS.ActiveLook().key == "shaman")
CLASS = { "Hunter", "HUNTER" }

-- 5. the addon is updated: settings saved by older versions are kept, what is new starts as it should
local old027 = { enabled = true, scale = 1.3, intensity = 0.8, combatOnly = true, hideInMouselook = false, hideArrow = true, look = "magefrost", clicks = false,
  arrowLayer = "pass", arrowPic = "blp", special = false, draw = "fast", minimapHide = true, minimapAngle = 212, looks = {}, windowPos = { "CENTER", "CENTER", 10, 20 } }
DB = boot(read("return " .. write(old027, "")))
for k, v in pairs(old027) do if type(v) ~= "table" then assert(DB[k] == v, "0.27 setting " .. k .. " was lost in the update") end end
assert(DB.windowPos[3] == 10 and type(DB.off) == "table" and next(DB.off) == nil and type(DB.variant) == "table")
assert(NS.ActiveLook().key == "magefrost" and NS.PartOn("magefrost", NS.looks.magefrost.parts[1][1]))
win = open(); assert(tile(win, "Mage").on and win.now.vars[3].active and win.size.value._text == "130%")
-- 0.18 and before: fewer settings still
DB = boot({ look = "blood", scale = 0.7, special = true, live = true, preview = "x", mage = "fire" })
assert(DB.look == "blood" and DB.scale == 0.7 and DB.enabled == true and DB.clicks == true and DB.minimapHide == false and DB.special == false)
-- a setting from a version that is still to come is left alone (going back to an older build loses nothing)
DB = boot({ look = "druid", someday = { a = 1 }, off = { druid = { moon = true, someday = true }, tinker = { x = true } } })
local back = read(save())
assert(back.someday.a == 1 and back.off.druid.moon == true and back.off.druid.someday == true and back.off.tinker.x == true and back.look == "druid")
io.write("T18 5 ok\n")

-- 6. a broken file: every wrong value is mended one by one, the right ones beside it are kept
DB = boot({ enabled = "yes", scale = 0/0, intensity = 55, combatOnly = 1, look = 12, clicks = false, minimapAngle = math.huge, off = { paladin = "all", [3] = { a = true }, druid = { moon = true } }, variant = "mage", looks = 5, hideArrow = false })
assert(DB.enabled == true and DB.scale == 1 and DB.intensity == 1 and DB.combatOnly == false and DB.look == "auto" and DB.minimapAngle == 180)
assert(DB.clicks == false and DB.hideArrow == false and DB.off.druid.moon == true and DB.off.paladin == nil and DB.off[3] == nil and type(DB.variant) == "table")
assert(#PRINTED == 0, tostring(LAST()))
read(save())
for _, bad in ipairs({ false, 7, "text", function() end }) do DB = boot(bad); assert(type(AureliaCursorDB) == "table" and DB.look == "auto" and #PRINTED == 0) end
io.write("T18 6 ok\n")

-- 7. something unreadable gets into the settings while playing: it is taken out at logout, the file can be read back
DB = boot(nil); win = open()
DB.scale = 0/0; DB.intensity = math.huge; DB.junk = function() end; DB.off.paladin = { wing = true, bad = 0/0, deep = { f = print } }
DB.windowPos = { "CENTER", "CENTER", 0/0, 4 }; DB.co = coroutine.create(function() end)
FRAME_TICKS(30)
local ok, s7 = pcall(save); assert(ok, tostring(s7))
assert(not s7:find("nan") and not s7:find("inf"), s7)
local t7 = read(s7)
assert(t7.scale == nil and t7.junk == nil and t7.co == nil and t7.off.paladin.wing == true and t7.off.paladin.bad == nil and t7.look == "auto")
DB = boot(t7); assert(DB.scale == 1 and DB.intensity == 1 and NS.PartOn("paladin", "wing") == false and #PRINTED == 0)
win = open(); assert(win:IsShown() and #PRINTED == 0)
-- a table that holds itself cannot hang the logout
DB.loop = {}; DB.loop.self = DB.loop
ok = pcall(logout); assert(ok)
io.write("T18 7 ok\n")

-- 8. the commands change the same saved settings
DB = boot(nil)
SlashCmdList.AURELIACURSOR("scale 1.6"); SlashCmdList.AURELIACURSOR("look rogue")
local t8 = read(save()); assert(t8.scale == 1.6, "scale by command")
io.write("T18 ok\n")
