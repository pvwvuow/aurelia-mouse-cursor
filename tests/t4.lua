dofile("tests/env.lua")
function UnitClass() return "Paladin", "PALADIN" end
AureliaCursorDB = nil; LOAD("."); LOGIN()
assert(NS.GetDB().look == "auto" and NS.ActiveLook() and NS.ActiveLook().key == "paladin", "a paladin gets the paladin look by itself")
FRAME_TICKS(200)
assert(VISIBLE_TEX_COUNT(NS.looks.paladin) > 8, "the paladin look draws")
SlashCmdList.AURELIACURSOR(""); assert(AureliaCursorSettings:IsShown())
-- the game's own effects switched on: only the click point is left of the drawn look
NS.Cfg("paladin").live = true; NS.SetSlotModel("paladin", 1, 166334); FRAME_TICKS(5)
assert(VISIBLE_TEX_COUNT(NS.looks.paladin) <= 1, "cut to the click point")
NS.ResetLook("paladin"); FRAME_TICKS(30)
assert(VISIBLE_TEX_COUNT(NS.looks.paladin) > 8, "and back")
io.write("T4 ok\n")
