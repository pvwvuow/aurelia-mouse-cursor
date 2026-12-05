local ADDON, ns = ...

-- Hunter, every spec: the hunter's sight. One emblem, drawn in light, that never turns:
--   a sight ring round the click point, and four arrowheads inside it that all point at the point
--   the arrowheads are the aim: a move spreads them, holding still draws them in, and they breathe a little,
--   like a hunter holding a bow drawn                                                          (aiming)
--   over something that can be attacked the sight turns red and the arrowheads snap shut on it  (Hunter's Mark)
--   a click is a shot: a glint at the point, the arrowheads kick apart and settle, a ring of light closes on the point
--   holding a button draws the bow: the arrowheads close right in, the sight burns brighter and a gold line runs
--   round the ring; letting go after a long hold is an Aimed Shot: a streak of light strikes the point and a
--   wave goes out                                                                              (Aimed Shot)
-- Sizes are screen units at scale 1.
local sin, cos, sqrt, exp, pi = math.sin, math.cos, math.sqrt, math.exp, math.pi
local min, max = math.min, math.max

local RING   = 62                    -- the sight picture; its heavy ring is 0.83 of the way out
local CHEV   = 15                    -- an arrowhead
local D_REST, D_MOVE, D_HOLD, D_LOCK = 12.5, 17, 8, 9.5      -- how far from the point the arrowheads stand
local ARC    = 36                    -- pieces of the gold line

local L = { key = "hunter", name = "Hunter" }
ns.AddLook(L, "HUNTER", "default")
-- what the player can switch off, one by one (the settings window lists them)
L.parts = { { "ring", "Sight ring" }, { "chev", "Arrowheads" }, { "arc", "Gold line while a button is held" }, { "shot", "Shot on a click" } }

local shadow, glow, ringG, ringR, hotG, hotR, flare, closing, wave, streak, dot
local chevG, chevR, arc, ghost = {}, {}, {}, {}
local g1x, g1y, g2x, g2y = 0, 0, 0, 0
local dist, distV, kick, kickV, bump, bumpV = D_REST, 0, 0, 0, 0, 0
local red, flash, moveF, still = 0, 0, 0, 0
local closeT, waveT, streakT = 9, 9, 9
local unitCheck, foe, spent = 0, false, false

local function overFoe()
    if not UnitExists or not UnitCanAttack then return false end
    local ok, bad = pcall(function()
        return UnitExists("mouseover") and UnitCanAttack("player", "mouseover") and not (UnitIsDead and UnitIsDead("mouseover"))
    end)
    return ok and bad and true or false
end

function L.Init(fx)
    shadow = fx.new("BACKGROUND", -8, "soft", "BLEND")
    glow   = fx.new("BACKGROUND", -6, "soft", "ADD")
    fx.part("shot")
    wave    = fx.new("BACKGROUND", -5, "scope_ring", "ADD")
    closing = fx.new("BACKGROUND", -4, "scope_ring", "ADD")
    fx.part("ring")
    for i = 1, 2 do ghost[i] = fx.new("BACKGROUND", -3, "hunt_ring", "ADD") end
    ringG = fx.new("ARTWORK", 0, "hunt_ring", "BLEND")
    ringR = fx.new("ARTWORK", 0, "hunt_ring_red", "BLEND")
    hotG  = fx.new("ARTWORK", 1, "hunt_ring", "ADD")
    hotR  = fx.new("ARTWORK", 1, "hunt_ring_red", "ADD")
    fx.part("arc")
    for i = 1, ARC do arc[i] = fx.new("ARTWORK", 2, "line", "ADD") end
    fx.part("chev")
    for i = 1, 4 do
        chevG[i] = fx.new("ARTWORK", 3, "hunt_chev", "BLEND")
        chevR[i] = fx.new("ARTWORK", 3, "hunt_chev_red", "BLEND")
    end
    fx.part("shot")
    streak = fx.new("ARTWORK", 5, "beam", "ADD")
    flare  = fx.new("ARTWORK", 6, "flare", "ADD")
    fx.part()
    dot = fx.new("OVERLAY", 7, "dot", "BLEND")
end

function L.Reset(fx)
    dist, distV, kick, kickV, bump, bumpV, flash, moveF, still = D_REST, 0, 0, 0, 0, 0, 0, 0, 0
    closeT, waveT, streakT = 9, 9, 9
    g1x, g1y, g2x, g2y = fx.cx, fx.cy, fx.cx, fx.cy
    ghost[1]:Hide(); ghost[2]:Hide()
    closing:Hide(); wave:Hide(); streak:Hide(); flare:Hide(); hotG:Hide(); hotR:Hide()
    for _, a in ipairs(arc) do a:Hide() end
end

function L.Click(fx, power)
    kickV = kickV + 170 * power              -- the arrowheads are thrown apart
    bumpV = bumpV + 1.1 * power              -- and the ring jumps
    flash = min(1.4, power)
    closeT = 0
    if power > 1 then streakT, waveT, spent = 0, 0, true end      -- the bow is loosed: the gold line goes out at once
end

function L.Update(fx, dt)
    local S, I, t = fx.scale, fx.intensity, fx.t
    local sx, sy = fx.cx, fx.cy
    local ch, sp = fx.charge, fx.speed

    unitCheck = unitCheck - dt
    if unitCheck <= 0 then unitCheck = 0.1; foe = overFoe() end
    red = red + ((foe and 1 or 0) - red) * min(1, dt * 16)

    -- the aim
    moveF = moveF + (min(sp / 600, 1) - moveF) * min(1, dt * 9)
    still = (sp < 60) and min(1, still + dt * 1.6) or 0
    if ch < 0.02 then spent = false end
    local hold = spent and 0 or max(0, (ch - 0.12) / 0.88)
    local want = D_REST + (D_MOVE - D_REST) * moveF - 1.2 * still + 0.5 * sin(t * 1.9) * (1 - moveF)
    if foe then want = D_LOCK end
    want = want + (D_HOLD - want) * hold
    distV = distV + ((want - dist) * 320 - distV * 22) * dt        -- a quick spring: it lands with a small overshoot
    dist = dist + distV * dt
    kickV = kickV + (-kick * 420 - kickV * 24) * dt
    kick = kick + kickV * dt
    bumpV = bumpV + (-bump * 500 - bumpV * 26) * dt
    bump = bump + bumpV * dt
    flash = flash * exp(-dt * 9)
    local breath = 0.5 + 0.5 * sin(t * 1.9)

    -- the dark behind it, so it reads on snow; the light under it
    fx.rect(shadow, sx, sy, 84 * S, 84 * S, 0, 1)
    shadow:SetVertexColor(0, 0.02, 0, 0.34 * I); shadow:Show()
    local gs = (70 + 6 * breath + 20 * hold + 30 * flash) * S
    fx.rect(glow, sx, sy, gs, gs, 0, 1)
    glow:SetVertexColor(0.45 + 0.55 * red, 0.85 - 0.7 * red, 0.25 - 0.2 * red, min(1, 0.16 + 0.05 * breath + 0.2 * hold + 0.35 * flash) * I); glow:Show()

    -- the sight ring: it does not turn. A shot makes it jump.
    local size = RING * S * (1 + 0.07 * bump + 0.012 * breath)
    if not L.off.ring then                   -- 1.2.1: not even worked out while off
        local a = (0.95 - 0.18 * moveF) * I
        if red < 0.98 then fx.rect(ringG, sx, sy, size, size, 0, 1); ringG:SetVertexColor(1, 1, 1, a * (1 - red)); ringG:Show() else ringG:Hide() end
        if red > 0.02 then fx.rect(ringR, sx, sy, size, size, 0, 1); ringR:SetVertexColor(1, 1, 1, a * red); ringR:Show() else ringR:Hide() end
        local hot = min(1, 0.55 * hold + 0.8 * flash + 0.25 * red * breath)
        if hot > 0.02 then
            if red < 0.5 then
                fx.rect(hotG, sx, sy, size, size, 0, 1); hotG:SetVertexColor(1, 1, 1, hot * I); hotG:Show(); hotR:Hide()
            else
                fx.rect(hotR, sx, sy, size, size, 0, 1); hotR:SetVertexColor(1, 1, 1, hot * I); hotR:Show(); hotG:Hide()
            end
        else
            hotG:Hide(); hotR:Hide()
        end

        -- a fast move leaves two faint after-images of the ring behind it (only then; they are nothing at rest)
        local e = min(1, dt * 26)
        g1x, g1y = g1x + (sx - g1x) * e, g1y + (sy - g1y) * e
        g2x, g2y = g2x + (g1x - g2x) * e, g2y + (g1y - g2y) * e
        if moveF > 0.08 and red < 0.5 then
            fx.rect(ghost[1], g1x, g1y, size, size, 0, 1); ghost[1]:SetVertexColor(1, 1, 1, 0.30 * moveF * I); ghost[1]:Show()
            fx.rect(ghost[2], g2x, g2y, size, size, 0, 1); ghost[2]:SetVertexColor(1, 1, 1, 0.14 * moveF * I); ghost[2]:Show()
        else
            ghost[1]:Hide(); ghost[2]:Hide()
        end
    end

    -- the four arrowheads, each pointing at the point
    if not L.off.chev then                   -- 1.2.1: not even worked out while off
        local d = (dist + max(-2, kick)) * S
        local cs = CHEV * S * (1 + 0.1 * hold)
        for i = 1, 4 do
            local ang = (i - 1) * pi / 2
            local ux, uy = cos(ang), sin(ang)                -- out from the point; the picture's top is its tail
            local x, y = sx + ux * d, sy + uy * d
            local g, r = chevG[i], chevR[i]
            if red < 0.98 then fx.rect(g, x, y, cs, cs, ux, uy); g:SetVertexColor(1, 1, 1, (1 - red) * I); g:Show() else g:Hide() end
            if red > 0.02 then fx.rect(r, x, y, cs, cs, ux, uy); r:SetVertexColor(1, 1, 1, red * I); r:Show() else r:Hide() end
        end
    end

    -- the bow being drawn: a gold line runs round the ring from the top
    local n = hold * ARC
    local rr = RING * 0.5 * 0.83 * S * (1 + 0.07 * bump) + 5.5 * S
    for i = 1, ARC do
        local tx = arc[i]
        if hold > 0.01 and i <= n + 0.999 then
            local a0 = pi / 2 - (i - 1) / ARC * 2 * pi
            local a1 = pi / 2 - min(i, n) / ARC * 2 * pi
            local x0, y0, x1, y1 = sx + cos(a0) * rr, sy + sin(a0) * rr, sx + cos(a1) * rr, sy + sin(a1) * rr
            local dx, dy = x1 - x0, y1 - y0
            local l = sqrt(dx * dx + dy * dy)
            if l > 0.05 then
                fx.rect(tx, (x0 + x1) * 0.5, (y0 + y1) * 0.5, 7 * S, l * 1.03, dx / l, dy / l)
                tx:SetVertexColor(1, 0.8, 0.35, 0.95 * I); tx:Show()
            else
                tx:Hide()
            end
        else
            tx:Hide()
        end
    end

    -- the shot
    if flash > 0.02 then
        local fs = (38 + 46 * min(1, flash)) * S
        fx.rect(flare, sx, sy, fs, fs, 0, 1)
        flare:SetVertexColor(1, 0.97 - 0.3 * red, 0.8 - 0.5 * red, min(1, flash) * I); flare:Show()
    else
        flare:Hide()
    end
    if closeT < 0.16 then                                -- a ring of light closes on the point
        closeT = closeT + dt
        local k = min(1, closeT / 0.16)
        local r2 = (60 - 46 * (1 - (1 - k) ^ 2)) * S
        fx.rect(closing, sx, sy, r2, r2, 0, 1)
        closing:SetVertexColor(0.8 + 0.2 * red, 1 - 0.7 * red, 0.6 - 0.45 * red, sin(k * pi) * 0.9 * I); closing:Show()
    else
        closing:Hide()
    end
    if streakT < 0.09 then                               -- Aimed Shot: the arrow itself, a streak that ends on the point
        streakT = streakT + dt
        local k = min(1, streakT / 0.07)
        local ux, uy = -0.34, 0.94                       -- it flies up and a little to the left, from below the cursor
        local far = 150 * S * (1 - k)
        local len = (70 - 30 * k) * S
        fx.rect(streak, sx - ux * (far + len * 0.5), sy - uy * (far + len * 0.5), 5 * S, len, ux, uy)
        streak:SetVertexColor(1, 0.95, 0.7, I); streak:Show()
    else
        streak:Hide()
    end
    if waveT < 0.4 then
        waveT = waveT + dt
        local k = min(1, waveT / 0.4)
        local r2 = (62 + 70 * (1 - (1 - k) ^ 2)) * S
        fx.rect(wave, sx, sy, r2, r2, 0, 1)
        wave:SetVertexColor(1, 0.85 - 0.5 * red, 0.45 - 0.3 * red, (1 - k) ^ 1.5 * 0.9 * I); wave:Show()
    else
        wave:Hide()
    end

    local ds = max(5, 6 * S)
    fx.rect(dot, sx, sy, ds, ds, 0, 1); dot:SetVertexColor(1, 1, 1, 1); dot:Show()
end
