local ADDON, ns = ...

-- Blood Death Knight. Every piece comes from the spec:
--   a blood-red rune circle that stands in for the cursor    (Death and Decay)
--   a dot in its middle: the exact point a click lands on
--   blood left hanging in the air along the cursor's path    (Death Strike)
--   a slow double heartbeat that pumps the light             (Heart Strike, Vampiric Blood)
--   runes drifting up out of the circle, and blood dripping from it
--   a click is a heartbeat you can see: the circle flares, the two soft waves of a beat go out and blood is flung off the ring
--   while a button is held the circle spins up and burns brighter, and its runes burn off faster   (Blood Boil, Dancing Rune Weapon)
-- Sizes are screen units at scale 1.

local sin, cos, sqrt, exp, random, pi = math.sin, math.cos, math.sqrt, math.exp, math.random, math.pi
local min, max, floor = math.min, math.max, math.floor

local CIRCLE  = 58           -- size of the rune circle picture (it faces the screen, flat)
local RADIUS  = 24           -- radius of its outer ring
local BEAT    = 1.15         -- seconds per heartbeat
local MAX_DROP, MAX_GLYPH, MAX_PULSE = 36, 10, 4

local L = { key = "blood", name = "Blood" }
ns.AddLook(L, "DEATHKNIGHT", 250)
-- what the player can switch off, one by one (the settings window lists them)
L.parts = { { "circle", "Rune circle" }, { "trail", "Blood on the path" }, { "drops", "Dripping blood" }, { "glyphs", "Rising runes" }, { "pulse", "Heartbeat on a click" } }
ns.AddLook(L, "DEATHKNIGHT", "default")          -- clients without specializations

local shadow, glow, circle, circleHot, dot
local pulses, drops, glyphs = {}, {}, {}
local trail
local sx, sy = 0, 0                              -- centre of the circle: exactly the cursor's click point
local dripIn, glyphAcc, dropAcc, spin, flash = 1, 0, 0, 0, 0

local function rnd(a, b) return a + (b - a) * random() end
local function heartbeat(t)                      -- 0..1, a strong beat and a softer one right after
    local p = (t % BEAT) / BEAT
    local a, b, c = p / 0.06, (p - 1) / 0.06, (p - 0.22) / 0.07
    return exp(-a * a) + exp(-b * b) + 0.55 * exp(-c * c)
end

function L.Init(fx)
    shadow    = fx.new("BACKGROUND", -8, "soft", "BLEND")
    glow      = fx.new("BACKGROUND", -6, "soft", "ADD")
    fx.part("circle")
    circle    = fx.new("BACKGROUND", -4, "blood_circle", "BLEND")
    circleHot = fx.new("BACKGROUND", -3, "blood_circle", "ADD")
    fx.part("pulse")
    for i = 1, MAX_PULSE do pulses[i] = { tex = fx.new("BACKGROUND", -2, "ring", "ADD"), age = 9, life = 1, power = 0 } end
    fx.part("trail")
    trail = fx.newTrail({ tex = "blood_trail", time = 0.24, long = 130, width = 26, tile = 96, head = 14, sag = 130, widen = 0, taper = 0.84, segs = 24,
                          glow = { 0.9, 0.04, 0.07, 0.30, 2.3 } })
    fx.part("drops")
    for i = 1, MAX_DROP do drops[i] = { tex = fx.new("ARTWORK", 2, "blood_drop", "BLEND"), life = 0, age = 1 } end
    fx.part("glyphs")
    for i = 1, MAX_GLYPH do glyphs[i] = { tex = fx.new("OVERLAY", 4, "blood_glyphs", "ADD"), life = 0, age = 1 } end
    fx.part()
    dot = fx.new("OVERLAY", 7, "dot", "BLEND")       -- above everything, the blood included
end

function L.Reset(fx)
    sx, sy = fx.cx, fx.cy
    dripIn, flash = 0.8, 0
    trail:Hide()
    for _, d in ipairs(drops) do d.age, d.life = 1, 0; d.tex:Hide() end
    for _, g in ipairs(glyphs) do g.age, g.life = 1, 0; g.tex:Hide() end
    for _, p in ipairs(pulses) do p.age = 9; p.tex:Hide() end
end

local function free(list)                -- 1.2.1: a pool whose part is switched off makes nothing
    if ns.PoolOff(list) then return end
    for _, o in ipairs(list) do if o.age >= o.life then return o end end
end
local function addDrop(x, y, vx, vy, size, life)
    local d = free(drops)
    if not d then return end
    d.x, d.y, d.vx, d.vy, d.size, d.life, d.age = x, y, vx, vy, size, life, 0
    d.tex:Show()
end
-- A wave: a ring that goes out from the circle. `wait` seconds pass before it starts.
local function addPulse(power, wait)
    for _, p in ipairs(pulses) do
        if p.age >= p.life then p.age, p.life, p.power = -wait, 0.8, power; p.tex:Show(); return end
    end
end

-- A click. `power` is 1, or more for the click that ends a long hold.
function L.Click(fx, power)
    local S = fx.scale
    flash = min(1.3, power)
    addPulse(1, 0); addPulse(0.55, 0.25)                     -- the two waves of a heartbeat: small and soft, the same for every click
    for _ = 1, 9 do                                          -- blood flung off the ring, all the way round
        local th, v = rnd(0, 2 * pi), rnd(90, 190) * S * power
        addDrop(sx + RADIUS * S * cos(th), sy + RADIUS * S * sin(th), cos(th) * v, sin(th) * v + 70 * S, rnd(5.5, 9), rnd(0.4, 0.7))
    end
end

function L.Update(fx, dt)
    local S, I, t = fx.scale, fx.intensity, fx.t

    -- the circle is the cursor: no smoothing, no lag. The blood stays behind where the cursor has been.
    sx, sy = fx.cx, fx.cy
    local ds = max(8, 10 * S)                    -- the click point never pulses, dims or gets too small to see
    fx.rect(dot, sx, sy, ds, ds, 0, 1)
    dot:SetVertexColor(1, 1, 1, 1); dot:Show()

    -- heartbeat. It pumps the light; the waves themselves only go out on a click
    local beat = heartbeat(t)
    local ch = fx.charge
    flash = flash * max(0, 1 - dt * 5)

    -- a dark backing so it reads on bright ground, the glow and the turning rune circle
    fx.disc(shadow, sx, sy, 92 * S, 1, 0, 1)
    shadow:SetVertexColor(0.05, 0, 0.01, 0.45 * I); shadow:Show()
    fx.disc(glow, sx, sy, (84 + 16 * beat + 18 * ch + 34 * flash) * S, 1, 0, 1)
    glow:SetVertexColor(0.95, 0.05, 0.08, min(1, 0.36 + 0.28 * beat + 0.25 * ch + 0.35 * flash) * I); glow:Show()
    spin = spin + dt * (0.38 + 3.4 * ch + 4 * flash)        -- it turns slowly; a held button spins it up, a click kicks it
    local ca, sa = cos(spin), sin(spin)
    local size = CIRCLE * S * (1 + 0.035 * beat + 0.05 * ch + 0.10 * flash)
    fx.disc(circle, sx, sy, size, ca, sa, 1)
    circle:SetVertexColor(1, 1, 1, 0.92 * I); circle:Show()
    fx.disc(circleHot, sx, sy, size, ca, sa, 1)
    circleHot:SetVertexColor(1, 0.55, 0.5, min(1, 0.10 + 0.60 * beat + 0.55 * ch + 0.8 * flash) * I); circleHot:Show()
    for _, p in ipairs(pulses) do
        if p.age < p.life then
            p.age = p.age + dt
            local k = min(p.age / p.life, 1)
            if k < 0 then
                p.tex:SetVertexColor(1, 1, 1, 0)                 -- still waiting to start
            else
                local e = 1 - (1 - k) * (1 - k)
                fx.disc(p.tex, sx, sy, 2 * RADIUS * S * (0.95 + 0.75 * e) / 0.8, 1, 0, 1)
                p.tex:SetVertexColor(1, 0.16, 0.16, 0.55 * p.power * (1 - k) * (1 - k) * I)
            end
            if k >= 1 then p.tex:Hide() end
        end
    end

    -- Death Strike: blood is left hanging in the air where the cursor went. It sinks, opens up, thins to
    -- strands and breaks into drops, each bit in its own time and in its own place.
    trail:Update()
    local n = trail.n
    if n >= 4 and trail.len > 20 * S then
        dropAcc = dropAcc + 16 * min(1, trail.len / (90 * S)) * dt
        while dropAcc >= 1 do
            dropAcc = dropAcc - 1
            local j = floor(rnd(0.45, 0.95) * n)
            addDrop(trail.x[j], trail.y[j], rnd(-30, 30) * S - fx.vx * 0.10, rnd(-10, 45) * S - fx.vy * 0.10, rnd(5, 8.5), rnd(0.45, 0.75))
        end
    end

    -- standing still: blood drips from the lower edge of the circle
    if trail.len < 8 * S then
        dripIn = dripIn - dt
        if dripIn <= 0 then
            dripIn = rnd(0.7, 1.5)
            local th = rnd(-2.6, -0.55)
            addDrop(sx + RADIUS * S * cos(th), sy + RADIUS * S * sin(th), 0, -6 * S, rnd(6, 8), rnd(0.6, 0.8))
        end
    end
    for _, d in ipairs(drops) do
        if d.age < d.life then
            d.age = d.age + dt
            local k = d.age / d.life
            if k >= 1 then
                d.tex:Hide()
            else
                d.vy = d.vy - 480 * S * dt
                d.x, d.y = d.x + d.vx * dt, d.y + d.vy * dt
                local sp = sqrt(d.vx * d.vx + d.vy * d.vy)
                local ux, uy = 0, 1
                if sp > 1 then ux, uy = -d.vx / sp, -d.vy / sp end           -- the tail of a drop points back along its fall
                local w = d.size * S * (1 - 0.55 * k)
                fx.rect(d.tex, d.x, d.y, w, w * (1 + min(sp / (240 * S), 1.5)), ux, uy)
                d.tex:SetVertexColor(1, 1, 1, min(1, (1 - k) / 0.3) * I)
            end
        end
    end

    -- runes lift off the ring, drift up and burn away
    glyphAcc = glyphAcc + (1.8 + 7 * ch) * dt
    while glyphAcc >= 1 do
        glyphAcc = glyphAcc - 1
        local g = free(glyphs)
        if g then
            local th = rnd(0.25, pi - 0.25)                          -- from the upper half of the ring
            g.ox, g.oy = RADIUS * cos(th), RADIUS * sin(th)
            g.rise, g.sway, g.ph, g.size, g.life, g.age = rnd(16, 26), rnd(1.5, 3.5), rnd(0, 6.28), rnd(11, 14), rnd(1.1, 1.6), 0
            fx.cell(g.tex, floor(rnd(0, 7.999)), 4, 2)
            g.tex:Show()
        end
    end
    for _, g in ipairs(glyphs) do
        if g.age < g.life then
            g.age = g.age + dt
            local k = g.age / g.life
            if k >= 1 then
                g.tex:Hide()
            else
                local x = sx + (g.ox + g.sway * sin(t * 2.4 + g.ph)) * S
                local y = sy + (g.oy + g.rise * (1 - (1 - k) * (1 - k)) * 1.25) * S
                local gs = g.size * S * (0.75 + 0.5 * k)
                fx.rect(g.tex, x, y, gs, gs, 0, 1)
                g.tex:SetVertexColor(1, 1, 1, 0.9 * min(k / 0.15, 1) * (1 - k) ^ 1.2 * I)
            end
        end
    end
end
