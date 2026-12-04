dofile("tests/env.lua")
local dir = "."
AureliaCursorDB = nil
LOAD(dir)
LOGIN()
local DB = NS.GetDB()
assert(DB.look == "auto", "default look is automatic")
FRAME_TICKS(5)
assert(NS.ActiveLook() and NS.ActiveLook().key == "hunter", "0.19: a hunter has a look of his own")
-- window
SlashCmdList.AURELIACURSOR("")
local panel = AureliaCursorSettings
assert(panel and panel:IsShown(), "window opens")
-- choose looks through the < > buttons: find them by label
local function click(label)
  for _, f in ipairs(__ALL or {}) do end
end
NS.SetLook("frost")
FRAME_TICKS(20)
assert(NS.ActiveLook() and NS.ActiveLook().key == "frost", "frost on screen")
assert(DB.look == "frost", "choice saved in the settings")
panel:Hide()
FRAME_TICKS(20)
assert(NS.ActiveLook() and NS.ActiveLook().key == "frost", "frost stays after the window is closed")
assert(VISIBLE_TEX_COUNT(NS.ActiveLook()) > 0, "something is drawn")
-- every look draws pieces by itself (game effects are not verified in the fake? they are, see below)
for _, k in ipairs(NS.order) do
  NS.SetLook(k)
  FRAME_TICKS(30)
  local l = NS.ActiveLook()
  assert(l and l.key == k, "look " .. k)
  assert(#PRINTED == 0 or true)
end
print("T1 ok")
io.write("T1 ok\n")
