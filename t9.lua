-- the "Not hidden?" helper: the ways of hiding the arrow are tried in turn and the player's answer is kept
local function boot(absent, cvars)
  ABSENT = absent
  dofile("tests/env.lua")
  function UnitClass() return "Paladin", "PALADIN" end
  CVARS = cvars or {}
  C_CVar = { GetCVar = function(n) return CVARS[n] end, SetCVar = function(n, v) if CVARS[n] == nil then error("no such cvar") end; CVARS[n] = v end }
  CURSOR = "unset"
  function SetCursor(c) CURSOR = c end
  AureliaCursorDB = nil; LOAD("."); LOGIN()
  NS.GetDB().special = KEEP_SPECIAL or false       -- the older checks below are about layers and pictures
  FRAME_TICKS(5)
end
local function button(label)
  for i = #ALL, 1, -1 do
    local f = ALL[i]
    if f._kind == "Button" and rawget(f, "text") and f.text._text == label then return f end
  end
end
local function click(label) local b = assert(button(label), "no button " .. label); b._scripts.OnClick(b) end
local KEEP, ARROW, SQUARE = "Only the effect, no arrow: keep this way", "The game's arrow is still there", "A black square"
local function pic() return (tostring(CURSOR):match("([%w%-%.]+)$")) end

-- 1. a game version with every kind of layer
boot(nil, {})
local DB = NS.GetDB()
assert(DB.arrowLayer == "motion" and DB.arrowPic == "tga" and DB.hideArrow == true)
DB.hideArrow = false
SlashCmdList.AURELIACURSOR(""); assert(AureliaCursorSettings:IsShown())
AureliaCursorSettings.fix:Click()
local T = AureliaCursorArrowTest
assert(T:IsShown() and not AureliaCursorSettings:IsShown(), "the helper is up, the settings window out of the way")
assert(DB.hideArrow == true); FRAME_TICKS(3)
assert(AureliaCursorCover:IsShown() and pic() == "nocursor.tga", "try 1: " .. tostring(pic()))
click(ARROW); FRAME_TICKS(3)
assert(DB.arrowLayer == "pass" and AureliaCursorCoverpass:IsShown() and not AureliaCursorCover:IsShown(), "try 2 is another layer, and only one layer is up")
click(SQUARE); FRAME_TICKS(3)
assert(DB.arrowLayer == "pass" and DB.arrowPic == "blp" and pic() == "nocursor.blp", "a square changes the picture, not the layer")
click(KEEP); FRAME_TICKS(3)
assert(not T:IsShown() and DB.hideArrow == true and DB.arrowLayer == "pass" and DB.arrowPic == "blp", "the answer is kept")
-- closing half way puts everything back as it was
SlashCmdList.AURELIACURSOR("arrow test"); FRAME_TICKS(2)
assert(T:IsShown() and DB.arrowLayer == "motion" and DB.arrowPic == "tga", "a new run starts from the first way")
click(ARROW); T:Hide(); T._scripts.OnHide(T); FRAME_TICKS(2)
assert(DB.arrowLayer == "pass" and DB.arrowPic == "blp" and DB.hideArrow == true, "closed half way: as it was")
-- nothing works: said plainly, box unticked, the arrow given back
SlashCmdList.AURELIACURSOR("arrow test"); click(ARROW); click(ARROW); FRAME_TICKS(2)
assert(DB.arrowLayer == "spread" and AureliaCursorCoverspread:IsShown())
click(ARROW); FRAME_TICKS(3)
assert(DB.hideArrow == false and CURSOR == nil and not AureliaCursorCoverspread:IsShown(), "none left: off again")
assert(LAST():find("no way to hide the arrow") and LAST():find("layers: motion, pass, spread"), LAST())
assert(not button(ARROW):IsShown() and T:IsShown(), "the answers are gone, the message stays")
-- the saved way survives a reload, a broken one is mended
DB.arrowLayer, DB.arrowPic = "pass", "blp"
local keep = AureliaCursorDB
dofile("tests/env.lua"); function UnitClass() return "Paladin", "PALADIN" end
C_CVar = nil; AureliaCursorDB = keep; LOAD("."); LOGIN()
assert(NS.GetDB().arrowLayer == "pass" and NS.GetDB().arrowPic == "blp")
keep.arrowLayer, keep.arrowPic = "bogus", 7
dofile("tests/env.lua"); function UnitClass() return "Paladin", "PALADIN" end
AureliaCursorDB = keep; LOAD("."); LOGIN()
assert(NS.GetDB().arrowLayer == "motion" and NS.GetDB().arrowPic == "tga")

-- 2. squares all the way: the pictures, then the game's own cursor setting, then give up and put the setting back
boot(nil, { gxCursor = "1" })
DB = NS.GetDB()
CVARS.gxCursor = "1"                     -- 0.17 switched it off by itself; the player put it back
NS.ArrowTest()
click(SQUARE); assert(DB.arrowPic == "blp"); click(SQUARE); assert(DB.arrowPic == "none")
FRAME_TICKS(2); assert(pic() == "no-such-picture")
click(SQUARE); assert(CVARS.gxCursor == "0" and DB.arrowPic == "tga", "then the game draws the cursor itself")
click(KEEP); assert(CVARS.gxCursor == "0" and DB.hideArrow == true)
CVARS.gxCursor = "1"; NS.ArrowTest()
click(SQUARE); click(SQUARE); click(SQUARE); click(SQUARE); click(SQUARE); click(SQUARE)
assert(CVARS.gxCursor == "1" and DB.hideArrow == false and LAST():find("black square"), "given up: the setting is as it was")

-- 3. an old game version: only the first kind of layer, or none at all
boot({ SetPassThroughButtons = true, SetPropagateMouseClicks = true }, {})
DB = NS.GetDB()
assert(#NS.ArrowLayers() == 1)
NS.ArrowTest(); click(ARROW)
assert(DB.hideArrow == false and LAST():find("layers: motion;"), LAST())
boot({ SetPassThroughButtons = true, SetPropagateMouseClicks = true, SetMouseMotionEnabled = true }, {})
DB = NS.GetDB()
assert(#NS.ArrowLayers() == 0 and DB.arrowLayer == "motion")
DB.hideArrow = true; FRAME_TICKS(3)
assert(pic() == "nocursor.tga" and not NS.ArrowCover(), "no layer: the picture alone")
NS.ArrowTest(); click(ARROW); assert(DB.hideArrow == false)
SlashCmdList.AURELIACURSOR("status")

-- 4. what the mouse is over, on every kind of game version
ABSENT = nil
GetMouseFoci = function() return { { GetName = function() return "WorldFrame" end } } end
assert(NS.MouseOver() == "WorldFrame")
GetMouseFoci = function() return {} end; assert(NS.MouseOver() == "nothing")
GetMouseFoci = function() error("x") end; assert(NS.MouseOver() == "nothing")
GetMouseFoci = nil; GetMouseFocus = function() return { GetName = function() return nil end } end
assert(NS.MouseOver() == "a frame without a name")
GetMouseFocus = nil; assert(NS.MouseOver() == "unknown")

-- 5. no look on screen: the helper says so and stays away
boot(nil, {})
function UnitClass() return "Hunter", "HUNTER" end
NS.SetLook("auto"); FRAME_TICKS(2)
if NS.ActiveLook() == nil then NS.ArrowTest(); assert(LAST():find("pick a look first")) end
io.write("T9 ok\n")
-- the fourth answer moves on to the next layer too
boot(nil, {}); NS.ArrowTest(); click("Clicks in the world stopped working")
assert(NS.GetDB().arrowLayer == "pass")
io.write("T9b ok\n")
-- 0.18: no special cursors any more. "the arrow is still there" goes straight on to the next layer, and the box is gone
boot(nil, {}); NS.ArrowTest()
click("The game's arrow is still there"); assert(NS.GetDB().arrowLayer == "pass", "straight to the next layer")
click("Close"); FRAME_TICKS(1); assert(NS.GetDB().arrowLayer == "motion" and NS.GetDB().special == false)
SlashCmdList.AURELIACURSOR(""); assert(button("Keep the game's loot, attack and talk cursors") == nil, "the box is gone")
io.write("T9c ok\n")
