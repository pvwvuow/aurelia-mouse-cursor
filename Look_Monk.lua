local ADDON, ns = ...

-- Monk, every spec: still water and mist. Nothing here is a picture of a thing: it is light round the click point,
-- and the game's own arrow can lie on it.
--   a small jade light that breathes; every few seconds a drop falls into still water and a ripple runs out from
--   it; jade mist lifts off and drifts up                                                        (Soothing Mist)
--   a ribbon of jade silk follows a move
--   a click is a strike with the open hand: lines of force shoot out, two ripples run out fast and the mist is
--   blown away                                                                                      (Tiger Palm)
--   holding a button gathers chi: ripples run inward to the point, faster and faster, and the light grows; letting
--   go after a long hold throws it all out again in three wide ripples                            (Chi Burst)
-- Sizes are screen units at scale 1.
local sin, cos, random, exp, pi = math.sin, math.cos, math.random, math.exp, math.pi
local min, max = math.min, math.max

local MAX_RIPPLE, MAX_MIST, MAX_RAY = 8, 16, 8
local RIM = 57 / 64                  -- how far out the ripple's edge is in its picture

local L = { key = "monk", name = "Monk" }
ns.AddLook(L, "MONK", "default")
-- what the player can switch off, one by one (the settings window lists them)
L.parts = { { "ripples", "Ripples on the water" }, { "mist", "Jade mist" }, { "trail", "Ribbon on the path" }, { "strike", "Strike on a click" } }

local glow, heart, flare, dot, trail
local ripples, mists, rays = {}, {}, {}
local dropT, gatherT, mistAcc, flash, rayT, rayA, rayP, rayX, rayY, spent = 1, 0, 0, 0, 9, 0, 1, 0, 0, false

local function rnd(a, b) return a + (b - a) * random() end
local function free(list)                -- 1.2.1: a pool whose part is switched off makes nothing
    if ns.PoolOff(list) then return end
    for _, p in ipairs(list) do if p.age >= p.life then return p end end
end

function L.Init(fx)
    glow = fx.new("BACKGROUND", -6, "soft", "ADD")
    fx.part("trail")
    trail = fx.newTrail({ tex = "light_trail", blend = "ADD", layer = "BACKGROUND", sub = -4, time = 0.22, long = 110, width = 16,
                          tile = 120, head = 12, nose = 0.3, sag = 0, widen = 0.5, taper = 0.55, segs = 20, scroll = 24,
                          rgb = { 0.45, 1, 0.62 }, short = 14, full = 70, glow = { 0.08, 0.90, 0.40, 0.16, 2.2 } })
    fx.part("mist")
    for i = 1, MAX_MIST do mists[i] = { tex = fx.new("BACKGROUND", -2, "mist", "ADD"), life = 0, age = 1 } end
    fx.part("ripples")
    for i = 1, MAX_RIPPLE do ripples[i] = { tex = fx.new("ARTWORK", 1, "monk_ripple", "ADD"), life = 0, age = 1 } end
    fx.part("strike")
    for i = 1, MAX_RAY do rays[i] = fx.new("ARTWORK", 2, "beam", "ADD") end
    fx.part()
    heart = fx.new("ARTWORK", 3, "soft", "ADD")
    fx.part("strike")
    flare = fx.new("ARTWORK", 4, "flare", "ADD")
    fx.part()
    dot = fx.new("OVERLAY", 7, "dot", "BLEND")
end

function L.Reset(fx)
    dropT, gatherT, mistAcc, flash, rayT, spent = 0.6, 0, 0, 0, 9, false
    trail:Hide()
    for _, r in ipairs(ripples) do r.age, r.life = 1, 0; r.tex:Hide() end
    for _, m in ipairs(mists) do m.age, m.life = 1, 0; m.tex:Hide() end
    for _, r in ipairs(rays) do r:Hide() end
    flare:Hide()
end

-- a ripple from radius r0 to r1; one that runs inward follows the cursor, one that runs out stays where it began
local function ripple(x, y, r0, r1, life, a, delay, inward)
    local r = free(ripples)
    if r then r.x, r.y, r.r0, r.r1, r.life, r.a, r.age, r.inward = x, y, r0, r1, life, a, -(delay or 0), inward or false end
end
local function mist(fx, x, y, vx, vy, size, grow, life, a)
    local m = free(mists)
    if not m then return end
    m.x, m.y, m.vx, m.vy, m.size, m.grow, m.life, m.a, m.age = x, y, vx, vy, size, grow, life, a, 0
    local an = rnd(0, 2 * pi)
    m.ux, m.uy = cos(an), sin(an)
    fx.cell(m.tex, random(0, 3), 2, 2)
end

function L.Click(fx, power)
    local S = fx.scale
    local x, y = fx.cx, fx.cy
    flash = min(1.4, power)
    rayT, rayA, rayP, rayX, rayY = 0, rnd(0, pi / 4), power, x, y
    ripple(x, y, 8, 54 * power, 0.42, 0.95)
    ripple(x, y, 6, 36 * power, 0.52, 0.55, 0.07)
    if power > 1 then ripple(x, y, 10, 104, 0.70, 0.8, 0.13); spent = true end
    for _ = 1, (power > 1) and 7 or 4 do            -- the mist is blown away
        local a, v = rnd(0, 2 * pi), rnd(60, 120) * S * power
        mist(fx, x + cos(a) * 8 * S, y + sin(a) * 8 * S, cos(a) * v, sin(a) * v, rnd(22, 30), rnd(18, 30), rnd(0.5, 0.8), 0.42)
    end
end

function L.Update(fx, dt)
    local S, I, t = fx.scale, fx.intensity, fx.t
    local sx, sy = fx.cx, fx.cy
    local ch, sp = fx.charge, fx.speed
    trail:Update()
    local breath = 0.5 + 0.5 * sin(t * 1.5)
    if ch < 0.02 then spent = false end
    local hold = spent and 0 or max(0, (ch - 0.12) / 0.88)
    flash = flash * exp(-dt * 9)

    local gs = (78 + 10 * breath + 30 * hold + 44 * min(1, flash)) * S
    fx.rect(glow, sx, sy, gs, gs, 0, 1)
    glow:SetVertexColor(0.08, 0.88, 0.40, min(1, 0.15 + 0.06 * breath + 0.22 * hold + 0.4 * flash) * I); glow:Show()
    local hs = (18 + 3 * breath + 12 * hold) * S
    fx.rect(heart, sx, sy, hs, hs, 0, 1)
    heart:SetVertexColor(0.50, 1, 0.66, min(1, 0.55 + 0.15 * breath + 0.3 * hold) * I); heart:Show()

    -- a drop into still water, every few seconds, while the cursor is not on the move
    dropT = dropT - dt
    if dropT <= 0 then
        dropT = 1.7
        if sp < 140 and hold < 0.05 then ripple(sx, sy, 8, 46, 1.6, 0.75) end
    end
    -- chi gathers while a button is held: ripples run inward, faster and faster
    if hold > 0.05 then
        gatherT = gatherT - dt
        if gatherT <= 0 then
            gatherT = 0.42 - 0.26 * hold
            ripple(sx, sy, 56 + 10 * hold, 12, 0.46, 0.35 + 0.5 * hold, 0, true)
        end
    else
        gatherT = 0
    end
    for _, r in ipairs(ripples) do
        if r.age < r.life then
            r.age = r.age + dt
            if r.age >= r.life or r.age < 0 then r.tex:Hide() else
                local k = r.age / r.life
                local e, al, x, y
                if r.inward then e, al, x, y = k ^ 1.6, sin(pi * k), sx, sy
                else e, al, x, y = 1 - (1 - k) ^ 2.2, min(1, k / 0.08) * (1 - k) ^ 1.5, r.x, r.y end
                local d = 2 * (r.r0 + (r.r1 - r.r0) * e) * S / RIM
                fx.rect(r.tex, x, y, d, d, 0, 1)
                r.tex:SetVertexColor(0.36, 1, 0.60, min(1, r.a * al) * I); r.tex:Show()
            end
        end
    end

    -- mist lifts off and drifts up
    mistAcc = mistAcc + dt * (4.2 + 3 * hold)
    while mistAcc >= 1 do
        mistAcc = mistAcc - 1
        local a, d = rnd(0, 2 * pi), rnd(4, 18) * S
        mist(fx, sx + cos(a) * d, sy + sin(a) * d * 0.6, rnd(-7, 7) * S, rnd(9, 17) * S, rnd(24, 32), rnd(16, 26), rnd(1.5, 2.1), 0.30)
    end
    for _, m in ipairs(mists) do
        if m.age < m.life then
            m.age = m.age + dt
            local k = m.age / m.life
            if k >= 1 then m.tex:Hide() else
                local drag = min(1, dt * 2.5)
                m.vx, m.vy = m.vx * (1 - drag), m.vy + (13 * S - m.vy) * drag
                m.x, m.y = m.x + m.vx * dt, m.y + m.vy * dt
                local w = (m.size + m.grow * k) * S
                fx.rect(m.tex, m.x, m.y, w, w, m.ux, m.uy)
                m.tex:SetVertexColor(0.24, 1, 0.52, m.a * min(1, k / 0.25) * (1 - k) * I); m.tex:Show()
            end
        end
    end

    -- the strike: lines of force from where the click was
    if rayT < 0.22 then
        rayT = rayT + dt
        local k = min(1, rayT / 0.22)
        local e = 1 - (1 - k) ^ 2
        for i, r in ipairs(rays) do
            local a = rayA + (i - 1) * pi / 4
            local c, s = cos(a), sin(a)
            local d = (16 + 50 * e * rayP) * S
            fx.rect(r, rayX + c * d, rayY + s * d, 2.6 * S, (24 * (1 - k) + 5) * S, c, s)
            r:SetVertexColor(0.72, 1, 0.80, (1 - k) ^ 1.2 * I); r:Show()
        end
    else
        for _, r in ipairs(rays) do r:Hide() end
    end
    if flash > 0.02 then
        local fs = (52 + 52 * min(1, flash)) * S
        fx.rect(flare, sx, sy, fs, fs, 0, 1)
        flare:SetVertexColor(0.78, 1, 0.84, min(1, flash) * I); flare:Show()
    else
        flare:Hide()
    end

    local ds = max(5, 6 * S)
    fx.rect(dot, sx, sy, ds, ds, 0, 1); dot:SetVertexColor(1, 1, 1, 1); dot:Show()
end
