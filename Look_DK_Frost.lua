local ADDON, ns = ...

-- Frost Death Knight. Every piece comes from the spec:
--   an ice-blue rune circle with crystal points that stands in for the cursor
--   a dot in its middle: the exact point a click lands on
--   a slow cold breath that swells the light                              (Pillar of Frost)
--   a click is a blast of cold: the circle flares, a ring of frost goes out with splinters of ice and a
--   burst of vapour; while a button is held the circle spins up and burns colder and brighter (Howling Blast, Frost Strike)
--   cold vapour breathed out along the way, which hangs, swells and thins (Howling Blast)
--   the screen itself freezes along the cursor's path: the glass goes milky with frost, and at once it melts:
--   holes open in the frost, beads of water are left, they run down and dry (Remorseless Winter, Frostscythe)
--   a few splinters of ice in the vapour                                  (Frost Strike, Obliterate)
-- The frost is one strip laid on the path, the way the Blood trail is: it stays where it was drawn and ages there.
-- Sizes are screen units at scale 1.

local sin, cos, sqrt, random, pi = math.sin, math.cos, math.sqrt, math.random, math.pi
local min, max, floor = math.min, math.max, math.floor
local FX = ns.fx

local RADIUS  = 24                   -- radius of the circle's outer ring
local CIRCLE  = 2 * RADIUS / 0.72    -- the picture is bigger than the ring: the crystal points stick out
local BREATH  = 2.8                  -- seconds per breath
local MAX_BIT, MAX_PULSE, MAX_MIST = 16, 3, 64
local MIST_STEP = 9                  -- a new puff of vapour for every so much path
local MIST_RATE = 40                 -- but never more puffs than this in a second

local L = { key = "frost", name = "Frost" , liveAware = true }
ns.AddLook(L, "DEATHKNIGHT", 251)
-- what the player can switch off, one by one (the settings window lists them)
L.parts = { { "circle", "Rune circle" }, { "trail", "Frost on the path" }, { "mist", "Cold vapour" }, { "bits", "Splinters of ice" }, { "pulse", "Ring of frost on a click" } }
-- the game's own frost under the circle. With it the drawn frost strip is left out; circle, breath and vapour stay.
L.live = { { id = 166381 } }

local shadow, glow, circle, circleHot, dot, trail
local pulses, bits, mist = {}, {}, {}
local sx, sy = 0, 0                  -- centre of the circle: exactly the cursor's click point
local moveF, spin, flash = 0, 0, 0
local lastX, lastY, mistDist, mistClock, spillIn = 0, 0, 0, 0, 0

local function rnd(a, b) return a + (b - a) * random() end

function L.Init(fx)
    shadow = fx.new("BACKGROUND", -8, "soft", "BLEND")
    -- frost_trail: the glass frosted over, then with melt holes, then beads of water with a little frost left, then water
    fx.part("trail")
    trail = fx.newTrail({ tex = "frost_trail", layer = "BACKGROUND", sub = -6, time = 0.45, long = 150, width = 56, tile = 170,
                          head = 20, nose = 0.3, sag = 18, widen = 0.12, taper = 0.3, segs = 24 })
    -- mist holds four painted puffs of vapour, two by two. They lie under the circle, so the cursor stays crisp.
    fx.part("mist")
    for i = 1, MAX_MIST do mist[i] = { tex = fx.new("BACKGROUND", -7, "mist", "BLEND"), life = 0, age = 1 } end
    fx.part()
    glow      = fx.new("BACKGROUND", -4, "soft", "ADD")
    fx.part("circle")
    circle    = fx.new("BACKGROUND", -3, "frost_circle", "BLEND")
    circleHot = fx.new("BACKGROUND", -2, "frost_circle", "ADD")
    fx.part("pulse")
    for i = 1, MAX_PULSE do pulses[i] = { tex = fx.new("BACKGROUND", -1, "ring", "ADD"), age = 9, life = 1 } end
    -- frost_bits holds four pictures in a row; only the long shard (1) is used
    fx.part("bits")
    for i = 1, MAX_BIT do bits[i] = { tex = fx.new("ARTWORK", 2, "frost_bits", "BLEND"), life = 0, age = 1 } end
    fx.part()
    dot = fx.new("OVERLAY", 7, "frost_dot", "BLEND")      -- above everything
end

function L.Reset(fx)
    sx, sy = fx.cx, fx.cy
    moveF, flash = 0, 0
    lastX, lastY, mistDist, mistClock, spillIn = sx, sy, 0, 0, 0
    trail:Hide()
    for _, m in ipairs(mist) do m.age, m.life = 1, 0; m.tex:Hide() end
    for _, b in ipairs(bits) do b.age, b.life = 1, 0; b.tex:Hide() end
    for _, p in ipairs(pulses) do p.age = 9; p.tex:Hide() end
end

local function free(list)                -- 1.2.1: a pool whose part is switched off makes nothing
    if ns.PoolOff(list) then return end
    for _, o in ipairs(list) do if o.age >= o.life then return o end end
end
-- A splinter of ice, flying tip first.
local function addBit(x, y, vx, vy, size, life)
    local b = free(bits)
    if not b then return end
    b.x, b.y, b.vx, b.vy, b.size, b.life, b.age = x, y, vx, vy, size, life, 0
    FX.cell(b.tex, 1, 4, 1)
    b.tex:Show()
end
-- One puff of vapour: it starts s0 across, swells to s1 and thins away. `sink` is the speed it settles to.
local function addMist(x, y, vx, vy, sink, s0, s1, life, alpha)
    local m = free(mist)
    if not m then return end
    m.x, m.y, m.vx, m.vy, m.sink, m.s0, m.s1, m.life, m.alpha, m.age = x, y, vx, vy, sink, s0, s1, life, alpha, 0
    m.ang, m.spin = rnd(0, 6.28), rnd(-0.7, 0.7)
    FX.cell(m.tex, (random() < 0.7) and (random() < 0.5 and 0 or 2) or (random() < 0.5 and 1 or 3), 2, 2)     -- mostly the two full puffs
    m.tex:Show()
end
local function addPulse(power)
    for _, p in ipairs(pulses) do
        if p.age >= p.life then p.age, p.life, p.power = 0, 0.75, power; p.tex:Show(); return end
    end
end

-- A click. `power` is 1, or more for the click that ends a long hold.
function L.Click(fx, power)
    local S = fx.scale
    flash = min(1.3, power)
    addPulse(power)
    for i = 1, 7 do                                          -- splinters of ice thrown out all the way round
        local th = (i + rnd(-0.35, 0.35)) * 2 * pi / 7
        local v = rnd(150, 260) * S * power
        addBit(sx + RADIUS * S * cos(th), sy + RADIUS * S * sin(th), cos(th) * v, sin(th) * v + 60 * S, rnd(8, 12), rnd(0.4, 0.6))
    end
    for i = 1, 6 do                                          -- and a burst of vapour that rolls outwards
        local th = (i + rnd(-0.3, 0.3)) * 2 * pi / 6
        addMist(sx + RADIUS * 0.7 * S * cos(th), sy + RADIUS * 0.7 * S * sin(th), cos(th) * 90 * S * power, sin(th) * 90 * S * power, -rnd(4, 10) * S,
                18 * S, rnd(46, 60) * S, rnd(0.6, 0.9), 0.6)
    end
end

function L.Update(fx, dt)
    local S, I, t = fx.scale, fx.intensity, fx.t

    -- the circle is the cursor: no smoothing, no lag. The vapour and the frost are what it leaves behind.
    sx, sy = fx.cx, fx.cy
    local ds = max(8, 10 * S)                    -- the click point never pulses, dims or gets too small to see
    fx.rect(dot, sx, sy, ds, ds, 0, 1)
    dot:SetVertexColor(1, 1, 1, 1); dot:Show()
    moveF = moveF + (min(fx.speed / 800, 1) - moveF) * min(1, dt * 6)

    -- a slow cold breath swells the light; the ring of frost itself only goes out on a click
    local phase = (t % BREATH) / BREATH
    local breath = 0.5 - 0.5 * cos(2 * pi * phase)
    breath = breath * breath
    local ch = fx.charge
    flash = flash * max(0, 1 - dt * 5)

    -- a dark backing so it reads on snow, the glow and the turning rune circle
    fx.disc(shadow, sx, sy, 96 * S, 1, 0, 1)
    shadow:SetVertexColor(0, 0.02, 0.07, 0.45 * I); shadow:Show()
    fx.disc(glow, sx, sy, (88 + 14 * breath + 18 * ch + 34 * flash) * S, 1, 0, 1)
    glow:SetVertexColor(0.25, 0.62, 1, min(1, 0.32 + 0.24 * breath + 0.25 * ch + 0.35 * flash) * I); glow:Show()
    spin = spin - dt * (0.30 + 3.2 * ch + 4 * flash)        -- it turns slowly; a held button spins it up, a click kicks it
    local ca, sa = cos(spin), sin(spin)
    local size = CIRCLE * S * (1 + 0.03 * breath + 0.05 * ch + 0.10 * flash)
    fx.disc(circle, sx, sy, size, ca, sa, 1)
    circle:SetVertexColor(1, 1, 1, 0.94 * I); circle:Show()
    fx.disc(circleHot, sx, sy, size, ca, sa, 1)
    circleHot:SetVertexColor(0.7, 0.9, 1, min(1, 0.08 + 0.42 * breath + 0.5 * ch + 0.8 * flash) * I); circleHot:Show()
    for _, p in ipairs(pulses) do
        if p.age < p.life then
            p.age = p.age + dt
            local k = min(p.age / p.life, 1)
            local e = 1 - (1 - k) * (1 - k)
            fx.disc(p.tex, sx, sy, 2 * RADIUS * S * (0.95 + 2.0 * p.power * e) / 0.8, 1, 0, 1)
            p.tex:SetVertexColor(0.62, 0.88, 1, min(1, 0.85 * p.power) * (1 - k) * (1 - k) * I)
            if k >= 1 then p.tex:Hide() end
        end
    end

    if fx.live then trail:Hide() else trail:Update() end

    local dx, dy = sx - lastX, sy - lastY
    local moved = sqrt(dx * dx + dy * dy)
    
    -- Howling Blast: the moving circle breathes out cold vapour. Each puff is on its own: it hangs where it
    -- was let go, swells, turns slowly, sinks a little and thins away.
    mistClock = min(mistClock + dt, 3 / MIST_RATE)
    mistDist = mistDist + moved
    local step = MIST_STEP * S
    local n = min(floor(mistDist / step), floor(mistClock * MIST_RATE), 3)
    if n > 0 then
        mistDist = min(mistDist - n * step, step)
        mistClock = mistClock - n / MIST_RATE
        -- a fast cursor lets go of fewer, bigger puffs, so the vapour has no holes in it
        local s0 = min(14 * S + fx.speed * 0.035, 44 * S)
        for i = 1, n do
            local k = (i - rnd(0, 1)) / n            -- somewhere on the stretch covered since the last frame
            local x, y = sx - dx * k + rnd(-3, 3) * S, sy - dy * k + rnd(-3, 3) * S
            addMist(x, y, fx.vx * 0.06 + rnd(-9, 9) * S, fx.vy * 0.06 + rnd(-6, 8) * S, -rnd(5, 12) * S,
                    s0, s0 + rnd(22, 30) * S, rnd(0.42, 0.62), 0.62)      -- 0.18: shorter lived, so it does not lie across the screen
            local pick = random()
            if pick < 0.12 then                  -- a splinter of ice
                addBit(x, y, rnd(-55, 55) * S - fx.vx * 0.12, rnd(-10, 60) * S - fx.vy * 0.12, rnd(7, 10), rnd(0.45, 0.7))
            end
        end
    end

    lastX, lastY = sx, sy

    -- standing still: vapour spills off the circle and sinks
    if moveF < 0.06 then
        spillIn = spillIn - dt * (1 + 2 * ch)
        if spillIn <= 0 then
            spillIn = rnd(0.13, 0.2)
            addMist(sx + rnd(-0.9, 0.9) * RADIUS * S, sy - RADIUS * 0.8 * S, rnd(-12, 12) * S, -rnd(4, 10) * S, -rnd(18, 28) * S,
                    16 * S, rnd(38, 50) * S, rnd(1.2, 1.6), 0.62)
        end
    end

    for _, m in ipairs(mist) do
        if m.age < m.life then
            m.age = m.age + dt
            local k = m.age / m.life
            if k >= 1 then
                m.tex:Hide()
            else
                local q = min(1, dt * 2)
                m.vx = m.vx * (1 - q)
                m.vy = m.vy + (m.sink - m.vy) * q
                m.x, m.y = m.x + m.vx * dt, m.y + m.vy * dt
                m.ang = m.ang + m.spin * dt
                local w = m.s0 + (m.s1 - m.s0) * (1 - (1 - k) * (1 - k))
                fx.rect(m.tex, m.x, m.y, w, w, sin(m.ang), cos(m.ang))
                m.tex:SetVertexColor(0.84, 0.94, 1, m.alpha * min(1, k / 0.08) * (1 - k) ^ 1.3 * I)
            end
        end
    end
    for _, b in ipairs(bits) do
        if b.age < b.life then
            b.age = b.age + dt
            local k = b.age / b.life
            if k >= 1 then
                b.tex:Hide()
            else
                b.vy = b.vy - 280 * S * dt
                b.x, b.y = b.x + b.vx * dt, b.y + b.vy * dt
                local ux, uy = 0, 1
                local sp = sqrt(b.vx * b.vx + b.vy * b.vy)
                if sp > 1 then ux, uy = b.vx / sp, b.vy / sp end
                local w = b.size * S * (1 - 0.3 * k)
                fx.rect(b.tex, b.x, b.y, w, w, ux, uy)
                b.tex:SetVertexColor(1, 1, 1, min(1, k / 0.1) * min(1, (1 - k) / 0.35) * I)
            end
        end
    end
end
