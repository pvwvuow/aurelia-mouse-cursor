local ADDON, ns = ...

-- Mouse Cursor: Aurelia (once CursorRune): an animated effect around the mouse cursor, one hand-built look per class spec.
-- Core.lua is the stage: it follows the cursor, owns the textures and gives every look helpers to
-- draw turned, stretched and flattened pieces. The looks themselves live in Look_*.lua.

local sqrt, min, max, floor, abs = math.sqrt, math.min, math.max, math.floor, math.abs
local TEX = "Interface\\AddOns\\" .. ADDON .. "\\Textures\\"
ns.TEX = TEX
ns.VERSION = "1.2.7"
ns.afterLogin = {}
local HIST = 128                         -- remembered cursor positions

-- charge: 0 to 1, how long a mouse button has been held (it fills in under a second and empties when let go)
local fx = { t = 0, cx = 0, cy = 0, vx = 0, vy = 0, speed = 0, scale = 1, intensity = 1, live = false, charge = 0 }
ns.fx = fx
ns.looks = {}                            -- [key] = look
ns.bySpec = {}                           -- [CLASSFILE][specID | "default"] = key
local NONE = {}                          -- "no part of this look is switched off"
function ns.AddLook(look, class, spec)
    look.off = NONE                      -- [part] = true for the parts the player switched off (see ns.SetPart)
    ns.looks[look.key] = look
    ns.bySpec[class] = ns.bySpec[class] or {}
    ns.bySpec[class][spec] = look.key
end

local DB
local DEFAULTS = { enabled = true, scale = 1, intensity = 1, combatOnly = false, hideInMouselook = true, hideArrow = true, look = "auto", clicks = true, lead = true, markReturn = true, shakeFind = true, light = false, arrowLayer = "motion", arrowPic = "tga", special = false, draw = "fast", minimapHide = false, minimapAngle = 180 }

-- 1.2.5: no parent. As a child of UIParent the effect stayed behind tooltips however high its strata and
-- level were set and however often it was raised (1.2.4, reported still completely behind): frame level
-- only orders frames that share a parent, and a child is drawn inside its parent's place in the order.
-- A root frame in the TOOLTIP strata is ordered against the tooltips themselves. While a tooltip is up
-- the effect frames go one step further and become children of that tooltip (see attachTop), which is
-- drawn above everything the tooltip itself draws, at any level the client clamps to.
local host = CreateFrame("Frame", "AureliaCursorFrame", nil)
host:SetAllPoints(UIParent); host:EnableMouse(false)
-- Above everything, tooltips and help windows too (they share the top strata, where the level decides; 0.15 sat
-- at level 100 and was drawn behind them). The highest level differs between game versions, and some clients
-- accept a level they then clamp or wrap instead of refusing it, so the level is read back and the highest
-- one the client really kept is used. A tooltip that is shown (or re-anchored to the cursor) is raised over
-- everything in its strata again, so while one is up the effect frames are raised back over it every frame
-- (see frame), not four times a second: at that rate the cursor sat behind the tooltip between raises.
local topFrames = {}
local function onTop(f, below, attachable)
    f:SetFrameStrata("TOOLTIP")
    if f.SetFixedFrameStrata then pcall(f.SetFixedFrameStrata, f, true) end
    local best, bestLevel = nil, -1
    for _, level in ipairs({ 10000, 5000, 2000, 1000, 512, 255, 200, 129, 128, 100 }) do
        local want = level - below
        if want > 0 and pcall(f.SetFrameLevel, f, want) then
            local got = f.GetFrameLevel and f:GetFrameLevel() or want
            if got and got > bestLevel then best, bestLevel = want, got end
            if got == want then break end
        end
    end
    if best and f.GetFrameLevel and f:GetFrameLevel() ~= best then pcall(f.SetFrameLevel, f, best) end
    f._aureliaBelow = below
    f._aureliaAttach = attachable and true or false
    topFrames[#topFrames + 1] = f
    table.sort(topFrames, function(a, b) return (a._aureliaBelow or 0) > (b._aureliaBelow or 0) end)
end
local function raiseTop()
    for _, f in ipairs(topFrames) do if f.Raise then f:Raise() end end
end
local TOOLTIPS = { "GameTooltip", "ItemRefTooltip", "ItemRefShoppingTooltip1", "ItemRefShoppingTooltip2",
    "ShoppingTooltip1", "ShoppingTooltip2", "WorldMapTooltip", "EmbeddedItemTooltip" }
-- The effect frames keep UIParent's effective scale wherever they hang, so every place and size the
-- look is told (in UIParent units) stays exact: as root frames their scale is UIParent's, as children
-- of a tooltip it is UIParent's divided by the tooltip's.
local function syncTopScale(f)
    if not f.SetScale then return end
    local want = (UIParent.GetEffectiveScale and UIParent:GetEffectiveScale()) or 1
    local parent = f.GetParent and f:GetParent() or nil
    if parent and parent.GetEffectiveScale then
        local pe = parent:GetEffectiveScale()
        if pe and pe > 0 then want = want / pe end
    end
    if f._aureliaScale ~= want then f._aureliaScale = want; pcall(f.SetScale, f, want) end
end
-- 1.2.7: every effect frame, every frame, parent first. The scale was only set when a frame was
-- made (and when it went onto a tooltip), so a screen scale that settled after that -- the first
-- moments after loading -- left the effect at the old scale: away from the mouse and far too big,
-- until a tooltip happened to put it right (1.2.5). 1.2.6 re-scaled only when the scale changed
-- and in level order, so the carrier was scaled against the host's old scale and then never again:
-- stuck away from the mouse for good. Four frames, parent first, every frame cannot go stale.
local function syncAllTopScale()
    syncTopScale(host)
    for _, f in ipairs(topFrames) do if f ~= host then syncTopScale(f) end end
end
local attachedTo = nil
local function attachTop(tip)
    if attachedTo == tip then return end
    attachedTo = tip
    for _, f in ipairs(topFrames) do
        if f._aureliaAttach and f.SetParent then
            pcall(f.SetParent, f, tip)          -- tip nil: back to a root frame, shown again at once
            f._aureliaScale = nil
            syncTopScale(f)
            if f.Raise then pcall(f.Raise, f) end
        end
    end
end
local function tooltipUp()
    for _, name in ipairs(TOOLTIPS) do
        local tip = rawget(_G, name)
        if tip and tip.IsShown and tip:IsShown() then
            if not tip._aureliaHooked and tip.HookScript then
                tip._aureliaHooked = true
                pcall(tip.HookScript, tip, "OnShow", function(self) attachTop(self); raiseTop() end)
                pcall(tip.HookScript, tip, "OnHide", function(self) if attachedTo == self then attachTop(nil) end end)
            end
            attachTop(tip)
            return true
        end
    end
    if attachedTo then attachTop(nil) end
    return false
end
onTop(host, 0, true)
syncTopScale(host)
-- 1.2.3: the carrier. A frame the size of the screen whose middle is put on the mouse once a frame. The pieces that
-- belong to the cursor (its point, its rings and wings) hang on it, so that one game call moves them all, on every
-- frame the game draws, however seldom the look itself is drawn. What lies in the world (a trail, sparks that
-- were left behind) hangs on the screen as before. Which picture is which: see follows().
-- Its fields: cx, cy = where its middle is (the cursor, as the look is told it); w, h = its size; px, py = where
-- it was last put.
local carrier = CreateFrame("Frame", nil, host)
onTop(carrier, 0)
carrier:SetSize(8, 8)
carrier:SetPoint("CENTER", host, "BOTTOMLEFT", 0, 0)
carrier.cx, carrier.cy = 0, 0
fx.carrier = carrier

-- ------------------------------------------------------------------ drawing helpers for the looks
local building                           -- textures of the look being set up
local buildingTrails                     -- and its trails
local curPart                            -- the part of the look that the pictures made now belong to (fx.part)
local CAN_BEND                           -- can this game client move the corners of a texture?

-- Show and Hide of a picture that is shown or hidden already never reach the game: a look asks for them every
-- frame for every piece, and each such call costs time.
-- 0.28: a picture of a part the player switched off is never shown, placed or coloured: it costs nothing.
local function showOnce(tx) if tx.off then return end if not tx.on then tx.on = true; tx.rawShow(tx) end end
local function hideOnce(tx) if tx.on then tx.on = false; tx.rawHide(tx) end end
local function colorOnce(tx, r, g, b, a)
    if tx.off then return end
    a = a or 1
    local d = r - tx.cr; if d < 0 then d = -d end
    local e = g - tx.cg; if e < 0 then e = -e end; d = d + e
    e = b - tx.cb; if e < 0 then e = -e end; d = d + e
    e = a - tx.ca; if e < 0 then e = -e end
    if d + e < 0.002 then return end
    tx.cr, tx.cg, tx.cb, tx.ca = r, g, b, a
    tx.rawColor(tx, r, g, b, a)
    tx.qga = nil                          -- 1.2.2: a plain colour replaces a gradient (see shade)
end
-- A look names its parts while it is set up: every picture and trail made after fx.part("wing") belongs to the wing,
-- until the next fx.part. fx.part() ends it: what follows is always shown (the click point, the soft light).
function fx.part(name) curPart = name end
function fx.new(layer, sub, file, blend)
    local tx = host:CreateTexture(nil, layer, nil, sub or 0)
    tx.part, tx.off = curPart, false
    tx.rawShow, tx.rawHide, tx.on, tx.pinned = tx.Show, tx.Hide, true, false
    tx.Show, tx.Hide = showOnce, hideOnce
    -- 0.19: a colour that has not changed (to 1/500) is not sent to the game again either
    tx.rawColor, tx.cr, tx.cg, tx.cb, tx.ca = tx.SetVertexColor, -1, -1, -1, -1
    tx.SetVertexColor = colorOnce
    tx.rawCorner = tx.SetVertexOffset            -- 1.2.0: looked up once, not on every corner of every frame
    -- without this the game snaps every texture to whole pixels and slow motion looks jittery
    if tx.SetSnapToPixelGrid then tx:SetSnapToPixelGrid(false) end
    if tx.SetTexelSnappingBias then tx:SetTexelSnappingBias(0) end
    tx:SetTexture(TEX .. file .. ".tga")
    tx:SetBlendMode(blend == "ADD" and "ADD" or "BLEND")
    tx:Hide()
    if CAN_BEND == nil then CAN_BEND = tx.SetVertexOffset and true or false end
    building[#building + 1] = tx
    return tx
end

-- Any four-cornered shape: upper left, lower left, upper right, lower right (screen units, y up).
-- "fast" (DB.draw) places a picture in one of two ways, and since 1.2.2 each picture takes the cheaper one for what it does:
--   moved   anchored by its middle, its corners measured from its own box. A picture that only moves (a ring, a dot,
--           an arrowhead that keeps its angle) costs one game call, one that also grows two; its corners are sent
--           only when its form changes.
--   pinned  pinned to the whole screen once, only its four corners are moved: four calls, whatever it does. For what
--           turns or changes its form all the time (a spinning rune), and for every piece of a trail.
-- A picture whose corners keep changing goes over to pinned, and back once they have kept still for a while.
-- "box": a new place, size and four corners every time, seven calls (0.15 and before).
local FAST = true
local function pinQuad(tx, ulx, uly, llx, lly, urx, ury, lrx, lry)
    if not tx.pinned then
        tx.pinned, tx.qmv = true, nil
        tx:ClearAllPoints()
        tx:SetAllPoints(host)
        tx.qW = nil                              -- the corners it had were measured from its own box: all are sent again
    end
    -- 0.19: a corner that has not moved (to 1/40 of a unit) is not sent again
    -- 1.2.0: the same test without a function call for every number, and the game's method looked up once
    local W, H, q = fx.W, fx.H, tx.crq
    if not q then q = { 1e9, 1e9, 1e9, 1e9, 1e9, 1e9, 1e9, 1e9 }; tx.crq = q end
    if tx.qW ~= W or tx.qH ~= H then tx.qW, tx.qH = W, H; for i = 1, 8 do q[i] = 1e9 end end      -- the screen changed size
    local set = tx.rawCorner
    if not set then set = tx.SetVertexOffset; tx.rawCorner = set end    -- a picture not made by fx.new
    local dx, dy = ulx - q[1], uly - q[2]
    if dx < 0 then dx = -dx end; if dy < 0 then dy = -dy end
    if dx + dy > 0.025 then q[1], q[2] = ulx, uly; set(tx, 1, ulx, uly - H) end
    dx, dy = llx - q[3], lly - q[4]
    if dx < 0 then dx = -dx end; if dy < 0 then dy = -dy end
    if dx + dy > 0.025 then q[3], q[4] = llx, lly; set(tx, 2, llx, lly) end
    dx, dy = urx - q[5], ury - q[6]
    if dx < 0 then dx = -dx end; if dy < 0 then dy = -dy end
    if dx + dy > 0.025 then q[5], q[6] = urx, ury; set(tx, 3, urx - W, ury - H) end
    dx, dy = lrx - q[7], lry - q[8]
    if dx < 0 then dx = -dx end; if dy < 0 then dy = -dy end
    if dx + dy > 0.025 then q[7], q[8] = lrx, lry; set(tx, 4, lrx - W, lry) end
end
-- 1.2.3: does this picture belong to the cursor, or does it lie in the world? Nobody says: it is seen. Whenever
-- the mouse has gone 3 units since the picture was last looked at, how far the picture went is set against how
-- far it went as seen from the mouse. One that keeps its place by the mouse rides on the carrier (after two such
-- looks in a row); one that keeps its place on the screen hangs on the screen (at once: a picture wrongly taken
-- along would jump). A picture that was not drawn for a quarter of a second is looked at afresh.
-- (A spark that happens to fly the way the mouse goes may ride for a moment: that is then the better guess for it too.)
-- The answer is also kept in tx.qfol.
-- A picture seen to lie in the world three times running (a spark, a mote: most pictures of a look on the move) is
-- then not looked at for its next six drawings: it costs next to nothing here, and should it join the cursor after
-- all, that is seen a quarter of a second later.
local function follows(tx, px, py)
    local nap = tx.qnap
    if nap then
        if nap > 1 then tx.qnap = nap - 1 else tx.qnap, tx.qkx = nil, nil end
        return false
    end
    local t, kx, cx, cy = fx.t, tx.qkx, carrier.cx, carrier.cy
    if not kx or t - tx.qkt > 0.25 or t < tx.qkt then
        tx.qkx, tx.qky, tx.qlx, tx.qly, tx.qkt = cx, cy, px, py, t
        return tx.qfol
    end
    local mx, my = cx - kx, cy - tx.qky
    local dx, dy = px - tx.qlx, py - tx.qly
    local am = (mx < 0 and -mx or mx) + (my < 0 and -my or my)
    if am < 3 then return tx.qfol end
    tx.qkx, tx.qky, tx.qlx, tx.qly, tx.qkt = cx, cy, px, py, t
    local stay = (dx < 0 and -dx or dx) + (dy < 0 and -dy or dy)
    dx, dy = dx - mx, dy - my
    local ride = (dx < 0 and -dx or dx) + (dy < 0 and -dy or dy)
    if ride * 2 < stay then
        local v = (tx.qvote or 0) + 1
        tx.qvote, tx.qst = v, 0
        if v >= 2 then tx.qfol = true end
    elseif stay * 2 < ride then
        tx.qvote, tx.qfol = 0, false
        local n = (tx.qst or 0) + 1
        if n >= 3 then tx.qst, tx.qnap = 0, 6 else tx.qst = n end
    else
        tx.qvote, tx.qst = 0, 0
        -- it jumped, far more than the mouse went (a spark that is thrown again, a piece shown again somewhere
        -- else): what was seen of it before says nothing now
        if stay > 4 * am + 12 then tx.qfol = false end
    end
    return tx.qfol
end
-- puts the middle of a picture on (x, y): by the carrier when it rides, by the screen when it does not. A picture
-- that sits still on the cursor is then never moved again: the carrier moves it.
local function place(tx, x, y, ride)
    local to = host
    if ride then x, y, to = x - carrier.cx, y - carrier.cy, carrier end
    if tx.qto ~= to then tx.qto = to; tx.qcx, tx.qcy = 1e9, 1e9 end
    local dx, dy = x - tx.qcx, y - tx.qcy
    if dx < 0 then dx = -dx end; if dy < 0 then dy = -dy end
    if dx + dy > 0.025 then
        tx.qcx, tx.qcy = x, y
        if ride then tx:SetPoint("CENTER", carrier, "CENTER", x, y) else tx:SetPoint("CENTER", host, "BOTTOMLEFT", x, y) end
    end
end
-- a picture drawn by its corners: pinned to the carrier when it rides (its corners are then measured from the
-- carrier's own lower left corner: the carrier is as big as the screen), to the screen when it does not
local function pinTo(tx, ride, ulx, uly, llx, lly, urx, ury, lrx, lry)
    if ride then
        if not tx.pinned or tx.qpa ~= carrier then
            tx.pinned, tx.qpa, tx.qmv = true, carrier, nil
            tx:ClearAllPoints()
            tx:SetAllPoints(carrier)
            tx.qW = nil
        end
        local bx, by = carrier.cx - fx.W * 0.5, carrier.cy - fx.H * 0.5
        return pinQuad(tx, ulx - bx, uly - by, llx - bx, lly - by, urx - bx, ury - by, lrx - bx, lry - by)
    end
    if tx.qpa then tx.qpa, tx.pinned = nil, false end      -- it was pinned to the carrier: to the screen again
    return pinQuad(tx, ulx, uly, llx, lly, urx, ury, lrx, lry)
end
-- 1.2.3: which of the two ways is the cheaper one differs between game versions, so it is measured, once, when the
-- game starts (a few hundred calls on a picture nobody sees, a millisecond or two): a place and a size a hundred
-- times, four corners a hundred times, three rounds. Where the corners take clearly less time in every round
-- (on many game versions a new place or size costs many times what a corner does), every picture is drawn by its
-- corners (fx.pin): those that ride are pinned to the carrier, the others to the screen. Where not, or where the
-- game cannot measure, each picture takes the way described above, as in 1.2.2.
-- fx.cal = what the two ways cost, in thousandths of a millisecond a picture.
function fx.measure()
    fx.pin, fx.cal = false, nil
    local clock = rawget(_G, "debugprofilestop")
    if not clock then return end
    pcall(function()
        local tx = host:CreateTexture(nil, "BACKGROUND")
        local set, size, point = tx.SetVertexOffset, tx.SetSize, tx.SetPoint
        if not set then return end
        tx:SetVertexColor(1, 1, 1, 0)
        local best, bestC, pin = 1e9, 1e9, true
        for _ = 1, 3 do
            tx:ClearAllPoints()
            local t0 = clock()
            for i = 1, 100 do
                size(tx, 20 + i % 7, 20 + i % 5)
                point(tx, "CENTER", host, "BOTTOMLEFT", 300 + i, 300 + i % 9)
            end
            local m = clock() - t0
            tx:ClearAllPoints()
            tx:SetAllPoints(host)
            t0 = clock()
            for i = 1, 100 do
                set(tx, 1, 290 + i, -310 - i % 9); set(tx, 2, 290 + i, 290 + i % 9)
                set(tx, 3, -700 + i, -310 - i % 9); set(tx, 4, -700 + i, 290 + i % 9)
            end
            local c = clock() - t0
            if not (m > 0 and c < 0.6 * m) then pin = false end
            if m < best then best = m end
            if c < bestC then bestC = c end
        end
        tx:ClearAllPoints()
        tx:Hide()
        fx.pin, fx.cal = pin, { best * 10, bestC * 10 }
    end)
end
function ns.PlaceReport()
    local how = fx.pin and "by their corners" or "by their middle"
    local c = fx.cal
    if not c then return "pictures are put " .. how .. " (this game version could not be measured)" end
    return string.format("pictures are put %s (measured: a place and a size cost %.2f, four corners %.2f, in thousandths of a millisecond a picture)", how, c[1], c[2])
end
function fx.quad(tx, ulx, uly, llx, lly, urx, ury, lrx, lry)
    if tx.off then return end
    tx.qup = nil                                 -- not the upright shortcut (fx.rect) this time
    if FAST then
        if tx.qpin and CAN_BEND then return pinQuad(tx, ulx, uly, llx, lly, urx, ury, lrx, lry) end
        -- 1.2.3: where corners are the cheap way (fx.measure) every picture is drawn by them
        if fx.pin then return pinTo(tx, follows(tx, (ulx + lrx) * 0.5, (uly + lry) * 0.5), ulx, uly, llx, lly, urx, ury, lrx, lry) end
        -- the box round the shape, and every corner measured from the same corner of the box
        local x0, x1, y0, y1 = ulx, ulx, uly, uly
        if llx < x0 then x0 = llx elseif llx > x1 then x1 = llx end
        if urx < x0 then x0 = urx elseif urx > x1 then x1 = urx end
        if lrx < x0 then x0 = lrx elseif lrx > x1 then x1 = lrx end
        if lly < y0 then y0 = lly elseif lly > y1 then y1 = lly end
        if ury < y0 then y0 = ury elseif ury > y1 then y1 = ury end
        if lry < y0 then y0 = lry elseif lry > y1 then y1 = lry end
        local a1, b1, a2, b2 = ulx - x0, uly - y1, llx - x0, lly - y0
        local a3, b3, a4, b4 = urx - x1, ury - y1, lrx - x1, lry - y0
        local m = tx.qmo
        if not m then m = { 1e9, 1e9, 1e9, 1e9, 1e9, 1e9, 1e9, 1e9 }; tx.qmo = m end
        local dx, dy = a1 - m[1], b1 - m[2]
        if dx < 0 then dx = -dx end; if dy < 0 then dy = -dy end
        local c1 = dx + dy > 0.025
        dx, dy = a2 - m[3], b2 - m[4]
        if dx < 0 then dx = -dx end; if dy < 0 then dy = -dy end
        local c2 = dx + dy > 0.025
        dx, dy = a3 - m[5], b3 - m[6]
        if dx < 0 then dx = -dx end; if dy < 0 then dy = -dy end
        local c3 = dx + dy > 0.025
        dx, dy = a4 - m[7], b4 - m[8]
        if dx < 0 then dx = -dx end; if dy < 0 then dy = -dy end
        local c4 = dx + dy > 0.025
        if c1 then m[1], m[2] = a1, b1 end
        if c2 then m[3], m[4] = a2, b2 end
        if c3 then m[5], m[6] = a3, b3 end
        if c4 then m[7], m[8] = a4, b4 end
        -- how often its form changed lately: 0 never, 1 every time
        local form = (tx.qform or 0) * 0.8
        if c1 or c2 or c3 or c4 then form = form + 0.2 end
        tx.qform = form
        local cx, cy = (x0 + x1) * 0.5, (y0 + y1) * 0.5
        local ride = follows(tx, cx, cy)
        if CAN_BEND and (form > 0.6 or (tx.pinned and form > 0.15)) then
            -- 1.2.3: it keeps changing its form: by its corners, on the carrier when it rides
            return pinTo(tx, ride, ulx, uly, llx, lly, urx, ury, lrx, lry)
        end
        if not tx.qmv then
            tx.qmv, tx.pinned = true, false
            tx:ClearAllPoints()
            tx.qcx, tx.qcy, tx.qsw, tx.qsh = 1e9, 1e9, -1, -1
            c1, c2, c3, c4 = true, true, true, true      -- the corners it has now are not these: all are sent
        end
        local w, h = x1 - x0, y1 - y0
        if w < 0.01 then w = 0.01 end
        if h < 0.01 then h = 0.01 end
        dx, dy = w - tx.qsw, h - tx.qsh
        if dx < 0 then dx = -dx end; if dy < 0 then dy = -dy end
        if dx + dy > 0.025 then tx.qsw, tx.qsh = w, h; tx:SetSize(w, h) end
        place(tx, cx, cy, ride)
        if CAN_BEND then
            local set = tx.rawCorner
            if not set then set = tx.SetVertexOffset; tx.rawCorner = set end    -- a picture not made by fx.new
            if c1 then set(tx, 1, a1, b1) end
            if c2 then set(tx, 2, a2, b2) end
            if c3 then set(tx, 3, a3, b3) end
            if c4 then set(tx, 4, a4, b4) end
        end
        return
    end
    tx.pinned, tx.qmv = false, nil
    tx.crq = nil
    local x0, x1 = min(ulx, llx, urx, lrx), max(ulx, llx, urx, lrx)
    local y0, y1 = min(uly, lly, ury, lry), max(uly, lly, ury, lry)
    tx:ClearAllPoints()
    tx:SetPoint("BOTTOMLEFT", host, "BOTTOMLEFT", x0, y0)
    tx:SetSize(max(x1 - x0, 0.01), max(y1 - y0, 0.01))
    if CAN_BEND then
        tx:SetVertexOffset(1, ulx - x0, uly - y1)
        tx:SetVertexOffset(2, llx - x0, lly - y0)
        tx:SetVertexOffset(3, urx - x1, ury - y1)
        tx:SetVertexOffset(4, lrx - x1, lry - y0)
    end
end
-- 1.2.2: an upright picture (most of them: dots, rings, glows, motes) goes straight to its place and size, without
-- the corner work of fx.quad. Its corners are set to nothing once, when it starts being drawn this way.
local function upright(tx, x, y, w, h)
    if not tx.qup then
        tx.qup, tx.qmv, tx.pinned = true, true, false
        tx:ClearAllPoints()
        tx.qcx, tx.qcy, tx.qsw, tx.qsh = 1e9, 1e9, -1, -1
        if CAN_BEND then
            local set = tx.rawCorner
            if not set then set = tx.SetVertexOffset; tx.rawCorner = set end    -- a picture not made by fx.new
            set(tx, 1, 0, 0); set(tx, 2, 0, 0); set(tx, 3, 0, 0); set(tx, 4, 0, 0)
        end
        local m = tx.qmo                             -- what fx.quad compares with, if it draws this picture later
        if not m then m = {}; tx.qmo = m end
        for i = 1, 8 do m[i] = 0 end
        tx.qform = 0
    end
    local dx, dy = w - tx.qsw, h - tx.qsh
    if dx < 0 then dx = -dx end; if dy < 0 then dy = -dy end
    if dx + dy > 0.025 then tx.qsw, tx.qsh = w, h; tx:SetSize(w, h) end
    place(tx, x, y, follows(tx, x, y))
end
-- A w by h rectangle around (x, y) whose top points along the unit vector (ux, uy).
function fx.rect(tx, x, y, w, h, ux, uy)
    if tx.off then return end
    if not CAN_BEND then ux, uy = 0, 1 end       -- this client cannot turn pictures: draw it upright
    if FAST and ux == 0 and uy == 1 and w > 0.01 and h > 0.01 and not tx.qpin then
        if not fx.pin then return upright(tx, x, y, w, h) end
        tx.qup = nil                             -- 1.2.3: by its corners (fx.measure)
        w, h = w * 0.5, h * 0.5
        return pinTo(tx, follows(tx, x, y), x - w, y + h, x - w, y - h, x + w, y + h, x + w, y - h)
    end
    local rx, ry = uy * w * 0.5, -ux * w * 0.5
    local tx_, ty_ = ux * h * 0.5, uy * h * 0.5
    fx.quad(tx, x - rx + tx_, y - ry + ty_, x - rx - tx_, y - ry - ty_, x + rx + tx_, y + ry + ty_, x + rx - tx_, y + ry - ty_)
end
-- A square turned by `angle` and then squashed to `flat` of its height: a disc lying on the ground.
function fx.disc(tx, x, y, size, c, s, flat)
    if not CAN_BEND then c, s = 1, 0 end
    local h = size * 0.5
    local ax, ay = h * c, h * s                  -- the turned right axis
    local bx, by = -h * s, h * c                 -- the turned up axis
    fx.quad(tx, x - ax + bx, y + (-ay + by) * flat, x - ax - bx, y + (-ay - by) * flat,
                x + ax + bx, y + (ay + by) * flat, x + ax - bx, y + (ay - by) * flat)
end
function fx.canBend() return CAN_BEND end
function ns.SetDraw(how)
    FAST = (how ~= "box")
    if fx.pin == nil then fx.measure() end       -- 1.2.3: once, when the game starts
end
function fx.cell(tx, i, cols, rows)
    local c, r = i % cols, (i - i % cols) / cols
    tx:SetTexCoord(c / cols, (c + 1) / cols, r / rows, (r + 1) / rows)
end

-- ------------------------------------------------------------------ where the cursor has been
-- Every remembered point keeps its place, its time, how far the cursor had travelled by then and which way
-- "sideways" was at that moment. Trails are built on these points, so a trail stays where it was drawn.
local hx, hy, ht, hd, hnx, hny, hown, hHead, hN = {}, {}, {}, {}, {}, {}, {}, 0, 0
local function setPoint(i, prev, x, y)
    hx[i], hy[i], ht[i] = x, y, fx.t
    if not prev then hd[i], hnx[i], hny[i], hown[i] = 0, 0, 1, false; return end
    local dx, dy = x - hx[prev], y - hy[prev]
    local d = sqrt(dx * dx + dy * dy)
    hd[i] = hd[prev] + d
    local nx, ny = hnx[prev], hny[prev]
    if d > 0.2 then
        nx, ny = -dy / d, dx / d
        if hown[prev] then
            if nx * hnx[prev] + ny * hny[prev] < 0 then nx, ny = -nx, -ny end     -- same side after a sharp turn back
        else
            hnx[prev], hny[prev] = nx, ny        -- the cursor rested there: that point takes the direction it is left in
        end
    end
    hnx[i], hny[i], hown[i] = nx, ny, d > 0.2
end
local function remember(x, y)
    if hN == 0 then hHead, hN = 1, 1; setPoint(1, nil, x, y); return end
    local prev = hHead - 1; if prev < 1 then prev = HIST end
    if hN > 1 then
        -- The newest point stands for "now". It is moved, not added to, while the cursor rests (a pause costs
        -- two points however long it lasts) or while frames come faster than every 8 ms.
        local dx, dy = x - hx[hHead], y - hy[hHead]
        local ox, oy = hx[hHead] - hx[prev], hy[hHead] - hy[prev]
        local resting = dx * dx + dy * dy < 0.04 and ox * ox + oy * oy < 0.04
        if resting or fx.t - ht[prev] < 0.008 then setPoint(hHead, prev, x, y); return end
    end
    prev = hHead
    hHead = hHead % HIST + 1
    if hN < HIST then hN = hN + 1 end
    setPoint(hHead, prev, x, y)
end
function fx.pathCount() return hN end
function fx.pathPoint(i)                 -- 0 is where the cursor is now, 1 the point before it, and so on
    local k = hHead - i; if k < 1 then k = k + HIST end
    return hx[k], hy[k], ht[k]
end

-- ------------------------------------------------------------------ trails
-- A trail is a strip laid along the cursor's path. Its picture is pinned to the path, so it never stretches
-- or slides, and every bit of it ages on its own: solid at first, then it opens up, thins to strands, breaks
-- into drops and is gone. The picture file holds those four states side by side, each one twice end to end.
local Trail = {}
Trail.__index = Trail
fx.Trail = Trail                         -- for the tests
local STATES, EDGE = 4, 0.5 / 256
-- 1.2.2: the same as min(1, max(0, ...)) (a number that is no number gives 0, as before), without two calls a time
-- 1.2.2: /mca test ribbon sets these for this session only (rate, noglow, points), to try a lighter trail by eye
fx.rt = {}
local function ramp(v, a, b)
    local r = (v - a) / (b - a)
    if not (r > 0) then return 0 elseif r > 1 then return 1 end
    return r
end

-- c: tex, time (seconds a bit of trail lives), width, tile (length of one repeat of the picture), head (length
--    of the rounded start), sag (how fast old parts sink), widen (-0.3 thins with age, 0.3 spreads), segs,
--    glow = { r, g, b, a, width } (optional soft light under the strip), blend ("ADD" for light), layer, sub,
--    scroll (how fast the picture flows along the strip, away from the cursor: fire and wind are never still),
--    nose (0 = the strip starts in a point at the cursor; above 0 it starts that wide, which a strip that is not
--    hidden under an opaque cursor needs: a piece squeezed to a point shows its picture skewed)
--    short, full (a strip shorter than `short` is not drawn at all, one of `full` or longer is drawn at full strength)
--    smooth (for a strip of clean light, where every flaw shows: the strip's sides are taken from the shape of the
--    path over a few points and not from the mouse's last pixel step, its brightness changes evenly along each
--    piece and not piece by piece, and one state gives way to the next without the two adding up)
local gradLo, gradHi, GRAD                -- GRAD: nil = not tried yet, 1 / 2 = which call this client has, false = none
-- Colours a piece of strip so that it has alpha `aa` at its younger end and `ab` at its older end.
local function shade(tx, r, g, b, aa, ab)
    tx.ca = -1                           -- a gradient replaces the colour: the next SetVertexColor must reach the game
    if GRAD == nil then
        GRAD = false
        if tx.SetGradient and CreateColor then
            gradLo, gradHi = CreateColor(1, 1, 1, 1), CreateColor(1, 1, 1, 1)
            if pcall(tx.SetGradient, tx, "VERTICAL", gradLo, gradHi) then GRAD = 1 end
        end
        if not GRAD and tx.SetGradientAlpha and pcall(tx.SetGradientAlpha, tx, "VERTICAL", 1, 1, 1, 1, 1, 1, 1, 1) then GRAD = 2 end
    end
    if GRAD then                         -- 1.2.2: the same shading as last time is not sent again
        local d = aa - (tx.qga or -9); if d < 0 then d = -d end
        local e = ab - (tx.qgb or -9); if e < 0 then e = -e end
        if d + e < 0.002 and tx.qgr == r and tx.qgg == g and tx.qgl == b then return end
        tx.qga, tx.qgb, tx.qgr, tx.qgg, tx.qgl = aa, ab, r, g, b
    end
    if GRAD == 1 then                    -- the younger end of a piece is its upper edge
        gradLo:SetRGBA(r, g, b, ab); gradHi:SetRGBA(r, g, b, aa)
        tx:SetGradient("VERTICAL", gradLo, gradHi)
    elseif GRAD == 2 then
        tx:SetGradientAlpha("VERTICAL", r, g, b, ab, r, g, b, aa)
    else
        tx:SetVertexColor(r, g, b, (aa + ab) * 0.5)
    end
end
-- 1.2.2: the stretch of the picture that lies on a piece is not sent again while it stays the same (to 1/10000)
local function coords(tx, u0, u1, v0, v1)
    local d = v0 - (tx.qv0 or -9); if d < 0 then d = -d end
    local e = v1 - (tx.qv1 or -9); if e < 0 then e = -e end
    if d + e < 0.0001 and tx.qu0 == u0 then return end
    tx.qu0, tx.qv0, tx.qv1 = u0, v0, v1
    tx:SetTexCoord(u0, v0, u0, v1, u1, v0, u1, v1)
end
function fx.gradients() return GRAD end
function fx.newTrail(c)
    local tr = setmetatable({ c = c, under = {}, over = {}, glow = {}, n = 0, len = 0, shown = 0,
                              x = {}, y = {}, age = {}, d = {}, nx = {}, ny = {}, hw = {},
                              px = {}, py = {}, pa = {}, pd = {}, lim = {}, fold = {}, folds = {} }, Trail)
    local layer, sub = c.layer or "ARTWORK", c.sub or 0
    tr.part, tr.off = curPart, false
    if buildingTrails then buildingTrails[#buildingTrails + 1] = tr end
    c.taper, c.scroll, c.nose = c.taper or 0, c.scroll or 0, c.nose or 0
    c.rgb = c.rgb or { 1, 1, 1 }           -- 0.19: a tint, for a strip painted in grey
    c.short, c.full, c.long = c.short or 6, c.full or 36, c.long or 150
    for i = 1, c.segs do
        -- 1.2.2: a trail's pieces change their form every time they are drawn: they are always pinned (see fx.quad)
        if c.glow then tr.glow[i] = fx.new(layer, sub - 1, "streak", "ADD"); tr.glow[i].qpin = true end
        tr.under[i] = fx.new(layer, sub, c.tex, c.blend)
        tr.over[i] = fx.new(layer, sub + 1, c.tex, c.blend)
        tr.under[i].qpin, tr.over[i].qpin = true, true
    end
    return tr
end
function Trail:Hide()
    for i = 1, self.c.segs do
        self.under[i]:Hide(); self.over[i]:Hide()
        if self.glow[i] then self.glow[i]:Hide() end
    end
    self.shown, self.n, self.len, self.built = 0, 0, 0, nil
    self.born = fx.t                     -- 1.2.1: drawn again, it starts from here, not from the path it missed
end
-- For a smooth strip: takes the shake of the hand out of the m + 1 points taken from the path, then puts a point
-- between every two of them on the curve through their neighbours, so a tight turn is round and not a row of
-- corners. Returns the new number of pieces.
function Trail:Refine(m)
    local X, Y, A, D = self.x, self.y, self.age, self.d
    local PX, PY, PA, PD = self.px, self.py, self.pa, self.pd
    -- 1.2.3: a strip that takes fewer points (self.thin times as far apart, see Update) is smoothed once and more
    -- gently: by as much on the screen as the full set of points is by the two passes below. So it keeps the shape
    -- of the full strip and does not cut its corners.
    local thin = self.thin or 1
    for _ = 1, (thin > 1) and 0 or 2 do
        local lx, ly = X[0], Y[0]
        for i = 1, m - 1 do
            local x, y = X[i], Y[i]
            X[i], Y[i] = (lx + 2 * x + X[i + 1]) * 0.25, (ly + 2 * y + Y[i + 1]) * 0.25
            lx, ly = x, y
        end
    end
    if thin > 1 then
        local w = 0.5 / (thin * thin)
        if w > 0.25 then w = 0.25 end
        local lx, ly = X[0], Y[0]
        for i = 1, m - 1 do
            local x, y = X[i], Y[i]
            X[i], Y[i] = x + (lx + X[i + 1] - 2 * x) * w, y + (ly + Y[i + 1] - 2 * y) * w
            lx, ly = x, y
        end
    end
    for i = 0, m do PX[i], PY[i], PA[i], PD[i] = X[i], Y[i], A[i], D[i] end
    for i = 0, m - 1 do
        local j, e, o = i + 1, 2 * i, 2 * i + 1
        X[e], Y[e], A[e], D[e] = PX[i], PY[i], PA[i], PD[i]
        if i == 0 then
            -- the first piece is as short as the last frame was: a curve through it would overshoot the cursor
            X[o], Y[o] = (PX[i] + PX[j]) * 0.5, (PY[i] + PY[j]) * 0.5
        else
            local h, k = i - 1, (j < m) and j + 1 or m
            X[o] = (9 * (PX[i] + PX[j]) - PX[h] - PX[k]) * 0.0625
            Y[o] = (9 * (PY[i] + PY[j]) - PY[h] - PY[k]) * 0.0625
        end
        A[o], D[o] = (PA[i] + PA[j]) * 0.5, (PD[i] + PD[j]) * 0.5
    end
    X[2 * m], Y[2 * m], A[2 * m], D[2 * m] = PX[m], PY[m], PA[m], PD[m]
    return 2 * m
end
-- the half width of the strip at point i
function Trail:Width(i, half, head)
    local c, A, D = self.c, self.age, self.d
    local ut = max(0, A[i] / c.time)     -- thins towards the old end, so the trail ends in a point and not in a cut
    local w = half * sqrt(min(1, c.nose + (D[0] - D[i]) / head)) * (1 + c.widen * ut) * (1 - c.taper * ut * sqrt(ut))
    if c.smooth then w = min(w, max(self.lim[i], 0.35 * w)) end
    return w
end
-- draws piece i, from point i - 1 (its younger end) to point i
function Trail:Piece(i)
    local c, t, all, g = self.c, fx.t, self.all, self.c.glow
    local X, Y, A, D, NX, NY, HW = self.x, self.y, self.age, self.d, self.nx, self.ny, self.hw
    local tile = c.tile * fx.scale
    local a, b = i - 1, i            -- a is the younger end of this piece
    local under, over, glow = self.under[i], self.over[i], self.glow[i]
    local seg = D[a] - D[b]
    if glow then self:Glow(i) end
    if seg < 0.05 then
        under:Hide(); over:Hide()
    else
        local u = (A[a] + A[b]) / (2 * c.time)
        -- two neighbouring states at a time: the next one fades in on top, then the one under it fades out
        local k = (u < 0.40) and 1 or (u < 0.64) and 2 or 3
        local uk = 0.02 + 0.24 * k
        local aUnder, aOver, uA, uB, oA, oB
        if c.smooth then
            -- worked out at both ends of the piece, and as a true cross-fade: light is added, so two states
            -- at full strength on top of each other would show as a bright lump
            local ua, ub = A[a] / c.time, A[b] / c.time
            oA, oB = ramp(ua, uk - 0.06, uk + 0.08), ramp(ub, uk - 0.06, uk + 0.08)
            uA, uB = (1 - oA) * all, (1 - oB) * all
            oA, oB = oA * all, oB * all
            if k == 3 then oA, oB = oA * (1 - ramp(ua, 0.86, 1)), oB * (1 - ramp(ub, 0.86, 1)) end
            aUnder, aOver = max(uA, uB), max(oA, oB)
        else
            -- 0.17: worked out at both ends too, so the brightness runs evenly along the strip and not in steps
            -- from piece to piece (which also lets a strip have fewer pieces)
            local ua, ub = A[a] / c.time, A[b] / c.time
            uA, uB = (1 - ramp(ua, uk, uk + 0.14)) * all, (1 - ramp(ub, uk, uk + 0.14)) * all
            oA, oB = ramp(ua, uk - 0.08, uk) * all, ramp(ub, uk - 0.08, uk) * all
            if k == 3 then oA, oB = oA * (1 - ramp(ua, 0.86, 1)), oB * (1 - ramp(ub, 0.86, 1)) end
            aUnder, aOver = max(uA, uB), max(oA, oB)
        end
        local F = self.fold
        local fa, fb = F[a] or 1, F[b] or 1
        if fa < 1 or fb < 1 then
            uA, uB, oA, oB = uA * fa, uB * fb, oA * fa, oB * fb
            aUnder, aOver = max(uA, uB), max(oA, oB)
        end
        local alx, aly, arx, ary = X[a] + NX[a] * HW[a], Y[a] + NY[a] * HW[a], X[a] - NX[a] * HW[a], Y[a] - NY[a] * HW[a]
        local blx, bly, brx, bry = X[b] + NX[b] * HW[b], Y[b] + NY[b] * HW[b], X[b] - NX[b] * HW[b], Y[b] - NY[b] * HW[b]
        -- which stretch of the picture lies on this piece of path
        local f = D[b] / tile + c.scroll * t / c.tile
        f = f - floor(f)
        local v1, v0 = f * 0.5, (f + min(seg / tile, 1)) * 0.5
        if aUnder > 0.004 then
            local u0, u1 = (k - 1) / STATES + EDGE, k / STATES - EDGE
            coords(under, u0, u1, v0, v1)
            fx.quad(under, alx, aly, blx, bly, arx, ary, brx, bry)
            if uA then shade(under, c.rgb[1], c.rgb[2], c.rgb[3], uA, uB) else under:SetVertexColor(c.rgb[1], c.rgb[2], c.rgb[3], aUnder) end
            under:Show()
        else
            under:Hide()
        end
        if aOver > 0.004 then
            local u0, u1 = k / STATES + EDGE, (k + 1) / STATES - EDGE
            coords(over, u0, u1, v0, v1)
            fx.quad(over, alx, aly, blx, bly, arx, ary, brx, bry)
            if oA then shade(over, c.rgb[1], c.rgb[2], c.rgb[3], oA, oB) else over:SetVertexColor(c.rgb[1], c.rgb[2], c.rgb[3], aOver) end
            over:Show()
        else
            over:Hide()
        end
    end
end
-- The soft light under the strip: one piece of it for every two pieces of the strip (it is blurred anyway).
function Trail:Glow(i)
    local glow = self.glow[i]
    local a, b = i - 1, (i < self.n) and i + 1 or i
    local c, D = self.c, self.d
    if i % 2 == 0 or D[a] - D[b] < 0.05 then glow:Hide(); return end
    if fx.rt.noglow then glow:Hide(); return end
    local g, all, A, X, Y, NX, NY, HW = c.glow, self.all, self.age, self.x, self.y, self.nx, self.ny, self.hw
    local F = self.fold
    local ga = g[4] * (1 - min(1, A[a] / c.time)) ^ 1.5 * all * (F[a] or 1)
    local gb = g[4] * (1 - min(1, A[b] / c.time)) ^ 1.5 * all * (F[b] or 1)
    if ga < 0.004 and gb < 0.004 then glow:Hide(); return end       -- 1.2.2: too faint to see: not drawn
    local wa, wb = HW[a] * g[5], HW[b] * g[5]
    if c.smooth then wa, wb = min(wa, max(self.lim[a], HW[a])), min(wb, max(self.lim[b], HW[b])) end
    fx.quad(glow, X[a] + NX[a] * wa, Y[a] + NY[a] * wa, X[b] + NX[b] * wb, Y[b] + NY[b] * wb,
                  X[a] - NX[a] * wa, Y[a] - NY[a] * wa, X[b] - NX[b] * wb, Y[b] - NY[b] * wb)
    shade(glow, g[1], g[2], g[3], ga, gb)
    glow:Show()
end
-- Between two full rebuilds (on a screen faster than 75 frames a second) only the piece at the cursor is moved to
-- where the cursor is now: the rest of the strip lies still on the path anyway.
function Trail:Head()
    if self.n < 1 or self.shown < 1 then return end
    self.x[0], self.y[0], self.d[0] = hx[hHead], hy[hHead], hd[hHead]
    self:Piece(1)
end
local TRAIL_EVERY = 1 / 45              -- 0.19: was 1 / 75; the piece at the cursor still moves every frame
-- After Update: n = number of pieces, len = length of path the trail covers, x[0..n] / y[0..n] = its points.
function Trail:Update()
    if self.off then return end
    local c, S, t = self.c, fx.scale, fx.t
    local X, Y, A, D, NX, NY, HW = self.x, self.y, self.age, self.d, self.nx, self.ny, self.hw
    self.upd = t                                 -- 1.2.3: the look asked for this trail at this drawing (see frame)
    -- 1.2.3: in sparing mode the look is drawn about 35 times a second, and the strip is built anew each time
    local every = fx.lean and 1 / 40 or TRAIL_EVERY
    if fx.rt.rate then every = 1 / fx.rt.rate end
    fx.lap("ribbon: head")                       -- 1.2.2: /mca profile times the parts of a trail too
    if self.shown > 0 and self.built and t >= self.built and t - self.built < every - 0.0005 then
        local r1, r2 = self:Head()
        fx.lap("rest of the look")               -- what the look does after its trail is not counted to the trail
        return r1, r2
    end
    self.built = t
    fx.lap("ribbon: shape")

    -- Points are taken at fixed moments of the clock (not "so many frames ago"), so each one is a fixed spot
    -- on the path: the strip does not crawl, at any frame rate.
    local take = c.smooth and floor(c.segs / 2) or c.segs      -- a smooth strip takes half its points, Refine adds the rest
    -- 0.18: a trail is never longer than c.long pixels. On a fast swipe it covers less time: how long ago the
    -- cursor was c.long pixels back along its path is found first, and the trail's points are spread over that.
    local span = c.time
    local cap = c.long * S
    if hN > 1 then
        local p0, used0 = hHead, 1
        while used0 < hN do
            local q = p0 - 1; if q < 1 then q = HIST end
            if t - ht[q] >= c.time then break end
            if hd[hHead] - hd[q] >= cap then
                local dd = hd[p0] - hd[q]
                local k = dd > 0 and (hd[hHead] - cap - hd[q]) / dd or 0      -- 0 at q, 1 at p0
                span = max(0.02, t - (ht[q] + (ht[p0] - ht[q]) * k))
                break
            end
            p0 = q; used0 = used0 + 1
        end
    end
    -- 1.2.1: a trail that was hidden (switched off, a look change) covers only the time since it came back
    if self.born then
        local alive = t - self.born
        if alive >= c.time then self.born = nil
        elseif alive < span then
            if alive < 0.02 then return end
            span = alive
        end
    end
    local full = span >= c.time - 1e-6
    local stretch = c.time / span        -- ages are given as if the trail had its whole time, so it still fades to its end
    local step = span / (take - 1)
    local sparse = self.sparse                    -- 1.2.2: 2 or 4: every 2nd or 4th point of the full set
    -- 1.2.3: how many points a strip takes goes by how long it is, at any speed. It took every one of them whenever
    -- the mouse went fast: the Paladin's ribbon was 38 pieces of 3 pixels then, each sent to the game anew at every
    -- drawing, and that was most of what a cursor on the move cost.
    --   a slow strip (it covers its whole time): every 2nd or 4th point of the full set, as before
    --   a fast one (cut off at c.long): as many points as make pieces of about 11 pixels (14 in sparing mode),
    --   and at least 12 pieces, so that it still fades evenly along its length
    -- self.thin: how many times as far apart the points are than those of the full set (Refine smooths by it)
    local thin = 1
    if full then
        if type(sparse) == "number" and sparse > 1 then step = step * sparse; thin = sparse end
    elseif fx.rt.points ~= 1 then
        local n = floor(c.long / ((fx.lean and 14 or 11) * (c.smooth and 2 or 1)) + 0.99)
        local least = c.smooth and 6 or 12
        if n < least then n = least end
        if n < take - 1 then thin = (take - 1) / n; step = span / n end
    end
    self.thin = thin
    local m = 0
    X[0], Y[0], A[0], D[0], NX[0], NY[0] = hx[hHead], hy[hHead], 0, hd[hHead], hnx[hHead], hny[hHead]
    local p, used = hHead, 1             -- p: the remembered point just younger than the one being placed
    local age = full and (t - floor(t / step) * step) or step
    if age < 0 then age = 0 end          -- on the exact tick of that clock the sum can come out a hair under zero, and a root of that is no number
    while m < take do
        local last = age >= span - 1e-9
        if last then age = span end
        local T = t - age
        local q
        while true do
            if used >= hN then q = nil; break end
            q = p - 1; if q < 1 then q = HIST end
            if ht[q] <= T then break end
            p = q; used = used + 1
        end
        if not q then break end          -- the path is not that old yet
        local gap = ht[p] - ht[q]
        local k = gap > 0 and (ht[p] - T) / gap or 0
        m = m + 1
        X[m], Y[m] = hx[p] + (hx[q] - hx[p]) * k, hy[p] + (hy[q] - hy[p]) * k - c.sag * S * age * age
        A[m], D[m], NX[m], NY[m] = age * stretch, hd[p] + (hd[q] - hd[p]) * k, hnx[p], hny[p]
        if last then break end
        age = age + step
    end
    local len = D[0] - D[m]
    if c.smooth and m >= 2 then
        m = self:Refine(m)
        -- How long the strip really is. The path's own length also counts every shake of the hand, so a cursor
        -- that trembles in place would get a scribble of light; a strip is worth drawing only if it goes somewhere.
        local run, far = 0, 0
        for i = 1, m do
            local dx, dy = X[i] - X[i - 1], Y[i] - Y[i - 1]
            run = run + sqrt(dx * dx + dy * dy)
            dx, dy = X[i] - X[0], Y[i] - Y[0]
            far = max(far, dx * dx + dy * dy)
        end
        len = min(run, 2.2 * sqrt(far))
    end
    self.n, self.len = m, len
    local all = ramp(len, c.short * S, c.full * S) * fx.intensity      -- a stub too short to read as a trail is not drawn
    if not CAN_BEND or all <= 0 then
        for i = 1, self.shown do
            self.under[i]:Hide(); self.over[i]:Hide()
            if self.glow[i] then self.glow[i]:Hide() end
        end
        self.shown = 0
        return
    end
    if c.smooth and m >= 1 then
        -- Which way is "sideways" at each point: across the line between its neighbours, reaching further out
        -- until that line is long enough to have a direction. A mouse moves in whole pixels, so the last step
        -- alone points anywhere, and a strip built on it is torn into wedges.
        local need = 6 * S
        need = need * need
        local px, py = NX[0], NY[0]
        for i = 0, m do
            local j, k = i, i
            local dx, dy, d2 = 0, 0, 0
            while d2 < need and (j > 0 or k < m) do
                if j > 0 then j = j - 1 end
                if k < m then k = k + 1 end
                dx, dy = X[j] - X[k], Y[j] - Y[k]
                d2 = dx * dx + dy * dy
            end
            local nx, ny = px, py
            if d2 >= need * 0.25 then
                local d = sqrt(d2)
                nx, ny = -dy / d, dx / d
                if i > 0 and nx * px + ny * py < 0 then nx, ny = -nx, -ny end     -- same side after a sharp turn back
            end
            NX[i], NY[i], px, py = nx, ny, nx, ny
        end
        -- How tight the path turns at each point. A strip wider than the turn it goes round folds over itself on
        -- the inside, which shows as a fan of spokes, so its half width is held under the radius of the turn.
        local LIM = self.lim
        for i = 0, m do
            local j, k = (i >= 2) and i - 2 or 0, (i + 2 <= m) and i + 2 or m
            local turn = abs(NX[j] * NY[k] - NY[j] * NX[k])
            if NX[j] * NX[k] + NY[j] * NY[k] < 0 then turn = 2 - turn end
            local dx, dy = X[j] - X[k], Y[j] - Y[k]
            LIM[i] = (turn > 0.02) and 0.9 * sqrt(dx * dx + dy * dy) / turn or 1e6
        end
    end
    if not c.smooth then
        -- 1.1.0: the side the strip is measured to stays the same through a turn right back. Otherwise the two
        -- edges swap there and the piece is drawn twisted, a hard-edged bow of light (a smooth strip did this already).
        for i = 1, m do
            if NX[i] * NX[i - 1] + NY[i] * NY[i - 1] < 0 then NX[i], NY[i] = -NX[i], -NY[i] end
        end
    end
    -- 1.1.0: where the path turns right back (a mouse shaken from side to side) the strip would end there in a
    -- straight cut across it, a hard edge of light. It fades out towards such a point instead.
    local F, folds, nf = self.fold, self.folds, 0
    for i = 1, m - 1 do
        local ax, ay, bx, by = X[i - 1] - X[i], Y[i - 1] - Y[i], X[i] - X[i + 1], Y[i] - Y[i + 1]
        local la, lb = ax * ax + ay * ay, bx * bx + by * by
        if la > 1e-6 and lb > 1e-6 and (ax * bx + ay * by) < -0.3 * sqrt(la * lb) then nf = nf + 1; folds[nf] = D[i] end
    end
    -- the strip fades out over about its own width before such a point, and comes back as far after it
    local reach = max(4, c.width * S * 0.7)
    for i = 0, m do
        local f = 1
        for k = 1, nf do
            local d = abs(D[i] - folds[k])
            if d < reach then f = min(f, d / reach) end
        end
        F[i] = f * f * (3 - 2 * f)
    end
    local half, head = c.width * S * 0.5, c.head * S
    self.all = all
    for i = 0, m do HW[i] = self:Width(i, half, head) end
    fx.lap("ribbon: pieces")
    for i = 1, m do self:Piece(i) end
    -- half the points next time when the strip is short for its number of pieces (the mouse moves slowly): the
    -- points left are every other one of the full set, so nothing moves when it switches
    -- 1.2.2: and a quarter when it is shorter still. Either way a piece stays under about 11 pixels long, so the
    -- strip keeps its shape; a little way back before it switches back, so it does not go to and fro.
    local pieces = c.smooth and 2 * (take - 1) or take
    local need = len / (9 * S)
    local was, f = type(sparse) == "number" and sparse or 1, 1
    -- 1.2.3: always, not only in sparing mode (0.18). A piece may be about 11 pixels long, 14 in sparing mode. Every
    -- 4th point only for a strip of 36 pieces or more: one of 24 would be left with too few to fade evenly.
    local r, lean = need / pieces, fx.lean
    if r < (lean and (was >= 2 and 0.84 or 0.78) or (was >= 2 and 0.69 or 0.64)) then f = 2 end
    if pieces >= 36 and r < (lean and (was >= 4 and 0.43 or 0.39) or (was >= 4 and 0.35 or 0.32)) then f = 4 end
    if fx.rt.points then f = fx.rt.points end
    self.sparse = f > 1 and f or false
    for i = m + 1, self.shown do
        self.under[i]:Hide(); self.over[i]:Hide()
        if self.glow[i] then self.glow[i]:Hide() end
    end
    self.shown = m
    fx.lap("rest of the look")
end
-- 1.2.3: on a frame the look is not drawn on, the cursor's end of the first piece goes with the cursor, so that no
-- gap opens between a fast cursor and its trail. Two corners of a picture (the strip, what fades in on it, its
-- glow) are moved as far as the cursor went since; its colour and its stretch of picture stay as they were drawn.
-- pinQuad is told where the corners are now, so the next drawing puts right only what is not.
function Trail:Stretch()
    if self.n < 1 or self.shown < 1 then return end
    local X, Y = self.x, self.y
    local x, y = hx[hHead], hy[hHead]
    local dx, dy = x - X[0], y - Y[0]
    if dx == 0 and dy == 0 then return end
    X[0], Y[0], self.d[0] = x, y, hd[hHead]
    local W, H = fx.W, fx.H
    for k = 1, 3 do
        local tx = (k == 1 and self.under[1]) or (k == 2 and self.over[1]) or (k == 3 and self.glow[1])
        local q = tx and tx.on and tx.pinned and not tx.qpa and tx.crq
        if q and tx.qW == W and tx.qH == H and q[1] < 1e8 and q[5] < 1e8 then
            local set = tx.rawCorner
            local ax, ay, bx, by = q[1] + dx, q[2] + dy, q[5] + dx, q[6] + dy
            q[1], q[2], q[5], q[6] = ax, ay, bx, by
            set(tx, 1, ax, ay - H)
            set(tx, 3, bx - W, by - H)
        end
    end
end

-- ------------------------------------------------------------------ live: the game's own spell effects
-- Any look can play the game's own spell effects (up to three at once). These are the real 3D effects with their
-- own particles. One is played in a frame the size of the screen and moved to the cursor every frame; whatever it
-- leaves behind while it moves is drawn by the game, not by this addon. A look that has a game effect of its own
-- (look.live) draws only its cursor piece while it plays, unless the player asks to keep the drawn pieces too
-- (fx.live tells the look which).
-- Placing an effect follows the way the CursorTrail addon by UppyDan does it: SetTransform, with the place given
-- as a share of the screen's diagonal. Sizes and turns marked "measured" come from that addon's tables.
local rad = math.rad
local live = { frames = {}, used = 0, bad = {} }       -- bad[id]: this game version has no such effect
local vecPos, vecRot
-- [file id] = { name, size, turn x, turn y, turn z (degrees), shift x, shift y, guessed }
local function M(name, size, rx, ry, rz, ox, oy, guess) return { name = name, scale = size, rx = rx or 0, ry = ry or 0, rz = rz or 0, ox = ox or 0, oy = oy or 0, guess = guess } end
ns.models = {
    [166294]  = M("Glow - Burning cloud, red", 0.02),
    [166029]  = M("Glow - Cloud, sunfire", 0.07, 0, 0, 0, -1, 1),
    [166640]  = M("Glow - Electric, red", 0.025, 90, 90, 0),
    [166054]  = M("Glow - Flame", 0.05, 0, 0, 0, 0, 4),
    [166594]  = M("Glow - Immunity", 0.01),
    [5149867] = M("Glow - Ring, exploding", 0.006),
    [4507709] = M("Glow - Ring, swirling red", 0.01),
    [1029302] = M("Object - Beam target", 0.004, 0, 0, 0, -0.6, 0.4),
    [166453]  = M("Object - Hands", 0.019, 0, 0, 270),
    [166316]  = M("Object - Heart", 0.021),
    [1414694] = M("Object - Pentagon flashers", 0.04),
    [166334]  = M("Object - Ring, yellow", 0.008),
    [166338]  = M("Object - Ring, yellow 2", 0.01),
    [4497548] = M("Object - Swirl, cloud and ring", 0.003),
    [165595]  = M("Object - Torrent, blue", 0.004),
    [519019]  = M("Object - Torrent, red", 0.004),
    [667272]  = M("Object - Vortex, green", 0.005),
    [963808]  = M("Spots - Arcane orb", 0.028),
    [166566]  = M("Spots - Flare", 0.05),
    [1513210] = M("Trail - Solar wrath", 0.009, 0, 90, 0),
    [1366901] = M("Trail - Soul turret", 0.012, 0, 90, 0),
    [1513212] = M("Trail - Star surge", 0.013, 0, 90, 0),
    [1121854] = M("Trail - Swirling, felblade", 0.005),
    [166159]  = M("Trail - Swirling, firestrike", 0.008, 0, 270, 270),
    [240896]  = M("Trail - Swirling, orange", 0.0032, 270, 23, 270),
    -- not in the list above: their size is a guess, use the size slider
    [166381]  = M("Frost, cold gathering", 0.04, 0, 0, 0, 0, 0, true),
    [166379]  = M("Ice, cold gathering", 0.034, 0, 0, 0, 0, 0, true),
    [240902]  = M("Plague cloud", 0.02, 0, 0, 0, 0, 0, true),
    [166538]  = M("Glow - Burning cloud, blue", 0.017, 0, 0, 0, 0, 0, true),
    [166471]  = M("Glow - Burning cloud, green", 0.017, 0, 0, 0, 0, 0, true),
    [166109]  = M("Fire, blue", 0.07, 0, 0, 0, 0, 0, true),
    [166405]  = M("Fire, incinerate", 0.017, 0, 0, 0, 0, 0, true),
    [166784]  = M("Cloud, corruption", 0.012, 0, 0, 0, 0, 0, true),
    [166926]  = M("Trail - Soul skull", 0.047, 0, 0, 0, 0, 0, true),
    [165751]  = M("Object - Ring of bones", 0.017, 0, 0, 0, 0, 0, true),
}
-- a slot is { id, k = size multiplier, dx, dy = shift in pixels, scale/rx/ry/rz = optional overrides }
local function modelConfig(sl)
    local k = ns.models[sl.id] or {}
    return { id = sl.id, scale = (sl.scale or k.scale or 0.02) * (sl.k or 1),
             rx = sl.rx or k.rx or 0, ry = sl.ry or k.ry or 0, rz = sl.rz or k.rz or 0,
             ox = k.ox or 0, oy = k.oy or 0, dx = sl.dx or 0, dy = sl.dy or 0 }
end

local function liveOff(why)
    for i = 1, #live.frames do
        local f = live.frames[i]
        pcall(function() if f.ClearModel then f:ClearModel() end f:SetAlpha(0); f:Hide() end)
    end
    live.used = 0
    if why then
        live.broken = true
        print("|cffffcc59Mouse Cursor: Aurelia|r the game's own effects cannot be shown here (" .. tostring(why) .. "), so the drawn version is used.")
    end
end
local function modelFrame(i)
    local f = live.frames[i]
    if f then return f end
    f = CreateFrame("PlayerModel", nil, nil)
    f:SetAllPoints(UIParent)
    onTop(f, 10, true)                                             -- just under the drawn pieces: the click dot stays on top
    if f.EnableMouse then f:EnableMouse(false) end
    f:Hide()
    f:SetScript("OnShow", function(self) self.reload = true end)     -- a model frame that was hidden has lost its effect
    live.frames[i] = f
    return f
end
-- the order of these calls matters: a frame that is not reset first keeps the last effect's size and place
local function loadModel(f, c)
    f.cfg = c
    f:Show()
    if f.ClearModel then f:ClearModel() end
    f._aureliaScale = nil; syncTopScale(f)
    if f.SetModelScale then f:SetModelScale(1) end
    f:SetPosition(0, 0, 0)
    f:SetFacing(0)
    if f.SetPitch then f:SetPitch(0) end
    if f.SetRoll then f:SetRoll(0) end
    f:SetAlpha(0)
    f:SetPosition(0, 111, 111)                               -- off the screen until it is placed: a big effect would flash
    f:ClearTransform()
    f:SetModel(c.id)
    if f.UseModelCenterToTransform then f:UseModelCenterToTransform(true) end
    f.reload = false
    f.age, f.checked = 0, false                              -- checked once, a moment later: did the game really load it?
end
local function liveSupported()
    if live.broken then return false end
    if live.ok == nil then
        live.ok = false
        local mk = rawget(_G, "CreateVector3D")
        if mk then
            local good, f = pcall(modelFrame, 1)
            if good and f and f.SetTransform and f.ClearTransform and f.SetModel then
                vecPos, vecRot = mk(0, 0, 0), mk(0, 0, 0)
                live.ok = true
            end
        end
    end
    return live.ok
end
ns.LiveAvailable = liveSupported
function ns.LiveBad(id) return live.bad[id] and true or false end

-- ---- what the player chose, per look: DB.looks[key] = { live = true/false, both = true, slots = { slot, slot, slot } }
local function cfg(key)
    DB.looks = DB.looks or {}
    local c = DB.looks[key]
    if not c then c = {}; DB.looks[key] = c end
    return c
end
ns.Cfg = cfg
function ns.LiveOn(key)
    local c = DB.looks and DB.looks[key]
    local on = c and c.live
    -- Off unless the player switched it on: the drawn look is what every look is made to be, and a game effect
    -- can be missing or empty on some game versions.
    return on and true or false
end
function ns.SlotInfo(key, i)                     -- for reading: never creates anything, never to be changed
    local c = DB.looks and DB.looks[key]
    local src = c and c.slots
    if not src then local l = ns.looks[key]; src = l and l.live end
    return (src and src[i]) or { id = 0 }
end
function ns.HasSlots(key)
    for i = 1, 3 do if (ns.SlotInfo(key, i).id or 0) > 0 then return true end end
    return false
end
function ns.Slots(key)                           -- for changing: the look's own effects are copied in the first time
    local c = cfg(key)
    if not c.slots then
        c.slots = {}
        local l = ns.looks[key]
        for i = 1, 3 do
            local d = l and l.live and l.live[i]
            c.slots[i] = d and { id = d.id } or { id = 0 }
        end
    end
    for i = 1, 3 do c.slots[i] = c.slots[i] or { id = 0 } end
    return c.slots
end
local function liveWanted(l)
    if not l or not DB then return nil end
    if not ns.LiveOn(l.key) then return nil end
    local c = DB.looks and DB.looks[l.key]
    local src = (c and c.slots) or l.live or {}
    local list = {}
    for i = 1, 3 do
        local sl = src[i]
        if sl and type(sl.id) == "number" and sl.id > 0 and not live.bad[sl.id] then list[#list + 1] = modelConfig(sl) end
    end
    if #list == 0 then return nil end
    return list, (c and c.both) and true or false
end
-- 1.2.2: the work is one function made once, not a new one every frame (each of those was left to the garbage collector)
local liveAlpha = 0
local function liveBody()
    local alpha = liveAlpha
    local es = UIParent:GetEffectiveScale()
    local w, h = UIParent:GetSize()
    local diag = sqrt(w * w + h * h) * es                    -- the screen's diagonal in real pixels
    local mx, my = GetCursorPosition()                       -- real pixels too
    local user = DB.scale
    for i = 1, live.used do
        local f = live.frames[i]
        if f.reload then loadModel(f, f.cfg) end
        local c = f.cfg
        vecPos:SetXYZ((mx + (c.ox + c.dx) * user) / diag, (my + (c.oy + c.dy) * user) / diag, 0)
        vecRot:SetXYZ(rad(c.rx), rad(c.ry), rad(c.rz))
        f:SetTransform(vecPos, vecRot, c.scale * user)
        f:SetAlpha(alpha)
    end
end
local function liveDraw(alpha)
    if live.used == 0 then return end
    liveAlpha = alpha
    local good, err = pcall(liveBody)
    if not good then liveOff(err); fx.live = false; ns.liveChanged = true end
end

-- ------------------------------------------------------------------ which look, and when to show it
local look, fade = nil, 0

-- ------------------------------------------------------------------ the mouse buttons
-- A look can answer a click (look.Click) and glow while a button is held (fx.charge). The buttons are only looked
-- at, nothing is taken from the game. Two ways are used together, because not every client has both: the game's
-- own "a mouse button went down" events (they also catch a click shorter than one frame), and asking every frame
-- whether a button is down.
local BUTTONS = { "LeftButton", "RightButton" }
local held = { LeftButton = false, RightButton = false }
local heldN, clock, askDown = 0, 0, nil
local pressAt, pressN = {}, 0            -- when each click not yet shown was made
local wasCharged = false
local function buttonDown(b)
    if held[b] ~= false then return end
    held[b] = true; heldN = heldN + 1
    if pressN < 4 then pressN = pressN + 1; pressAt[pressN] = clock end
end
local function buttonUp(b)
    if held[b] ~= true then return end
    held[b] = false; heldN = heldN - 1
end
function ns.ButtonEvent(event, b)
    held.seen = true                             -- 1.2.3: this game tells of its buttons (see poll)
    if event == "GLOBAL_MOUSE_DOWN" then buttonDown(b) else buttonUp(b) end
end
-- Called every frame. `on`: the look is on screen and may answer.
local polled = false
local function poll()                            -- which buttons are down now (game versions without the button events)
    if askDown == nil then
        askDown = rawget(_G, "IsMouseButtonDown") or false
        if askDown and not pcall(askDown, "LeftButton") then askDown = false end
    end
    if askDown then
        -- 1.2.3: a game that tells of every button itself is asked on every eighth frame only. That is still there to
        -- put right a button whose letting go the game did not tell of (let go outside its window); on every frame
        -- it was two calls to the game that nearly always said what was known.
        if held.seen then
            local n = (held.skip or 0) + 1
            if n < 8 then held.skip = n; return end
            held.skip = 0
        end
        for i = 1, #BUTTONS do
            local b = BUTTONS[i]
            if askDown(b) then buttonDown(b) else buttonUp(b) end
        end
    end
end
local function buttonsBusy() return heldN > 0 or pressN > 0 end
local function buttons(dt, on)
    clock = clock + dt
    if polled then polled = false else poll() end
    if not (on and DB.clicks) then
        fx.charge, wasCharged = 0, false
        -- a click made while the look is away for a moment (the right button turns the camera) is shown when it is
        -- back, if that is at once; an older one is forgotten
        local n = 0
        for i = 1, pressN do
            if DB.clicks and clock - pressAt[i] < 0.3 then n = n + 1; pressAt[n] = pressAt[i] end
        end
        pressN = n
        return
    end
    for _ = 1, pressN do if look.Click then look.Click(fx, 1) end end
    pressN = 0
    if heldN > 0 then
        fx.charge = min(1, fx.charge + dt / 0.7)
        if fx.charge >= 0.85 then wasCharged = true end
    else
        if wasCharged then                       -- let go after a long hold: one more answer, a stronger one
            wasCharged = false
            if look.Click then look.Click(fx, 1.5) end
        end
        fx.charge = max(0, fx.charge - dt / 0.3)
    end
end
function ns.ButtonReport() return (askDown and "asked every frame" or "events only") .. ", held now: " .. heldN end

-- Hiding the game's own arrow (off unless the player asks: /mca arrow hide): the game is given an empty picture
-- for its cursor. The picture must not be empty through and through: Windows takes a cursor whose every pixel is
-- fully clear for a picture without transparency and draws it as a black square (0.11 and 0.12 did that). So four
-- pixels in its far corner are 3% dark, which nobody can see.
-- Should a game version still draw a square, the game's own "hardware cursor" setting is the cause; with it off the
-- game draws the cursor itself and the picture is truly empty (ns.SetSoftCursor, /mca arrow soft).
-- Three pictures can be handed to the game, because game versions differ in what they take: "tga" (the above),
-- "blp" (the same as a BLP file, the format of the game's own cursors) and "none" (a file that does not exist,
-- which some versions show as no cursor at all). The player's choice is DB.arrowPic.
local PICS = { "tga", "blp", "none" }
local PIC_FILE = { tga = TEX .. "nocursor.tga", blp = TEX .. "nocursor.blp", none = TEX .. "no-such-picture" }
-- The game keeps its cursor in step with what is under the mouse in the world by itself, and asking again for the
-- picture that was asked for last is taken for "nothing to change": the arrow it has just put back stays (0.15
-- and 0.16 after the first loot cursor). So now and then the cursor is first handed back and then emptied again,
-- in one go: a real change, and nothing is drawn in between.
local CURSOR_CVARS = { "gxCursor", "hardwareCursor" }
local function cursorCVar()
    local get = (C_CVar and C_CVar.GetCVar) or rawget(_G, "GetCVar")
    if not get then return nil end
    for i = 1, #CURSOR_CVARS do
        local good, v = pcall(get, CURSOR_CVARS[i])
        if good and v ~= nil then return CURSOR_CVARS[i], tostring(v) end
    end
end
-- true: the game draws its cursor itself. false: the hardware cursor is on. nil: this game version has no such setting.
function ns.SoftCursor()
    local name, v = cursorCVar()
    if not name then return nil end
    return v == "0"
end
function ns.SetSoftCursor(on)
    local name = cursorCVar()
    local set = (C_CVar and C_CVar.SetCVar) or rawget(_G, "SetCVar")
    if not (name and set) then return false end
    return (pcall(set, name, on and "0" or "1"))
end
local arrowHidden = false
-- The game ignores SetCursor while the mouse is over the 3D world (it is "locked to what the player points at"),
-- so over the world the arrow could never be hidden. The one way round: a screen-sized layer of ours under the
-- mouse that lets every click through to the world. The game then sees the mouse over a frame and SetCursor works.
-- Game versions differ in how a frame can let clicks through, so there are three kinds of layer (DB.arrowLayer):
--   "motion"  takes the mouse's movement only                  (SetMouseMotionEnabled)
--   "pass"    takes the mouse, hands every button on           (SetPassThroughButtons)
--   "spread"  takes the mouse, clicks carry on to what is under it   (SetPropagateMouseClicks)
-- (Unit tooltips and mouseover macros in the world may not work while a layer is up.)
local LAYERS = { "motion", "pass", "spread" }
local LAYER_NEEDS = { motion = "SetMouseMotionEnabled", pass = "SetPassThroughButtons", spread = "SetPropagateMouseClicks" }
local covers, shownCover = {}, nil
local function layerOK(kind) return host[LAYER_NEEDS[kind] or ""] ~= nil end
local function getCover(kind)
    if covers[kind] ~= nil then return covers[kind] or nil end
    if not layerOK(kind) then covers[kind] = false; return nil end
    if kind ~= "motion" and InCombatLockdown and InCombatLockdown() then return nil end     -- built after the fight
    local good, f = pcall(function()
        local fr = CreateFrame("Frame", "AureliaCursorCover" .. ((kind == "motion") and "" or kind), UIParent)
        fr:SetAllPoints(UIParent)
        fr:SetFrameStrata("BACKGROUND"); fr:SetFrameLevel(0)
        fr:SetScript("OnEnter", function() if ns.ArrowAgain then ns.ArrowAgain() end end)
        fr:SetScript("OnLeave", function() end)
        if kind == "motion" then
            fr:EnableMouse(false)
            fr:SetMouseClickEnabled(false)
            fr:SetMouseMotionEnabled(true)
        elseif kind == "pass" then
            fr:EnableMouse(true)
            fr:SetPassThroughButtons("LeftButton", "RightButton", "MiddleButton", "Button4", "Button5")
        else
            fr:EnableMouse(true)
            fr:SetPropagateMouseClicks(true)
        end
        fr:Hide()
        return fr
    end)
    covers[kind] = (good and f) or false
    return covers[kind] or nil
end
function ns.ArrowCover() return shownCover and true or false end

-- The game's special cursors (loot, skin, attack, talk, a vendor's coin ...) are kept: only the plain arrow is
-- hidden (DB.special). The game has no way to ask "which cursor do you want to show now", so this is worked out:
--   in the world   the layer lets the mouse's movement through to what is under it (SetPropagateMouseMotion), so
--                  the game still knows what the mouse points at. When that is something the game has a cursor
--                  of its own for, the layer steps aside and the game shows it; when the mouse leaves, it is back.
--   over a window  the game's own windows ask for their cursors by name (a bag at a vendor: the coin). Such a
--                  request is left alone until that window takes it back or the mouse moves off it.
local mine = false                               -- true while this addon itself is the one changing the cursor
local aside = false                              -- the layer has stepped aside for something in the world
local otherWants, otherTop = false, nil          -- a window asked for a cursor of its own; over which frame
local sawAside = 0                               -- for /mca status: proof that the game still sees through the layer
local unitTip, unitTipText = false, nil          -- the tooltip of a creature the mouse just left is still fading
local hard, beat = 0, 0                          -- frames left to clear the cursor on; time since it was last cleared
local seenUnit, seenTip = false, false           -- what was under the mouse on the last frame
local function blankNow()
    mine = true
    SetCursor(PIC_FILE[DB.arrowPic] or PIC_FILE.tga)
    mine = false
end
-- handed back and emptied again: this the game cannot take for "no change"
local function blankHard()
    beat = 0
    mine = true
    SetCursor(nil)
    SetCursor(PIC_FILE[DB.arrowPic] or PIC_FILE.tga)
    mine = false
end
local function plainNow()
    mine = true
    SetCursor(nil)
    mine = false
end
-- asked for from outside the frame loop: the layer's OnEnter, a mouse button let go, another window's ResetCursor,
-- the game telling that something else is under the mouse. Also on the next frames: the game may put its own
-- cursor back just after this.
function ns.ArrowAgain()
    if arrowHidden and not aside and not otherWants then hard = 2; blankHard() end
end
local function through(c)                        -- does this layer let the mouse's movement on to the world?
    if not c or not c.SetPropagateMouseMotion then return end
    local wantIt = DB.special and true or false
    if rawget(c, "through") == wantIt then return end
    if InCombatLockdown and InCombatLockdown() then return end        -- the game refuses this in a fight; done after it
    if pcall(c.SetPropagateMouseMotion, c, wantIt) then rawset(c, "through", wantIt) end
end
local function topFocus()
    local foci, focus = rawget(_G, "GetMouseFoci"), rawget(_G, "GetMouseFocus")
    if foci then
        local good, t = pcall(foci)
        if good and type(t) == "table" then return t[1] end
    elseif focus then
        local good, x = pcall(focus)
        if good then return x end
    end
    return nil
end
-- Is the mouseover creature one the game has a cursor of its own for? A plain arrow is all it shows for other
-- players on your side, for pets and for yourself, so the layer stays up over those.
local SKIN = { "UNIT_SKINNABLE_LEATHER", "UNIT_SKINNABLE_HERB", "UNIT_SKINNABLE_ROCK", "UNIT_SKINNABLE_BOLTS" }
local function tipSaysSkin()
    local tip = rawget(_G, "GameTooltip")
    if not (tip and tip:IsShown()) then return false end
    for i = 2, 8 do
        local fs = rawget(_G, "GameTooltipTextLeft" .. i)
        local line = fs and fs:IsShown() and fs:GetText()
        if line then
            for k = 1, #SKIN do if line == rawget(_G, SKIN[k]) then return true end end
        end
    end
    return false
end
-- A corpse: the game has the loot bag or the skinning knife for it only while there is something to take. An
-- emptied corpse gets the plain arrow, so the layer stays up over it (0.15 made way for every corpse).
local function corpseHasCursor()
    if UnitIsPlayer("mouseover") then return false end
    local can, guid = rawget(_G, "CanLootUnit"), rawget(_G, "UnitGUID")
    if not (can and guid) then return true end                -- a game version that cannot tell: the game's cursor
    local id = guid("mouseover")
    if not id then return true end
    if can(id) then return true end
    return tipSaysSkin()
end
local function unitHasCursor()
    if UnitIsUnit("mouseover", "player") then return false end
    if UnitIsDead("mouseover") then return corpseHasCursor() end                           -- loot, skin
    if UnitCanAttack("player", "mouseover") then return true end                           -- the sword
    if UnitIsPlayer("mouseover") or UnitPlayerControlled("mouseover") then return false end
    return true                                                                            -- talk, vendor, trainer, flight, quest
end
local function tipLine()
    local fs = rawget(_G, "GameTooltipTextLeft1")
    return fs and fs:GetText() or nil
end
local function tipUp()
    local tip = rawget(_G, "GameTooltip")
    if not (tip and tip:IsShown() and tip:GetOwner() == UIParent) then return false end
    return (tip:GetAlpha() or 1) > 0.98                                                    -- a fading one is on its way out
end
-- Is there something under the mouse, in the world, that the game shows a cursor of its own for?
local function worldThing()
    local exists = rawget(_G, "UnitExists")
    if exists and exists("mouseover") then
        unitTip = true
        local g, line = pcall(tipLine)
        unitTipText = g and line or nil
        local good, yes = pcall(unitHasCursor)
        return (not good) or (yes and true or false)       -- a game that will not tell: the game's cursor is shown
    end
    -- no creature: a chest, a herb, an ore vein, a mailbox, a door. All the game says about those is their tooltip.
    local good, up = pcall(tipUp)
    if not (good and up) then unitTip = false; return false end
    if unitTip then
        local g, line = pcall(tipLine)
        if g and line ~= nil and unitTipText ~= nil and line ~= unitTipText then unitTip = false end
    end
    return not unitTip
end
local function release()
    if shownCover then shownCover:Hide(); shownCover = nil end
    if not aside and not otherWants then plainNow() end
    arrowHidden, aside, otherWants, otherTop = false, false, false, nil
    seenUnit, seenTip, hard = false, false, 0
end
local function arrow(hide, dt)
    if hide and (GetCursorInfo() or SpellIsTargeting()) then hide = false end    -- dragging an item, or aiming a spell
    if hide then
        local repair = rawget(_G, "InRepairMode")
        if repair and repair() then hide = false end                             -- the vendor's repair hammer
    end
    if not hide then
        if arrowHidden then release() end
        return
    end
    local c = getCover(DB.arrowLayer)
    through(c)
    arrowHidden = true
    local step = false
    local top = topFocus()
    local world = (top == nil or top == c or top == WorldFrame)
    if world then
        otherWants, otherTop = false, nil
        -- what is under the mouse in the world. Whenever that changes the game may have put its own cursor up.
        local exists = rawget(_G, "UnitExists")
        local unit = exists and exists("mouseover") and true or false
        local good, tipOn = pcall(tipUp)
        tipOn = good and tipOn or false
        if unit ~= seenUnit or tipOn ~= seenTip then seenUnit, seenTip, hard = unit, tipOn, 2 end
        if DB.special then
            local fine, yes = pcall(worldThing)  -- a game version that will not let an addon read this: the arrow stays hidden
            step = fine and yes or false
            if step and not aside then sawAside = sawAside + 1 end
        end
    elseif DB.special then
        if otherWants then
            if otherTop == nil then otherTop = top elseif otherTop ~= top then otherWants, otherTop = false, nil end
        end
    else
        otherWants, otherTop = false, nil
    end
    -- The layer stays up in every case (0.15 and 0.16 took it away for a loot cursor, and from then on the game
    -- kept its arrow). The game puts up its own cursor for the thing under the mouse by itself: it is only not
    -- emptied while that thing is there.
    if shownCover and shownCover ~= c then shownCover:Hide() end
    if c and not c:IsShown() then c:Show() end
    shownCover = c
    if step then
        aside = true
        return
    end
    if aside then aside = false; hard = 2 end    -- the mouse left it: the game's arrow is up now and has to go
    if otherWants then return end                -- a window's own cursor (a vendor's coin): left alone
    beat = beat + (dt or 0)
    if hard > 0 then
        hard = hard - 1
        blankHard()
    elseif beat >= 0.25 then
        blankHard()                              -- and four times a second in any case: nothing can leave the arrow up for longer
    else
        blankNow()                               -- asked again every frame: the game puts its own cursor back whenever it likes
    end
end
function ns.ArrowAside() return aside, otherWants and true or false end
function ns.ArrowSpecialReport()
    local c = shownCover or covers[DB.arrowLayer]
    local exists = rawget(_G, "UnitExists")
    local good, tipOn = pcall(tipUp)
    local now = "now: " .. (aside and "making way for the game's cursor" or (otherWants and "a window's own cursor is left alone" or "hiding")) ..
        ", creature under the mouse: " .. tostring(exists and exists("mouseover") and true or false) ..
        ", world tooltip up: " .. tostring(good and tipOn or false)
    local can = host.SetPropagateMouseMotion ~= nil
    return (DB.special and "kept" or "hidden too") .. ", mouse movement passed on to the world: " ..
        ((not can) and "this game cannot" or tostring(c and rawget(c, "through") or false)) ..
        ", made way for the game's cursor " .. sawAside .. " times. " .. now
end
-- Other code changing the cursor. A window that takes its cursor back hands the mouse to the plain arrow, which is
-- answered with the empty picture at once and not a frame later.
local function otherAsked() if not mine and arrowHidden and DB.special then otherWants, otherTop = true, nil end end
local function otherReset()
    if mine then return end
    otherWants, otherTop = false, nil
    ns.ArrowAgain()
end
if hooksecurefunc then
    pcall(hooksecurefunc, "SetCursor", function(cur) if cur == nil then otherReset() else otherAsked() end end)
    pcall(hooksecurefunc, "ResetCursor", otherReset)
    for _, name in ipairs({ "ShowContainerSellCursor", "ShowMerchantSellCursor", "ShowBuybackSellCursor", "ShowInventorySellCursor", "ShowInspectCursor" }) do
        if rawget(_G, name) then pcall(hooksecurefunc, name, otherAsked) end
    end
    local cc = rawget(_G, "C_Container")
    if type(cc) == "table" and cc.ShowContainerSellCursor then pcall(hooksecurefunc, cc, "ShowContainerSellCursor", otherAsked) end
end
-- For the "Not hidden?" helper in the settings window: which way is in use, and stepping to the next one.
function ns.ArrowLayers()
    local l = {}
    for _, k in ipairs(LAYERS) do if layerOK(k) then l[#l + 1] = k end end
    return l
end
function ns.ArrowWay() return DB.arrowLayer, DB.arrowPic end
function ns.ArrowSet(layer, pic)
    if layer and LAYER_NEEDS[layer] then DB.arrowLayer = layer end
    if pic and PIC_FILE[pic] then DB.arrowPic = pic end
end
-- what: "layer" or "pic". Moves on to the next one this game version has; false when there is none left.
function ns.ArrowNext(what)
    local list, key = PICS, "arrowPic"
    if what == "layer" then list, key = ns.ArrowLayers(), "arrowLayer" end
    for i, k in ipairs(list) do
        if k == DB[key] then
            if list[i + 1] then DB[key] = list[i + 1]; return true end
            return false
        end
    end
    if list[1] and DB[key] ~= list[1] then DB[key] = list[1]; return true end
    return false
end
-- What the game says the mouse is over (told to the player in the helper and in /mca status: it shows whether
-- the layer is doing its job).
function ns.MouseOver()
    local f
    local foci, focus = rawget(_G, "GetMouseFoci"), rawget(_G, "GetMouseFocus")
    if foci then
        local good, t = pcall(foci)
        if good and type(t) == "table" then f = t[1] end
    elseif focus then
        local good, x = pcall(focus)
        if good then f = x end
    else
        return "unknown"
    end
    if not f then return "nothing" end
    local good, name = pcall(function() return f.GetName and f:GetName() end)
    return (good and name) or "a frame without a name"
end

-- Which spec is the player? Modern clients know it. Classic clients have no specs, only talent trees: the tree with
-- the most points is the spec (the trees come in the same order as the specs: Blood, Frost, Unholy / Arcane, Fire, Frost).
local TREE_SPEC = { DEATHKNIGHT = { 250, 251, 252 }, MAGE = { 62, 63, 64 } }
local function detectSpec(class)
    local gs, gi = rawget(_G, "GetSpecialization"), rawget(_G, "GetSpecializationInfo")
    local csi = rawget(_G, "C_SpecializationInfo")          -- the newest clients keep them here only
    if type(csi) == "table" then gs, gi = gs or csi.GetSpecialization, gi or csi.GetSpecializationInfo end
    if gs and gi then
        local good, id = pcall(function() local i = gs(); if i then return (gi(i)) end end)
        if good and id then return id, "specialization" end
    end
    local nt, ti, ids = rawget(_G, "GetNumTalentTabs"), rawget(_G, "GetTalentTabInfo"), TREE_SPEC[class]
    if nt and ti and ids then
        local good, id, pts = pcall(function()
            local best, bestPts = nil, 0
            for i = 1, math.min(nt() or 0, 3) do
                local a, b, c, d, e = ti(i)
                local points = (type(a) == "number") and e or c          -- Wrath puts the tree's number first, older clients its name
                if type(points) == "number" and points > bestPts then best, bestPts = ids[i], points end
            end
            return best, bestPts
        end)
        if good and id then return id, "talent points (" .. tostring(pts) .. ")" end
        return nil, good and "no talent points spent" or "talents could not be read"
    end
    return nil, "this game version has no specs"
end
local trying                                     -- a look the settings window is showing for a moment (ns.Try); never saved
local function pickLook(own)
    if not own and trying and ns.looks[trying] then return ns.looks[trying] end
    if not own and DB.look and DB.look ~= "auto" and ns.looks[DB.look] then return ns.looks[DB.look] end
    local _, class = UnitClass("player")
    local set = ns.bySpec[class]
    if not set then return nil end
    local id = detectSpec(class)
    return ns.looks[(id and set[id]) or set.default or ""]
end
function ns.SpecHow()
    local _, class = UnitClass("player")
    local id, how = detectSpec(class)
    return "Spec " .. tostring(id or "unknown") .. " from " .. how
end
function ns.SpecReport()
    local localized, class = UnitClass("player")
    local id, how = detectSpec(class)
    local own = ns.looks[(id and ns.bySpec[class] and ns.bySpec[class][id]) or (ns.bySpec[class] and ns.bySpec[class].default) or ""]
    return string.format("class %s, spec %s (%s), own look %s", tostring(class), tostring(id or "unknown"), how, own and own.key or "none")
end
-- Starts or stops the game's own effects for the look on screen (after the player changed what they want).
function ns.ApplyLive()
    local want, both = liveWanted(look)
    local on = false
    if want and liveSupported() then
        local good, err = pcall(function()
            for i, c in ipairs(want) do loadModel(modelFrame(i), c) end
            for i = #want + 1, #live.frames do
                local f = live.frames[i]
                if f.ClearModel then f:ClearModel() end
                f:SetAlpha(0); f:Hide()
            end
            live.used = #want
        end)
        if good then on = true else liveOff(err) end
    else
        liveOff()
    end
    local cut = on and not both                  -- the look draws only its cursor piece
    if cut ~= fx.live and look and look.textures then
        for _, tx in ipairs(look.textures) do tx:Hide() end
    end
    fx.live = cut
    fade = 0                                     -- the look is reset on the next frame
end
-- sliders: size and place change at once, nothing is started again
function ns.LiveSoft()
    local want = liveWanted(look)
    if not want or #want ~= live.used then return ns.ApplyLive() end
    for i, c in ipairs(want) do if live.frames[i].cfg.id ~= c.id then return ns.ApplyLive() end end
    for i, c in ipairs(want) do live.frames[i].cfg = c end
end
function ns.SetSlotModel(key, i, id)
    local sl = ns.Slots(key)
    sl[i] = { id = id }
    if id > 0 then cfg(key).live = true end
    ns.ApplyLive()
end
function ns.ResetLook(key)
    if DB.looks then DB.looks[key] = nil end
    ns.ApplyLive()
end
ns.order = { "warrior", "paladin", "hunter", "rogue", "priest", "shaman", "arcane", "fire", "magefrost", "warlock", "druid", "blood", "frost", "unholy", "monk", "demonhunter", "evoker" }
ns.label = { blood = "Death Knight - Blood", frost = "Death Knight - Frost", unholy = "Death Knight - Unholy",
             arcane = "Mage - Arcane", fire = "Mage - Fire", magefrost = "Mage - Frost", paladin = "Paladin",
             warrior = "Warrior", hunter = "Hunter", rogue = "Rogue", priest = "Priest", shaman = "Shaman", warlock = "Warlock", druid = "Druid",
             monk = "Monk", demonhunter = "Demon Hunter", evoker = "Evoker" }
function ns.GetDB() return DB end

-- ------------------------------------------------------------------ parts of a look that the player switched off
-- DB.off[look key][part] = true. A look lists its parts in look.parts = { { "wing", "Wing of light" }, ... }.
function ns.PartOn(key, part)
    local o = DB and DB.off and DB.off[key]
    return not (o and o[part])
end
function ns.ApplyParts(l)
    if not l then return end
    local o = (DB and type(DB.off) == "table" and DB.off[l.key]) or NONE
    l.off = o
    if l.textures then
        for _, tx in ipairs(l.textures) do
            local off = (tx.part and o[tx.part]) and true or false
            if off ~= tx.off then
                if off then tx:Hide() end
                tx.off = off
            end
        end
    end
    if l.trails then
        for _, tr in ipairs(l.trails) do
            local off = (tr.part and o[tr.part]) and true or false
            if off ~= tr.off then tr:Hide(); tr.off = off end
        end
    end
end
function ns.SetPart(key, part, on)
    if not ns.looks[key] or type(part) ~= "string" then return end
    if type(DB.off) ~= "table" then DB.off = {} end
    local o = DB.off[key]
    if type(o) ~= "table" then o = {}; DB.off[key] = o end
    o[part] = (not on) and true or nil
    if next(o) == nil then DB.off[key] = nil end
    ns.ApplyParts(ns.looks[key])
    -- 1.2.1: what was flying when a part changed is cleared, so a part switched back on starts from nothing
    -- (switched off, its particles are not even made: see ns.PoolOff)
    local l = ns.looks[key]
    if l == ns.ActiveLook() and l.textures and l.Reset then pcall(l.Reset, fx) end
end
-- 1.2.1: a pool of particles whose part is switched off makes none (each look's free() asks this first), so a part
-- that is off costs nothing, not just shows nothing
function ns.PoolOff(list)
    local p = list[1]
    if type(p) ~= "table" then return false end
    local tx = p.tex or p.body or p.back or p.core or p.glow
    return tx and tx.off or false
end

-- ------------------------------------------------------------------ which classes this version of the game has
-- By the game's own version number: 1.x and 2.x have the nine first classes (WoW Forever is 1.16), the Death Knight
-- came with 3.0, the Monk with 5.0, the Demon Hunter with 7.0 and the Evoker with 10.0. The player's own class is
-- there in any case.
local gameClasses
function ns.GameHas(class)
    if not gameClasses then
        gameClasses = { WARRIOR = true, PALADIN = true, HUNTER = true, ROGUE = true, PRIEST = true, SHAMAN = true, MAGE = true, WARLOCK = true, DRUID = true }
        local toc = 0
        pcall(function() toc = tonumber((select(4, GetBuildInfo()))) or 0 end)
        if toc >= 30000 then gameClasses.DEATHKNIGHT = true end
        if toc >= 50000 then gameClasses.MONK = true end
        if toc >= 70000 then gameClasses.DEMONHUNTER = true end
        if toc >= 100000 then gameClasses.EVOKER = true end
        pcall(function() local _, own = UnitClass("player"); if type(own) == "string" then gameClasses[own] = true end end)
    end
    return gameClasses[class] and true or false
end
function ns.ActiveLook() return look end
function ns.OwnLookKey() local l = pickLook(true); return l and l.key end
-- The look the player chose, kept in the saved settings: "auto" is the look of the character's class and spec.
function ns.SetLook(key)
    DB.look = (key and ns.looks[key]) and key or "auto"
    ns.Refresh()
end
-- Shows a look for a moment (the mouse is over it in the settings window) without choosing it; nil ends it.
function ns.Try(key)
    key = (key and ns.looks[key]) and key or nil
    if key == trying then return end
    trying = key
    ns.Refresh()
end
function ns.Trying() return trying end
-- Every option back to how a new player finds it. What was found out about this game version (how its arrow can be
-- hidden) is kept: that is not the player's choice.
function ns.ResetAll()
    for _, k in ipairs({ "enabled", "scale", "intensity", "combatOnly", "hideInMouselook", "hideArrow", "clicks", "look", "minimapHide", "lead", "markReturn", "shakeFind", "light" }) do DB[k] = DEFAULTS[k] end
    DB.looks, DB.mage, DB.dk = {}, nil, nil
    DB.off, DB.variant = {}, {}                  -- every part of every cursor is back
    for _, l in pairs(ns.looks) do ns.ApplyParts(l) end
    trying = nil
    ns.ApplyLive()
    ns.Refresh()
end
function ns.Refresh()
    local l = pickLook()
    if l == look then return end
    if look then for _, tx in ipairs(look.textures) do tx:Hide() end end
    look = l
    if not l then arrow(false) end               -- from one look to another the arrow stays hidden: no flash of it in between
    fade = 0
    fx.W, fx.H = host:GetWidth() or 0, host:GetHeight() or 0
    if l and not l.textures then
        building, buildingTrails = {}, {}
        l.textures, l.trails = building, buildingTrails
        curPart = nil
        l.Init(fx)
        curPart, buildingTrails = nil, nil
        ns.ApplyParts(l)
        if not CAN_BEND and not ns.warned then
            ns.warned = true
            print("|cffffcc59Mouse Cursor: Aurelia|r this game version cannot turn pictures, so the effect is drawn in a simpler way.")
        end
    end
    ns.ApplyLive()
end

-- on: the look is in use at all. The second answer: it is on screen now (it is put away while the camera is turned).
local function shouldShow()
    if not DB.enabled or not look then return false, false end
    if DB.combatOnly and not ns.windowOpen and not UnitAffectingCombat("player") then return false, false end
    if DB.hideInMouselook and IsMouselooking and IsMouselooking() then return true, false end
    return true, true
end

-- A moment after an effect was started: did the game really load it? If not, this game version does not have it
-- (the picture is then simply empty), so that effect is dropped and the drawn look comes back.
local function liveCheck(dt)
    local failed
    for i = 1, live.used do
        local f = live.frames[i]
        if f and not f.checked and f.GetModelFileID then
            f.age = (f.age or 0) + dt
            if f.age > 1.5 then
                f.checked = true
                local ok, fid = pcall(f.GetModelFileID, f)
                if ok and (fid == nil or fid == 0) and f.cfg then
                    live.bad[f.cfg.id] = true
                    failed = f.cfg.id
                end
            end
        end
    end
    if failed then
        print("|cffffcc59Mouse Cursor: Aurelia|r this game version has no effect number " .. failed .. ", so the drawn look is used. Pick another effect in /mca.")
        ns.ApplyLive()
        if ns.RefreshPanel then ns.RefreshPanel() end
    end
end

local hostAlpha = -1                             -- what the frame's alpha was last set to: not set again while it stays
local coreDot = host:CreateTexture(nil, "OVERLAY", nil, 7)
if coreDot.SetSnapToPixelGrid then coreDot:SetSnapToPixelGrid(false) end
coreDot:SetTexture(TEX .. "dot.tga"); coreDot:Hide()
coreDot.pinned = false
-- The hardware cursor cannot show an empty picture (a black square instead), so while the arrow is hidden the game
-- is asked to draw its cursor itself, once; it is put back when the player lets the arrow be seen again. A player
-- who switches it back on by hand is left alone.
local function softAuto()
    if DB.hideArrow then
        if DB.softAuto == nil and ns.SoftCursor() == false and ns.SetSoftCursor(true) then
            DB.softAuto = "changed"
            print("|cffffcc59Mouse Cursor: Aurelia|r the game's Hardware Cursor setting was switched off, so the arrow can be hidden. It comes back on with the arrow (/mca arrow show).")
        elseif DB.softAuto == nil then
            DB.softAuto = "left"
        end
    elseif DB.softAuto ~= nil then
        if DB.softAuto == "changed" and ns.SoftCursor() == true then ns.SetSoftCursor(false) end
        DB.softAuto = nil
    end
end
-- what one frame of this addon costs, measured; above the budget the trails take half their points
local clockMs = rawget(_G, "debugprofilestop")
if clockMs and not pcall(clockMs) then clockMs = nil end
-- 1.2.2: the budget is a share of the frame, not a fixed time. 0.5 ms a frame was 7% of a frame at 144 frames a
-- second and 12% at 240, and up to that the addon took it.
local SHARE = 0.010                              -- of the time a frame takes: 0.167 ms at 60 frames a second, 0.069 ms at 144
local BUDGET_MIN, BUDGET_MAX = 0.06, 0.5         -- milliseconds a frame
local SLOW_FPS = 30                              -- below this many frames a second the game is taken to be struggling
local cost = { sum = 0, frames = 0, last = 0, over = 0, under = 0, peak = 0, slow = 0, budget = 0.3 }
local prof                                       -- 1.2.2: /mca profile, while it measures (see ns.Profile)
local function costAdd(ms, dt)
    if prof then prof.tick(ms, dt) end
    cost.sum, cost.frames = cost.sum + ms, cost.frames + 1
    if ms > cost.peak then cost.peak = ms end
    cost.last = cost.last + dt
    if cost.last < 1 then return end
    local avg = cost.sum / cost.frames
    cost.avg, cost.max, cost.fps = avg, cost.peak, cost.frames / cost.last
    cost.sum, cost.frames, cost.last, cost.peak = 0, 0, 0, 0
    local budget = SHARE * 1000 / cost.fps
    if budget < BUDGET_MIN then budget = BUDGET_MIN elseif budget > BUDGET_MAX then budget = BUDGET_MAX end
    cost.budget = budget
    if avg > budget then cost.over, cost.under = cost.over + 1, 0 else cost.over = 0 end
    if avg < budget * 0.35 then cost.under = cost.under + 1 end
    -- 0.26: a game that itself runs slowly (a raid, a city) is spared too, whatever this addon costs
    if cost.fps < SLOW_FPS then cost.slow, cost.under = cost.slow + 1, 0 else cost.slow = 0 end
    if not fx.lean and (cost.over >= 2 or cost.slow >= 2) then fx.lean = true end
    if fx.lean and cost.under >= 10 and not DB.light then fx.lean, cost.under = false, 0 end
end
function ns.CostNow() return cost.avg, cost.fps end
function ns.CostReport()
    if not clockMs then return "this game version cannot measure it" end
    if not cost.avg then return "measuring ..." end
    return string.format("%.3f ms a frame on average, %.3f ms at most, %.0f frames a second; %s", cost.avg, cost.max, cost.fps,
        fx.lean and "sparing mode (over the budget, or the game runs slowly): fewer trail points, about 35 drawings a second (the cursor still follows the mouse on every frame)" or "drawn in full")
end
-- 1.2.2: the same as a share of the frame, the way the game's own addon list shows it
function ns.CostShare()
    if not (cost.avg and cost.fps) then return "" end
    return string.format(" (%.2f%% of the frame, budget %.3f ms)", cost.avg * cost.fps / 10, cost.budget)
end
-- 1.2.2: /mca profile: for five seconds, where this addon's time goes: the whole frame, the look's drawing and its
-- trails. Measured only then (the look and the trails are timed by stand-ins that are taken away afterwards).
-- A look can also mark its own parts with fx.lap("name"): each lap runs to the next one or to the end of the
-- drawing. While nothing is measured fx.lap does nothing.
local lapName, lapT
local function lapOff() end
local function lapOn(name)
    local now = clockMs()
    if lapName and prof then prof.parts[lapName] = (prof.parts[lapName] or 0) + now - lapT end
    lapName, lapT = name, now
end
fx.lap = lapOff
local function lapEnd() if lapName then lapOn(nil) end end
function ns.Profile(done)
    if not clockMs then return false end
    if prof then return true end
    local l = look
    local p = { all = 0, look = 0, trails = 0, frames = 0, draws = 0, time = 0, parts = {} }
    local rawUpdate, rawTrail = l and l.Update, rawget(Trail, "Update")
    if rawUpdate then
        l.Update = function(...)
            local t0 = clockMs()
            rawUpdate(...)
            lapEnd()
            p.look, p.draws = p.look + clockMs() - t0, p.draws + 1
        end
    end
    if rawTrail then
        Trail.Update = function(...)
            local t0 = clockMs()
            local a, b, c = rawTrail(...)
            p.trails = p.trails + clockMs() - t0
            return a, b, c
        end
    end
    function p.tick(ms, dt)
        p.all, p.frames, p.time = p.all + ms, p.frames + 1, p.time + dt
        if p.time < 5 then return end
        lapEnd()
        prof, lapName, fx.lap = nil, nil, lapOff
        if rawUpdate then l.Update = rawUpdate end
        if rawTrail then Trail.Update = rawTrail end
        done(p)
    end
    prof, lapName, fx.lap = p, nil, lapOn
    return true
end
-- 0.26: a cursor that lies still is drawn 30 times a second instead of every frame: nothing has to follow the mouse
-- then, and what moves by itself (a flame, a spark) looks the same. A move, a click or a held button wakes it at
-- once, and it stays awake until what they started has played out. In sparing mode a cursor on the move is drawn
-- about 60 times a second (1.2.2; it was 100, which spared nothing below 100 frames a second).
local AWAKE, REST_STEP, LEAN_STEP = 1.2, 1 / 31, 1 / 66
local LIGHT_STEP, LIGHT_REST = 1 / 66, 1 / 22    -- a hair under 1/60 and 1/20: a 60 fps game is not made to skip frames
-- 1.2.3: the cursor's own pieces ride on the carrier and are at the mouse on every frame, so the look itself need
-- not be drawn that often. On the move it is drawn about 60 times a second at any frame rate (LEAN_STEP, which
-- was the step of sparing mode only; before, a cursor on the move was drawn on every frame), and about 35 times
-- in sparing mode and with "Light on the CPU" (LIGHT_STEP).
LIGHT_STEP = 1 / 36
local awake, owed, lastX, lastY = AWAKE, 0, -1, -1
local prevX, prevY
local since = 0                                 -- seconds since the look was last drawn
local skipped, frameDt = 0, 1 / 60                -- frames not drawn since; the usual length of a frame
function ns.RestReport()
    if awake <= 0 then return "resting: drawn 30 times a second" end
    return "awake: its own pieces follow the mouse on every frame, the look is drawn about " ..
        (((DB and DB.light) or fx.lean) and "35" or "60") .. " times a second"
end
local raiseIn = 0

-- 1.1.0: three things the other cursor addons taught.
-- Catch up: what an addon draws reaches the screen a frame after the mouse was read, so on the move it trails
-- the mouse. It is put ahead by most of the last frame's movement (nothing at all once the mouse stops).
local LEAD, LEAD_MAX = 0.75, 90
-- Where the cursor comes back: while a mouse button turns the camera the game hides its cursor, and so does this
-- addon. A small star then marks where the cursor will be again (after a short moment: a quick right click shows nothing).
local mark = CreateFrame("Frame", nil, nil)
mark:SetSize(64, 64); mark:EnableMouse(false); onTop(mark, 1, true); syncTopScale(mark); mark:Hide()
local markGlow = mark:CreateTexture(nil, "OVERLAY", nil, 6)
markGlow:SetTexture(TEX .. "flare.tga"); markGlow:SetBlendMode("ADD"); markGlow:SetAllPoints(mark)
local markDot = mark:CreateTexture(nil, "OVERLAY", nil, 7)
markDot:SetTexture(TEX .. "dot.tga"); markDot:SetPoint("CENTER"); markDot:SetSize(6, 6)
local lookX, lookY, lookFor, markA, markT = nil, nil, 0, 0, 0
local function markUpdate(turning, dt)
    if turning and DB.markReturn and lookX then lookFor = lookFor + dt else lookFor = 0 end
    local want = (lookFor > 0.18) and 1 or 0
    if want == 0 and markA <= 0 then return end
    if want > 0 and not mark:IsShown() then
        local es = UIParent:GetEffectiveScale()
        local s = 34 * DB.scale
        mark:SetSize(s, s); markDot:SetSize(max(4, 6 * DB.scale), max(4, 6 * DB.scale))
        mark:ClearAllPoints(); mark:SetPoint("CENTER", UIParent, "BOTTOMLEFT", lookX / es, lookY / es)
        mark:SetAlpha(0); markA = 0; mark:Show()
    end
    markA = markA + (want - markA) * min(1, dt * (want > 0 and 10 or 14))
    if want == 0 and markA < 0.02 then markA = 0; mark:Hide(); return end
    markT = markT + dt
    local breathe = 0.82 + 0.18 * math.sin(markT * 3)
    markGlow:SetVertexColor(1, 0.82, 0.42, 0.7 * breathe)
    markDot:SetVertexColor(1, 0.97, 0.88, 0.9)
    mark:SetAlpha(markA * DB.intensity)
end
-- Shake to find: wave the mouse quickly from side to side and the cursor swells for a moment, with a ring that
-- spreads out of it, so it is found at once on a busy screen.
local shake = { dir = 0, run = 0, n = 0, since = 9, cool = 0, t = -1 }
local pulse = host:CreateTexture(nil, "OVERLAY", nil, 6)
if pulse.SetSnapToPixelGrid then pulse:SetSnapToPixelGrid(false) end
pulse:SetTexture(TEX .. "ring.tga"); pulse:SetBlendMode("ADD"); pulse:Hide()
local pulseOn = false
local function shakeFeel(dx, dt)
    shake.since, shake.cool = shake.since + dt, max(0, shake.cool - dt)
    if shake.since > 0.4 then shake.n = 0 end
    local s = (dx > 0.5 and 1) or (dx < -0.5 and -1) or 0
    if s ~= 0 then
        if s ~= shake.dir then
            if shake.run >= 30 then shake.n, shake.since = shake.n + 1, 0 end
            shake.dir, shake.run = s, 0
        end
        shake.run = shake.run + abs(dx)
    end
    if shake.n >= 4 and shake.cool <= 0 and DB.shakeFind then
        shake.n, shake.cool, shake.t = 0, 1.6, 0
    end
end
-- 0 .. 1: how much bigger the cursor is drawn now (it swells in a tenth of a second and settles in one)
local function shakeSwell(dt)
    if shake.t < 0 then return 0 end
    shake.t = shake.t + dt
    local t = shake.t
    if t > 1.25 then shake.t = -1; return 0 end
    if t < 0.1 then return t / 0.1 end
    if t < 0.35 then return 1 end
    local u = (t - 0.35) / 0.9
    return 1 - u * u * (3 - 2 * u)
end
function ns.ShakeTest() shake.t, shake.cool = 0, 1.6 end
local napping = false
function ns.Wake() napping = false end
local function frame(_, dt)
    if not look then arrow(false); return end    -- no look: the game's arrow is not kept hidden either
    if dt <= 0 then return end
    softAuto()
    -- Above whatever was put on top since (a tooltip that is shown or clicked is raised over everything in its
    -- layer; 0.16 then sat behind it). While a tooltip is up this is done every frame, because a tooltip
    -- anchored to the cursor is raised again as it follows the mouse and the cursor fell behind it between
    -- the old four-times-a-second raises. With no tooltip up, four times a second is enough.
    raiseIn = raiseIn - dt
    if tooltipUp() then raiseTop() end
    if raiseIn <= 0 then
        raiseIn = 0.25
        raiseTop()
        carrier.es = nil                         -- 1.2.3: and the scale and size of the screen are asked for again
    end
    if dt > 0.05 then dt = 0.05 end
    liveCheck(dt)
    if ns.liveChanged then                       -- the game's effects failed while they were drawn: back to the drawn look
        ns.liveChanged = nil
        for _, tx in ipairs(look.textures) do tx:Hide() end
        fade = 0
    end
    -- 1.2.3: the scale of the screen and its size were asked of the game on every frame, three calls that all but
    -- never say anything new. They are asked four times a second now (with the Raise above).
    local es = carrier.es
    if not es then
        es = UIParent:GetEffectiveScale()
        carrier.es = es
        fx.W, fx.H = host:GetWidth() or 0, host:GetHeight() or 0
    end
    local mx, my = GetCursorPosition()
    local cx, cy = mx / es, my / es
    syncAllTopScale()   -- 1.2.7: never stale, parent first (see syncAllTopScale)
    local rdx, rdy = 0, 0                        -- how far the mouse really moved since the last frame
    if prevX then rdx, rdy = cx - prevX, cy - prevY end
    prevX, prevY = cx, cy
    local on, want = shouldShow()
    local turning = on and not want and IsMouselooking and IsMouselooking() and true or false
    if not turning then lookX, lookY = mx, my end           -- the cursor comes back here after a camera turn
    markUpdate(turning, dt)
    napping = (not on) and fade < 0.01 and markA <= 0 and not ns.windowOpen
    if want then shakeFeel(rdx, dt) else shake.n, shake.run = 0, 0 end
    if DB.lead and want and rdx * rdx + rdy * rdy < LEAD_MAX * LEAD_MAX then
        cx, cy = cx + rdx * LEAD, cy + rdy * LEAD
    end
    -- the arrow stays hidden while the camera is turned: let go of it then and it is back for a moment afterwards (0.14 did)
    arrow(on and DB.hideArrow, dt)
    if want and fade < 0.02 then -- coming back: start at the cursor, nothing streaks across the screen
        hN, hHead = 0, 0
        fx.cx, fx.cy, fx.vx, fx.vy, fx.speed = cx, cy, 0, 0, 0
        fx.scale, fx.intensity = DB.scale, DB.intensity
        look.Reset(fx)
    end
    fade = fade + ((want and 1 or 0) - fade) * min(1, dt * 9)
    if fade < 0.01 and not want then
        if hostAlpha ~= 0 then hostAlpha = 0; host:SetAlpha(0) end
        liveDraw(0); buttons(dt, false); return
    end
    if fade > 0.999 then fade = 1 end
    if hostAlpha ~= fade then hostAlpha = fade; host:SetAlpha(fade) end
    liveDraw(fade * DB.intensity)
    -- 1.2.3: the cursor's own pieces hang on the carrier: this one call moves them all to the mouse, on every frame
    local moved = false
    if FAST then
        local car, W, H = carrier, fx.W, fx.H
        car.cx, car.cy = cx, cy
        if W ~= car.w or H ~= car.h then car.w, car.h = W, H; car:SetSize(max(W, 1), max(H, 1)) end
        if cx ~= car.px or cy ~= car.py then
            car.px, car.py, moved = cx, cy, true
            car:SetPoint("CENTER", host, "BOTTOMLEFT", cx, cy)
        end
    end

    poll(); polled = true
    if cx ~= lastX or cy ~= lastY or fade < 1 or fx.charge > 0 or buttonsBusy() or ns.windowOpen or shake.t >= 0 then awake = AWAKE
    else awake = awake - dt end
    lastX, lastY = cx, cy
    -- 1.2.0 "Light on the CPU": fewer trail points always, about 60 drawings a second on the move, 22 at rest
    if DB.light then fx.lean = true elseif not clockMs then fx.lean = false end
    -- 1.2.3: see LIGHT_STEP above. Drawn the older way ("box") nothing rides on the carrier, so the look is drawn as before.
    local step
    if awake <= 0 then step = DB.light and LIGHT_REST or REST_STEP
    elseif not FAST then step = (DB.light or fx.lean) and LEAN_STEP or 0
    elseif DB.light or fx.lean then step = LIGHT_STEP
    else step = LEAN_STEP end
    -- 1.2.0: drawn every k-th frame, k from the frame rate, so the rhythm is even (every 2nd frame, never 2, 2, 3...);
    -- the look is told the whole time since it was last drawn
    since = since + dt
    local d = (dt < 0.1) and dt or 0.1
    if d > frameDt then frameDt = d else frameDt = frameDt + (d - frameDt) * 0.1 end    -- slower at once, faster slowly
    if step > 0 then
        -- 1.2.3: by the time that has gone since the last drawing, not by a count of frames worked out from the
        -- usual frame. That count came out too low whenever the frames were uneven (after one long frame it took
        -- every frame for a long one), and a sparing cursor was drawn 50 times a second, not 35. A quarter of a
        -- frame early is on time: a game at 60 frames a second is not made to skip a frame.
        if since + 0.25 * ((dt < frameDt) and dt or frameDt) < step then
            -- 1.2.3: not drawn this time. The cursor's own pieces are at the mouse already (the carrier). The path
            -- still takes the mouse's new place, and the first piece of every trail the look drew last time is
            -- stretched to it (Trail:Stretch; the rest of a trail lies still on the path anyway), so that no gap
            -- opens between a fast cursor and its trail.
            local trails = look.trails
            if moved and awake > 0 and trails then
                local keep, any = fx.t, false
                for i = 1, #trails do
                    local tr = trails[i]
                    if tr.upd == keep and tr.shown > 0 and not tr.off then
                        if not any then
                            any = true
                            fx.t = keep + ((since > 0.05) and 0.05 or since)
                            remember(cx, cy)
                            fx.t = keep
                        end
                        tr:Stretch()
                    end
                end
            end
            return
        end
    end
    skipped = 0
    dt = (since > 0.05) and 0.05 or since
    since = 0

    fx.t = fx.t + dt
    local k = min(1, dt * 18)
    fx.vx = fx.vx + ((cx - fx.cx) / dt - fx.vx) * k
    fx.vy = fx.vy + ((cy - fx.cy) / dt - fx.vy) * k
    fx.speed = sqrt(fx.vx * fx.vx + fx.vy * fx.vy)
    fx.cx, fx.cy = cx, cy
    local swell = shakeSwell(dt)
    fx.scale, fx.intensity = DB.scale * (1 + 0.9 * swell), DB.intensity
    if shake.t >= 0 then
        local t = shake.t
        local r = (40 + 260 * min(1, t / 0.7)) * DB.scale
        local a = max(0, 1 - t / 0.7)
        fx.rect(pulse, cx, cy, r, r, 0, 1)
        pulse:SetVertexColor(1, 0.84, 0.46, 0.75 * a * a)
        if not pulseOn then pulseOn = true; pulse:Show() end
    elseif pulseOn then pulseOn = false; pulse:Hide() end
    remember(cx, cy)
    buttons(dt, want and not (fx.live and not look.liveAware))
    if fx.live and not look.liveAware then
        -- the player picked the game's own effects for a look that has no part to play next to them (Blood): only the click point is drawn
        for _, tx in ipairs(look.textures) do tx:Hide() end
        local ds = max(8, 10 * fx.scale)
        fx.rect(coreDot, cx, cy, ds, ds, 0, 1)
        coreDot:SetVertexColor(1, 1, 1, 1)
        if not coreDot.vis then coreDot.vis = true; coreDot:Show() end
        return
    end
    if coreDot.vis then coreDot.vis = false; coreDot:Hide() end
    look.Update(fx, dt)
end
-- 1.1.0: while the cursor is off (switched off, or only in combat and out of it) nothing has to follow the mouse:
-- it is looked at five times a second instead of every frame, and combat wakes it at once.
local nap = 0
local function OnUpdate(self, dt)
    if napping then
        nap = nap + dt
        if nap < 0.2 then return end
        dt, nap = nap, 0
        return frame(self, dt)
    end
    nap = 0
    if not clockMs then return frame(self, dt) end
    local t0 = clockMs()
    frame(self, dt)
    if look and dt > 0 then costAdd(clockMs() - t0, dt) end
end

-- ------------------------------------------------------------------ events and commands
local ev = CreateFrame("Frame")
ev:SetScript("OnEvent", function(_, event, arg1)
    if event == "GLOBAL_MOUSE_DOWN" or event == "GLOBAL_MOUSE_UP" then
        ns.ButtonEvent(event, arg1)
        if event == "GLOBAL_MOUSE_UP" then ns.ArrowAgain() end       -- the cursor comes back after a camera turn: empty at once
    elseif event == "UPDATE_MOUSEOVER_UNIT" then
        ns.ArrowAgain()
    elseif event == "PLAYER_LOGIN" then
        local old = rawget(_G, "CursorRuneDB")
        if AureliaCursorDB == nil and type(old) == "table" then              -- the addon's old name: its settings are taken over
            AureliaCursorDB = {}
            for k, v in pairs(old) do if type(v) ~= "table" then AureliaCursorDB[k] = v end end
        end
        if type(AureliaCursorDB) ~= "table" then AureliaCursorDB = {} end
        DB = AureliaCursorDB
        ns.RetireOld()
        -- A setting that is missing, or is not the kind of thing it should be, gets its starting value; every other one
        -- is left exactly as it was saved, whatever version of the addon saved it.
        for k, v in pairs(DEFAULTS) do if type(DB[k]) ~= type(v) then DB[k] = v end end
        local function within(k, lo, hi) local v = DB[k]; if v ~= v or v < lo or v > hi then DB[k] = DEFAULTS[k] end end
        within("scale", 0.5, 2); within("intensity", 0.1, 1); within("minimapAngle", -100000, 100000)
        DB.special = false                       -- 0.18: the game's special cursors are not kept any more: hidden like the arrow
        DB.live, DB.models, DB.liveScale = nil, nil, nil          -- 0.9.0 settings, replaced by DB.looks
        DB.preview = nil                                          -- 0.10 only showed a look while the window was open; now the choice is DB.look
        if DB.look ~= "auto" and not ns.looks[DB.look] then DB.look = "auto" end
        if not (LAYER_NEEDS[DB.arrowLayer] and layerOK(DB.arrowLayer)) then DB.arrowLayer = ns.ArrowLayers()[1] or "motion" end
        if not PIC_FILE[DB.arrowPic] then DB.arrowPic = "tga" end
        if DB.draw ~= "box" then DB.draw = "fast" end
        ns.SetDraw(DB.draw)
        if type(DB.looks) ~= "table" then DB.looks = {} end
        if type(DB.off) ~= "table" then DB.off = {} end
        for k, o in pairs(DB.off) do if type(k) ~= "string" or type(o) ~= "table" then DB.off[k] = nil end end
        if type(DB.variant) ~= "table" then DB.variant = {} end
        for _, l in pairs(ns.looks) do ns.ApplyParts(l) end
        if type(DB.minimapAngle) ~= "number" then DB.minimapAngle = DEFAULTS.minimapAngle end
        ns.Refresh()
        host:SetScript("OnUpdate", OnUpdate)
        for _, fn in ipairs(ns.afterLogin) do pcall(fn) end          -- the parts in the other files that wait for the settings
    elseif event == "PLAYER_LOGOUT" then
        -- The game writes the settings to a file now. A number that is not a number would be written in a way the
        -- game cannot read back, and it would then throw the whole file away: so nothing like that is left in it.
        local function clean(t, depth)
            for k, v in pairs(t) do
                local kind = type(v)
                if kind == "number" then if v ~= v or v == math.huge or v == -math.huge then t[k] = nil end
                elseif kind == "table" then if depth < 6 then clean(v, depth + 1) else t[k] = nil end
                elseif kind ~= "string" and kind ~= "boolean" then t[k] = nil end
            end
        end
        if type(DB) == "table" then pcall(clean, DB, 0) end
    elseif event == "PLAYER_REGEN_DISABLED" then
        ns.Wake()
    elseif event == "PLAYER_ENTERING_WORLD" then
        for i = 1, live.used do live.frames[i].reload = true end     -- after a loading screen the effect is started again
    elseif DB then
        ns.Refresh()
    end
end)
ev:RegisterEvent("PLAYER_LOGIN")
for _, name in ipairs({ "PLAYER_SPECIALIZATION_CHANGED", "ACTIVE_TALENT_GROUP_CHANGED", "PLAYER_ENTERING_WORLD", "PLAYER_TALENT_UPDATE", "CHARACTER_POINTS_CHANGED",
                        "GLOBAL_MOUSE_DOWN", "GLOBAL_MOUSE_UP", "UPDATE_MOUSEOVER_UNIT", "PLAYER_LOGOUT", "PLAYER_REGEN_DISABLED" }) do
    pcall(ev.RegisterEvent, ev, name)            -- these do not exist on every client
end

local function say(msg) print("|cffffcc59Mouse Cursor: Aurelia|r " .. msg) end
-- The addon was called CursorRune before 0.25. Two of them would draw two cursors, so the old one, when it is still
-- installed, is put to rest for this session and switched off for the next.
function ns.RetireOld()
    local loaded = false
    pcall(function()
        local f = (C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
        loaded = f and f("CursorRune") and true or false
    end)
    if not loaded then return false end
    pcall(function()
        for _, name in ipairs({ "CursorRuneFrame", "CursorRuneCover", "CursorRuneCoverpass", "CursorRuneUIPanel", "CursorRuneArrowTest" }) do
            local f = rawget(_G, name)
            if f and f.Hide then f:Hide() end
        end
    end)
    pcall(function()
        local f = (C_AddOns and C_AddOns.DisableAddOn) or DisableAddOn
        if f then f("CursorRune") end
    end)
    say("the older CursorRune is still installed. It was switched off; please delete the folder Interface\\AddOns\\CursorRune and type /reload.")
    return true
end
SLASH_AURELIACURSOR1, SLASH_AURELIACURSOR2, SLASH_AURELIACURSOR3 = "/mca", "/mousecursor", "/aureliacursor"
-- 1.2.0: one way to switch the cursor on or off, for the switch at the top of the window, the minimap button, the
-- key the player can bind (Key Bindings > AddOns) and /mca on|off: all of them keep the others up to date.
function ns.SetEnabled(on)
    if not DB then return end
    DB.enabled = on and true or false
    ns.Wake()
    if ns.MinimapUpdate then ns.MinimapUpdate() end
    if ns.RefreshPanel then ns.RefreshPanel() end
end
BINDING_HEADER_AURELIACURSOR = "Mouse Cursor: Aurelia"
BINDING_NAME_AURELIACURSOR_TOGGLE = "Cursor on / off"
BINDING_NAME_AURELIACURSOR_SETTINGS = "Open the settings"
function AureliaCursor_Binding(what)
    if not DB then return end
    if what == "TOGGLE" then
        ns.SetEnabled(not DB.enabled)
        print("|cffffcc59Mouse Cursor: Aurelia|r the cursor is " .. (DB.enabled and "on" or "off") .. ".")
    elseif what == "SETTINGS" and ns.TogglePanel then
        ns.TogglePanel()
    end
end
SlashCmdList.AURELIACURSOR = function(msg)
    local cmd, arg = (msg or ""):lower():match("^(%S*)%s*(.-)$")
    if cmd == "on" then ns.SetEnabled(true); say("on")
    elseif cmd == "off" then ns.SetEnabled(false); say("off")
    elseif cmd == "light" and (arg == "on" or arg == "off") then
        DB.light = (arg == "on"); say("light on the CPU: " .. arg)
        if ns.RefreshPanel then ns.RefreshPanel() end
    elseif cmd == "combat" then DB.combatOnly = not DB.combatOnly; say("only in combat: " .. tostring(DB.combatOnly))
    elseif cmd == "scale" and tonumber(arg) then DB.scale = max(0.5, min(tonumber(arg), 2)); say("scale " .. DB.scale)
    elseif cmd == "intensity" and tonumber(arg) then DB.intensity = max(0.1, min(tonumber(arg), 1)); say("intensity " .. DB.intensity)
    elseif cmd == "arrow" and (arg == "hide" or arg == "show") then
        DB.hideArrow = (arg == "hide")
        say(DB.hideArrow and "hiding the game's own arrow. Still there, or a black square: /mca arrow test. Back: /mca arrow show" or "the game's arrow is back")
        if ns.RefreshPanel then ns.RefreshPanel() end
    elseif cmd == "draw" and (arg == "fast" or arg == "box") then
        DB.draw = arg; ns.SetDraw(arg)
        say(arg == "fast" and "pictures are drawn the fast way. If they are out of place or missing: /mca draw box" or "pictures are drawn the older, slower way")
    elseif cmd == "arrow" and arg == "test" then
        if ns.ArrowTest then ns.ArrowTest() else say("the helper is not available") end
    elseif cmd == "arrow" and (arg == "soft" or arg == "hard") then
        if ns.SoftCursor() == nil then say("this game version has no hardware cursor setting to change")
        elseif not ns.SetSoftCursor(arg == "soft") then say("the game would not change its cursor setting")
        elseif arg == "soft" then say("the game now draws its cursor itself (its Hardware Cursor setting is off). If nothing changes: /reload. Back: /mca arrow hard")
        else say("the game's Hardware Cursor setting is on again") end
        if ns.RefreshPanel then ns.RefreshPanel() end
    elseif (cmd == "lead" or cmd == "mark" or cmd == "shake") and (arg == "on" or arg == "off") then
        local k = ({ lead = "lead", mark = "markReturn", shake = "shakeFind" })[cmd]
        DB[k] = (arg == "on")
        say(({ lead = "catch up with the mouse", mark = "mark where the cursor comes back after a camera turn", shake = "shake to find" })[cmd] .. ": " .. arg)
        if ns.RefreshPanel then ns.RefreshPanel() end
    elseif cmd == "shake" and arg == "test" then
        ns.ShakeTest()
    elseif cmd == "clicks" and (arg == "on" or arg == "off") then
        DB.clicks = (arg == "on")
        say(DB.clicks and "the look answers mouse clicks" or "the look no longer answers mouse clicks")
        if ns.RefreshPanel then ns.RefreshPanel() end
    elseif cmd == "look" or cmd == "preview" then
        if arg == "" or arg == "off" or arg == "auto" then ns.SetLook("auto"); say("look: automatic (your class and spec)")
        elseif ns.looks[arg] then ns.SetLook(arg); say("look: " .. ns.looks[arg].name .. ". Back to your own: /mca look auto")
        else
            local l = {}
            for k in pairs(ns.looks) do l[#l + 1] = k end
            table.sort(l)
            say("unknown look. Try: auto, " .. table.concat(l, ", "))
        end
        if ns.RefreshPanel then ns.RefreshPanel() end
    elseif cmd == "live" and (arg == "on" or arg == "off") then
        if look then
            cfg(look.key).live = (arg == "on")
            ns.ApplyLive()
            if arg == "off" then say("the game's own spell effects: off for this look")
            elseif live.used > 0 then say("the game's own spell effects: on for this look")
            else say("no game effect is picked for this look: open /mca and pick one") end
        end
    elseif cmd == "model" then
        local key = look and look.key
        if arg == "list" then
            local ids = {}
            for id in pairs(ns.models) do ids[#ids + 1] = id end
            table.sort(ids, function(a, b) return ns.models[a].name < ns.models[b].name end)
            for _, id in ipairs(ids) do say(id .. "  " .. ns.models[id].name) end
        elseif not key then say("no look is active")
        elseif arg == "reset" then
            ns.ResetLook(key); say("this look is back to its own settings")
        else
            local a, b = arg:match("^(%d+)%s*([%d%.]*)$")
            if a and tonumber(a) > 0 then
                ns.Slots(key)[1] = { id = tonumber(a), k = tonumber(b) }
                cfg(key).live = true
                ns.ApplyLive()
                say(look.name .. " now plays effect " .. a .. ((ns.models[tonumber(a)] and (" (" .. ns.models[tonumber(a)].name .. ")")) or "") .. ". Undo: /mca model reset")
            else
                say("/mca model list | model <number> [size] | model reset")
            end
        end
    elseif cmd == "test" and arg:match("^place") then
        -- 1.2.3: the way pictures are put, for this session only: by their corners, by their middle, or as measured
        local v = arg:match("^place%s+(%S+)$")
        if v == "corners" then fx.pin = fx.canBend() ~= false
        elseif v == "middle" then fx.pin = false
        elseif v == "auto" then fx.measure() end
        say("placing: " .. ns.PlaceReport() .. ". Change: /mca test place corners, middle or auto")
    elseif cmd == "test" and arg:match("^ribbon") then
        -- 1.2.2: try a lighter trail by eye, for this session only
        local what, v = arg:match("^ribbon%s+(%S+)%s*(%S*)$")
        local rt, n = fx.rt, tonumber(v)
        if what == "rate" then rt.rate = n and max(5, min(n, 120)) or nil
        elseif what == "glow" then rt.noglow = (v == "off") or nil
        elseif what == "points" then rt.points = (n == 1 or n == 2 or n == 4) and n or nil end
        say(string.format("ribbon test (this session only): built %s, glow %s, points %s. Change: /mca test ribbon rate 15 to 45 or auto; glow on or off; points 1, 2, 4 or auto",
            rt.rate and (rt.rate .. " times a second") or "auto", rt.noglow and "off" or "on", rt.points and ("every " .. rt.points) or "auto"))
    elseif cmd == "profile" then
        local started = ns.Profile(function(p)
            local fps, all = p.frames / p.time, p.all / p.frames
            local each = (p.draws > 0) and p.look / p.draws or 0
            local trails = (p.draws > 0) and p.trails / p.draws or 0
            say(string.format("profile: %.3f ms a frame (%.2f%% of the frame) at %.0f frames a second; the look drawn %.0f times a second, %.3f ms each (of it trails %.3f ms); everything else %.3f ms a frame",
                all, all * fps / 10, fps, p.draws / p.time, each, trails, (p.all - p.look) / p.frames))
            local names = {}
            for k in pairs(p.parts) do names[#names + 1] = k end
            if #names > 0 and p.draws > 0 then
                table.sort(names, function(a, b) return p.parts[a] > p.parts[b] end)
                for i, k in ipairs(names) do names[i] = string.format("%s %.3f", k, p.parts[k] / p.draws) end
                say("profile, the look's parts (ms a drawing): " .. table.concat(names, ", "))
            end
        end)
        say(started and "profile: measuring for five seconds, move the mouse as you play ..." or "profile: this game version cannot measure it")
    elseif cmd == "status" then
        say("cost: " .. ns.CostReport() .. ns.CostShare())
        say("placing: " .. ns.PlaceReport())
        say("now: " .. ns.RestReport())
        say(ns.SpecReport())
        say("look on screen: " .. (look and look.key or "none") .. (" (chosen: " .. tostring(DB.look) .. ")") ..
            ", drawn pieces cut: " .. tostring(fx.live) .. ", game effects supported: " .. tostring(liveSupported()) .. ", running: " .. live.used ..
            ", arrow hidden: " .. tostring(arrowHidden) .. ", mouse layer up: " .. tostring(ns.ArrowCover()))
        say("arrow: layer " .. tostring(DB.arrowLayer) .. " (this game has: " .. table.concat(ns.ArrowLayers(), ", ") .. "), picture " .. tostring(DB.arrowPic) ..
            ", the game sees the mouse over: " .. ns.MouseOver())
        say("clicks: " .. (DB.clicks and "on" or "off") .. ", buttons " .. ns.ButtonReport() ..
            ", game draws its cursor itself: " .. tostring(ns.SoftCursor()))
        for i = 1, live.used do
            local f = live.frames[i]
            local fid = f.GetModelFileID and f:GetModelFileID()
            say(string.format("effect %d: id %s, loaded %s, shown %s, alpha %.2f", i, tostring(f.cfg and f.cfg.id), tostring(fid), tostring(f:IsShown()), f:GetAlpha() or -1))
        end
    elseif cmd == "reset" then
        ns.ResetAll(); say("every option is back to how it started")
        if ns.RefreshPanel then ns.RefreshPanel() end
    elseif cmd == "center" then
        DB.windowPos = nil
        if ns.OpenPanel then ns.OpenPanel() end
    elseif cmd == "" or cmd == "config" or cmd == "options" or cmd == "settings" then
        if ns.TogglePanel then ns.TogglePanel() else say("the settings window is not available") end
    else
        -- 1.2.2: in the game's chat a "|" before a letter starts a code (|t a picture, |h a link, ...) and ate the
        -- letters after it ("hide|showest|softard"). Every "|" is doubled, which the chat shows as one.
        local function plain(s) return (s:gsub("|", "||")) end
        say(plain("/mca on | off | combat | scale 0.5-2 | intensity 0.1-1 | arrow hide|show|test|soft|hard | clicks on|off | lead on|off | mark on|off | shake on|off|test | light on|off | look <auto|warrior|paladin|hunter|rogue|priest|shaman|arcane|fire|magefrost|warlock|druid|blood|frost|unholy|monk|demonhunter|evoker>"))
        say(plain("/mca (opens the settings window) | reset | center | status | profile | draw fast|box | live on|off | model list | model <number> [size] | model reset"))
    end
end
