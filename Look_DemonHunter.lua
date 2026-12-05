local ADDON, ns = ...

-- Demon Hunter, every spec: fel fire and the cut of a glaive. Light round the click point only; the game's own arrow
-- can lie on it.
--   two fine cuts of fel light cross at the point, violet at their edge and green where they are hottest; now and
--   then a glint runs along one of them. Embers of fel fire rise from the point, green at first, violet as they
--   cool                                                                                        (the warglaives)
--   a short violet streak follows a move                                                             (Fel Rush)
--   a click is two cuts across the screen, one after the other, and embers fly along them        (Chaos Strike)
--   holding a button feeds the fire: the cuts grow and shake, embers are drawn in from all round; letting go after
--   a long hold is four cuts in a row                                                             (Blade Dance)
-- Sizes are screen units at scale 1.
local sin, cos, random, exp, pi = math.sin, math.cos, math.random, math.exp, math.pi
local min, max = math.min, math.max

local MAX_EMBER, MAX_CUT = 30, 4
local DIAG = 0.7071

local L = { key = "demonhunter", name = "Demon Hunter" }
ns.AddLook(L, "DEMONHUNTER", "default")
-- what the player can switch off, one by one (the settings window lists them)
L.parts = { { "cuts", "Crossed cuts" }, { "embers", "Fel embers" }, { "trail", "Streak on the path" }, { "slash", "Cuts on a click" } }

local glow, fel, glint, dot, trail
local scars, cuts, embers = {}, {}, {}
local flash, emberAcc, glintT, glintOn, flick, flickT, spent = 0, 0, 2, 1, 1, 0, false

local function rnd(a, b) return a + (b - a) * random() end
local function free(list)                -- 1.2.1: a pool whose part is switched off makes nothing
    if ns.PoolOff(list) then return end
    for _, p in ipairs(list) do if p.age >= p.life then return p end end
end

function L.Init(fx)
    glow = fx.new("BACKGROUND", -6, "soft", "ADD")
    fx.part("trail")
    trail = fx.newTrail({ tex = "light_trail", blend = "ADD", layer = "BACKGROUND", sub = -4, time = 0.18, long = 120, width = 15,
                          tile = 120, head = 12, nose = 0.3, sag = 0, widen = -0.2, taper = 0.6, segs = 20, scroll = 60,
                          rgb = { 0.80, 0.45, 1 }, short = 14, full = 70, glow = { 0.45, 1, 0.15, 0.14, 2.0 } })
    fx.part()
    fel = fx.new("BACKGROUND", -1, "soft", "ADD")
    fx.part("slash")
    for i = 1, MAX_CUT do cuts[i] = { tex = fx.new("ARTWORK", 0, "dh_slash", "ADD"), life = 0, age = 1 } end
    fx.part("cuts")
    for i = 1, 2 do scars[i] = fx.new("ARTWORK", 1, "dh_slash", "ADD") end
    fx.part("embers")
    for i = 1, MAX_EMBER do embers[i] = { tex = fx.new("ARTWORK", 2, "soft", "ADD"), life = 0, age = 1 } end
    fx.part("cuts")
    glint = fx.new("ARTWORK", 3, "holy_glint", "ADD")
    fx.part()
    dot = fx.new("OVERLAY", 7, "dot", "BLEND")
end

function L.Reset(fx)
    flash, emberAcc, glintT, spent = 0, 0, 1.2, false
    trail:Hide()
    for _, c in ipairs(cuts) do c.age, c.life = 1, 0; c.tex:Hide() end
    for _, e in ipairs(embers) do e.age, e.life = 1, 0; e.tex:Hide() end
    glint:Hide()
end

local function ember(x, y, vx, vy, rise, size, life)
    local e = free(embers)
    if e then e.x, e.y, e.vx, e.vy, e.rise, e.size, e.life, e.age, e.ph = x, y, vx, vy, rise, size, life, 0, rnd(0, 6.28) end
end
local function cut(x, y, ang, len, delay)
    local c = free(cuts)
    if c then c.x, c.y, c.ux, c.uy, c.len, c.life, c.age = x, y, cos(ang), sin(ang), len, 0.30, -delay end
end

function L.Click(fx, power)
    local S = fx.scale
    local x, y = fx.cx, fx.cy
    flash = min(1.4, power)
    local len = (150 + 60 * (power - 1) * 2) * S
    local tilt = rnd(-0.18, 0.18)
    cut(x, y, pi / 4 + tilt, len, 0)
    cut(x, y, 3 * pi / 4 + tilt, len, 0.07)
    if power > 1 then
        cut(x, y, tilt, len * 0.9, 0.14)
        cut(x, y, pi / 2 + tilt, len * 0.9, 0.21)
        spent = true
    end
    for i = 1, (power > 1) and 14 or 8 do           -- embers fly along the cuts, both ways
        local a = ((i % 2 == 0) and pi / 4 or 3 * pi / 4) + tilt + ((i % 4 < 2) and 0 or pi) + rnd(-0.16, 0.16)
        local v = rnd(150, 320) * S * power
        ember(x, y, cos(a) * v, sin(a) * v, rnd(20, 40) * S, rnd(7, 11), rnd(0.35, 0.6))
    end
end

function L.Update(fx, dt)
    local S, I, t = fx.scale, fx.intensity, fx.t
    local sx, sy = fx.cx, fx.cy
    local ch, sp = fx.charge, fx.speed
    trail:Update()
    local breath = 0.5 + 0.5 * sin(t * 2.1)
    if ch < 0.02 then spent = false end
    local hold = spent and 0 or max(0, (ch - 0.12) / 0.88)
    flash = flash * exp(-dt * 9)
    flickT = flickT - dt                              -- fire is never quite still
    if flickT <= 0 then flickT = 0.06; flick = 0.82 + 0.18 * random() end

    local gs = (84 + 10 * breath + 30 * hold + 50 * min(1, flash)) * S
    fx.rect(glow, sx, sy, gs, gs, 0, 1)
    glow:SetVertexColor(0.50, 0.12, 0.85, min(1, 0.20 + 0.06 * breath + 0.18 * hold + 0.35 * flash) * I); glow:Show()
    local fs = (26 + 6 * flick + 22 * hold + 46 * min(1, flash)) * S
    fx.rect(fel, sx, sy, fs, fs, 0, 1)
    fel:SetVertexColor(0.45, 1, 0.15, min(1, 0.30 + 0.10 * flick + 0.35 * hold + 0.3 * flash) * I); fel:Show()

    -- the two cuts that cross at the point
    local len = (52 + 4 * breath + 30 * hold) * S
    local wide = (15 + 5 * hold) * S
    local al = min(1, (0.56 + 0.12 * breath + 0.3 * hold + 0.4 * flash) * flick) * (1 - 0.35 * min(1, sp / 900))
    for i, sc in ipairs(scars) do
        local shake = hold * 1.6 * S
        local ux, uy = (i == 1) and DIAG or -DIAG, DIAG
        fx.rect(sc, sx + rnd(-shake, shake), sy + rnd(-shake, shake), wide, len, ux, uy)
        sc:SetVertexColor(1, 1, 1, al * I); sc:Show()
    end
    -- a glint runs along one of them, then after a while along the other
    glintT = glintT - dt
    if glintT <= -0.36 then glintT = rnd(1.4, 2.4); glintOn = 3 - glintOn end
    if glintT <= 0 and sp < 300 then
        local k = -glintT / 0.36
        local ux = (glintOn == 1) and DIAG or -DIAG
        local d = (0.5 - k) * len * 0.8
        local s = (16 + 10 * sin(pi * k)) * S
        fx.rect(glint, sx + ux * d, sy + DIAG * d, s, s, 0, 1)
        glint:SetVertexColor(0.80, 1, 0.55, sin(pi * k) * I); glint:Show()
    else
        glint:Hide()
    end

    -- the cuts of a click
    for _, c in ipairs(cuts) do
        if c.age < c.life then
            c.age = c.age + dt
            if c.age >= c.life or c.age < 0 then c.tex:Hide() else
                local k = c.age / c.life
                local e = 1 - (1 - min(1, k / 0.35)) ^ 3
                fx.rect(c.tex, c.x, c.y, (30 + 26 * (1 - e)) * S, c.len * (0.25 + 0.75 * e), c.ux, c.uy)
                c.tex:SetVertexColor(1, 1, 1, min(1, (1 - k) ^ 1.3 * 1.25) * I); c.tex:Show()
            end
        end
    end

    -- embers: they rise from the point; while a button is held they are drawn in from all round
    emberAcc = emberAcc + dt * (11 + 16 * hold)
    while emberAcc >= 1 do
        emberAcc = emberAcc - 1
        if hold > 0.3 and random() < 0.6 then
            local a, d = rnd(0, 2 * pi), rnd(38, 58) * S
            ember(sx + cos(a) * d, sy + sin(a) * d, -cos(a) * d * 2.4, -sin(a) * d * 2.4, 0, rnd(6, 8), 0.4)
        else
            ember(sx + rnd(-9, 9) * S, sy + rnd(-6, 6) * S, rnd(-14, 14) * S, rnd(20, 40) * S, rnd(34, 62) * S, rnd(6, 10), rnd(0.6, 1.0))
        end
    end
    for _, e in ipairs(embers) do
        if e.age < e.life then
            e.age = e.age + dt
            local k = e.age / e.life
            if k >= 1 then e.tex:Hide() else
                if e.rise > 0 then
                    local drag = min(1, dt * 4)
                    e.vx, e.vy = e.vx * (1 - drag), e.vy + (e.rise - e.vy) * drag
                end
                e.x, e.y = e.x + (e.vx + 9 * S * sin(t * 5 + e.ph)) * dt, e.y + e.vy * dt
                local w = e.size * S * (1 - 0.5 * k)
                fx.rect(e.tex, e.x, e.y, w, w, 0, 1)
                -- green while it is hot, violet as it cools
                e.tex:SetVertexColor(0.50 + 0.25 * k, 1 - 0.75 * k, 0.20 + 0.75 * k, min(1, k / 0.1) * (1 - k) ^ 0.8 * I); e.tex:Show()
            end
        end
    end

    local ds = max(5, 6 * S)
    fx.rect(dot, sx, sy, ds, ds, 0, 1); dot:SetVertexColor(1, 1, 1, 1); dot:Show()
end
