local ADDON, ns = ...

-- Druid, every spec. The cursor is carried on a breath of wind through leaves:
--   a soft green-gold glint on the click point, three leaves circling it on the wind and turning as they go;
--   in a move they swing out behind it                                                           (Mark of the Wild)
--   leaves come loose on the path and flutter down, gone in under a second; a faint green breeze follows it
--   two currents of wind, green-gold strokes of light, curl round it and carry the leaves      (Cyclone, Thorns)
--   fireflies wander round it, each blinking on its own
--   a click calls moonlight down on the cursor: a silver beam from above with sparks falling in it, a crescent at
--   its top, a splash of moonlight on the ground and a burst of leaves                              (Moonfire)
--   holding a button sends the leaves wide in a slow spiral and green light rises; letting go after a long
--   hold calls a brighter beam                                                                       (Tranquility)
local sin, cos, sqrt, random, atan2 = math.sin, math.cos, math.sqrt, math.random, math.atan2 or math.atan
local min, max, pi = math.min, math.max, math.pi

local ORBIT, LEAF = 3, 18
local MAX_FALL, MAX_MOTE = 16, 30
local MAX_BEAM, CURRENT, CSEG, FLIES = 40, 2, 9, 5

local L = { key = "druid", name = "Druid" }
ns.AddLook(L, "DRUID", "default")
-- what the player can switch off, one by one (the settings window lists them)
L.parts = { { "leaves", "Circling leaves" }, { "falls", "Falling leaves" }, { "wind", "Currents of wind" }, { "flies", "Fireflies" }, { "motes", "Motes of green light" }, { "moon", "Moonfire on a click" } }

local glow, core, star, trail, dot, beam, beamHot, moon, moonGlow
local orbit, falls, motes, beams, flies = {}, {}, {}, {}, {}
local used, splash = 0, nil
local sx, sy, spin, moveF, beamT, beamP, fallDist, lastX, lastY, wide, swayX, swayY = 0, 0, 0, 0, 9, 1, 0, 0, 0, 0, 0, 0

local function rnd(a, b) return a + (b - a) * random() end
local function free(list)                -- 1.2.1: a pool whose part is switched off makes nothing
    if ns.PoolOff(list) then return end
    for _, p in ipairs(list) do if p.age >= p.life then return p end end
end

function L.Init(fx)
    glow  = fx.new("BACKGROUND", -6, "soft", "ADD")
    fx.part("wind")
    trail = fx.newTrail({ tex = "light_trail", blend = "ADD", layer = "BACKGROUND", sub = -4, time = 0.20, long = 100, width = 12,
                          tile = 120, head = 10, nose = 0.25, sag = 0, widen = 0.5, taper = 0.6, segs = 22, scroll = 50,
                          rgb = { 0.55, 1, 0.45 }, short = 16, full = 70 })
    fx.part("moon")
    splash  = fx.new("BACKGROUND", -4, "ring", "ADD")
    fx.part()                            -- 1.2.1: strokes shared by the wind and Moonfire's sparks; each is drawn only while its part is on
    for i = 1, MAX_BEAM do beams[i] = fx.new("ARTWORK", -1, "beam", "ADD") end
    fx.part("flies")
    for i = 1, FLIES do flies[i] = { tex = fx.new("ARTWORK", 0, "soft", "ADD"), a = rnd(0, 6.28), r = rnd(30, 52), sp = rnd(0.4, 0.9) * ((i % 2 == 0) and 1 or -1), ph = rnd(0, 6.28), bl = rnd(1.5, 3) } end
    fx.part("moon")
    beam    = fx.new("BACKGROUND", -3, "soft", "ADD")
    beamHot = fx.new("BACKGROUND", -2, "beam", "ADD")
    fx.part("falls")
    for i = 1, MAX_FALL do falls[i] = { tex = fx.new("ARTWORK", 0, "druid_leaves", "BLEND"), life = 0, age = 1 } end
    fx.part("leaves")
    for i = 1, ORBIT do orbit[i] = { tex = fx.new("ARTWORK", 1, "druid_leaves", "BLEND"), ph = (i - 1) * 2 * pi / ORBIT, spin = rnd(1.5, 3) } end
    fx.part()
    core = fx.new("ARTWORK", 2, "soft", "ADD")
    star = fx.new("ARTWORK", 3, "holy_glint", "ADD")
    fx.part("moon")
    moonGlow = fx.new("ARTWORK", 4, "soft", "ADD")
    moon     = fx.new("ARTWORK", 5, "moon", "ADD")
    fx.part("motes")
    for i = 1, MAX_MOTE do motes[i] = { tex = fx.new("OVERLAY", 1, "soft", "ADD"), life = 0, age = 1 } end
    fx.part()
    dot = fx.new("OVERLAY", 7, "dot", "BLEND")
end

function L.Reset(fx)
    sx, sy, moveF, beamT, fallDist, lastX, lastY, wide, swayX, swayY = fx.cx, fx.cy, 0, 9, 0, fx.cx, fx.cy, 0, 0, 0
    trail:Hide()
    for _, l in ipairs({ falls, motes }) do for _, p in ipairs(l) do p.age, p.life = 1, 0; p.tex:Hide() end end
    for i, o in ipairs(orbit) do fx.cell(o.tex, (i - 1) % 4, 2, 2) end
    beam:Hide(); beamHot:Hide(); moon:Hide(); moonGlow:Hide(); splash:Hide()
    for _, b in ipairs(beams) do b:Hide() end
end

-- one stroke of light from (x1, y1) to (x2, y2)
local function stroke(fx, x1, y1, x2, y2, w, r, g, b, a)
    local dx, dy = x2 - x1, y2 - y1
    local d = sqrt(dx * dx + dy * dy)
    if d < 0.5 or used >= MAX_BEAM or a <= 0.003 then return end
    used = used + 1
    local tx = beams[used]
    fx.rect(tx, (x1 + x2) * 0.5, (y1 + y2) * 0.5, w, d + w * 0.8, dx / d, dy / d)
    tx:SetVertexColor(r, g, b, min(1, a)); tx:Show()
end

local function fall(fx, x, y, vx, vy, size, life)
    local f = free(falls)
    if not f then return end
    f.x, f.y, f.vx, f.vy, f.size, f.age, f.life = x, y, vx, vy, size, 0, life
    f.ang, f.spin, f.ph = rnd(0, 6.28), rnd(-4, 4), rnd(0, 6.28)
    fx.cell(f.tex, math.floor(random() * 4) % 4, 2, 2)
end
local function mote(x, y, vx, vy, size, life)
    local m = free(motes)
    if m then m.x, m.y, m.vx, m.vy, m.size, m.age, m.life, m.ph = x, y, vx, vy, size, 0, life, rnd(0, 6.28) end
end

function L.Click(fx, power)
    local S = fx.scale
    beamT, beamP = 0, power
    for _ = 1, 5 + 3 * power do
        local a, v = rnd(0, 2 * pi), rnd(80, 170) * S * power
        fall(fx, sx, sy, cos(a) * v, sin(a) * v + 50 * S, rnd(13, 18), rnd(0.6, 0.9))
    end
    for _ = 1, 8 do
        local a, v = rnd(0, 2 * pi), rnd(60, 140) * S
        mote(sx, sy, cos(a) * v, sin(a) * v, rnd(6, 10), rnd(0.4, 0.7))
    end
end

function L.Update(fx, dt)
    local S, I, t = fx.scale, fx.intensity, fx.t
    sx, sy = fx.cx, fx.cy
    local ch, sp = fx.charge, fx.speed
    local ds = max(5, 6 * S)
    fx.rect(dot, sx, sy, ds, ds, 0, 1); dot:SetVertexColor(1, 1, 1, 1); dot:Show()
    moveF = moveF + (min(sp / 900, 1) - moveF) * min(1, dt * 6)
    local pulse = 0.5 + 0.5 * sin(t * 1.8)

    fx.disc(glow, sx, sy, (80 + 12 * pulse + 40 * ch) * S, 1, 0, 1)
    glow:SetVertexColor(0.45, 0.9, 0.3, (0.14 + 0.05 * pulse + 0.18 * ch) * I); glow:Show()
    local cs = (22 + 4 * pulse) * S
    fx.rect(core, sx, sy, cs, cs, 0, 1); core:SetVertexColor(0.7, 1, 0.5, 0.55 * I); core:Show()
    local ss = (18 + 3 * pulse + 6 * ch) * S
    fx.rect(star, sx, sy, ss, ss, cos(t * 0.7), sin(t * 0.7)); star:SetVertexColor(0.9, 1, 0.75, 0.9 * I); star:Show()

    trail:Update()
    used = 0

    -- the currents of wind: two curls of light turning round the cursor, thin at both ends (1.2.1: not even worked out while off)
    if not L.off.wind then
        for c = 1, CURRENT do
            local a0 = spin * 1.1 + (c - 1) * pi
            local px, py
            for j = 0, CSEG do
                local k = j / CSEG
                local a = a0 + k * 2.4
                local r = (20 + 16 * k + 4 * sin(t * 2 + c) + 50 * wide) * S
                local x = sx + cos(a) * r + swayX * S * k
                local y = sy + sin(a) * r * 0.62 + swayY * S * k
                if px then
                    local m = sin(k * pi)
                    stroke(fx, px, py, x, y, (1.2 + 2.2 * m) * S, 0.65, 1, 0.45, (0.18 + 0.5 * m) * (0.7 + 0.3 * sin(t * 3 + c)) * I)
                end
                px, py = x, y
            end
        end
    end

    -- fireflies: each wanders on its own ring and blinks
    if not L.off.flies then                   -- 1.2.1: not even worked out while off
        for i, f in ipairs(flies) do
            f.a = f.a + dt * f.sp * (1 + moveF)
            local r = (f.r + 8 * sin(t * 0.9 + f.ph) + 40 * wide) * S
            local x = sx + cos(f.a) * r + 6 * S * sin(t * 2.3 + f.ph) + swayX * S * 1.3
            local y = sy + sin(f.a) * r * 0.7 + 5 * S * cos(t * 1.9 + f.ph) + swayY * S * 1.3
            local blink = max(0, sin(t * f.bl + f.ph)) ^ 2
            local w = (7 + 5 * blink) * S
            fx.rect(f.tex, x, y, w, w, 0, 1); f.tex:SetVertexColor(0.85, 1, 0.45, (0.15 + 0.85 * blink) * I); f.tex:Show()
        end
    end

    -- the circling leaves: they lag behind a move (on a spring) and go wide while a button is held
    wide = wide + (ch - wide) * min(1, dt * 4)
    local k = min(1, dt * 7)
    swayX = swayX + (-fx.vx * 0.03 - swayX) * k
    swayY = swayY + (-fx.vy * 0.03 - swayY) * k
    spin = spin + dt * (1.6 + 1.5 * moveF - 0.6 * wide)
    if not L.off.leaves then                   -- 1.2.1: not even worked out while off
        for i, o in ipairs(orbit) do
            local a = spin + o.ph
            local r = (24 + 4 * sin(t * 1.3 + i) + 46 * wide) * S
            local lag = (0.4 + 0.6 * ((i - 1) / (ORBIT - 1)))
            local x = sx + cos(a) * r + swayX * S * lag
            local y = sy + sin(a) * r * 0.62 + swayY * S * lag + 3 * S * sin(t * 2.1 + i)
            local turnA = t * o.spin + i
            local sz = LEAF * S * (0.9 + 0.15 * sin(a))
            -- turning on the wind: the leaf is narrowed as it turns edge-on
            local edge = 0.55 + 0.45 * math.abs(cos(t * 1.7 + i * 2))
            fx.rect(o.tex, x, y, sz * edge, sz, cos(turnA), sin(turnA))
            o.tex:SetVertexColor(1, 1, 1, (0.85 + 0.15 * sin(a)) * I); o.tex:Show()
        end
    end

    -- leaves come loose on the path, one for every so much of it
    local dx, dy = sx - lastX, sy - lastY
    lastX, lastY = sx, sy
    fallDist = min(fallDist + sqrt(dx * dx + dy * dy), 80 * S)
    local step = 34 * S
    local n = 0
    while fallDist >= step and n < 2 do
        fallDist, n = fallDist - step, n + 1
        local f = rnd(0, 1)
        fall(fx, sx - dx * f + rnd(-6, 6) * S, sy - dy * f + rnd(-6, 6) * S, fx.vx * 0.05 + rnd(-15, 15) * S, rnd(0, 25) * S, rnd(11, 15), rnd(0.55, 0.8))
    end
    for _, f in ipairs(falls) do
        if f.age < f.life then
            f.age = f.age + dt
            local q = f.age / f.life
            if q >= 1 then f.tex:Hide() else
                f.vx = f.vx * (1 - min(1, dt * 2.2))
                f.vy = f.vy * (1 - min(1, dt * 2.2)) - 60 * S * dt
                f.x = f.x + (f.vx + 30 * S * cos(t * 4 + f.ph)) * dt
                f.y = f.y + max(f.vy, -60 * S) * dt
                f.ang = f.ang + f.spin * dt
                local sz = f.size * S
                local edge = 0.5 + 0.5 * math.abs(cos(t * 3 + f.ph))
                fx.rect(f.tex, f.x, f.y, sz * edge, sz, cos(f.ang), sin(f.ang))
                f.tex:SetVertexColor(1, 1, 1, min(1, q / 0.1) * (1 - q) ^ 0.8 * I); f.tex:Show()
            end
        end
    end

    -- Moonfire: a beam of silver light comes down, a crescent at its top
    if beamT < 0.6 and not L.off.moon then       -- 1.2.1: Moonfire off: not even worked out
        beamT = beamT + dt
        local q = min(1, beamT / 0.55)
        local inK = min(1, beamT / 0.06)
        local al = inK * (1 - q) ^ 1.2 * I
        local h = 230 * S
        fx.rect(beam, sx, sy + h * 0.45, (34 + 14 * beamP) * S, h, 0, 1)
        beam:SetVertexColor(0.55, 0.7, 1, 0.55 * al); beam:Show()
        fx.rect(beamHot, sx, sy + h * 0.45, (12 + 6 * beamP) * S, h, 0, 1)
        beamHot:SetVertexColor(0.85, 0.92, 1, al); beamHot:Show()
        -- sparks of moonlight falling down the beam. 1.2.0: they belong to Moonfire; drawn with the wind's strokes
        -- they were left falling like rain when Moonfire was switched off
        for j = 1, beam.off and 0 or 5 do
            local f = ((beamT * 2.2 + j / 5) % 1)
            local yy = sy + h * (0.9 - 0.9 * f)
            local xx = sx + 6 * S * sin(j * 2.1 + beamT * 9)
            stroke(fx, xx, yy + 9 * S, xx, yy, 2.2 * S, 0.85, 0.92, 1, al * sin(f * pi))
        end
        local sq = min(1, beamT / 0.4)
        fx.disc(splash, sx, sy - 2 * S, (20 + 110 * (1 - (1 - sq) ^ 2) * beamP) * S, 1, 0, 0.4)
        splash:SetVertexColor(0.6, 0.75, 1, (1 - sq) * 0.8 * I); splash:Show()
        local my = sy + h * 0.9 + 6 * S * q
        fx.rect(moon, sx, my, 44 * S, 44 * S, 0, 1); moon:SetVertexColor(0.85, 0.9, 1, al); moon:Show()
        fx.rect(moonGlow, sx, my, 90 * S, 90 * S, 0, 1); moonGlow:SetVertexColor(0.5, 0.6, 1, 0.4 * al); moonGlow:Show()
    else
        beam:Hide(); beamHot:Hide(); moon:Hide(); moonGlow:Hide(); splash:Hide()
    end

    -- motes of green light, rising; many while Tranquility is held
    if random() < dt * (3 + 22 * wide) then
        local a, r = rnd(0, 2 * pi), rnd(8, 30 + 40 * wide) * S
        mote(sx + cos(a) * r, sy + sin(a) * r * 0.6, rnd(-8, 8) * S, rnd(20, 45) * S, rnd(6, 10), rnd(0.6, 1))
    end
    for _, m in ipairs(motes) do
        if m.age < m.life then
            m.age = m.age + dt
            local q = m.age / m.life
            if q >= 1 then m.tex:Hide() else
                m.vx = m.vx * (1 - min(1, dt * 2.6))
                m.vy = m.vy + (28 * S - m.vy) * min(1, dt * 2)
                m.x, m.y = m.x + (m.vx + 6 * S * sin(t * 5 + m.ph)) * dt, m.y + m.vy * dt
                local w = m.size * S * (0.75 + 0.4 * sin(t * 13 + m.ph)) * (1 - 0.3 * q)
                fx.rect(m.tex, m.x, m.y, w, w, 0, 1)
                m.tex:SetVertexColor(0.6, 1, 0.45, min(1, q / 0.12) * (1 - q) * I); m.tex:Show()
            end
        end
    end
    for i = used + 1, MAX_BEAM do beams[i]:Hide() end
end
