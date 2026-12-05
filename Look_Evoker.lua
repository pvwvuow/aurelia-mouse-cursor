local ADDON, ns = ...

-- Evoker, every spec: the scales of a dragon and a breath that is held. Light round the click point only; the game's
-- own arrow can lie on it.
--   a teal light that breathes slowly, as something large does; small scales, teal and bronze, hang round the
--   point with their tips towards it and catch the light as they drift off
--   a teal ribbon follows a move and sheds a scale now and then
--   a click scatters the scales and a fine ring runs out                                           (Living Flame)
--   holding a button is an empowered spell: a ring in three parts lies round the point and fills part by part.
--   Letting go lets the breath out, as strong as the parts that were full: one, two or three rings and so many
--   more scales                                                                                     (Fire Breath)
-- Sizes are screen units at scale 1.
local sin, cos, random, exp, pi = math.sin, math.cos, math.random, math.exp, math.pi
local min, max = math.min, math.max

local MAX_SCALE, MAX_RING = 34, 4
local ARC_R = 30                     -- the radius of the ring in three parts
local ARC_SIZE = 2 * ARC_R / (50 / 64)
local STAGE = { 0.28, 0.56, 0.84 }   -- how long a button is held (of the full time) for each part to fill
local TEAL, BRONZE = { 0.26, 0.88, 0.92 }, { 1, 0.78, 0.38 }

local L = { key = "evoker", name = "Evoker" }
ns.AddLook(L, "EVOKER", "default")
-- what the player can switch off, one by one (the settings window lists them)
L.parts = { { "scales", "Dragon scales" }, { "ring", "Ring while a button is held" }, { "trail", "Ribbon on the path" }, { "rings", "Rings on a click" } }

local glow, heart, flare, dot, trail
local scales, rings, arcs = {}, {}, {}
local flash, scaleAcc, shedAcc, lastCh, stage, letT, letN, spent = 0, 0, 0, 0, 0, 9, 0, false

local function rnd(a, b) return a + (b - a) * random() end
local function free(list)                -- 1.2.1: a pool whose part is switched off makes nothing
    if ns.PoolOff(list) then return end
    for _, p in ipairs(list) do if p.age >= p.life then return p end end
end

function L.Init(fx)
    glow = fx.new("BACKGROUND", -6, "soft", "ADD")
    fx.part("trail")
    trail = fx.newTrail({ tex = "light_trail", blend = "ADD", layer = "BACKGROUND", sub = -4, time = 0.22, long = 115, width = 17,
                          tile = 120, head = 12, nose = 0.3, sag = 0, widen = 0.3, taper = 0.55, segs = 20, scroll = 30,
                          rgb = { 0.40, 0.92, 1 }, short = 14, full = 70, glow = { 1, 0.75, 0.30, 0.13, 2.2 } })
    fx.part("rings")
    for i = 1, MAX_RING do rings[i] = { tex = fx.new("BACKGROUND", -2, "scope_ring", "ADD"), life = 0, age = 1 } end
    fx.part("ring")
    for i = 1, 3 do arcs[i] = { tex = fx.new("ARTWORK", 0, "evo_arc", "ADD"), pop = 0, c = cos((i - 1) * 2 * pi / 3), s = sin((i - 1) * 2 * pi / 3) } end
    fx.part("scales")
    for i = 1, MAX_SCALE do scales[i] = { tex = fx.new("ARTWORK", 2, "evo_scale", "ADD"), life = 0, age = 1 } end
    fx.part()
    heart = fx.new("ARTWORK", 3, "soft", "ADD")
    fx.part("rings")
    flare = fx.new("ARTWORK", 4, "flare", "ADD")
    fx.part()
    dot = fx.new("OVERLAY", 7, "dot", "BLEND")
end

function L.Reset(fx)
    flash, scaleAcc, shedAcc, lastCh, stage, letT, letN, spent = 0, 0, 0, 0, 0, 9, 0, false
    trail:Hide()
    for _, s in ipairs(scales) do s.age, s.life = 1, 0; s.tex:Hide() end
    for _, r in ipairs(rings) do r.age, r.life = 1, 0; r.tex:Hide() end
    for _, a in ipairs(arcs) do a.pop = 0; a.tex:Hide() end
    flare:Hide()
end

-- a scale at (x, y) that flies with (vx, vy); its tip points back the way it came from
local function scale(x, y, ux, uy, vx, vy, size, life, col)
    local s = free(scales)
    if s then s.x, s.y, s.ux, s.uy, s.vx, s.vy, s.size, s.life, s.col, s.age, s.ph = x, y, ux, uy, vx, vy, size, life, col, 0, rnd(0, 6.28) end
end
local function ring(x, y, r1, life, a, delay)
    local r = free(rings)
    if r then r.x, r.y, r.r1, r.life, r.a, r.age = x, y, r1, life, a, -delay end
end
-- the breath let out: n is how many parts of the ring were full (0 for a plain click)
local function breath(fx, n)
    local S = fx.scale
    local x, y = fx.cx, fx.cy
    flash = min(1.5, 0.9 + 0.2 * n)
    ring(x, y, 62 + 14 * n, 0.34, 0.9, 0)
    for i = 2, n do ring(x, y, 62 + 14 * n + 26 * (i - 1), 0.34 + 0.08 * i, 0.75, 0.07 * (i - 1)) end
    for _ = 1, 8 + 5 * n do
        local a = rnd(0, 2 * pi)
        local c, s = cos(a), sin(a)
        local v = rnd(110, 230) * S * (1 + 0.22 * n)
        scale(x + c * 10 * S, y + s * 10 * S, c, s, c * v, s * v, rnd(16, 23), rnd(0.45, 0.8), (random() < 0.5) and TEAL or BRONZE)
    end
end

function L.Click(fx, power)
    if power > 1 then                             -- let go after a long hold: all three parts were full
        if not spent then spent = true; letT, letN = 0, 3; breath(fx, 3) end
    else
        breath(fx, 0)
    end
end

function L.Update(fx, dt)
    local S, I, t = fx.scale, fx.intensity, fx.t
    local sx, sy = fx.cx, fx.cy
    local ch, sp = fx.charge, fx.speed
    trail:Update()
    local br = 0.5 + 0.5 * sin(t * 1.0)           -- slow: something large is breathing
    if ch < 0.02 then spent = false end
    -- how many parts are full; a button let go before the third lets the breath out here (the third does in Click)
    local now = 0
    if not spent then for i = 1, 3 do if ch >= STAGE[i] then now = i end end end
    if not spent and ch < lastCh - 0.0001 and stage >= 1 then
        spent = true; letT, letN = 0, stage; breath(fx, stage); now = 0
    end
    if now > stage then arcs[now].pop = 1 end      -- a part has just filled
    stage, lastCh = now, ch
    local hold = spent and 0 or ch
    flash = flash * exp(-dt * 8)

    local gs = (80 + 14 * br + 26 * hold + 46 * min(1, flash)) * S
    fx.rect(glow, sx, sy, gs, gs, 0, 1)
    glow:SetVertexColor(0.10, 0.66, 0.78, min(1, 0.14 + 0.08 * br + 0.16 * hold + 0.4 * flash) * I); glow:Show()
    local hs = (16 + 4 * br + 8 * hold) * S
    fx.rect(heart, sx, sy, hs, hs, 0, 1)
    heart:SetVertexColor(1, 0.85, 0.50, min(1, 0.55 + 0.2 * br + 0.25 * hold) * I); heart:Show()

    -- the ring in three parts: dim as soon as a button is held, each part brighter as its turn comes, gold when full
    letT = letT + dt
    for i, a in ipairs(arcs) do
        a.pop = a.pop * exp(-dt * 9)
        local size, al, col = ARC_SIZE * S, 0, TEAL
        if letT < 0.26 and i <= letN then           -- let go: the full parts fly outward and are gone
            local k = letT / 0.26
            size, al, col = size * (1 + 0.7 * (1 - (1 - k) ^ 2)), (1 - k) ^ 1.5, BRONZE
        elseif hold > 0.06 then
            if i <= stage then al, col = 0.92, BRONZE
            else
                local from = STAGE[i - 1] or 0.06
                al = 0.20 + ((i == stage + 1) and 0.45 * max(0, min(1, (hold - from) / (STAGE[i] - from))) or 0)
            end
            al = al * min(1, (hold - 0.06) / 0.08)
            size = size * (1 + 0.16 * a.pop)
        end
        if al > 0.01 then
            fx.disc(a.tex, sx, sy, size, a.c, a.s, 1)
            a.tex:SetVertexColor(col[1], col[2], col[3], min(1, al + 0.5 * a.pop) * I); a.tex:Show()
        else
            a.tex:Hide()
        end
    end

    for _, r in ipairs(rings) do
        if r.age < r.life then
            r.age = r.age + dt
            if r.age >= r.life or r.age < 0 then r.tex:Hide() else
                local k = r.age / r.life
                local d = 2 * (18 + (r.r1 - 18) * (1 - (1 - k) ^ 2.4)) * S / 0.906
                fx.rect(r.tex, r.x, r.y, d, d, 0, 1)
                r.tex:SetVertexColor(1, 0.82, 0.46, r.a * (1 - k) ^ 1.5 * I); r.tex:Show()
            end
        end
    end

    -- scales hang round the point, tips towards it, and drift off; a move sheds one now and then
    scaleAcc = scaleAcc + dt * (7 + 5 * hold) * (1 - 0.6 * min(1, sp / 500))
    while scaleAcc >= 1 do
        scaleAcc = scaleAcc - 1
        local a, d = rnd(0, 2 * pi), rnd(17, 30) * S
        local c, s = cos(a), sin(a)
        scale(sx + c * d, sy + s * d, c, s, c * rnd(5, 12) * S, s * rnd(5, 12) * S + 5 * S, rnd(14, 20), rnd(1.3, 1.9), (random() < 0.6) and TEAL or BRONZE)
    end
    shedAcc = shedAcc + dt * min(1, sp / 500) * 9
    while shedAcc >= 1 do
        shedAcc = shedAcc - 1
        local a = rnd(0, 2 * pi)
        scale(sx + rnd(-5, 5) * S, sy + rnd(-5, 5) * S, cos(a), sin(a), -fx.vx * 0.06 + rnd(-12, 12) * S, -fx.vy * 0.06 + rnd(-12, 12) * S, rnd(10, 14), rnd(0.5, 0.8), (random() < 0.5) and TEAL or BRONZE)
    end
    for _, s in ipairs(scales) do
        if s.age < s.life then
            s.age = s.age + dt
            local k = s.age / s.life
            if k >= 1 then s.tex:Hide() else
                local drag = min(1, dt * 3.2)
                s.vx, s.vy = s.vx * (1 - drag), s.vy * (1 - drag)
                s.x, s.y = s.x + s.vx * dt, s.y + s.vy * dt
                local w = s.size * S * (1 - 0.25 * k)
                fx.rect(s.tex, s.x, s.y, w, w, s.ux, s.uy)
                local glint = 0.62 + 0.38 * sin(t * 9 + s.ph)          -- it catches the light
                s.tex:SetVertexColor(s.col[1], s.col[2], s.col[3], min(1, k / 0.15) * (1 - k) * glint * I); s.tex:Show()
            end
        end
    end

    if flash > 0.02 then
        local fs = (54 + 56 * min(1, flash)) * S
        fx.rect(flare, sx, sy, fs, fs, 0, 1)
        flare:SetVertexColor(1, 0.92, 0.70, min(1, flash) * I); flare:Show()
    else
        flare:Hide()
    end

    local ds = max(5, 6 * S)
    fx.rect(dot, sx, sy, ds, ds, 0, 1); dot:SetVertexColor(1, 1, 1, 1); dot:Show()
end
