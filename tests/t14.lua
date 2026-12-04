-- 0.17: the layer never goes away; the arrow is hidden, the game's own special cursors are left up
-- while they are there, a stuck arrow is cleared by handing the cursor back and emptying it in one go
dofile("tests/env.lua")
local DIR = DIR or "."
local calls, raw = {}, {}                          -- every cursor change, in order: file name, "nil", or "reset"
-- the empty picture has two names, taken in turn; `calls` has them as one, `raw` as they were asked for
local function record(x)
  local n = x and (x:match("([%w_%-]+%.?%w*)$") or x) or "nil"
  raw[#raw + 1] = n
  calls[#calls + 1] = (n:gsub("nocursor2", "nocursor"))
end
function SetCursor(x) record(x) end
function ResetCursor() calls[#calls + 1] = "reset" end
function ShowContainerSellCursor() calls[#calls + 1] = "sell" end
function hooksecurefunc(a, b, c)
  local t, name, fn = _G, a, b
  if type(a) == "table" then t, name, fn = a, b, c end
  local orig = assert(rawget(t, name), "hook of something that is not there: " .. tostring(name))
  rawset(t, name, function(...) orig(...); fn(...) end)
end
local unit, looking, combat, lock, held, top, repair = nil, false, false, false, nil, nil, false
function UnitExists(u) return u == "mouseover" and unit ~= nil end
function UnitIsUnit(a, b) return unit.me or false end
function UnitIsDead() if unit.secret then error("secret") end return unit.dead or false end
function UnitCanAttack() return unit.hostile or false end
function UnitIsPlayer() return unit.player or false end
function UnitPlayerControlled() return unit.player or unit.pet or false end
function UnitGUID() return "guid" end
function CanLootUnit() return unit.loot or false end
UNIT_SKINNABLE_LEATHER = "Skinnable"
function IsMouselooking() return looking end
function InCombatLockdown() return lock end
function GetCursorInfo() return held end
function InRepairMode() return repair end
function GetMouseFoci() return { top } end
GameTooltip = CreateFrame("GameTooltip"); GameTooltip._shown = false; GameTooltip._owner = UIParent
__methods.GetOwner = function(s) return s._owner end
GameTooltipTextLeft1 = GameTooltip:CreateFontString()
local spread = {}
__methods.SetPropagateMouseMotion = function(s, v) spread[#spread + 1] = v end
local function tip(text, alpha, owner) if not GameTooltip then return end GameTooltip._shown = text ~= nil; GameTooltipTextLeft1._text = text; GameTooltip._alpha = alpha or 1; GameTooltip._owner = owner or UIParent end

-- a fresh game for every load: an earlier load of the addon would still be hooked into these
local function fresh()
  SetCursor = function(x) record(x) end
  ResetCursor = function() calls[#calls + 1] = "reset" end
  ShowContainerSellCursor = function() calls[#calls + 1] = "sell" end
end
local function boot(absent)
  fresh()
  ABSENT = absent
  calls, raw, spread, unit, looking, lock, held, top, repair = {}, {}, {}, nil, false, false, nil, nil, false
  tip(nil)
  AureliaCursorDB = nil; LOAD(DIR); LOGIN()
  NS.SetLook("blood"); NS.GetDB().hideArrow = true
  FRAME_TICKS(3)
  top = AureliaCursorCover
end
local function since(n) local t = {} for i = n + 1, #calls do t[#t + 1] = calls[i] end return table.concat(t, " ") end
local function tick(n) local at = #calls; FRAME_TICKS(n or 1); return since(at) end
local BLANK = "nocursor.tga"

-- the plain case: layer up, empty picture every frame, mouse movement passed on to the world (asked for once)
local PAIR = "nil " .. BLANK                       -- handed back and emptied again, in one go
-- a frame never ends with the arrow handed back: the last request in every frame is the empty picture
local function ends(got) return got == "" or got:sub(-#BLANK) == BLANK end
local function frames(n) local all = {}; for i = 1, n do local g = tick(1); assert(ends(g), "a frame ended with the arrow: " .. g); all[i] = g end; return all end
local function count(list, what) local k = 0; for _, g in ipairs(list) do if g == what then k = k + 1 end end; return k end


-- 0.18: the special cursors are cancelled. The arrow is hidden always, over everything; the mouse is not passed on
boot()
assert(NS.GetDB().special == false)
assert(#spread == 1 and spread[1] == false, "mouse movement kept by the layer")
local l
for _, u in ipairs({ { hostile = true }, { dead = true, loot = true }, { dead = true }, {}, { player = true }, { secret = true, dead = true } }) do
  unit = u; l = frames(6); assert(count(l, "") == 0, "always emptied"); unit = nil; frames(2)
end
tip("Copper Vein"); l = frames(6); assert(count(l, "") == 0, "a herb or ore: emptied too"); tip(nil)
-- a window asks for its own cursor (a vendor's coin): emptied again in the same frame
top = UIParent; local at = #calls; ShowContainerSellCursor(); SetCursor("Interface\\Cursor\\Buy"); l = frames(2)
assert(calls[#calls] == BLANK); top = AureliaCursorCover
-- an old saved setting from 0.15-0.17 with the special cursors on: switched off at login
fresh(); calls, raw, spread = {}, {}, {}; AureliaCursorDB = { special = true, look = "blood", hideArrow = true }; LOAD(DIR); LOGIN(); FRAME_TICKS(3)
assert(NS.GetDB().special == false and spread[#spread] == false)
top = AureliaCursorCover; unit = { hostile = true }; l = frames(5); assert(count(l, "") == 0); unit = nil
-- the slash words are gone
SlashCmdList.AURELIACURSOR("arrow cursors"); assert(NS.GetDB().special == false)
-- the arrow shown: the game's arrow is simply back, layer down
SlashCmdList.AURELIACURSOR("arrow show"); FRAME_TICKS(2); assert(not AureliaCursorCover:IsShown())
SlashCmdList.AURELIACURSOR("status")
io.write("T14 ok\n")
