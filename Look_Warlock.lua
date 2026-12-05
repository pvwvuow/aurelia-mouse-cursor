local ADDON, ns = ...

-- Warlock, every spec. No picture: fel fire held in shadow, all of it drawn in light.
--   a small fel-green flame stands on the click point over a pool of dark violet shadow           (Hellfire, Immolate)
--   three tendrils of shadow writhe out of it, slowly, like something trying to get loose           (Corruption)
--   two captured souls circle it, violet sparks each with a tail of soul light behind it            (Soul Shard)
--   a short tongue of fel fire is left on the path, gone in a quarter second; fel sparks rise off it
--   a click throws a bolt of shadow the way the mouse last went and bursts shadow out of the cursor (Shadow Bolt)
--   holding a button drains souls: the tendrils reach out, violet motes stream in from all round and the souls
--   spin in close; letting go after a long hold throws a bigger bolt                                 (Drain Soul)
local sin, cos, sqrt, random = math.sin, math.cos, math.sqrt, math.random
local min, max, pi, floor = math.min, math.max, math.pi, math.floor

local FRAMES, FPS = 32, 30               -- fel_flip: 32 frames of one flame, eight across and four down
local TAIL, TENDRIL, SEG = 7, 3, 7       -- points in a soul's tail; tendrils, and the pieces of each
local MAX_BEAM = 56
local MAX_MOTE, MAX_WISP = 36, 16

local L = { key = "warlock", name = "Warlock" }
ns.AddLook(L, "WARLOCK", "default")
-- what the player can switch off, one by one (the settings window lists them)
L.parts = { { "flame", "Fel flame" }, { "tendrils", "Tendrils of shadow" }, { "souls", "Captured souls" }, { "trail", "Fel fire on the path" }, { "motes", "Sparks and smoke" }, { "bolt", "Shadow bolt on a click" } }

local pool, glow, trail, dot, burst, burstRing
local flames, souls, motes, wisps, beams, bolts = {}, {}, {}, {}, {}, {}
local used = 0
local sx, sy, orbit, moveF, burstT, burstP, drainIn, moteIn, dirA, reach = 0, 0, 0, 0, 9, 1, 0, 0, 2.25, 0

local function rnd(a, b) return a + (b - a) * random() end
local function free(list)                -- 1.2.1: a pool whose part is switched off makes nothing
    if ns.PoolOff(list) then return end
    for _, p in ipairs(list) do if p.age >= p.life then return p end end
end

function L.Init(fx)
    pool  = fx.new("BACKGROUND", -8, "soft", "BLEND")
    glow  = fx.new("BACKGROUND", -7, "soft", "ADD")
    fx.part("trail")
    trail = fx.newTrail({ tex = "fel_trail", blend = "ADD", layer = "BACKGROUND", sub = -4, time = 0.26, long = 120, width = 26, tile = 120,
                          head = 12, nose = 0.3, sag = -60, widen = 0.5, taper = 0.55, segs = 24, scroll = 90,
                          glow = { 0.35, 1, 0.15, 0.30, 2.3 } })
    fx.part("motes")
    for i = 1, MAX_WISP do wisps[i] = { tex = fx.new("BACKGROUND", -5, "mist", "BLEND"), life = 0, age = 1 } end
    fx.part("bolt")
    burstRing = fx.new("ARTWORK", -1, "ring", "BLEND")
    fx.part()                            -- 1.2.1: strokes shared by the tendrils and the Shadow Bolts; each is drawn only while its part is on
    for i = 1, MAX_BEAM do beams[i] = fx.new("ARTWORK", 1, "beam", "ADD") end
    fx.part("souls")
    for i = 1, 2 do
        local sl = { glow = fx.new("ARTWORK", 3, "soft", "ADD"), hot = fx.new("ARTWORK", 4, "holy_glint", "ADD"), tail = {}, tx = {}, ty = {}, n = 0 }
        for j = 1, TAIL do sl.tail[j] = fx.new("ARTWORK", 2, "soft", "ADD"); sl.tx[j], sl.ty[j] = 0, 0 end
        souls[i] = sl
    end
    fx.part("bolt")
    for i = 1, 3 do bolts[i] = { core = fx.new("ARTWORK", 3, "soft", "ADD"), dark = fx.new("ARTWORK", 2, "soft", "BLEND"), life = 0, age = 1 } end
    fx.part("flame")
    for i = 1, 3 do flames[i] = { tex = fx.new("ARTWORK", 2, "fel_flip", "ADD"), h = 62 - 12 * i, off = 9 * i, sway = 1.4 * i } end
    fx.part("bolt")
    burst = fx.new("ARTWORK", 3, "fel_flip", "ADD")
    fx.part("motes")
    for i = 1, MAX_MOTE do motes[i] = { tex = fx.new("OVERLAY", 1, "soft", "ADD"), life = 0, age = 1 } end
    fx.part()
    dot = fx.new("OVERLAY", 7, "dot", "BLEND")
end

function L.Reset(fx)
    sx, sy, moveF, burstT = fx.cx, fx.cy, 0, 9
    trail:Hide()
    for _, l in ipairs({ motes, wisps }) do for _, p in ipairs(l) do p.age, p.life = 1, 0; p.tex:Hide() end end
    burst:Hide(); burstRing:Hide()
    for _, b in ipairs(beams) do b:Hide() end
    for _, sl in ipairs(souls) do sl.n = 0 end
    for _, b in ipairs(bolts) do b.age, b.life = 1, 0; b.core:Hide(); b.dark:Hide() end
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

local function flame(fx, tx, n, x, y, w, h, ux, uy)
    fx.cell(tx, floor(n) % FRAMES, 8, 4)
    fx.rect(tx, x + ux * h * 0.43, y + uy * h * 0.43, w, h, ux, uy)
end
local function mote(x, y, vx, vy, size, life, r, g, b, pull)
    local m = free(motes)
    if m then m.x, m.y, m.vx, m.vy, m.size, m.age, m.life, m.r, m.g, m.b, m.pull, m.ph = x, y, vx, vy, size, 0, life, r, g, b, pull, rnd(0, 6.28) end
end

function L.Click(fx, power)
    local S = fx.scale
    burstT, burstP = 0, power
    for _, b in ipairs(bolts) do
        if b.age >= b.life then
            b.x, b.y, b.ux, b.uy, b.age, b.life, b.p = sx, sy, cos(dirA), sin(dirA), 0, 0.4, power
            break
        end
    end
    for _ = 1, 7 + 5 * power do
        local w = free(wisps)
        if w then
            local a, v = rnd(0, 2 * pi), rnd(60, 150) * S * power
            w.x, w.y, w.vx, w.vy, w.age, w.life, w.s0, w.s1, w.ang, w.spin = sx, sy, cos(a) * v, sin(a) * v, 0, rnd(0.4, 0.6), rnd(16, 22) * S, rnd(40, 56) * S, rnd(0, 6.28), rnd(-1.5, 1.5)
            fx.cell(w.tex, (random() < 0.5) and 0 or 2, 2, 2)
        end
    end
    for _ = 1, 10 do
        local a, v = rnd(0, 2 * pi), rnd(90, 220) * S * power
        mote(sx, sy, cos(a) * v, sin(a) * v, rnd(6, 10), rnd(0.35, 0.6), 0.45, 1, 0.2, false)
    end
end

function L.Update(fx, dt)
    local S, I, t = fx.scale, fx.intensity, fx.t
    sx, sy = fx.cx, fx.cy
    local ch, sp = fx.charge, fx.speed
    local ds = max(5, 6 * S)
    fx.rect(dot, sx, sy, ds, ds, 0, 1); dot:SetVertexColor(1, 1, 1, 1); dot:Show()
    moveF = moveF + (min(sp / 900, 1) - moveF) * min(1, dt * 6)
    local pulse = 0.5 + 0.5 * sin(t * 2)
    local bf = (burstT < 0.25) and (1 - burstT / 0.25) or 0

    fx.disc(pool, sx, sy - 4 * S, (70 + 8 * pulse + 30 * ch) * S, 1, 0, 0.8)
    pool:SetVertexColor(0.10, 0, 0.16, (0.45 + 0.15 * ch) * I); pool:Show()
    fx.disc(glow, sx, sy, (86 + 12 * pulse + 60 * bf) * S, 1, 0, 1)
    glow:SetVertexColor(0.35, 0.95, 0.15, (0.13 + 0.05 * pulse + 0.35 * bf + 0.1 * ch) * I); glow:Show()

    trail:Update()

    -- the flame on the click point leans back from the way the cursor goes
    local lean = max(-0.6, min(-fx.vx / 1500, 0.6))
    local ux, uy = sin(lean), cos(lean)
    if not L.off.flame then                   -- 1.2.1: not even worked out while off
        for i, f in ipairs(flames) do
            local o = 0.10 * sin(t * (2.1 + 0.7 * i) + f.sway)
            local co, so = cos(o), sin(o)
            local hx, hy = ux * co - uy * so, ux * so + uy * co
            local hh = f.h * S * (1 + 0.3 * moveF + 0.5 * ch + 0.4 * bf)
            flame(fx, f.tex, t * FPS + f.off, sx - hx * 5 * S, sy - hy * 5 * S, hh * 0.9, hh, hx, hy)
            f.tex:SetVertexColor(1, 1, 1, I); f.tex:Show()
        end
    end

    used = 0
    if sp > 200 then dirA = math.atan2 and math.atan2(fx.vy, fx.vx) or math.atan(fx.vy, fx.vx) end

    -- Corruption: tendrils of shadow writhe out of the flame. Each is a chain of strokes along a slow, moving wave
    reach = reach + (ch - reach) * min(1, dt * 4)
    if not L.off.tendrils then                   -- 1.2.1: not even worked out while off
        for i = 1, TENDRIL do
            local base = (i / TENDRIL) * 2 * pi + 0.4 * sin(t * 0.5 + i) + 0.6 * sin(t * 0.23 * i)
            local len = (30 + 8 * sin(t * 1.3 + i * 2) + 50 * reach) * S
            local px, py = sx, sy
            for j = 1, SEG do
                local k = j / SEG
                local a = base + 0.9 * k * sin(t * 2.2 + i * 1.7 - k * 4)
                local x, y = sx + cos(a) * len * k, sy + sin(a) * len * k * 0.8
                local w = (5.5 * (1 - k) + 1.2) * S
                local al = (1 - k * 0.85) * (0.55 + 0.3 * reach) * I
                stroke(fx, px, py, x, y, w * 2.6, 0.45, 0.08, 0.75, al * 0.35)     -- the violet haze round it
                stroke(fx, px, py, x, y, w, 0.75 + 0.25 * k, 0.35, 1, al)
                px, py = x, y
            end
        end
    end

    -- the souls: violet sparks circling on a tilted ring, each with a tail of where it has been
    orbit = orbit + dt * (1.8 + 5 * ch)
    if L.off.souls then for _, sl in ipairs(souls) do sl.n = 0 end else   -- 1.2.1: off, the souls are not worked out
        for i, sl in ipairs(souls) do
            local a = orbit + (i - 1) * pi
            local r = (32 - 14 * ch) * S
            local x, y = sx + cos(a) * r, sy + 6 * S + sin(a) * r * 0.4 + 3 * S * sin(t * 2.3 + i)
            local near = 0.5 - 0.5 * sin(a)
            -- the tail: a new point every frame, the oldest let go
            for j = TAIL, 2, -1 do sl.tx[j], sl.ty[j] = sl.tx[j - 1], sl.ty[j - 1] end
            sl.tx[1], sl.ty[1] = x, y
            if sl.n < TAIL then
                sl.n = sl.n + 1
                if sl.n == 1 then for j = 2, TAIL do sl.tx[j], sl.ty[j] = x, y end end
            end
            for j = 2, TAIL do
                local k = (j - 1) / TAIL
                local w = (13 - 9 * k) * S
                fx.rect(sl.tail[j], sl.tx[j], sl.ty[j], w, w, 0, 1)
                sl.tail[j]:SetVertexColor(0.65, 0.3, 1, (1 - k) * 0.55 * I); sl.tail[j]:Show()
            end
            sl.tail[1]:Hide()
            local gs = (22 + 6 * pulse) * S * (0.8 + 0.3 * near)
            fx.rect(sl.glow, x, y, gs, gs, 0, 1); sl.glow:SetVertexColor(0.7, 0.3, 1, (0.6 + 0.3 * near) * I); sl.glow:Show()
            local hs = (13 + 3 * pulse) * S * (0.8 + 0.3 * near)
            fx.rect(sl.hot, x, y, hs, hs, cos(t * 3 + i), sin(t * 3 + i)); sl.hot:SetVertexColor(1, 0.85, 1, (0.7 + 0.3 * near) * I); sl.hot:Show()
        end
    end

    -- the Shadow Bolts: a dark heart in a violet glow, a tail of shadow behind
    for _, b in ipairs(bolts) do
        if b.age < b.life then
            b.age = b.age + dt
            local k = min(1, b.age / b.life)
            if k >= 1 then b.core:Hide(); b.dark:Hide() else
                local d = 700 * S * b.age * (1 - 0.3 * k)
                local hx, hy = b.x + b.ux * d, b.y + b.uy * d
                local al = (1 - k) ^ 1.2 * I
                local big = (b.p > 1) and 1.5 or 1
                local sl = min(d, 90 * S * big)
                stroke(fx, hx - b.ux * sl, hy - b.uy * sl, hx, hy, 16 * S * big, 0.55, 0.12, 0.9, 0.55 * al)
                stroke(fx, hx - b.ux * sl * 0.6, hy - b.uy * sl * 0.6, hx, hy, 5 * S * big, 0.85, 0.6, 1, 0.7 * al)
                local cs = (30 + 6 * sin(t * 30)) * S * big
                fx.rect(b.core, hx, hy, cs, cs, 0, 1); b.core:SetVertexColor(0.7, 0.3, 1, al); b.core:Show()
                fx.rect(b.dark, hx, hy, cs * 0.5, cs * 0.5, 0, 1); b.dark:SetVertexColor(0.08, 0, 0.12, 0.9 * al); b.dark:Show()
            end
        end
    end

    -- Shadow Bolt: a dark ring bursts out, a spurt of fel flame stands up
    if burstT < 0.45 then
        burstT = burstT + dt
        local k = min(1, burstT / 0.42)
        local out = 1 - (1 - k) ^ 2
        fx.disc(burstRing, sx, sy, (30 + 170 * out * burstP) * S, 1, 0, 1)
        burstRing:SetVertexColor(0.22, 0.02, 0.32, (1 - k) * 0.85 * I); burstRing:Show()
        local h = (80 + 40 * burstP) * S * (0.6 + 0.4 * out)
        flame(fx, burst, 4 + k * 20, sx, sy - 6 * S, h * 0.9, h, 0, 1)
        burst:SetVertexColor(1, 1, 1, (1 - k) * I); burst:Show()
    else
        burst:Hide(); burstRing:Hide()
    end
    for _, w in ipairs(wisps) do
        if w.age < w.life then
            w.age = w.age + dt
            local k = w.age / w.life
            if k >= 1 then w.tex:Hide() else
                w.vx, w.vy = w.vx * (1 - min(1, dt * 3.5)), w.vy * (1 - min(1, dt * 3.5))
                w.x, w.y, w.ang = w.x + w.vx * dt, w.y + w.vy * dt, w.ang + w.spin * dt
                fx.disc(w.tex, w.x, w.y, w.s0 + (w.s1 - w.s0) * (1 - (1 - k) ^ 2), cos(w.ang), sin(w.ang), 1)
                w.tex:SetVertexColor(0.16, 0.02, 0.24, min(1, k / 0.1) * (1 - k) * 0.6 * I); w.tex:Show()
            end
        end
    end

    -- motes: fel sparks rise off the flame; violet souls are drawn in while a button is held
    moteIn = moteIn - dt * (4 + 6 * moveF)
    while moteIn <= 0 do
        moteIn = moteIn + 1
        mote(sx + rnd(-8, 8) * S, sy + rnd(4, 20) * S, rnd(-14, 14) * S - fx.vx * 0.04, rnd(30, 60) * S, rnd(4, 7), rnd(0.4, 0.8), 0.5, 1, 0.25, false)
    end
    if ch > 0.05 then
        drainIn = drainIn - dt * 26 * ch
        while drainIn <= 0 do
            drainIn = drainIn + 1
            local a, r = rnd(0, 2 * pi), rnd(70, 110) * S
            mote(sx + cos(a) * r, sy + sin(a) * r, 0, 0, rnd(7, 11), rnd(0.45, 0.6), 0.75, 0.3, 1, true)
        end
    end
    for _, m in ipairs(motes) do
        if m.age < m.life then
            m.age = m.age + dt
            local k = m.age / m.life
            if k >= 1 then m.tex:Hide() else
                if m.pull then
                    -- drawn to the cursor along a curl
                    local dx, dy = sx - m.x, sy - m.y
                    local f = min(1, dt * (3 + 9 * k))
                    m.x, m.y = m.x + (dx - dy * 0.35) * f, m.y + (dy + dx * 0.35) * f
                else
                    m.vx = m.vx * (1 - min(1, dt * 2.6))
                    m.vy = m.vy + (35 * S - m.vy) * min(1, dt * 2)
                    m.x, m.y = m.x + (m.vx + 8 * S * sin(t * 6 + m.ph)) * dt, m.y + m.vy * dt
                end
                local w = m.size * S * (0.75 + 0.4 * sin(t * 17 + m.ph)) * (1 - 0.3 * k)
                fx.rect(m.tex, m.x, m.y, w, w, 0, 1)
                m.tex:SetVertexColor(m.r, m.g, m.b, min(1, k / 0.12) * (1 - k) * I); m.tex:Show()
            end
        end
    end
    for i = used + 1, MAX_BEAM do beams[i]:Hide() end
end
