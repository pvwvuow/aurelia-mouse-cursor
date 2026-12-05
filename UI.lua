local ADDON, ns = ...

-- The settings window: /mca.
-- Built from plain frames, textures and font strings only (no templates of the game), so it looks and works the
-- same on every game version.
-- 0.26, a new face: the night sky of Aurelia. The cursors sit on an orbit round the Aurelia star, each one shown as
-- what it really draws (a picture taken of the cursor itself). Point at one and it is on the mouse; click and it
-- stays. The star in the middle is "Automatic". The options are a short column on the right.
-- Nothing here draws the cursor: the window only changes what the player chose and asks Core to apply it.

local floor, max, min, sin, cos, pi = math.floor, math.max, math.min, math.sin, math.cos, math.pi
local TEX = ns.TEX

local C = {
    bg     = { 0.030, 0.032, 0.044, 0.98 },
    line   = { 0.330, 0.290, 0.200, 1 },
    accent = { 1.00, 0.80, 0.35, 1 },
    text   = { 1.00, 0.97, 0.90, 1 },
    dim    = { 0.70, 0.67, 0.60, 1 },
    hover  = { 0.155, 0.128, 0.070, 1 },
    faint  = { 1, 1, 1, 0.045 },
    danger = { 0.96, 0.40, 0.36, 1 },
}
local GLYPH = { close = TEX .. "ui_close.tga", diamond = TEX .. "ui_diamond.tga", mark = TEX .. "ui_mark.tga", star = TEX .. "ui_star.tga" }

-- ------------------------------------------------------------------ the cursors, as the window shows them
local CLASS_COLOR = {
    warrior = { 0.78, 0.61, 0.43 }, paladin = { 0.96, 0.55, 0.73 }, hunter = { 0.67, 0.83, 0.45 }, rogue = { 1.00, 0.96, 0.41 },
    priest  = { 1.00, 1.00, 1.00 }, shaman  = { 0.30, 0.64, 0.98 }, mage   = { 0.41, 0.80, 0.94 }, warlock = { 0.66, 0.59, 0.88 },
    druid   = { 1.00, 0.49, 0.04 }, dk      = { 0.88, 0.22, 0.30 }, monk   = { 0.20, 1.00, 0.60 }, dh      = { 0.72, 0.36, 0.94 },
    evoker  = { 0.30, 0.78, 0.74 },
}
-- Every class with its cursors, in the game's own order of classes. The ring shows the classes that this version of
-- the game has (ns.GameHas); the others stand in a row under it. A class with more than one cursor (one for each
-- spec) has one medallion: which of them is asked at the right, under the cursor's name.
local CLASSES = {
    { class = "warrior", file = "WARRIOR",     name = "Warrior",      looks = { { key = "warrior" } } },
    { class = "paladin", file = "PALADIN",     name = "Paladin",      looks = { { key = "paladin" } } },
    { class = "hunter",  file = "HUNTER",      name = "Hunter",       looks = { { key = "hunter" } } },
    { class = "rogue",   file = "ROGUE",       name = "Rogue",        looks = { { key = "rogue" } } },
    { class = "priest",  file = "PRIEST",      name = "Priest",       looks = { { key = "priest" } } },
    { class = "dk",      file = "DEATHKNIGHT", name = "Death Knight", looks = { { key = "blood", name = "Blood" }, { key = "frost", name = "Frost" }, { key = "unholy", name = "Unholy" } } },
    { class = "shaman",  file = "SHAMAN",      name = "Shaman",       looks = { { key = "shaman" } } },
    { class = "mage",    file = "MAGE",        name = "Mage",         looks = { { key = "arcane", name = "Arcane" }, { key = "fire", name = "Fire" }, { key = "magefrost", name = "Frost" } } },
    { class = "warlock", file = "WARLOCK",     name = "Warlock",      looks = { { key = "warlock" } } },
    { class = "monk",    file = "MONK",        name = "Monk",         looks = { { key = "monk" } } },
    { class = "druid",   file = "DRUID",       name = "Druid",        looks = { { key = "druid" } } },
    { class = "dh",      file = "DEMONHUNTER", name = "Demon Hunter", looks = { { key = "demonhunter" } } },
    { class = "evoker",  file = "EVOKER",      name = "Evoker",       looks = { { key = "evoker" } } },
}
local LOOK_NAME = {
    warrior = "Warrior", paladin = "Paladin", hunter = "Hunter", rogue = "Rogue", priest = "Priest", shaman = "Shaman",
    arcane = "Mage: Arcane", fire = "Mage: Fire", magefrost = "Mage: Frost", warlock = "Warlock", druid = "Druid",
    blood = "Death Knight: Blood", frost = "Death Knight: Frost", unholy = "Death Knight: Unholy",
    monk = "Monk", demonhunter = "Demon Hunter", evoker = "Evoker",
}
local LOOK_CLASS, LOOK_ENTRY = {}, {}             -- a cursor's class, and that class's line in CLASSES
for _, e in ipairs(CLASSES) do
    for _, l in ipairs(e.looks) do LOOK_CLASS[l.key] = e.class; LOOK_ENTRY[l.key] = e end
end
local function lookColor(key) return CLASS_COLOR[LOOK_CLASS[key] or ""] or C.text end
local function lookName(key) return LOOK_NAME[key] or (ns.looks[key] and ns.looks[key].name) or tostring(key) end

-- ------------------------------------------------------------------ a small kit of parts
local function bodyFont()
    if GameFontNormal and GameFontNormal.GetFont then
        local f = GameFontNormal:GetFont()
        if f then return f end
    end
    return STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
end
local fantasy
local function titleFont()                       -- the game's serif; the normal font where a game version has not got it
    if fantasy == nil then
        fantasy = false
        local good, res = pcall(function()
            local fs = UIParent:CreateFontString(nil, "OVERLAY")
            return fs:SetFont("Fonts\\MORPHEUS.TTF", 14, "")
        end)
        if good and res ~= false then fantasy = "Fonts\\MORPHEUS.TTF" end
    end
    return fantasy or bodyFont()
end
local function Text(parent, str, size, color, justify, layer)
    local fs = parent:CreateFontString(nil, layer or "OVERLAY", "GameFontHighlight")
    fs:SetFont(bodyFont(), size or 12, "")
    local c = color or C.text
    fs:SetTextColor(c[1], c[2], c[3], c[4] or 1)
    fs:SetJustifyH(justify or "LEFT")
    if str then fs:SetText(str) end
    return fs
end
local function Title(parent, str, size, color, justify, layer)
    local fs = Text(parent, nil, size or 16, color or C.accent, justify, layer)
    fs:SetFont(titleFont(), size or 16, "")
    if str then fs:SetText(str) end
    return fs
end
local function Solid(parent, layer, c, sub)
    local t = parent:CreateTexture(nil, layer or "BACKGROUND", nil, sub or 0)
    t:SetColorTexture(c[1], c[2], c[3], c[4] or 1)
    return t
end
local function Glyph(parent, name, size, c, layer)
    local t = parent:CreateTexture(nil, layer or "ARTWORK")
    t:SetTexture(GLYPH[name])
    t:SetSize(size, size)
    c = c or C.text
    t:SetVertexColor(c[1], c[2], c[3], c[4] or 1)
    return t
end
local function Border(f, c)
    c = c or C.line
    local e = {}
    e.t = Solid(f, "BORDER", c); e.t:SetPoint("TOPLEFT"); e.t:SetPoint("TOPRIGHT"); e.t:SetHeight(1)
    e.b = Solid(f, "BORDER", c); e.b:SetPoint("BOTTOMLEFT"); e.b:SetPoint("BOTTOMRIGHT"); e.b:SetHeight(1)
    e.l = Solid(f, "BORDER", c); e.l:SetPoint("TOPLEFT"); e.l:SetPoint("BOTTOMLEFT"); e.l:SetWidth(1)
    e.r = Solid(f, "BORDER", c); e.r:SetPoint("TOPRIGHT"); e.r:SetPoint("BOTTOMRIGHT"); e.r:SetWidth(1)
    f.edges = e
    function f:SetBorderColor(r, g, b, a)
        for _, t in pairs(self.edges) do t:SetColorTexture(r, g, b, a or 1) end
    end
end
-- A window: the night sky, a hairline round it, a second faint one inside, a small gold diamond on each inner corner.
local function Window(name, w, h)
    local f = CreateFrame("Frame", name, UIParent)
    f:SetSize(w, h)
    f.bg = f:CreateTexture(nil, "BACKGROUND", nil, -8)
    f.bg:SetTexture(TEX .. "ui_sky.tga"); f.bg:SetAllPoints(); f.bg:SetVertexColor(1, 1, 1, C.bg[4])
    Border(f, C.line)
    local IN = 5
    local function hair(p1, p2, wide)
        local t = Solid(f, "BORDER", C.line); t:SetAlpha(0.42)
        t:SetPoint(p1, f, p1, (p1:find("LEFT") and IN or -IN), (p1:find("TOP") and -IN or IN))
        t:SetPoint(p2, f, p2, (p2:find("LEFT") and IN or -IN), (p2:find("TOP") and -IN or IN))
        if wide then t:SetHeight(1) else t:SetWidth(1) end
    end
    hair("TOPLEFT", "TOPRIGHT", true); hair("BOTTOMLEFT", "BOTTOMRIGHT", true); hair("TOPLEFT", "BOTTOMLEFT"); hair("TOPRIGHT", "BOTTOMRIGHT")
    for _, p in ipairs({ "TOPLEFT", "TOPRIGHT", "BOTTOMLEFT", "BOTTOMRIGHT" }) do
        local g = f:CreateTexture(nil, "ARTWORK"); g:SetTexture(GLYPH.diamond); g:SetSize(7, 7)
        g:SetVertexColor(C.accent[1], C.accent[2], C.accent[3], 1)
        g:SetPoint("CENTER", f, p, (p:find("LEFT") and IN or -IN) + (p:find("LEFT") and 0.5 or -0.5), (p:find("TOP") and -IN or IN) + (p:find("TOP") and -0.5 or 0.5))
    end
    return f
end
local function Tip(f, title, text)
    f.tipTitle, f.tipText = title, text
    f:HookScript("OnEnter", function(self)
        if not GameTooltip or not self.tipTitle then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(self.tipTitle, 1, 0.82, 0.38)
        if self.tipText then GameTooltip:AddLine(self.tipText, 0.92, 0.90, 0.84, true) end
        GameTooltip:Show()
    end)
    f:HookScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
end

local hovers = {}                                 -- every part that lights up under the mouse
local function calm(b, fn) b.Calm = fn; hovers[#hovers + 1] = b end
local function calmAll() for _, b in ipairs(hovers) do b:Calm() end end
-- a button: a hairline frame; a warm fill and a gold edge under the mouse
local function Button(parent, label, w, h, onClick)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(w, h)
    b.bg = Solid(b, "BACKGROUND", C.faint); b.bg:SetAllPoints()
    Border(b, C.line)
    b.text = Text(b, label, 12, C.text, "CENTER")
    b.text:SetPoint("LEFT", 6, 0); b.text:SetPoint("RIGHT", -6, 0)
    b.text:SetWordWrap(false)
    b.onClick = onClick
    b:RegisterForClicks("LeftButtonUp")
    function b:Refresh()
        if self.hovering then
            self.bg:SetColorTexture(C.hover[1], C.hover[2], C.hover[3], 0.95)
            self:SetBorderColor(C.accent[1], C.accent[2], C.accent[3], 1)
        else
            self.bg:SetColorTexture(C.faint[1], C.faint[2], C.faint[3], C.faint[4])
            self:SetBorderColor(C.line[1], C.line[2], C.line[3], 1)
        end
        local tc = self.textColor or C.text
        self.text:SetTextColor(tc[1], tc[2], tc[3], 1)
    end
    function b:SetLabel(t) self.text:SetText(t or "") end
    b:SetScript("OnEnter", function(self) self.hovering = true; self:Refresh() end)
    b:SetScript("OnLeave", function(self) self.hovering = false; self:Refresh() end)
    b:SetScript("OnClick", function(self) if self.onClick then self.onClick(self) end end)
    calm(b, function(self) self.hovering = false; self:Refresh() end)
    b:Refresh()
    return b
end
-- a bare glyph that lights up gold (the close cross)
local function IconButton(parent, glyph, size, hit, onClick)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(hit, hit)
    b.icon = Glyph(b, glyph, size, C.dim); b.icon:SetPoint("CENTER")
    b:RegisterForClicks("LeftButtonUp")
    b:SetScript("OnEnter", function(self) self.icon:SetVertexColor(C.accent[1], C.accent[2], C.accent[3], 1) end)
    b:SetScript("OnLeave", function(self) self.icon:SetVertexColor(C.dim[1], C.dim[2], C.dim[3], 1) end)
    b:SetScript("OnClick", function(self) if onClick then onClick(self) end end)
    calm(b, function(self) self.icon:SetVertexColor(C.dim[1], C.dim[2], C.dim[3], 1) end)
    return b
end
-- a line of text to click
local function Link(parent, label, w, onClick)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(w, 16)
    b.text = Text(b, label, 11, C.dim)
    b.text:SetPoint("LEFT", 0, 0); b.text:SetPoint("RIGHT", 0, 0)
    b.text:SetWordWrap(false)
    b:RegisterForClicks("LeftButtonUp")
    b:SetScript("OnEnter", function(self) self.text:SetTextColor(C.accent[1], C.accent[2], C.accent[3], 1) end)
    b:SetScript("OnLeave", function(self) self.text:SetTextColor(C.dim[1], C.dim[2], C.dim[3], 1) end)
    b:SetScript("OnClick", function(self) if onClick then onClick(self) end end)
    calm(b, function(self) self.text:SetTextColor(C.dim[1], C.dim[2], C.dim[3], 1) end)
    return b
end
local function mix(a, b, k) return a + (b - a) * k end
-- A switch: a short hairline with a diamond on it. Off, the diamond lies dim at the left end; on, it is gold at the
-- right end and the line behind it is gold. It slides when it is clicked.
local SW = 30
local function Switch(parent, label, w, getter, setter, tip)
    local f = CreateFrame("Button", nil, parent)
    f:SetSize(w, 24)
    f.label = Text(f, label, 12, C.text)
    f.label:SetPoint("LEFT", 0, 0); f.label:SetPoint("RIGHT", f, "RIGHT", -(SW + 22), 0)
    f.label:SetWordWrap(false)
    f.text = f.label
    f.track = Solid(f, "ARTWORK", C.line); f.track:SetPoint("RIGHT", f, "RIGHT", -8, 0); f.track:SetSize(SW, 1)
    f.fill = Solid(f, "ARTWORK", C.accent, 1); f.fill:SetPoint("LEFT", f.track, "LEFT", 0, 0); f.fill:SetHeight(1)
    f.knob = Glyph(f, "diamond", 13, C.dim, "OVERLAY")
    f.pos, f.target = 0, 0
    f:RegisterForClicks("LeftButtonUp")
    function f:Paint()
        local p = self.pos
        self.knob:ClearAllPoints(); self.knob:SetPoint("CENTER", self.track, "LEFT", SW * p, 0)
        local lift = self.hovering and 1 or 0
        self.knob:SetVertexColor(mix(C.dim[1], C.accent[1], max(p, lift * 0.5)), mix(C.dim[2], C.accent[2], max(p, lift * 0.5)), mix(C.dim[3], C.accent[3], max(p, lift * 0.5)), 1)
        if p > 0.02 then self.fill:SetWidth(SW * p); self.fill:Show() else self.fill:Hide() end
        local lc = self.hovering and C.accent or C.text
        self.label:SetTextColor(lc[1], lc[2], lc[3], (p > 0.5 or self.hovering) and 1 or 0.72)
    end
    function f:Refresh(snap)
        self.on = getter() and true or false
        self.target = self.on and 1 or 0
        if snap then self.pos = self.target end
        self:Paint()
    end
    function f:Slide(dt)                         -- called every frame while the window is open
        if self.pos == self.target then return end
        self.pos = self.pos + (self.target - self.pos) * min(1, dt * 16)
        if math.abs(self.target - self.pos) < 0.01 then self.pos = self.target end
        self:Paint()
    end
    f:SetScript("OnClick", function(self) setter(not getter()); self:Refresh(); if self.after then self.after() end end)
    f:SetScript("OnEnter", function(self) self.hovering = true; self:Paint() end)
    f:SetScript("OnLeave", function(self) self.hovering = false; self:Paint() end)
    calm(f, function(self) self.hovering = false; self:Paint() end)
    if tip then Tip(f, label, tip) end
    return f
end
-- a slider: a hairline, filled with gold up to a diamond
local function Slider(parent, label, w, lo, hi, step, getter, setter, fmt)
    local THUMB, INSET = 14, 6
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(w, 40)
    f.busy = true
    f.label = Text(f, label, 12, C.text); f.label:SetPoint("TOPLEFT", 0, 0)
    f.value = Text(f, "", 12, C.accent, "RIGHT"); f.value:SetPoint("TOPRIGHT", 0, 0)
    local s = CreateFrame("Slider", nil, f)
    s:SetPoint("TOPLEFT", f, "TOPLEFT", INSET, -22); s:SetPoint("TOPRIGHT", f, "TOPRIGHT", -INSET, -22)
    s:SetHeight(14)
    s:SetOrientation("HORIZONTAL")
    s:SetMinMaxValues(lo, hi)
    s:SetValueStep(step)
    if s.SetObeyStepOnDrag then s:SetObeyStepOnDrag(true) end
    local track = Solid(s, "BACKGROUND", C.line); track:SetPoint("LEFT"); track:SetPoint("RIGHT"); track:SetHeight(1)
    local fill = Solid(s, "BORDER", C.accent); fill:SetPoint("LEFT", s, "LEFT", 0, 0); fill:SetHeight(1)
    s:SetThumbTexture(GLYPH.diamond)
    local th = s:GetThumbTexture()
    if th then th:SetSize(THUMB, THUMB); th:SetVertexColor(C.accent[1], C.accent[2], C.accent[3], 1) end
    f.slider = s
    local trackW = w - 2 * INSET
    local function round(v) return floor(v / step + 0.5) * step end
    local function show(v)
        f.value:SetText(fmt(v))
        local frac = (v - lo) / (hi - lo)
        if frac <= 0.001 then fill:Hide() else fill:SetWidth(max(1, THUMB / 2 + frac * (trackW - THUMB))); fill:Show() end
    end
    s:SetScript("OnValueChanged", function(_, v)
        if f.busy then return end
        v = max(lo, min(hi, round(v)))
        show(v)
        if f.cur ~= v then f.cur = v; setter(v) end
    end)
    if th then
        s:SetScript("OnEnter", function() th:SetVertexColor(1, 1, 1, 1) end)
        s:SetScript("OnLeave", function() th:SetVertexColor(C.accent[1], C.accent[2], C.accent[3], 1) end)
        calm(f, function() th:SetVertexColor(C.accent[1], C.accent[2], C.accent[3], 1) end)
    end
    function f:Refresh()
        self.busy = true
        local v = getter()
        if type(v) ~= "number" then v = lo end
        v = max(lo, min(hi, round(v)))
        s:SetValue(v)
        self.cur = v
        show(v)
        self.busy = false
    end
    return f
end
-- One cursor to pick: a round medallion with a picture of what the cursor really draws (taken from the cursor itself),
-- a rim in the colour of its class, its name beside or under it. Under the mouse it grows and lights up; the one that
-- is chosen has a gold rim and a slow gold light round it.
local function Crest(parent, size, label, color, art, side)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(size, size)
    b.size, b.color = size, color
    b.halo = b:CreateTexture(nil, "BACKGROUND"); b.halo:SetTexture(TEX .. "ui_halo.tga"); b.halo:SetBlendMode("ADD"); b.halo:SetPoint("CENTER")
    b.plate = b:CreateTexture(nil, "BORDER"); b.plate:SetTexture(TEX .. "ui_plate.tga"); b.plate:SetPoint("CENTER")
    b.art = b:CreateTexture(nil, "ARTWORK"); b.art:SetTexture(art); b.art:SetPoint("CENTER")
    b.rim = b:CreateTexture(nil, "OVERLAY"); b.rim:SetTexture(TEX .. "ui_rim.tga"); b.rim:SetPoint("CENTER")
    b.text = Text(b, label, 11, color, (side == "RIGHT") and "LEFT" or "CENTER")
    if side == "RIGHT" then b.text:SetPoint("LEFT", b, "RIGHT", 8, 0) else b.text:SetPoint("TOP", b, "BOTTOM", 0, -4) end
    b.k, b.s, b.pop, b.glow = 0, 0, 1, 1         -- lit by the mouse, lit by being chosen, grown in (the window opening), the slow pulse
    b:RegisterForClicks("LeftButtonUp")
    function b:Paint()
        local k, s = self.k, self.s
        local z = self.size * (1 + 0.13 * k + 0.05 * s) * (0.72 + 0.28 * self.pop)
        self.plate:SetSize(z, z); self.rim:SetSize(z, z); self.halo:SetSize(z * 1.42, z * 1.42)
        local az = z * (self.artScale or 0.92)
        self.art:SetSize(az, az)
        local c, g = self.color, C.accent
        local lit = max(k, s)
        self.rim:SetVertexColor(mix(c[1], g[1], s), mix(c[2], g[2], s), mix(c[3], g[3], s), 0.5 + 0.5 * lit)
        local ha = 0.60 * s * self.glow + 0.42 * k * (1 - s)
        if ha > 0.01 then
            self.halo:SetVertexColor(mix(c[1], g[1], s), mix(c[2], g[2], s), mix(c[3], g[3], s), ha); self.halo:Show()
        else self.halo:Hide() end
        local v = 0.74 + 0.26 * lit
        if self.tint then self.art:SetVertexColor(self.tint[1] * v, self.tint[2] * v, self.tint[3] * v, 1) else self.art:SetVertexColor(v, v, v, 1) end
        self:SetAlpha((self.missing and 0.32 or 1) * self.pop)
    end
    function b:Lit(dt)                           -- every frame while the window is open: towards what it should be
        local tk, ts = (self.hovering and not self.missing) and 1 or 0, self.on and 1 or 0
        local moved = false
        if self.k ~= tk then self.k = self.k + (tk - self.k) * min(1, dt * 14); if math.abs(tk - self.k) < 0.01 then self.k = tk end; moved = true end
        if self.s ~= ts then self.s = self.s + (ts - self.s) * min(1, dt * 9); if math.abs(ts - self.s) < 0.01 then self.s = ts end; moved = true end
        return moved
    end
    b:SetScript("OnEnter", function(self) self.hovering = true; if self.onEnter and not self.missing then self.onEnter(self) end end)
    b:SetScript("OnLeave", function(self) self.hovering = false; if self.onLeave then self.onLeave(self) end end)
    b:SetScript("OnClick", function(self) if self.onClick and not self.missing then self.onClick(self) end end)
    calm(b, function(self) self.hovering = false end)
    return b
end

-- ------------------------------------------------------------------ the window
local W, H = 760, 600
local STAGE_X, STAGE_W = 22, 404                  -- the left part: the orbit
local OX, OY = STAGE_X + STAGE_W / 2, 252         -- the orbit's centre, from the window's upper left corner (lower when no class stands under it)
local ORBIT = 140                                 -- its radius (ui_orbit.tga is drawn for exactly this)
local CREST, CREST_AUTO, CREST_DK = 54, 78, 42     -- CREST is 48 when twelve classes or more stand on the ring
local RX = STAGE_X + STAGE_W + 34                 -- where the right column starts
local RW = W - RX - 26
local win
local parts = {}                                  -- everything that shows a setting: each has a Refresh
local function refreshAll(snap) for _, p in ipairs(parts) do p:Refresh(snap) end end
local function hex(c) return string.format("|cff%02x%02x%02x", floor(c[1] * 255 + 0.5), floor(c[2] * 255 + 0.5), floor(c[3] * 255 + 0.5)) end

local function chosen() return ns.GetDB().look or "auto" end
local function choose(key)
    ns.SetLook(key)
    ns.Try(nil)
    local e = LOOK_ENTRY[key]
    if e and #e.looks > 1 then                    -- which of the class's cursors it was is kept for the next click on the class
        local db = ns.GetDB()
        if type(db.variant) ~= "table" then db.variant = {} end
        db.variant[e.class] = key
    end
    refreshAll()
end
-- the cursor a click on a class gives: the one that is chosen, else the one last chosen for that class, else the one
-- of the player's own spec, else the class's first
local function classLook(e)
    local c = chosen()
    if LOOK_ENTRY[c] == e then return c end
    local v = ns.GetDB().variant
    v = type(v) == "table" and v[e.class]
    if v and LOOK_ENTRY[v] == e and ns.looks[v] then return v end
    local own = ns.OwnLookKey()
    if own and LOOK_ENTRY[own] == e then return own end
    for _, l in ipairs(e.looks) do if ns.looks[l.key] then return l.key end end   -- a cursor whose file did not load is passed over
    return e.looks[1].key
end

local function savePos()
    local p, _, rp, x, y = win:GetPoint(1)
    if type(p) == "string" and type(x) == "number" and type(y) == "number" then ns.GetDB().windowPos = { p, rp or p, x, y } end
end
local function restorePos()
    local pos = ns.GetDB().windowPos
    win:ClearAllPoints()
    if type(pos) == "table" and type(pos[1]) == "string" and type(pos[2]) == "string" and type(pos[3]) == "number" and type(pos[4]) == "number" then
        if pcall(win.SetPoint, win, pos[1], UIParent, pos[2], pos[3], pos[4]) then return end
        win:ClearAllPoints()
    end
    win:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
end

-- where the small stars of the window's sky lie (from the orbit's centre), how big, how fast they twinkle
local STARS = { { -172, 96, 3, 1.1 }, { -118, 150, 2, 1.7 }, { 96, 168, 3, 0.9 }, { 178, 64, 2, 1.4 }, { 186, -92, 3, 1.2 }, { 64, -74, 2, 2.0 },
                { -66, 58, 2, 1.5 }, { -182, -58, 3, 0.8 }, { -84, -192, 2, 1.3 }, { 150, -196, 3, 1.0 }, { 20, 96, 2, 1.8 }, { -150, -150, 2, 1.6 } }

local function build()
    local db = ns.GetDB()
    if type(db.variant) ~= "table" then db.variant = {} end
    local everyClass = true
    for _, e in ipairs(CLASSES) do if not ns.GameHas(e.file) then everyClass = false end end
    local OY = OY + (everyClass and 38 or 0)      -- no row under the ring: the ring stands in the middle of its part
    -- the more classes this game version has, the smaller the medallions and the wider the ring, so that a name under
    -- one never touches the next one
    local nRing = 0
    for _, e in ipairs(CLASSES) do if ns.GameHas(e.file) then nRing = nRing + 1 end end
    local ORBIT = (nRing >= 13) and 158 or (nRing == 12) and 150 or ORBIT
    local crest = (nRing >= 12) and 46 or (nRing == 11) and 50 or CREST
    local f = Window("AureliaCursorSettings", W, H)
    win = f
    f:SetFrameStrata("DIALOG")
    f:SetToplevel(true)
    f:SetMovable(true)
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    f:Hide()
    restorePos()
    local level = f:GetFrameLevel() or 1

    -- ---- the head: drag it to move the window
    local bar = CreateFrame("Frame", nil, f)
    bar:SetPoint("TOPLEFT", 0, 0); bar:SetPoint("TOPRIGHT", -52, 0); bar:SetHeight(60)
    bar:SetFrameLevel(level + 1)
    bar:EnableMouse(true)
    bar:RegisterForDrag("LeftButton")
    bar:SetScript("OnDragStart", function() f:StartMoving() end)
    bar:SetScript("OnDragStop", function() f:StopMovingOrSizing(); savePos() end)
    local logo = Glyph(f, "mark", 30, C.accent); logo:SetPoint("TOPLEFT", 22, -17)
    local title = Title(f, "Aurelia", 26, C.accent); title:SetPoint("LEFT", logo, "RIGHT", 10, 0)
    local sub = Text(f, "MOUSE CURSOR", 10, C.dim); sub:SetPoint("BOTTOMLEFT", title, "BOTTOMRIGHT", 12, 5)
    local ver = Text(f, "v" .. ns.VERSION, 10, C.dim, "RIGHT"); ver:SetPoint("TOPRIGHT", -52, -27); ver:SetAlpha(0.8)
    -- 1.2.0: the cursor on or off, at once, from the top of the window
    local power = Switch(f, "Cursor on", 128, function() return db.enabled end, function(v) ns.SetEnabled(v) end,
        "The whole addon on or off. Off: the game's own arrow is all you see. Also: right-click the minimap button, or bind a key (Key Bindings, AddOns).")
    power:SetPoint("TOPRIGHT", -96, -22); power:SetFrameLevel(level + 10)
    power.after = function() power.label:SetText(db.enabled and "Cursor on" or "Cursor off") end
    local powerRefresh = power.Refresh
    function power:Refresh(snap) powerRefresh(self, snap); self.label:SetText(db.enabled and "Cursor on" or "Cursor off") end
    f.power = power
    local close = IconButton(f, "close", 13, 32, function() f:Hide() end)
    close:SetPoint("TOPRIGHT", -12, -14); close:SetFrameLevel(level + 10)
    Tip(close, "Close", "You can also press Esc.")
    -- a hairline under the head, a diamond in its middle
    local hl = Solid(f, "ARTWORK", C.line); hl:SetPoint("TOPLEFT", 22, -62); hl:SetPoint("TOPRIGHT", f, "TOP", -10, -62); hl:SetHeight(1)
    local hr = Solid(f, "ARTWORK", C.line); hr:SetPoint("TOPLEFT", f, "TOP", 10, -62); hr:SetPoint("TOPRIGHT", -22, -62); hr:SetHeight(1)
    local hd = Glyph(f, "diamond", 7, C.accent); hd:SetPoint("CENTER", f, "TOP", 0, -62)

    -- ---- the sky: the orbit, a ring of dots that turns inside it, a few stars that twinkle
    local stage = CreateFrame("Frame", nil, f)
    stage:SetPoint("TOPLEFT", STAGE_X, -66); stage:SetSize(STAGE_W, H - 66 - 48)
    stage:SetFrameLevel(level + 1)
    local function at(obj, x, y, point) obj:SetPoint(point or "CENTER", f, "TOPLEFT", OX + x, -(OY - y)) end
    local Q = 160 * ORBIT / 140                   -- ui_orbit.tga is drawn for a ring of 140
    local quarters = { { "BOTTOMLEFT", 0, 1, 0, 1 }, { "BOTTOMRIGHT", 1, 0, 0, 1 }, { "TOPLEFT", 0, 1, 1, 0 }, { "TOPRIGHT", 1, 0, 1, 0 } }
    f.orbit = {}
    for i, q in ipairs(quarters) do
        local t = stage:CreateTexture(nil, "BACKGROUND")
        t:SetTexture(TEX .. "ui_orbit.tga"); t:SetSize(Q, Q); t:SetTexCoord(q[2], q[3], q[4], q[5])
        t:SetVertexColor(C.accent[1], C.accent[2], C.accent[3], 0.42)
        at(t, 0, 0, q[1])
        f.orbit[i] = t
    end
    local dots = stage:CreateTexture(nil, "BACKGROUND", nil, 1)
    dots:SetTexture(TEX .. "ui_dots.tga"); dots:SetSize(200, 200); dots:SetVertexColor(C.accent[1], C.accent[2], C.accent[3], 0.38)
    at(dots, 0, 0)
    local stars = {}
    for i, sdef in ipairs(STARS) do
        local t = stage:CreateTexture(nil, "BACKGROUND", nil, 2)
        t:SetTexture(TEX .. "soft.tga"); t:SetBlendMode("ADD"); t:SetSize(sdef[3] * 2.4, sdef[3] * 2.4)
        t:SetVertexColor(1, 0.90, 0.66, 0.5)
        at(t, sdef[1], sdef[2])
        stars[i] = t
    end

    -- ---- the cursors: the classes of this game version on the ring, the others in a row under it
    local ring, rest = {}, {}
    for _, e in ipairs(CLASSES) do
        if ns.GameHas(e.file) then ring[#ring + 1] = e else rest[#rest + 1] = e end
    end
    f.ringN, f.restN = #ring, #rest
    f.tiles = {}
    local order = {}                              -- in the order they come in when the window opens
    local function addCrest(e, size, x, y)
        local t = Crest(f, size, e.name, CLASS_COLOR[e.class], TEX .. "thumb_" .. classLook(e) .. ".tga")
        at(t, x, y)
        t:SetFrameLevel(level + 3)
        t.entry = e
        t.missing = true                          -- dead only when not one of the class's cursors loaded
        for _, l in ipairs(e.looks) do if ns.looks[l.key] then t.missing = false end end
        t.onClick = function() choose(classLook(e)) end
        function t:Refresh()
            local k = classLook(e)                -- the picture is of the cursor a click would give
            if self.artKey ~= k then self.artKey = k; self.art:SetTexture(TEX .. "thumb_" .. k .. ".tga") end
            self.on = (LOOK_ENTRY[chosen()] == e)
            self:Paint()
        end
        parts[#parts + 1] = t
        f.tiles[#f.tiles + 1] = t
        order[#order + 1] = t
        return t
    end
    -- the star in the middle: Automatic
    local auto = Crest(f, CREST_AUTO, "Automatic", C.accent, GLYPH.star)
    at(auto, 0, 0)
    auto:SetFrameLevel(level + 3)
    auto.tint, auto.artScale = C.accent, 0.80
    auto.text:SetTextColor(C.text[1], C.text[2], C.text[3], 1)
    auto.text:ClearAllPoints(); auto.text:SetPoint("TOP", auto, "BOTTOM", 0, -6)
    auto.text:SetFont((auto.text:GetFont()), 12, "")
    auto.info = Text(f, "", 10, C.dim, "CENTER"); auto.info:SetPoint("TOP", auto.text, "BOTTOM", 0, -3)
    auto.info:SetWidth(190); auto.info:SetWordWrap(false)
    auto.onClick = function() choose("auto") end
    function auto:Refresh()
        self.on = (chosen() == "auto")
        local own = ns.OwnLookKey()
        if own then self.info:SetText("yours: " .. hex(lookColor(own)) .. ((LOOK_ENTRY[own] and LOOK_ENTRY[own].name) or lookName(own)) .. "|r")
        else self.info:SetText("your class has none yet") end
        self:Paint()
    end
    parts[#parts + 1] = auto
    f.auto = auto
    order[1] = auto
    for i, e in ipairs(ring) do
        local a = (i - 1) * 2 * pi / #ring
        addCrest(e, crest, ORBIT * sin(a), ORBIT * cos(a))
    end
    -- under the ring: the classes that only other versions of the game have (none on the newest one)
    if #rest > 0 then
        local cap = Text(f, "Classes of other versions of the game", 10, C.dim, "CENTER")
        cap:SetPoint("TOP", f, "TOPLEFT", OX, -(OY + ORBIT + CREST / 2 + 30))
        local capL = Solid(f, "ARTWORK", C.line); capL:SetHeight(1); capL:SetPoint("RIGHT", cap, "LEFT", -10, 0); capL:SetWidth(46); capL:SetAlpha(0.6)
        local capR = Solid(f, "ARTWORK", C.line); capR:SetHeight(1); capR:SetPoint("LEFT", cap, "RIGHT", 10, 0); capR:SetWidth(46); capR:SetAlpha(0.6)
        local rowY = -(ORBIT + CREST / 2 + 30 + 14 + 12 + CREST_DK / 2)
        local step = 100
        for i, e in ipairs(rest) do addCrest(e, CREST_DK, (i - 1 - (#rest - 1) / 2) * step, rowY) end
    end

    -- ---- right: what is on the mouse now
    local now = CreateFrame("Frame", nil, f)
    now:SetSize(RW, 92); now:SetPoint("TOPLEFT", RX, -80)
    now:SetFrameLevel(level + 3)
    now.cap = Text(now, "On your mouse now", 10, C.dim); now.cap:SetPoint("TOPLEFT", 0, 0)
    now.name = Title(now, "", 22, C.text); now.name:SetPoint("TOPLEFT", 0, -15); now.name:SetWidth(RW)
    now.name:SetWordWrap(false)
    -- a class with a cursor for each spec: which one
    now.vars = {}
    for i = 1, 3 do
        local b = CreateFrame("Button", nil, now)
        b:SetSize(66, 18); b:SetPoint("TOPLEFT", (i - 1) * 74, -47)
        b.text = Text(b, "", 11, C.dim); b.text:SetPoint("LEFT", 0, 1)
        b.line = Solid(b, "ARTWORK", C.accent); b.line:SetPoint("BOTTOMLEFT", 0, 0); b.line:SetSize(20, 1)
        b:RegisterForClicks("LeftButtonUp")
        function b:Paint()
            local c = (self.active or self.hovering) and C.accent or C.dim
            self.text:SetTextColor(c[1], c[2], c[3], 1)
            if self.active then self.line:Show() else self.line:Hide() end
        end
        b:SetScript("OnClick", function(self) if self.key and not self.active then choose(self.key) end end)
        b:SetScript("OnEnter", function(self) self.hovering = true; self:Paint() end)
        b:SetScript("OnLeave", function(self) self.hovering = false; self:Paint() end)
        calm(b, function(self) self.hovering = false; self:Paint() end)
        now.vars[i] = b
    end
    now.line = Text(now, "", 11, C.dim); now.line:SetWidth(RW); now.line:SetJustifyV("TOP")
    function now:Refresh()
        local look = ns.ActiveLook()
        local key = look and look.key
        if key then
            local c = lookColor(key)
            self.name:SetText(lookName(key)); self.name:SetTextColor(c[1], c[2], c[3], 1)
        else
            self.name:SetText("No cursor"); self.name:SetTextColor(C.dim[1], C.dim[2], C.dim[3], 1)
        end
        local e = key and LOOK_ENTRY[key]
        local several = e and #e.looks > 1 and chosen() ~= "auto"
        for i, b in ipairs(self.vars) do
            local l = several and e.looks[i]
            if l and ns.looks[l.key] then
                b.key, b.active = l.key, (l.key == key)
                b.text:SetText(l.name)
                b:Paint(); b:Show()
            else
                b.key = nil; b:Hide()
            end
        end
        self.line:ClearAllPoints(); self.line:SetPoint("TOPLEFT", 0, several and -72 or -47)
        local say
        if not key then say = "Your class has no cursor of its own yet. Pick one from the ring."
        elseif not db.enabled then say = "The cursor is switched off: turn it on with the switch at the top."
        elseif chosen() == "auto" then say = "Automatic: every character gets the cursor of its own class."
        else say = "Kept for every character. The star in the middle goes back to Automatic." end
        self.line:SetText(say)
    end
    parts[#parts + 1] = now
    f.now = now
    local nsep = Solid(f, "ARTWORK", C.line); nsep:SetPoint("TOPLEFT", RX, -194); nsep:SetSize(RW, 1); nsep:SetAlpha(0.7)

    -- ---- right: two pages. "This cursor": its parts, its size and brightness. "Options": everything else.
    local pages, tabs = {}, {}
    f.checks, f.switches = {}, {}
    f.switches[1], parts[#parts + 1] = f.power, f.power
    f.checks.enabled = f.power                   -- the on/off switch is the one at the top now
    local function showPage(i)
        f.page = i
        for j, pg in ipairs(pages) do
            if j == i then pg:Show() else pg:Hide() end
            tabs[j].active = (j == i); tabs[j]:Paint()
        end
    end
    f.ShowPage = showPage
    for i, label in ipairs({ "THIS CURSOR", "OPTIONS" }) do
        local pg = CreateFrame("Frame", nil, f)
        pg:SetAllPoints(f); pg:SetFrameLevel(level + 2)
        pages[i] = pg
        local b = CreateFrame("Button", nil, f)
        b:SetSize((i == 1) and 96 or 66, 22); b:SetPoint("TOPLEFT", RX + (i - 1) * 110, -195)
        b:SetFrameLevel(level + 4)
        b.text = Text(b, label, 10, C.dim); b.text:SetPoint("LEFT", 0, 0)
        b.line = Solid(b, "OVERLAY", C.accent); b.line:SetPoint("TOPLEFT", 0, 1); b.line:SetSize((i == 1) and 76 or 50, 1)
        b:RegisterForClicks("LeftButtonUp")
        function b:Paint()
            local c = (self.active or self.hovering) and C.accent or C.dim
            self.text:SetTextColor(c[1], c[2], c[3], 1)
            if self.active then self.line:Show() else self.line:Hide() end
        end
        b:SetScript("OnClick", function() showPage(i) end)
        b:SetScript("OnEnter", function(self) self.hovering = true; self:Paint() end)
        b:SetScript("OnLeave", function(self) self.hovering = false; self:Paint() end)
        calm(b, function(self) self.hovering = false; self:Paint() end)
        tabs[i] = b
    end
    f.tabs, f.pages = tabs, pages

    -- page 1: the parts of the cursor that is on the mouse. Each can be switched off; that is kept for that cursor.
    local pieces = { rows = {} }
    pieces.cap = Text(pages[1], "", 11, C.dim); pieces.cap:SetPoint("TOPLEFT", RX, -226); pieces.cap:SetWidth(RW); pieces.cap:SetWordWrap(false)
    for i = 1, 7 do                              -- 1.2.0: seven (the Paladin's shaft of light)
        local row
        row = Switch(pages[1], " ", RW, function() return row.part ~= nil and ns.PartOn(pieces.key, row.part) end,
            function(v) if row.part and pieces.key then ns.SetPart(pieces.key, row.part, v) end end)
        row:SetPoint("TOPLEFT", RX, -(246 + (i - 1) * 28))
        pieces.rows[i] = row
        f.switches[#f.switches + 1] = row
    end
    function pieces:Refresh(snap)
        local l = ns.ActiveLook()
        local key = l and l.key
        if key ~= self.key then snap = true end
        self.key = key
        local list = (l and l.parts) or {}
        for i, row in ipairs(self.rows) do
            local p = list[i]
            if p then
                row.part = p[1]
                row.label:SetText(p[2])
                row:Show(); row:Refresh(snap)
            else
                row.part = nil; row:Hide()
            end
        end
        if not key then self.cap:SetText("Pick a cursor from the ring first.")
        elseif #list == 0 then self.cap:SetText("This cursor has nothing to switch off.")
        else self.cap:SetText("Switch off what you do not want to see.") end
    end
    parts[#parts + 1] = pieces
    f.pieces = pieces
    f.size = Slider(pages[1], "Size", RW, 0.5, 2, 0.05, function() return db.scale end, function(v) db.scale = v end,
        function(v) return string.format("%d%%", floor(v * 100 + 0.5)) end)
    f.size:SetPoint("TOPLEFT", RX, -446)
    parts[#parts + 1] = f.size
    f.strength = Slider(pages[1], "Brightness", RW, 0.1, 1, 0.05, function() return db.intensity end, function(v) db.intensity = v end,
        function(v) return string.format("%d%%", floor(v * 100 + 0.5)) end)
    f.strength:SetPoint("TOPLEFT", RX, -498)
    parts[#parts + 1] = f.strength

    -- page 2: the options
    local y = 230
    local function switch(name, label, get, set, tip, after)
        local c = Switch(pages[2], label, RW, get, set, tip)
        c:SetPoint("TOPLEFT", RX, -y)
        c.after = after or function() now:Refresh() end
        parts[#parts + 1] = c
        f.checks[name] = c
        f.switches[#f.switches + 1] = c
        y = y + 29
        return c
    end
    local function flag(name, label, tip, after)
        return switch(name, label, function() return db[name] end, function(v) db[name] = v and true or false end, tip, after)
    end
    flag("light", "Light on the CPU", "Fewer trail points, and the look is drawn about 35 times a second on the move (22 at rest); its own pieces still follow the mouse on every frame. For a slow computer or a very high frame rate.")
    flag("hideArrow", "Hide the game's own arrow", "Only the drawn cursor is left. Turn it off and the game's arrow lies on top of the cursor.")
    y = y - 3
    local fix = Link(pages[2], "Arrow still there, or a black square?", RW - 14, function() ns.ArrowTest(true) end)
    fix:SetPoint("TOPLEFT", RX + 14, -y)
    Tip(fix, "The arrow will not hide", "Game versions differ in how their arrow can be hidden. This tries the ways one after the other; you say what you see.")
    f.fix = fix
    y = y + 23
    flag("clicks", "Answer my clicks", "Every cursor does something when you click, and something else when you hold a button down.")
    flag("lead", "Keep up with the mouse", "On the move the cursor is drawn a frame ahead, so it does not trail behind your mouse. Turn it off if it feels jumpy.")
    flag("shakeFind", "Shake to find", "Wave the mouse quickly from side to side and the cursor swells for a moment, with a ring around it.")
    flag("combatOnly", "Only while I am in combat", "Outside combat the game's own arrow is shown. While this window is open you see the cursor all the same.")
    flag("hideInMouselook", "Hide while I turn the camera", "The cursor fades away while a mouse button is held to look around, as the game's arrow does.")
    flag("markReturn", "Mark where it comes back", "While you turn the camera a small star shows where the cursor will be when you let go.")
    switch("minimap", "Button at the minimap", function() return not db.minimapHide end,
        function(v) db.minimapHide = not v; if ns.MinimapUpdate then ns.MinimapUpdate() end end,
        "The small round button at the edge of the minimap. Without it, /mca opens this window.")
    local saved = Text(pages[2], "", 10, C.dim)
    saved:SetPoint("TOPLEFT", RX, -(y + 10)); saved:SetWidth(RW); saved:SetJustifyV("TOP")
    -- 1.2.0: what the cursor costs right now, measured by the game itself
    function saved:Refresh()
        local ms, fps = ns.CostNow and ns.CostNow()
        local cost
        if not db.enabled then cost = "Switched off: it costs next to nothing."
        elseif ms and fps and fps > 0 then cost = string.format("Cost now: %.2f ms a frame at %d fps.", ms, floor(fps + 0.5))
        else cost = "Cost now: measuring..." end
        self:SetText("Kept for every character, and through updates. " .. cost)
    end
    parts[#parts + 1] = saved
    f.saved = saved
    showPage(1)

    -- ---- the foot
    local fsep = Solid(f, "ARTWORK", C.line); fsep:SetPoint("BOTTOMLEFT", 22, 46); fsep:SetPoint("BOTTOMRIGHT", -22, 46); fsep:SetHeight(1)
    fsep:SetAlpha(0.7)
    local hint = Text(f, "Click a class to put its cursor on your mouse.", 11, C.dim)
    hint:SetPoint("BOTTOMLEFT", 24, 19); hint:SetWidth(W - 48 - 290); hint:SetWordWrap(false)
    local done = Button(f, "Close", 100, 24, function() f:Hide() end)
    done:SetPoint("BOTTOMRIGHT", -24, 13); done:SetFrameLevel(level + 10)
    local reset = Button(f, "Reset", 160, 24)
    reset:SetPoint("RIGHT", done, "LEFT", -8, 0); reset:SetFrameLevel(level + 10)
    local function disarm()
        reset.armed = nil
        reset:SetLabel("Reset"); reset.textColor = nil; reset:Refresh()
    end
    reset.onClick = function(self)                -- asked twice: the second click within four seconds does it
        if self.armed then
            disarm()
            ns.ResetAll()
            if ns.MinimapUpdate then ns.MinimapUpdate() end
            refreshAll()
        else
            self.armed = 4
            self:SetLabel("Click again to reset"); self.textColor = C.danger; self:Refresh()
        end
    end
    Tip(reset, "Reset", "Every option goes back to how it started, every part of every cursor comes back, and the cursor goes to Automatic.")
    f.reset, f.close = reset, done

    -- ---- the window's own life, only while it is open: it opens with the cursors coming in one after the other,
    -- the sky turns and twinkles, what is under the mouse or chosen lights up, the switches slide
    local tick, age, turn = 0, 0, 0
    local canTurn = dots.SetRotation and true or false
    local function ease(x) x = max(0, min(1, x)); return 1 - (1 - x) * (1 - x) * (1 - x) end
    f.Animate = function(dt)
        age = age + dt
        local opening = age < 1.2
        if opening then f:SetAlpha(min(1, age / 0.16)) elseif f.dimmed then f.dimmed = nil; f:SetAlpha(1) end
        f.dimmed = opening or nil
        local pulse = 0.72 + 0.28 * sin(age * 2.4)
        for i, t in ipairs(order) do
            local pop = opening and ease((age - 0.05 - 0.035 * (i - 1)) / 0.30) or 1
            local moved = t:Lit(dt)
            if moved or t.pop ~= pop or t.s > 0 then t.pop, t.glow = pop, pulse; t:Paint() end
        end
        for _, c in ipairs(f.switches) do c:Slide(dt) end
        turn = turn + dt * 0.05
        if canTurn then dots:SetRotation(turn) end
        for i, t in ipairs(stars) do
            local sdef = STARS[i]
            t:SetAlpha(0.25 + 0.75 * (0.5 + 0.5 * sin(age * sdef[4] + i * 1.7)))
        end
        logo:SetAlpha(0.82 + 0.18 * pulse)
    end
    f:SetScript("OnUpdate", function(_, dt)
        if dt > 0.1 then dt = 0.1 end
        f.Animate(dt)
        if reset.armed then
            reset.armed = reset.armed - dt
            if reset.armed <= 0 then disarm() end
        end
        tick = tick + dt
        if tick < 0.25 then return end
        tick = 0
        now:Refresh()                             -- the class or its talents changed, a command was typed
        if f.saved then f.saved:Refresh() end
        local l = ns.ActiveLook()
        if (l and l.key) ~= pieces.key then pieces:Refresh(true) end
    end)
    f:SetScript("OnShow", function()
        ns.windowOpen = true
        age = 0
        calmAll()
        for _, t in ipairs(order) do t.k, t.s, t.pop = 0, 0, 0 end
        refreshAll(true)
        f.Animate(0)
    end)
    f:SetScript("OnHide", function()
        ns.windowOpen = false
        ns.Try(nil)
        calmAll()
        disarm()
        if GameTooltip then GameTooltip:Hide() end
    end)
    if UISpecialFrames then table.insert(UISpecialFrames, "AureliaCursorSettings") end
end

-- ------------------------------------------------------------------ the helper for a game arrow that will not hide
-- Game versions differ in how the arrow can be hidden, and which way works cannot be read from the game. So the ways
-- are tried one after the other and the player says what he sees. The answer is kept.
local tester
local function buildTester()
    local TWD, THT = 470, 286
    local f = Window("AureliaCursorArrowTest", TWD, THT)
    f:SetPoint("TOP", UIParent, "TOP", 0, -90)
    f:SetFrameStrata("FULLSCREEN_DIALOG")
    f:EnableMouse(true)
    f:Hide()
    f.title = Title(f, "", 18, C.accent); f.title:SetPoint("TOPLEFT", 18, -14); f.title:SetWidth(TWD - 36); f.title:SetWordWrap(false)
    f.body = Text(f, "", 12, C.text); f.body:SetPoint("TOPLEFT", 18, -44); f.body:SetWidth(TWD - 36); f.body:SetJustifyV("TOP")
    f.info = Text(f, "", 10, C.dim); f.info:SetPoint("BOTTOMLEFT", 18, 16); f.info:SetWidth(TWD - 36 - 100); f.info:SetWordWrap(false)
    local function say(msg) print("|cffffcc59Mouse Cursor: Aurelia|r " .. msg) end
    local function show()
        f.title:SetText("Hiding the game's arrow: try " .. f.try)
        f.body:SetText("Move the mouse off this window, over empty ground in the game world. Look at it, and click something there. Then come back and say what happened.")
        for _, b in ipairs(f.answers) do b:Show() end
    end
    local function finish(msg)
        f.title:SetText("Hiding the game's arrow")
        f.body:SetText(msg)
        for _, b in ipairs(f.answers) do b:Hide() end
    end
    local function restore()
        ns.ArrowSet(f.was.layer, f.was.pic)
        ns.GetDB().hideArrow = f.was.hide
        if f.was.soft == false and ns.SoftCursor() == true then ns.SetSoftCursor(false) end
    end
    local function report()
        return "layers: " .. table.concat(ns.ArrowLayers(), ", ") .. "; the game draws its cursor itself: " .. tostring(ns.SoftCursor()) .. "; mouse over: " .. f.seen
    end
    local function answer(i, label, onClick)
        local b = Button(f, label, TWD - 36, 26, onClick)
        b:SetPoint("TOPLEFT", 18, -(102 + (i - 1) * 32))
        return b
    end
    local function stillThere()
        if ns.ArrowNext("layer") then f.try = f.try + 1; show(); return end
        local r = report()
        restore(); ns.GetDB().hideArrow = false; f.done = true
        say("no way to hide the arrow was found on this game version. Please pass this on: " .. r)
        finish("This game version let none of the ways hide its arrow, so the box is unticked again. A line for the addon's author is in the chat window.")
    end
    f.answers = {
        answer(1, "Only the effect, no arrow: keep this way", function()
            f.done = true
            say("kept. If clicks or tooltips in the world misbehave now, untick \"Hide the game's own arrow\".")
            f:Hide()
        end),
        answer(2, "The game's arrow is still there", stillThere),
        answer(3, "A black square", function()
            if ns.ArrowNext("pic") then f.try = f.try + 1; show(); return end
            if ns.SoftCursor() == false and ns.SetSoftCursor(true) then          -- last: the game draws the cursor itself, and the first picture again
                ns.ArrowSet(nil, "tga"); f.try = f.try + 1; show(); return
            end
            local r = report()
            restore(); ns.GetDB().hideArrow = false; f.done = true
            say("every picture shows as a black square on this game version. Please pass this on: " .. r)
            finish("This game version draws every empty picture as a black square, so the box is unticked again. A line for the addon's author is in the chat window.")
        end),
        answer(4, "Clicks in the world stopped working", stillThere),
    }
    local done = Button(f, "Close", 90, 24, function() f:Hide() end)
    done:SetPoint("BOTTOMRIGHT", -18, 12)
    f.seen, f.tick = "?", 0
    f:SetScript("OnUpdate", function(self, dt)
        self.tick = self.tick + dt
        if self.tick < 0.2 then return end
        self.tick = 0
        local over = ns.MouseOver()
        if not (self.IsMouseOver and self:IsMouseOver()) and over ~= "AureliaCursorArrowTest" then self.seen = over end       -- what it was over before it came back to this window
        local layer, pic = ns.ArrowWay()
        self.info:SetText("way: " .. tostring(layer) .. " / " .. tostring(pic) .. "   mouse over: " .. self.seen)
    end)
    f:SetScript("OnHide", function(self)
        if not self.done then restore() end       -- closed half way: as it was
        if self.back then self.back = nil; ns.OpenPanel() end
    end)
    f.Start = function(self, back)
        local db = ns.GetDB()
        local layer, pic = ns.ArrowWay()
        self.was = { layer = layer, pic = pic, hide = db.hideArrow, soft = ns.SoftCursor() }
        self.try, self.done, self.back = 1, false, back and true or nil
        db.hideArrow = true
        ns.ArrowSet(ns.ArrowLayers()[1] or "motion", "tga")
        show()
        self:Show()
    end
    if UISpecialFrames then table.insert(UISpecialFrames, "AureliaCursorArrowTest") end
    return f
end
function ns.ArrowTest(fromWindow)
    if not ns.ActiveLook() then print("|cffffcc59Mouse Cursor: Aurelia|r pick a cursor first: the arrow is only hidden while a cursor is shown."); return end
    if not tester then
        local good, f = pcall(buildTester)
        if not good then print("|cffffcc59Mouse Cursor: Aurelia|r the helper could not be built (" .. tostring(f) .. ")"); return end
        tester = f
    end
    local back = fromWindow and win and win:IsShown()
    if win and win:IsShown() then win:Hide() end
    tester:Start(back)
end

-- ------------------------------------------------------------------ opening it
local broken
local function ready()
    if win and not broken then return true end
    if not broken then
        local good, err = pcall(build)
        if good then return true end
        broken = tostring(err)
        if win then pcall(win.Hide, win) end
        ns.windowOpen = false
    end
    print("|cffffcc59Mouse Cursor: Aurelia|r the settings window could not be built (" .. broken .. "). The commands still work: /mca help")
    return false
end
function ns.OpenPanel()
    if not ready() then return end
    restorePos()
    win:Show()
    refreshAll()
end
function ns.TogglePanel()
    if not ready() then return end
    if win:IsShown() then win:Hide() else ns.OpenPanel() end
end
function ns.RefreshPanel()                       -- something changed behind the window's back (a command, a new spec)
    if win and not broken and win:IsShown() then refreshAll() end
end

-- an entry in the game's own options, which leads to this window
local hooked = CreateFrame("Frame")
hooked:RegisterEvent("PLAYER_LOGIN")
hooked:SetScript("OnEvent", function()
    pcall(function()
        local p = CreateFrame("Frame")
        p.name = "Mouse Cursor: Aurelia"
        p.OnCommit, p.OnDefault, p.OnRefresh = function() end, function() end, function() end
        local t = Title(p, "Aurelia", 22, C.accent); t:SetPoint("TOPLEFT", 16, -16)
        local d = Text(p, "Mouse cursor. All its settings are in its own window.", 12, C.text); d:SetPoint("TOPLEFT", t, "BOTTOMLEFT", 0, -8)
        local b = Button(p, "Open the settings", 200, 28, function()
            if HideUIPanel and SettingsPanel and SettingsPanel:IsShown() and not (InCombatLockdown and InCombatLockdown()) then pcall(HideUIPanel, SettingsPanel) end
            if InterfaceOptionsFrame and InterfaceOptionsFrame:IsShown() then InterfaceOptionsFrame:Hide() end
            if GameMenuFrame and GameMenuFrame:IsShown() and not (InCombatLockdown and InCombatLockdown()) then GameMenuFrame:Hide() end
            ns.OpenPanel()
        end)
        b:SetPoint("TOPLEFT", d, "BOTTOMLEFT", 0, -14)
        if Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory then
            local cat = Settings.RegisterCanvasLayoutCategory(p, "Mouse Cursor: Aurelia")
            Settings.RegisterAddOnCategory(cat)
        elseif InterfaceOptions_AddCategory then
            InterfaceOptions_AddCategory(p)
        end
    end)
end)
