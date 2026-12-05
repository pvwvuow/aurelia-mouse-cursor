local ADDON, ns = ...

-- Rogue, every spec: three blades. An emblem round the click point; its middle is open, so the game's own arrow
-- can lie on it.
--   three curved blades of poison-green light chase each other round the point. They do not turn on their own:
--   every blow snaps them a third of the way round, with a small overshoot                       (Sinister Strike)
--   a click is a strike: a thin quick slash across the point, one way then the other, a glint, a splash of poison
--   every strike lights a red combo point under the emblem, up to five; the strike after the fifth spends them:
--   a long heavy slash, the blades spin right round, the points fly out                                 (Eviscerate)
--   a drop of poison gathers and falls at rest                                                      (Instant Poison)
--   a fast move half fades the emblem into the shadows and leaves a wisp of smoke behind         (Stealth, Sprint)
--   holding a button gathers smoke and the emblem fades away; letting go after a long hold bursts out of the
--   smoke with a heavy strike                                                                   (Vanish, Ambush)
-- Sizes are screen units at scale 1.
local sin, cos, sqrt, random, exp, pi = math.sin, math.cos, math.sqrt, math.random, math.exp, math.pi
local min, max = math.min, math.max

local EMB = 64                           -- the emblem's picture; its blades are 0.66 of the way out
local RAD = EMB * 0.5 * 0.62
local THIRD = 2 * pi / 3
local MAX_SMOKE, MAX_DROP = 14, 16

local L = { key = "rogue", name = "Rogue" }
ns.AddLook(L, "ROGUE", "default")
-- what the player can switch off, one by one (the settings window lists them)
L.parts = { { "blades", "Three blades" }, { "pips", "Combo points" }, { "poison", "Poison drops" }, { "smoke", "Smoke" }, { "trail", "Streak on the path" }, { "slash", "Slash on a click" } }

local shadow, glow, emblem, emblemHot, flare, dot, trail
local smoke, drops, pips, slashes = {}, {}, {}, {}
local ang, angV, target, bump, bumpV, flash, flashHeavy, fade = 0, 0, 0, 0, 0, 0, false, 1
local combo, comboT, spendT, side, smokeAcc, dripIn, spent = 0, 9, 9, 1, 0, 1.5, false

local function rnd(a, b) return a + (b - a) * random() end
local function free(list)                -- 1.2.1: a pool whose part is switched off makes nothing
    if ns.PoolOff(list) then return end
    for _, p in ipairs(list) do if p.age >= p.life then return p end end
end

function L.Init(fx)
    shadow = fx.new("BACKGROUND", -8, "soft", "BLEND")
    fx.part("smoke")
    for i = 1, MAX_SMOKE do smoke[i] = { tex = fx.new("BACKGROUND", -7, "mist", "BLEND"), life = 0, age = 1 } end
    fx.part()
    glow   = fx.new("BACKGROUND", -6, "soft", "ADD")
    fx.part("trail")
    trail = fx.newTrail({ tex = "light_trail", blend = "ADD", layer = "BACKGROUND", sub = -4, time = 0.16, long = 90, width = 8,
                          tile = 100, head = 8, nose = 0.25, sag = 0, widen = 0, taper = 0.7, segs = 20, scroll = 30,
                          rgb = { 0.45, 1, 0.25 }, short = 18, full = 70 })
    fx.part("slash")
    for i = 1, 2 do
        slashes[i] = { body = fx.new("ARTWORK", 0, "war_slash", "ADD"), core = fx.new("ARTWORK", 1, "war_slash_core", "ADD"), age = 1, life = 0 }
    end
    fx.part("blades")
    emblem    = fx.new("ARTWORK", 2, "rogue_blades", "BLEND")
    emblemHot = fx.new("ARTWORK", 3, "rogue_blades", "ADD")
    fx.part("pips")
    for i = 1, 5 do pips[i] = { tex = fx.new("ARTWORK", 4, "rogue_pip", "BLEND"), age = 9 } end
    fx.part("poison")
    for i = 1, MAX_DROP do drops[i] = { tex = fx.new("ARTWORK", 5, "poison_drop", "BLEND"), life = 0, age = 1 } end
    fx.part("slash")
    flare = fx.new("ARTWORK", 6, "flare", "ADD")
    fx.part()
    dot = fx.new("OVERLAY", 7, "dot", "BLEND")
end

function L.Reset(fx)
    ang, angV, target, bump, bumpV, flash, fade = 0, 0, 0, 0, 0, 0, 1
    combo, comboT, spendT, smokeAcc, dripIn, spent = 0, 9, 9, 0, 1.5, false
    trail:Hide()
    for _, l in ipairs({ smoke, drops }) do for _, p in ipairs(l) do p.age, p.life = 1, 0; p.tex:Hide() end end
    for _, s in ipairs(slashes) do s.age, s.life = 1, 0; s.body:Hide(); s.core:Hide() end
    for _, p in ipairs(pips) do p.tex:Hide() end
    flare:Hide(); emblemHot:Hide()
end

local function drop(x, y, vx, vy, size, life)
    local d = free(drops)
    if d then d.x, d.y, d.vx, d.vy, d.size, d.life, d.age = x, y, vx, vy, size, life, 0 end
end
local function puff(fx, x, y, vx, vy, size, life)
    local p = free(smoke)
    if p then
        p.x, p.y, p.vx, p.vy, p.size, p.life, p.age, p.ang, p.spin = x, y, vx, vy, size, life, 0, rnd(0, 6.28), rnd(-1, 1)
        fx.cell(p.tex, (random() < 0.5) and 0 or 2, 2, 2)
    end
end
-- a slash through the point: this way, then the other way
local function strike(fx, x, y, len, wide, heavy)
    side = -side
    local a = ((side > 0) and -0.72 or (pi + 0.72)) + rnd(-0.1, 0.1)
    local s = (slashes[1].age >= slashes[1].life or slashes[1].age > slashes[2].age) and slashes[1] or slashes[2]
    s.dx, s.dy = cos(a), sin(a)
    s.x0, s.y0 = x - s.dx * len * 0.5, y - s.dy * len * 0.5
    s.len, s.wide, s.age, s.life, s.heavy = len, wide, 0, heavy and 0.42 or 0.3, heavy
end

function L.Click(fx, power)
    local S = fx.scale
    local sx, sy = fx.cx, fx.cy
    local heavy = power > 1 or combo >= 5
    if heavy then
        if combo >= 5 then combo, spendT = 0, 0 end              -- the combo points are spent
        target = target + 2 * pi + THIRD                         -- right round, and on to the next third
        strike(fx, sx, sy, 150 * S, 1.2, true)
        bumpV = bumpV + 2.2
    else
        combo = combo + 1
        pips[combo].age = 0
        target = target + THIRD
        strike(fx, sx, sy, 96 * S, 1, false)
        bumpV = bumpV + 1.2
    end
    comboT, flash, flashHeavy = 0, 1, heavy
    for _ = 1, heavy and 9 or 5 do
        local a, v = rnd(0, 2 * pi), rnd(90, 210) * S
        drop(sx + cos(a) * RAD * S, sy + sin(a) * RAD * S, cos(a) * v, sin(a) * v + 60 * S, rnd(5, 8), rnd(0.4, 0.65))
    end
    if power > 1 then                                            -- out of the smoke
        spent = true
        for i = 1, 8 do
            local a = i / 8 * 2 * pi + rnd(-0.3, 0.3)
            puff(fx, sx, sy, cos(a) * rnd(70, 120) * S, sin(a) * rnd(70, 120) * S, rnd(26, 38), rnd(0.5, 0.75))
        end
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

    -- into the shadows: a fast move half fades it, a held button fades it away
    local want = max(0.07, 1 - 0.5 * min(1, max(0, sp - 500) / 1300) - 0.92 * hold)
    fade = fade + (want - fade) * min(1, dt * 10)

    -- the blades are snapped round by each blow, on a spring
    angV = angV + ((target - ang) * 260 - angV * 19) * dt
    ang = ang + angV * dt
    if target > 16 * pi then target, ang = target - 16 * pi, ang - 16 * pi end
    bumpV = bumpV + (-bump * 460 - bumpV * 24) * dt
    bump = bump + bumpV * dt
    flash = flash * exp(-dt * 10)

    fx.rect(shadow, sx, sy, 78 * S, 78 * S, 0, 1)
    shadow:SetVertexColor(0.02, 0, 0.03, 0.36 * fade * I); shadow:Show()
    local gs = (62 + 6 * breath + 30 * min(1, flash)) * S
    fx.rect(glow, sx, sy, gs, gs, 0, 1)
    glow:SetVertexColor(0.3, 0.9, 0.15, min(1, 0.13 + 0.05 * breath + 0.35 * flash) * fade * I); glow:Show()
    local size = EMB * S * (1 + 0.07 * bump + 0.012 * breath)
    local ca, sa = cos(ang), sin(ang)
    fx.disc(emblem, sx, sy, size, ca, sa, 1)
    emblem:SetVertexColor(1, 1, 1, fade * I); emblem:Show()
    local hot = min(1, 0.10 * breath + 0.8 * flash)
    if hot > 0.02 then
        fx.disc(emblemHot, sx, sy, size, ca, sa, 1); emblemHot:SetVertexColor(1, 1, 1, hot * fade * I); emblemHot:Show()
    else
        emblemHot:Hide()
    end

    -- the slashes
    for _, s in ipairs(slashes) do
        if s.age < s.life then
            s.age = s.age + dt
            if s.age >= s.life then
                s.body:Hide(); s.core:Hide()
            else
                local g = min(1, s.age / 0.045)
                g = 1 - (1 - g) * (1 - g)
                local l = s.len * g
                local mx, my = s.x0 + s.dx * l * 0.5, s.y0 + s.dy * l * 0.5
                local k = s.age / s.life
                local w = s.len * 0.2 * s.wide * (0.3 + 0.7 * g) * (1 - 0.4 * k)
                fx.rect(s.body, mx, my, w, l, -s.dx, -s.dy)
                if s.heavy then s.body:SetVertexColor(1, 0.5 - 0.2 * k, 0.3 - 0.15 * k, (1 - k) ^ 1.5 * I)
                else s.body:SetVertexColor(0.45, 1, 0.25, (1 - k) ^ 1.5 * 0.8 * I) end
                s.body:Show()
                local ca2 = 1 - min(1, s.age / (s.life * 0.6))
                if ca2 > 0.01 then
                    fx.rect(s.core, mx, my, w, l, -s.dx, -s.dy)
                    s.core:SetVertexColor(0.95, 1, 0.9, ca2 * I); s.core:Show()
                else
                    s.core:Hide()
                end
            end
        end
    end
    if flash > 0.02 then
        local fs = (44 + 50 * flash) * S * (flashHeavy and 1.5 or 1)
        fx.rect(flare, sx, sy, fs, fs, 0, 1)
        if flashHeavy then flare:SetVertexColor(1, 0.6, 0.5, flash * I) else flare:SetVertexColor(0.8, 1, 0.62, flash * I) end
        flare:Show()
    else
        flare:Hide()
    end

    -- the combo points: an arc of red under the emblem. They go out three seconds after the last blow.
    comboT = comboT + dt
    if combo > 0 and comboT >= 3.4 then combo = 0 end
    local pa = (comboT < 3) and 1 or max(0, 1 - (comboT - 3) / 0.4)
    local rp = (RAD + 19) * S
    if spendT < 0.3 then spendT = spendT + dt end
    local sk = min(1, spendT / 0.3)
    for i, p in ipairs(pips) do
        local a = -pi / 2 + (i - 3) * 0.30
        if sk < 1 then                                           -- spent: they fly out and are gone
            local r = rp + 46 * S * (1 - (1 - sk) ^ 2)
            local ps = 10 * S * (1 + 0.5 * sk)
            fx.rect(p.tex, sx + cos(a) * r, sy + sin(a) * r, ps * 0.8, ps, 0, 1)
            p.tex:SetVertexColor(1, 1, 1, (1 - sk) * I); p.tex:Show()
        elseif i <= combo and pa > 0.01 then
            p.age = p.age + dt
            local ps = 11.5 * S * (1 + 0.8 * exp(-p.age * 16))       -- it pops in
            fx.rect(p.tex, sx + cos(a) * rp, sy + sin(a) * rp, ps * 0.8, ps, 0, 1)
            p.tex:SetVertexColor(1, 1, 1, pa * fade * I); p.tex:Show()
        else
            p.tex:Hide()
        end
    end

    -- poison: it gathers and drips at rest; blows splash it
    if sp < 40 and hold < 0.05 then
        dripIn = dripIn - dt
        if dripIn <= 0 then
            dripIn = rnd(1.2, 2.4)
            drop(sx + rnd(-7, 7) * S, sy - RAD * S, 0, -8 * S, rnd(6, 8), rnd(0.6, 0.8))
        end
    end
    for _, d in ipairs(drops) do
        if d.age < d.life then
            d.age = d.age + dt
            local k = d.age / d.life
            if k >= 1 then d.tex:Hide() else
                d.vy = d.vy - 520 * S * dt
                d.x, d.y = d.x + d.vx * dt, d.y + d.vy * dt
                local v = sqrt(d.vx * d.vx + d.vy * d.vy)
                local ux, uy = 0, 1
                if v > 1 then ux, uy = -d.vx / v, -d.vy / v end       -- its tail points back along its fall
                local w = d.size * S * (1 - 0.5 * k)
                fx.rect(d.tex, d.x, d.y, w, w * (1 + min(v / (260 * S), 1.3)), ux, uy)
                d.tex:SetVertexColor(1, 1, 1, min(1, (1 - k) / 0.3) * I); d.tex:Show()
            end
        end
    end

    -- smoke: a wisp left behind by a fast move; it gathers round the point while a button is held
    smokeAcc = smokeAcc + dt * (min(1, max(0, sp - 500) / 900) * 9 + 13 * hold)
    while smokeAcc >= 1 do
        smokeAcc = smokeAcc - 1
        if hold > 0.05 then
            local a = rnd(0, 2 * pi)
            local r = rnd(26, 40) * S
            puff(fx, sx + cos(a) * r, sy + sin(a) * r, -cos(a) * 30 * S, -sin(a) * 30 * S, rnd(22, 32), rnd(0.5, 0.8))
        else
            puff(fx, sx + rnd(-6, 6) * S, sy + rnd(-6, 6) * S, rnd(-14, 14) * S - fx.vx * 0.05, rnd(-6, 16) * S - fx.vy * 0.05, rnd(18, 26), rnd(0.4, 0.6))
        end
    end
    for _, p in ipairs(smoke) do
        if p.age < p.life then
            p.age = p.age + dt
            local k = p.age / p.life
            if k >= 1 then p.tex:Hide() else
                local drag = min(1, dt * 2.5)
                p.vx, p.vy = p.vx * (1 - drag), p.vy * (1 - drag)
                p.x, p.y, p.ang = p.x + p.vx * dt, p.y + p.vy * dt, p.ang + p.spin * dt
                fx.disc(p.tex, p.x, p.y, p.size * S * (0.6 + 0.8 * k), cos(p.ang), sin(p.ang), 1)
                p.tex:SetVertexColor(0.2, 0.13, 0.3, min(1, k / 0.15) * (1 - k) * 0.55 * I); p.tex:Show()
            end
        end
    end

    local ds = max(5, 6 * S)
    fx.rect(dot, sx, sy, ds, ds, 0, 1); dot:SetVertexColor(1, 1, 1, 1); dot:Show()
end
