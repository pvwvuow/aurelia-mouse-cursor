-- 1.2.5: the effect is drawn above tooltips. Frame level only orders frames that share a parent, so
-- under UIParent the effect stayed completely behind the tooltip however high it was raised (1.2.4).
-- The effect frames are root frames, and while a tooltip is shown they hang on that tooltip itself.
dofile("tests/env.lua")
local DIR = DIR or "."
GameTooltip = CreateFrame("GameTooltip", nil, UIParent)
GameTooltip._shown = false
AureliaCursorDB = nil; LOAD(DIR); LOGIN()
local host = AureliaCursorFrame
host._w, host._h = 1366, 768
assert(host:GetParent() == nil, "the effect frame is a root frame, not a child of UIParent")
NS.SetLook("hunter")
local function tick() host._scripts.OnUpdate(host, 1 / 60) end
tick(); tick()
assert(host:GetParent() == nil, "no tooltip up: still a root frame")
GameTooltip:Show(); tick()
assert(host:GetParent() == GameTooltip, "tooltip up: the effect hangs on the tooltip, above everything it draws")
tick(); tick()
assert(host:GetParent() == GameTooltip, "and stays there while it is up")
GameTooltip:Hide()
assert(host:GetParent() == nil, "tooltip hidden: back to a root frame at once, not hidden with it")
tick()
assert(host:GetParent() == nil and host:IsShown(), "and the effect is still shown")
io.write("T23 ok\n")
