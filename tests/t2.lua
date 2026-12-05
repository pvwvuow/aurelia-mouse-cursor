-- the settings window of Mouse Cursor: Aurelia: every part of it, in every state it can be in
local DIR = "."
local CLASS = { "Hunter", "HUNTER" }
local function boot(db, absent, before)
  ABSENT = absent
  dofile("tests/env.lua")
  function UnitClass() return CLASS[1], CLASS[2] end
  COMBAT = false
  function UnitAffectingCombat() return COMBAT end
  AureliaCursorDB = db; LOAD(DIR)
  if before then before() end
  LOGIN(); FRAME_TICKS(3)
  return NS.GetDB()
end
local function open() SlashCmdList.AURELIACURSOR(""); return AureliaCursorSettings end
local function tile(win, name) for _, t in ipairs(win.tiles) do if t.entry.name == name then return t end end error("no tile " .. name) end
local function enter(b) b._scripts.OnEnter(b) end
local function leave(b) b._scripts.OnLeave(b) end
local function tick(win, n, dt) for i = 1, n or 20 do win._scripts.OnUpdate(win, dt or 0.016) end end
local function clean(win, tag) local p = PROBLEMS(win, tag); assert(#p == 0, table.concat(p, "\n")) end
local function key() local l = NS.ActiveLook(); return l and l.key end
local function shownTex() FRAME_TICKS(40); return AureliaCursorFrame._alpha > 0.5 and VISIBLE_TEX_COUNT(NS.ActiveLook()) > 0 end

-- 1. opening and closing
local DB = boot(nil)
assert(AureliaCursorSettings == nil, "nothing is built before it is asked for")
local win = open()
assert(win and win:IsShown() and NS.windowOpen == true and #PRINTED == 0, tostring(LAST()))
local esc = false
for _, n in ipairs(UISpecialFrames) do if n == "AureliaCursorSettings" then esc = true end end
assert(esc, "Esc closes it")
assert(win._w == 760 and win._strata == "DIALOG")
clean(win, "first look")
SlashCmdList.AURELIACURSOR(""); assert(not win:IsShown() and NS.windowOpen == false, "the command closes it again")
SlashCmdList.AURELIACURSOR("settings"); assert(win:IsShown())
win.close:Click(); assert(not win:IsShown(), "the Close button")
NS.OpenPanel(); NS.OpenPanel(); assert(win:IsShown(), "asked twice, still open")
io.write("T2 1 ok\n")

-- 2. automatic: the hunter's own cursor, said in words. This game version has nine classes: they stand on the ring,
-- the classes of other versions under it.
assert(DB.look == "auto" and key() == "hunter")
assert(win.auto.on == true and win.auto.info._text:find("Hunter"), win.auto.info._text)
assert(not tile(win, "Hunter").on, "automatic is what is chosen, not the class under it")
assert(#win.tiles == 13 and win.ringN == 9 and win.restN == 4, "nine classes on the ring, four under it")
assert(win.now.cap._text == "On your mouse now" and win.now.name._text == "Hunter" and win.now.line._text:find("Automatic"))
assert(win.page == 1 and win.pages[1]:IsShown() and not win.pages[2]:IsShown() and win.tabs[1].active and not win.tabs[2].active)

-- 3. the mouse over a class shows nothing of it: the cursor on the mouse stays the chosen one until a click
local rogue = tile(win, "Rogue")
enter(rogue)
assert(key() == "hunter" and DB.look == "auto" and NS.Trying() == nil, "pointing at a class does not show its cursor")
assert(win.now.cap._text == "On your mouse now" and win.now.name._text == "Hunter")
assert(rogue.hovering and not rogue.on and win.auto.on)
clean(win, "pointing")
leave(rogue); assert(key() == "hunter")
for _, t in ipairs(win.tiles) do enter(t); tick(win, 3); assert(key() == "hunter" and DB.look == "auto", "pointed at: " .. t.entry.name); leave(t) end
enter(win.auto); assert(key() == "hunter"); leave(win.auto)
enter(rogue); win:Hide(); assert(key() == "hunter"); win = open(); assert(not rogue.hovering, "nothing left lit")

-- 4. a click puts it on the mouse and keeps it
enter(rogue); rogue:Click()
assert(DB.look == "rogue" and key() == "rogue" and rogue.on and not win.auto.on)
assert(win.now.cap._text == "On your mouse now" and win.now.name._text == "Rogue" and win.now.line._text:find("Kept for every character"))
leave(rogue); assert(key() == "rogue")
enter(win.auto); assert(key() == "rogue", "the star too only on a click"); leave(win.auto)
for _, t in ipairs(win.tiles) do assert(t.on == (t == rogue), "one class is chosen at a time") end
clean(win, "rogue")
-- every class can be chosen, on both pages nothing lies on anything
for _, t in ipairs(win.tiles) do
  t:Click()
  assert(NS.looks[DB.look] and key() == DB.look and t.on, "chosen: " .. t.entry.name)
  local found = false
  for _, l in ipairs(t.entry.looks) do if l.key == DB.look then found = true end end
  assert(found, "a click on a class gives a cursor of that class")
  FRAME_TICKS(3); tick(win, 2); clean(win, t.entry.name)
  win.ShowPage(2); clean(win, t.entry.name .. " options"); win.ShowPage(1)
end
io.write("T2 4 ok\n")

-- 5. a class with three cursors: one medallion, the three names beside the cursor's name
win.auto:Click()
for i = 1, 3 do assert(not win.now.vars[i]:IsShown(), "no names to pick while the cursor is a single one") end
local mage, dkt = tile(win, "Mage"), tile(win, "Death Knight")
mage:Click(); assert(DB.look == "arcane" and mage.on and win.now.name._text == "Mage: Arcane", "the class's first cursor")
assert(win.now.vars[1]:IsShown() and win.now.vars[1].text._text == "Arcane" and win.now.vars[2].text._text == "Fire" and win.now.vars[3].text._text == "Frost")
assert(win.now.vars[1].active and not win.now.vars[2].active)
enter(win.now.vars[2]); assert(key() == "arcane", "pointing at a name shows nothing either"); leave(win.now.vars[2])
win.now.vars[2]:Click(); assert(DB.look == "fire" and key() == "fire" and mage.on and win.now.vars[2].active and not win.now.vars[1].active)
assert(mage.artKey == "fire", "the medallion shows the one that was picked")
win.now.vars[3]:Click(); assert(DB.look == "magefrost" and win.now.name._text == "Mage: Frost" and DB.variant.mage == "magefrost")
clean(win, "mage frost")
dkt:Click(); assert(DB.look == "blood" and win.now.vars[1].text._text == "Blood" and win.now.vars[3].text._text == "Unholy")
win.now.vars[3]:Click(); assert(DB.look == "unholy" and DB.variant.dk == "unholy")
mage:Click(); assert(DB.look == "magefrost", "a class remembers which of its cursors was picked last")
dkt:Click(); assert(DB.look == "unholy")
win.auto:Click(); assert(DB.look == "auto" and key() == "hunter" and not win.now.vars[1]:IsShown())
assert(mage.artKey == "magefrost" and dkt.artKey == "unholy", "and its medallion keeps showing that one")
io.write("T2 5 ok\n")

-- 5b. the parts of a cursor: each can be switched off, for that cursor only, and it is kept
local function row(label) for _, r in ipairs(win.pieces.rows) do if r:IsShown() and r.label._text == label then return r end end error("no part " .. label) end
local function nrows() local n = 0; for _, r in ipairs(win.pieces.rows) do if r:IsShown() then n = n + 1 end end; return n end
for _, k in ipairs(NS.order) do
  local l = NS.looks[k]
  assert(type(l.parts) == "table" and #l.parts >= 1 and #l.parts <= 7, k .. " has parts the window can show")
end
assert(nrows() == #NS.looks.hunter.parts and win.pieces.cap._text:find("Switch off"))
tile(win, "Paladin"):Click()
assert(nrows() == 7 and row("Shaft of light from above").on and row("Wing of light").on and row("Hammer on a click").on)
row("Wing of light"):Click()
assert(DB.off.paladin.wing == true and not NS.PartOn("paladin", "wing") and not row("Wing of light").on and NS.PartOn("paladin", "hammer"))
row("Hammer on a click"):Click(); assert(DB.off.paladin.hammer == true)
row("Hammer on a click"):Click(); assert(DB.off.paladin.hammer == nil, "switched on again: nothing is left behind")
tile(win, "Druid"):Click(); assert(row("Moonfire on a click").on, "another cursor has its own parts, all on")
row("Moonfire on a click"):Click(); assert(DB.off.druid.moon == true and DB.off.paladin.wing == true)
tile(win, "Death Knight"):Click(); win.now.vars[1]:Click(); assert(DB.look == "blood")
row("Blood on the path"):Click(); assert(DB.off.blood.trail == true)
win.now.vars[2]:Click(); for _, r in ipairs(win.pieces.rows) do if r:IsShown() then assert(r.on, "the frost cursor is whole") end end
tile(win, "Paladin"):Click(); assert(not row("Wing of light").on and row("Star of light").on, "back on the paladin: as it was left")
clean(win, "parts")
-- the second page and back
win.tabs[2]:Click(); assert(win.page == 2 and win.pages[2]:IsShown() and not win.pages[1]:IsShown() and win.tabs[2].active)
clean(win, "options page")
win.tabs[1]:Click(); assert(win.page == 1 and win.pages[1]:IsShown())
-- reset brings every part back
win.reset:Click(); win.reset:Click()
assert(next(DB.off) == nil and next(DB.variant) == nil and NS.PartOn("paladin", "wing") and NS.PartOn("druid", "moon") and NS.PartOn("blood", "trail"))
assert(DB.look == "auto" and tile(win, "Mage").artKey == "arcane")
io.write("T2 5b ok\n")

-- 6. the boxes
local function box(name, field)
  local c = win.checks[name]
  local was = DB[field]
  assert(c.on == (was and true or false) and c.target == (was and 1 or 0), name .. " shows what is saved")
  c:Click(); assert(DB[field] == not was and c.on == (not was), name .. " changes it")
  c:Click(); assert(DB[field] == was, name .. " and back")
end
box("enabled", "enabled"); box("hideArrow", "hideArrow"); box("clicks", "clicks"); box("combatOnly", "combatOnly"); box("hideInMouselook", "hideInMouselook")
assert(shownTex(), "the cursor is drawn")
win.checks.enabled:Click(); FRAME_TICKS(60)
assert(AureliaCursorFrame._alpha == 0 and win.now.line._text:find("switched off"), "switched off: nothing is drawn, and the window says so")
rogue:Click(); FRAME_TICKS(60); assert(AureliaCursorFrame._alpha == 0, "off is off, whatever is picked"); win.auto:Click()
clean(win, "off")
win.checks.enabled:Click(); assert(shownTex())
-- only in combat: the window still shows the cursor, so the player sees what he is setting
win.checks.combatOnly:Click(); assert(DB.combatOnly and shownTex(), "shown while the window is open")
win:Hide(); FRAME_TICKS(60); assert(AureliaCursorFrame._alpha == 0, "window closed, no fight: hidden")
COMBAT = true; assert(shownTex(), "in a fight: shown"); COMBAT = false
win = open(); win.checks.combatOnly:Click(); assert(not DB.combatOnly)
io.write("T2 6 ok\n")

-- 7. the sliders
local sl = win.size.slider
assert(sl._val == 1 and win.size.value._text == "100%")
sl:SetValue(1.5); assert(DB.scale == 1.5 and win.size.value._text == "150%")
sl:SetValue(1.23); assert(math.abs(DB.scale - 1.25) < 1e-9 and win.size.value._text == "125%", "to the nearest step")
sl:SetValue(9); assert(DB.scale == 2, "never past the end"); sl:SetValue(-3); assert(DB.scale == 0.5)
win.strength.slider:SetValue(0.1); assert(DB.intensity == 0.1 and win.strength.value._text == "10%")
clean(win, "sliders at their ends")
DB.scale, DB.intensity = 1.35, 0.7; NS.RefreshPanel()
assert(math.abs(sl._val - 1.35) < 1e-9 and win.size.value._text == "135%" and win.strength.value._text == "70%", "a change made elsewhere is shown")
assert(math.abs(DB.scale - 1.35) < 1e-9, "showing a value does not change it")
DB.scale = "big"; NS.RefreshPanel(); assert(win.size.value._text == "50%", "a broken saved value does no harm")
DB.scale = 1; NS.RefreshPanel()
io.write("T2 7 ok\n")

-- 8. reset: asked twice
rogue:Click(); win.checks.clicks:Click(); sl:SetValue(1.8); DB.arrowLayer, DB.arrowPic = "pass", "blp"
win.reset:Click()
assert(win.reset.text._text == "Click again to reset" and DB.look == "rogue" and DB.scale == 1.8, "the first click only asks")
clean(win, "reset asked")
tick(win, 300); assert(win.reset.text._text == "Reset" and DB.look == "rogue", "not answered in four seconds: forgotten")
win.reset:Click(); win:Hide(); win = open(); assert(win.reset.text._text == "Reset", "closing forgets it too")
win.reset:Click(); tick(win, 30); win.reset:Click()
assert(DB.look == "auto" and DB.scale == 1 and DB.intensity == 1 and DB.clicks == true and DB.enabled == true and DB.hideArrow == true and DB.combatOnly == false and DB.hideInMouselook == true)
assert(DB.arrowLayer == "pass" and DB.arrowPic == "blp", "what was found out about this game version is kept")
assert(win.auto.on and not rogue.on and win.size.value._text == "100%" and win.checks.clicks.on and key() == "hunter" and win.reset.text._text == "Reset")
SlashCmdList.AURELIACURSOR("scale 1.4"); SlashCmdList.AURELIACURSOR("reset"); assert(DB.scale == 1 and win.size.value._text == "100%", "the command does the same, and the window follows")
io.write("T2 8 ok\n")

-- 9. where the window is: kept, mended, centred
local bar
for _, f in ipairs(ALL) do if f._kind == "Frame" and rawget(f, "_parent") == win and f._scripts.OnDragStop then bar = f end end
assert(bar, "the title can be dragged")
win:ClearAllPoints(); win:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 40, -60); bar._scripts.OnDragStop(bar)
assert(DB.windowPos[1] == "TOPLEFT" and DB.windowPos[3] == 40 and DB.windowPos[4] == -60)
win:Hide(); win:ClearAllPoints(); win = open()
local p, _, rp, x, y = win:GetPoint(1); assert(p == "TOPLEFT" and x == 40 and y == -60, "opened where it was left")
clean(win, "moved")
SlashCmdList.AURELIACURSOR("center"); p = win:GetPoint(1); assert(p == "CENTER" and DB.windowPos == nil and win:IsShown())
DB.windowPos = { "nowhere", 3 }; win:Hide(); win = open(); assert(win:GetPoint(1) == "CENTER", "a broken place: the middle")
io.write("T2 9 ok\n")

-- 10. everything survives a reload
tile(win, "Mage"):Click(); win.now.vars[2]:Click(); win.checks.hideInMouselook:Click(); win.size.slider:SetValue(0.75)
for _, r in ipairs(win.pieces.rows) do if r:IsShown() and r.label._text == "Embers" then r:Click() end end
assert(AureliaCursorDB.off.fire.embers == true)
local keep = AureliaCursorDB
DB = boot(keep); win = open()
assert(DB.look == "fire" and DB.scale == 0.75 and DB.hideInMouselook == false and DB.off.fire.embers == true and DB.variant.mage == "fire")
assert(tile(win, "Mage").on and win.now.vars[2].active and win.size.value._text == "75%" and not win.checks.hideInMouselook.on and win.checks.hideInMouselook.pos == 0, "a switch is where it belongs at once when the window opens")
for _, r in ipairs(win.pieces.rows) do if r:IsShown() then assert(r.on == (r.label._text ~= "Embers"), r.label._text); assert(r.pos == (r.on and 1 or 0)) end end
clean(win, "after a reload")
io.write("T2 10 ok\n")

-- 11. other classes: a death knight (the longest names), and one that has no cursor of its own
CLASS = { "Death Knight", "DEATHKNIGHT" }
DB = boot(nil); win = open()
assert(key() == "blood" and win.auto.info._text:find("Death Knight") and win.now.name._text == "Death Knight: Blood")
assert(win.ringN == 10 and win.restN == 3, "the player's own class stands on the ring whatever the game version")
assert(not win.now.vars[1]:IsShown(), "automatic: the spec decides, no names to pick")
clean(win, "death knight")
CLASS = { "Tinker", "TINKER" }
DB = boot(nil); win = open()
assert(key() == nil and win.now.name._text == "No cursor" and win.auto.info._text:find("none yet") and win.now.line._text:find("Pick one"))
local shown = 0; for _, r in ipairs(win.pieces.rows) do if r:IsShown() then shown = shown + 1 end end
assert(shown == 0 and win.pieces.cap._text:find("Pick a cursor"))
clean(win, "no cursor")
win.fix:Click(); assert(LAST():find("pick a cursor first") and win:IsShown(), "the helper has nothing to do without a cursor")
tile(win, "Shaman"):Click(); assert(DB.look == "shaman" and key() == "shaman")
CLASS = { "Hunter", "HUNTER" }
io.write("T2 11 ok\n")

-- 11b. every game version: which classes stand on the ring, and nothing lies on anything
local function version(toc, class, ring, rest)
  CLASS = class
  DB = boot(nil, nil, function() function GetBuildInfo() return "x", "1", "d", toc end end); win = open()
  tick(win, 120)
  assert(win.ringN == ring and win.restN == rest and #win.tiles == 13, toc .. ": " .. win.ringN .. "+" .. win.restN)
  for _, t in ipairs(win.tiles) do
    t:Click(); FRAME_TICKS(2); tick(win, 30); clean(win, toc .. " " .. t.entry.name)
    win.ShowPage(2); clean(win, toc .. " options " .. t.entry.name); win.ShowPage(1)
  end
  win.auto:Click(); tick(win, 30); clean(win, toc .. " auto")
end
version(11509, { "Hunter", "HUNTER" }, 9, 4)          -- Classic Era
version(20506, { "Shaman", "SHAMAN" }, 9, 4)          -- The Burning Crusade
version(38002, { "Death Knight", "DEATHKNIGHT" }, 10, 3)   -- Wrath
version(40402, { "Druid", "DRUID" }, 10, 3)           -- Cataclysm
version(50504, { "Monk", "MONK" }, 11, 2)             -- Mists
version(90207, { "Demon Hunter", "DEMONHUNTER" }, 12, 1)
version(120105, { "Evoker", "EVOKER" }, 13, 0)        -- retail
version(120105, { "Tinker", "TINKER" }, 13, 0)        -- a class that does not exist yet
-- a game that tells nothing about its version: the nine first classes, no error
CLASS = { "Hunter", "HUNTER" }
DB = boot(nil, nil, function() function GetBuildInfo() error("no") end end); win = open(); assert(win.ringN == 9 and #PRINTED == 0)
DB = boot(nil, nil, function() GetBuildInfo = nil end); win = open(); assert(win.ringN == 9 and #PRINTED == 0)
io.write("T2 11b ok\n")

-- 12. a cursor whose file did not load: its class is dimmed and dead, the rest works
DB = boot(nil, nil, function() NS.looks.druid = nil; NS.looks.arcane = nil end); win = open()
local druid = tile(win, "Druid")
tick(win, 120); assert(druid.missing and math.abs(druid._alpha - 0.32) < 1e-6 and tile(win, "Shaman")._alpha == 1)
enter(druid); druid:Click(); leave(druid); assert(DB.look == "auto" and key() == "hunter")
local mage2 = tile(win, "Mage")
assert(not mage2.missing and mage2.artKey == "fire", "a class with one cursor missing lives on with the others")
mage2:Click(); assert(DB.look == "fire" and not win.now.vars[1]:IsShown() and win.now.vars[2]:IsShown() and win.now.vars[3]:IsShown(), "the missing one cannot be picked")
clean(win, "missing cursors")
DB = boot(nil, nil, function() NS.looks.arcane = nil; NS.looks.fire = nil; NS.looks.magefrost = nil end); win = open(); tick(win, 120)
assert(tile(win, "Mage").missing); tile(win, "Mage"):Click(); assert(DB.look == "auto")
-- a saved choice that no longer exists does no harm
DB = boot({ look = "gone", variant = { mage = "gone", dk = 7 }, off = { paladin = { wing = true, nosuch = true }, nosuch = { a = true }, druid = "x" } }); win = open()
assert(DB.look == "auto" and key() == "hunter" and #PRINTED == 0)
tile(win, "Mage"):Click(); assert(DB.look == "arcane")
assert(NS.PartOn("paladin", "wing") == false and NS.PartOn("druid", "moon") == true)
io.write("T2 12 ok\n")

-- 13. game versions: no serif font, no tooltip, tooltips that work
DB = boot(nil, nil, function() NO_FONT = { ["Fonts\\MORPHEUS.TTF"] = true }; GameTooltip = nil end); win = open()
assert(win and win:IsShown() and #PRINTED == 0)
enter(win.checks.clicks); leave(win.checks.clicks); enter(win.reset); leave(win.reset); enter(win.fix); leave(win.fix)
clean(win, "no serif font")
NO_FONT = nil
DB = boot(nil); win = open()
local tip = GameTooltip
local lines = {}
tip.SetOwner = function() end; tip.AddLine = function(_, t) lines[#lines + 1] = t end
enter(win.checks.combatOnly); assert(tip._text == "Only while I am in combat" and lines[1]:find("Outside combat") and tip:IsShown())
leave(win.checks.combatOnly); assert(not tip:IsShown())
enter(win.fix); assert(tip._text == "The arrow will not hide"); win:Hide(); assert(not tip:IsShown(), "closing takes the tooltip with it")
io.write("T2 13 ok\n")

-- 14. the window cannot be built: said every time it is asked for, nothing else breaks
DB = boot(nil, nil, function() GameFontNormal = { GetFont = function() error("no fonts today") end } end)
SlashCmdList.AURELIACURSOR("")
assert(LAST():find("could not be built") and LAST():find("no fonts today"), LAST())
local n = #PRINTED; SlashCmdList.AURELIACURSOR(""); assert(#PRINTED == n + 1 and LAST():find("could not be built"), "said again, not silently nothing")
NS.RefreshPanel(); FRAME_TICKS(20); assert(key() == "hunter" and NS.windowOpen ~= true)
SlashCmdList.AURELIACURSOR("scale 1.2"); assert(DB.scale == 1.2, "the commands still work")
io.write("T2 14 ok\n")

-- 15. the entry in the game's own options
local got = {}
DB = boot(nil, nil, function()
  Settings = { RegisterCanvasLayoutCategory = function(p, name) got.panel, got.name = p, name; return { id = 1 } end, RegisterAddOnCategory = function(c) got.cat = c end }
end)
assert(got.name == "Mouse Cursor: Aurelia" and got.cat and got.cat.id == 1 and got.panel.name == "Mouse Cursor: Aurelia")
local btn
for _, f in ipairs(ALL) do if f._kind == "Button" and rawget(f, "text") and f.text._text == "Open the settings" then btn = f end end
btn:Click(); assert(AureliaCursorSettings:IsShown(), "its button opens the window")
Settings = nil
DB = boot(nil, nil, function() InterfaceOptions_AddCategory = function(p) got.old = p end end)
assert(got.old and got.old.name == "Mouse Cursor: Aurelia"); InterfaceOptions_AddCategory = nil
DB = boot(nil, nil, function() Settings = { RegisterCanvasLayoutCategory = function() error("changed again") end, RegisterAddOnCategory = function() end } end)
assert(#PRINTED == 0 and open():IsShown(), "a game that changed its options API does no harm"); Settings = nil
io.write("T2 15 ok\n")

-- 16. the addon's old name: its settings are taken over, and it is put to rest
local hidden, disabled = {}, nil
DB = boot(nil, nil, function()
  CursorRuneDB = { look = "rogue", scale = 1.3, hideArrow = false, looks = { x = 1 } }
  C_AddOns = { IsAddOnLoaded = function(n) return n == "CursorRune" end, DisableAddOn = function(n) disabled = n end }
  CursorRuneFrame = { Hide = function() hidden.frame = true end }; CursorRuneCover = { Hide = function() hidden.cover = true end }
end)
assert(DB.look == "rogue" and DB.scale == 1.3 and DB.hideArrow == false and type(DB.looks) == "table" and DB.looks.x == nil, "settings taken over")
assert(hidden.frame and hidden.cover and disabled == "CursorRune" and PRINTED[1]:find("delete the folder"), tostring(PRINTED[1]))
C_AddOns, CursorRuneDB, CursorRuneFrame, CursorRuneCover = nil, nil, nil, nil
DB = boot({ look = "druid" }, nil, function() CursorRuneDB = { look = "rogue" }; IsAddOnLoaded = function() return false end end)
assert(DB.look == "druid" and #PRINTED == 0, "its own settings win, and nothing is said when the old one is gone")
CursorRuneDB, IsAddOnLoaded = nil, nil
assert(SLASH_AURELIACURSOR1 == "/mca" and SLASH_AURELIACURSOR2 == "/mousecursor")
io.write("T2 16 ok\n")

-- 17. the window's own life: it fades in, the cursors come in one after the other, what is pointed at or chosen lights up
DB = boot(nil); win = open()
local warrior, unholy = tile(win, "Warrior"), tile(win, "Evoker")
assert(win._alpha == 0 and warrior.pop == 0 and win.auto.s == 0, "it starts from nothing")
tick(win, 8); assert(win._alpha > 0 and win._alpha < 1 and win.auto.pop > 0 and win.auto.pop < 1 and unholy.pop == 0, "the middle first, the last one later")
tick(win, 120); assert(win._alpha == 1 and warrior.pop == 1 and unholy.pop == 1 and win.auto.s == 1 and warrior.s == 0 and warrior._alpha == 1, "all there, the chosen one lit")
local z0 = warrior.plate._w
enter(warrior); tick(win, 1); assert(warrior.k > 0 and warrior.k < 1, "it grows, not jumps"); tick(win, 60)
assert(warrior.k == 1 and warrior.plate._w > z0 * 1.1 and warrior.halo:IsShown(), "under the mouse: bigger, with a light")
leave(warrior); tick(win, 60); assert(warrior.k == 0 and warrior.plate._w == z0 and not warrior.halo:IsShown(), "and back")
warrior:Click(); tick(win, 80); assert(warrior.s == 1 and win.auto.s == 0 and warrior.halo:IsShown(), "chosen: the gold moves over")
local sw = win.checks.clicks
assert(sw.pos == 1); sw:Click(); assert(sw.target == 0 and sw.pos == 1, "a switch slides"); tick(win, 2); assert(sw.pos > 0 and sw.pos < 1)
tick(win, 60); assert(sw.pos == 0 and not sw.fill:IsShown()); sw:Click(); tick(win, 60); assert(sw.pos == 1 and sw.fill:IsShown())
win:Hide(); win = open(); assert(win._alpha == 0 and warrior.pop == 0, "every opening plays it again"); tick(win, 120); assert(warrior.pop == 1 and warrior.s == 1)
clean(win, "after the animations")
-- a long frame (the game hitched): nothing overshoots
enter(unholy); win._scripts.OnUpdate(win, 3.0); assert(unholy.k <= 1 and unholy.k >= 0 and unholy.plate._w < 70); leave(unholy)
-- a game version whose pictures cannot be turned: the ring of dots simply stands still
DB = boot(nil, { SetRotation = true }); win = open(); tick(win, 100); assert(win:IsShown() and #PRINTED == 0)
clean(win, "no rotation")
io.write("T2 17 ok\n")

-- 18. the button at the minimap
DB = boot(nil)
local mb = AureliaCursorMinimapButton
assert(mb and mb:IsShown() and rawget(mb, "_parent") == Minimap and DB.minimapHide == false and DB.minimapAngle == 180)
local p1, rel, _, bx, by = mb:GetPoint(1)
assert(p1 == "CENTER" and rel == Minimap and math.abs(bx + 75) < 1e-6 and math.abs(by) < 1e-6, "at the left edge of the minimap")
mb._scripts.OnClick(mb, "LeftButton"); win = AureliaCursorSettings; assert(win and win:IsShown(), "left click: the window")
mb._scripts.OnClick(mb, "LeftButton"); assert(not win:IsShown(), "and again: closed")
mb._scripts.OnClick(mb, "RightButton"); assert(DB.enabled == false and LAST():find("the cursor is off"), "right click: off")
FRAME_TICKS(60); assert(AureliaCursorFrame._alpha == 0)
assert(math.abs(mb.icon._vc[1] - 0.55) < 1e-6, "its sign goes grey")
mb._scripts.OnClick(mb, "RightButton"); assert(DB.enabled == true and LAST():find("the cursor is on") and mb.icon._vc[1] == 1)
-- the window follows a right click, and the switch in the window follows the button
win = open(); mb._scripts.OnClick(mb, "RightButton"); assert(win.checks.enabled.on == false and win.now.line._text:find("switched off"))
win.checks.enabled:Click(); assert(DB.enabled == true and mb.icon._vc[1] == 1, "the switch colours the button too")
win.checks.minimap:Click(); assert(DB.minimapHide == true and not mb:IsShown() and win.checks.minimap.on == false, "switched off in the window")
win.checks.minimap:Click(); assert(DB.minimapHide == false and mb:IsShown())
-- dragged round the minimap: it follows the mouse, and the place is kept
function GetCursorPosition() local cx, cy = Minimap:GetCenter(); return cx, cy + 300 end
mb._scripts.OnDragStart(mb); mb._scripts.OnUpdate(mb, 0.016); mb._scripts.OnDragStop(mb)
assert(math.abs(DB.minimapAngle - 90) < 1e-6 and mb._scripts.OnUpdate == nil, "straight above")
p1, rel, _, bx, by = mb:GetPoint(1); assert(math.abs(bx) < 1e-6 and math.abs(by - 75) < 1e-6)
-- a square minimap: along its edge
function GetMinimapShape() return "SQUARE" end
DB.minimapAngle = 45; NS.MinimapUpdate(); p1, rel, _, bx, by = mb:GetPoint(1); assert(math.abs(bx - 75) < 1e-6 and math.abs(by - 75) < 1e-6, "into the corner")
function GetMinimapShape() return "ROUND" end
-- its tooltip
local lines2 = {}
GameTooltip.SetOwner = function() end; GameTooltip.AddLine = function(_, t) lines2[#lines2 + 1] = t end
enter(mb); assert(GameTooltip._text == "Mouse Cursor: Aurelia" and lines2[1]:find("settings") and lines2[2]:find("cursor off") and GameTooltip:IsShown())
leave(mb); assert(not GameTooltip:IsShown())
-- reset brings a hidden button back; where it sits is kept
win.checks.minimap:Click(); assert(not mb:IsShown()); win.reset:Click(); win.reset:Click(); assert(mb:IsShown() and DB.minimapHide == false and DB.minimapAngle == 45)
-- kept through a reload; a broken place does no harm
DB = boot({ minimapHide = true, minimapAngle = "left" }); mb = AureliaCursorMinimapButton
assert(mb and not mb:IsShown() and DB.minimapAngle == 180)
-- an interface without a minimap: no button, no error, the switch does nothing bad
DB = boot(nil, nil, function() Minimap = nil; AureliaCursorMinimapButton = nil end)
assert(AureliaCursorMinimapButton == nil and #PRINTED == 0)
win = open(); win.checks.minimap:Click(); win.checks.minimap:Click(); win.checks.enabled:Click(); win.checks.enabled:Click(); assert(#PRINTED == 0)
io.write("T2 ok\n")
