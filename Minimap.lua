local ADDON, ns = ...

-- The small round button at the edge of the minimap. Its sign is the addon's own: an arrow with the Aurelia star on
-- its tip (Aurelia: Emote Wheel has the star in a ring of dots, so the two are told apart at a glance).
--   left click: the settings window        right click: the cursor on or off        drag: round the minimap
-- Whether it is shown and where it sits are kept (DB.minimapHide, DB.minimapAngle).

local atan2 = math.atan2 or function(y, x) return math.atan(y, x) end
local cos, sin, rad, deg, max, min = math.cos, math.sin, math.rad, math.deg, math.max, math.min
local GOLD = { 1.00, 0.80, 0.35 }
local button

local function place()
    local map = rawget(_G, "Minimap")
    if not (button and map) then return end
    local angle = ns.GetDB().minimapAngle
    if type(angle) ~= "number" then angle = 180 end
    local a = rad(angle)
    local half = (map:GetWidth() or 140) / 2 + 5
    local x, y = cos(a) * half, sin(a) * half
    local shape = GetMinimapShape and GetMinimapShape() or "ROUND"
    if shape ~= "ROUND" then                     -- a square minimap (some interfaces): along its edge
        x = max(-half, min(x * 1.42, half))
        y = max(-half, min(y * 1.42, half))
    end
    button:ClearAllPoints()
    button:SetPoint("CENTER", map, "CENTER", x, y)
end
local function onDrag()
    local map = rawget(_G, "Minimap")
    local mx, my = map:GetCenter()
    if not mx then return end
    local px, py = GetCursorPosition()
    local s = map:GetEffectiveScale() or 1
    if s <= 0 then s = 1 end
    ns.GetDB().minimapAngle = deg(atan2(py / s - my, px / s - mx)) % 360
    place()
end
local function tooltip(self)
    if self.dragging or not GameTooltip then return end
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:SetText("Mouse Cursor: Aurelia", GOLD[1], GOLD[2], GOLD[3])
    GameTooltip:AddLine("Left-click: settings", 0.92, 0.90, 0.84)
    GameTooltip:AddLine("Right-click: the cursor " .. (ns.GetDB().enabled and "off" or "on"), 0.92, 0.90, 0.84)
    GameTooltip:AddLine("Drag: move this button", 0.68, 0.65, 0.58)
    GameTooltip:Show()
end
local function build()
    local map = rawget(_G, "Minimap")
    if button or not map then return end
    local b = CreateFrame("Button", "AureliaCursorMinimapButton", map)
    b:SetSize(31, 31)
    b:SetFrameStrata("MEDIUM")
    b:SetFrameLevel(8)
    b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
    local overlay = b:CreateTexture(nil, "OVERLAY")
    overlay:SetSize(53, 53)
    overlay:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    overlay:SetPoint("TOPLEFT")
    local bg = b:CreateTexture(nil, "BACKGROUND")
    bg:SetSize(20, 20)
    bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
    bg:SetPoint("TOPLEFT", 7, -5)
    local icon = b:CreateTexture(nil, "ARTWORK")
    icon:SetSize(18, 18)
    icon:SetTexture(ns.TEX .. "ui_mark.tga")
    icon:SetPoint("TOPLEFT", 7, -6)
    b.icon = icon
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:RegisterForDrag("LeftButton")
    b:SetScript("OnClick", function(self, btn)
        if btn == "RightButton" then
            local db = ns.GetDB()
            if ns.SetEnabled then ns.SetEnabled(not db.enabled) else db.enabled = not db.enabled end
            print("|cffffcc59Mouse Cursor: Aurelia|r the cursor is " .. (db.enabled and "on" or "off") .. ".")
            ns.MinimapUpdate()
            if ns.RefreshPanel then ns.RefreshPanel() end
            if GameTooltip and GameTooltip:IsShown() and GameTooltip:GetOwner() == self then tooltip(self) end
        else
            ns.TogglePanel()
        end
    end)
    b:SetScript("OnDragStart", function(self)
        self.dragging = true
        if GameTooltip then GameTooltip:Hide() end
        self:SetScript("OnUpdate", onDrag)
    end)
    b:SetScript("OnDragStop", function(self) self.dragging = false; self:SetScript("OnUpdate", nil); place() end)
    b:SetScript("OnEnter", tooltip)
    b:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    button = b
end
-- shown or not, where, and its sign gold while the cursor is on, grey while it is off
function ns.MinimapUpdate()
    if not button then
        if not pcall(build) or not button then return end
    end
    local db = ns.GetDB()
    if db.minimapHide then button:Hide() else button:Show() end
    if db.enabled then button.icon:SetVertexColor(GOLD[1], GOLD[2], GOLD[3], 1) else button.icon:SetVertexColor(0.55, 0.55, 0.55, 1) end
    place()
end
ns.afterLogin[#ns.afterLogin + 1] = ns.MinimapUpdate
