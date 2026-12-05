local ADDON, ns = ...

-- Unholy Death Knight. Every piece comes from the spec:
--   a plague-green rune circle with hooked bone claws that stands in for the cursor
--   a dot in its middle: the exact point a click lands on
--   a swarm of small plague flies that circles the cursor and streams after it   (Unholy Blight)
--   murky miasma that comes off the flies and hangs where they have been         (Outbreak)
--   pustules that swell on the ring and burst into a smear of filth              (Festering Wound)
--   sludge flung off the circle when it moves, and dripping from it when it rests (Death and Decay, Epidemic)
--   a few dull spores shed by the flies                                          (Virulent Plague)
--   a click bursts it: every pustule on the ring pops, sludge is flung all the way round, a ring of rot goes out
--   and the swarm is blown apart, then gathers again; while a button is held the circle spins up, the flies
--   race and the pustules come faster                                           (Festering Strike, Scourge Strike)
-- Nothing here is laid on the cursor's path: every fly is a small creature with its own pace, so the swarm
-- strings out behind a fast cursor and gathers again when it rests.
-- Sizes are screen units at scale 1.

local sin, cos, sqrt, random, pi = math.sin, math.cos, math.sqrt, math.random, math.pi
local min, max = math.min, math.max
local FX = ns.fx

local RADIUS = 24                    -- radius of the circle's outer ring
local CIRCLE = 2 * RADIUS / 0.72     -- the picture is bigger than the ring: the claws stick out
local POP    = 0.22                  -- seconds a burst pustule's ring lasts
local FLIES, MAX_SPORE, MAX_BUBBLE, MAX_HAZE, MAX_GLOB, MAX_SPLAT = 10, 10, 6, 18, 26, 8

local L = { key = "unholy", name = "Unholy" , liveAware = true }
ns.AddLook(L, "DEATHKNIGHT", 252)
-- what the player can switch off, one by one (the settings window lists them)
L.parts = { { "circle", "Rune circle" }, { "flies", "Plague flies" }, { "haze", "Miasma" }, { "bubbles", "Pustules" }, { "slime", "Sludge" }, { "wave", "Ring of rot on a click" } }
-- the game's own plague cloud under the circle. With it the drawn swarm and slime are left out.
L.live = { { id = 240902 } }

local shadow, glow, circle, circleHot, dot, wave
local haze, flies, spores, bubbles, globs, splats = {}, {}, {}, {}, {}, {}
local sx, sy = 0, 0                  -- centre of the circle: exactly the cursor's click point
local bubbleIn, moveF, hazeIn, hazeFly, globAcc, dripIn = 0.5, 0, 0, 0, 0, 0.6
local spin, flash, waveAge, wavePower = 0, 0, 9, 1

local function rnd(a, b) return a + (b - a) * random() end

function L.Init(fx)
    shadow = fx.new("BACKGROUND", -8, "soft", "BLEND")
    -- mist holds four painted puffs of vapour, two by two
    fx.part("haze")
    for i = 1, MAX_HAZE do haze[i] = { tex = fx.new("BACKGROUND", -7, "mist", "BLEND"), life = 0, age = 1 } end
    fx.part()
    glow      = fx.new("BACKGROUND", -6, "soft", "ADD")
    fx.part("circle")
    circle    = fx.new("BACKGROUND", -4, "unholy_circle", "BLEND")
    circleHot = fx.new("BACKGROUND", -3, "unholy_circle", "ADD")
    fx.part("wave")
    wave      = fx.new("BACKGROUND", -2, "ring", "ADD")
    -- unholy_slime holds four pictures, two by two: 0 splat, 1 smeared splat, 2 falling drop (thin end up), 3 glob
    fx.part("slime")
    for i = 1, MAX_SPLAT do splats[i] = { tex = fx.new("ARTWORK", 0, "unholy_slime", "BLEND"), life = 0, age = 1 } end
    for i = 1, MAX_GLOB do globs[i] = { tex = fx.new("ARTWORK", 1, "unholy_slime", "BLEND"), life = 0, age = 1 } end
    fx.part("flies")
    for i = 1, MAX_SPORE do spores[i] = { tex = fx.new("ARTWORK", 1, "soft", "ADD"), life = 0, age = 1 } end
    fx.part("bubbles")
    for i = 1, MAX_BUBBLE do
        bubbles[i] = { tex = fx.new("OVERLAY", 1, "unholy_bubble", "BLEND"), pop = fx.new("OVERLAY", 1, "ring", "ADD"), age = 9, life = 1 }
    end
    fx.part("flies")
    for i = 1, FLIES do
        -- unholy_fly holds two pictures side by side: the body (head up) and the pair of wings
        local f = { glow = fx.new("ARTWORK", 2, "soft", "ADD"),
                    body = fx.new("OVERLAY", 2, "unholy_fly", "BLEND"),
                    wings = fx.new("OVERLAY", 3, "unholy_fly", "BLEND"),
                    r = 27 + 5 * ((i * 7) % 5),                                  -- how far out it circles
                    w = ((i % 2 == 0) and 1 or -1) * (1.9 + 0.4 * ((i * 3) % 4)),  -- how fast, and which way round
                    th = i * 2.4, ph = i * 1.7,
                    om = 9 + ((i * 5) % 7) * 1.4,                                -- how keenly it keeps up with the cursor
                    size = 5 + (i % 3) * 0.8, flap = 38 + (i % 4) * 4,           -- small: a swarm of gnats, not ten wasps
                    x = 0, y = 0, vx = 0, vy = 0, ux = 0, uy = 1, sporeIn = 0.2 * i }
        fx.cell(f.body, 0, 2, 1)
        fx.cell(f.wings, 1, 2, 1)
        flies[i] = f
    end
    fx.part()
    dot = fx.new("OVERLAY", 7, "unholy_dot", "BLEND")     -- above everything, the flies included
end

function L.Reset(fx)
    local S = fx.scale
    sx, sy = fx.cx, fx.cy
    moveF, bubbleIn, hazeIn, globAcc, dripIn = 0, 0.5, 0, 0, 0.6
    flash, waveAge = 0, 9
    wave:Hide()
    for _, f in ipairs(flies) do                 -- the swarm starts gathered round the cursor
        f.x, f.y = sx + f.r * S * cos(f.th), sy + f.r * S * 0.85 * sin(f.th)
        f.vx, f.vy = 0, 0
        local d = (f.w > 0) and 1 or -1
        f.ux, f.uy = -sin(f.th) * d, cos(f.th) * d
    end
    for _, h in ipairs(haze) do h.age, h.life = 1, 0; h.tex:Hide() end
    for _, s in ipairs(spores) do s.age, s.life = 1, 0; s.tex:Hide() end
    for _, g in ipairs(globs) do g.age, g.life = 1, 0; g.tex:Hide() end
    for _, p in ipairs(splats) do p.age, p.life = 1, 0; p.tex:Hide() end
    for _, b in ipairs(bubbles) do b.age, b.life = 9, 1; b.tex:Hide(); b.pop:Hide() end
end

local function free(list)                -- 1.2.1: a pool whose part is switched off makes nothing
    if ns.PoolOff(list) then return end
    for _, o in ipairs(list) do if o.age >= o.life then return o end end
end
local function addSpore(x, y, vx, vy, size, life)
    local s = free(spores)
    if not s then return end
    s.x, s.y, s.vx, s.vy, s.size, s.life, s.age = x, y, vx, vy, size, life, 0
    s.tex:Show()
end
-- A flying piece of sludge: pic 2 is a drop that falls fat end first, pic 3 a glob that tumbles.
local function addGlob(pic, x, y, vx, vy, size, life)
    local g = free(globs)
    if not g then return end
    g.pic, g.x, g.y, g.vx, g.vy, g.size, g.life, g.age = pic, x, y, vx, vy, size, life, 0
    g.ang, g.spin = rnd(0, 6.28), rnd(-6, 6)
    FX.cell(g.tex, pic, 2, 2)
    g.tex:Show()
end
-- A smear of filth left where a pustule burst. It stays where it landed and slowly runs down.
local function addSplat(x, y, size)
    local p = free(splats)
    if not p then return end
    p.x, p.y, p.size, p.life, p.age, p.ang = x, y, size, rnd(0.9, 1.3), 0, rnd(0, 6.28)
    FX.cell(p.tex, (random() < 0.3) and 0 or 1, 2, 2)
    p.tex:Show()
end

-- A click. `power` is 1, or more for the click that ends a long hold.
function L.Click(fx, power)
    local S = fx.scale
    flash = min(1.3, power)
    waveAge, wavePower = 0, power
    if fx.live then return end                   -- the game's own plague is drawn: the circle alone answers
    for _, b in ipairs(bubbles) do               -- every pustule that is swelling pops now
        if b.age < b.life then b.age = b.life end
    end
    for i = 1, 9 do                              -- sludge flung off the ring, all the way round
        local th = (i + rnd(-0.4, 0.4)) * 2 * pi / 9
        local v = rnd(110, 210) * S * power
        addGlob((random() < 0.5) and 2 or 3, sx + RADIUS * S * cos(th), sy + RADIUS * S * sin(th), cos(th) * v, sin(th) * v + 60 * S, rnd(5, 8.5), rnd(0.45, 0.75))
    end
    for _, f in ipairs(flies) do                 -- the swarm is blown apart; every fly finds its way back
        local dx, dy = f.x - sx, f.y - sy
        local d = sqrt(dx * dx + dy * dy)
        if d < 1 then dx, dy, d = cos(f.th), sin(f.th), 1 end
        local v = rnd(420, 700) * S * power
        f.vx, f.vy = f.vx + dx / d * v, f.vy + dy / d * v
    end
end

function L.Update(fx, dt)
    local S, I, t = fx.scale, fx.intensity, fx.t

    -- the circle is the cursor: no smoothing, no lag. The swarm is what follows.
    sx, sy = fx.cx, fx.cy
    local ds = max(8, 10 * S)                    -- the click point never pulses, dims or gets too small to see
    fx.rect(dot, sx, sy, ds, ds, 0, 1)
    dot:SetVertexColor(1, 1, 1, 1); dot:Show()
    moveF = moveF + (min(fx.speed / 800, 1) - moveF) * min(1, dt * 6)

    -- rot never rests: an uneven, sickly flicker instead of a beat
    local flick = 0.5 + 0.3 * sin(t * 2.1) + 0.2 * sin(t * 6.7 + 1.3)
    local ch = fx.charge
    flash = flash * max(0, 1 - dt * 5)
    fx.disc(shadow, sx, sy, 96 * S, 1, 0, 1)
    shadow:SetVertexColor(0.01, 0.04, 0, 0.5 * I); shadow:Show()
    fx.disc(glow, sx, sy, (84 + 8 * flick + 18 * ch + 34 * flash) * S, 1, 0, 1)
    glow:SetVertexColor(0.30, 0.85, 0.08, min(1, 0.24 + 0.16 * flick + 0.25 * ch + 0.35 * flash) * I); glow:Show()
    spin = spin + dt * (0.34 + 3.2 * ch + 4 * flash)        -- it turns slowly; a held button spins it up, a click kicks it
    local a = spin
    local ca, sa = cos(a), sin(a)
    local size = CIRCLE * S * (1 + 0.05 * ch + 0.10 * flash)
    fx.disc(circle, sx, sy, size, ca, sa, 1)
    circle:SetVertexColor(1, 1, 1, 0.95 * I); circle:Show()
    fx.disc(circleHot, sx, sy, size, ca, sa, 1)
    circleHot:SetVertexColor(0.7, 1, 0.3, min(1, 0.05 + 0.26 * flick + 0.5 * ch + 0.8 * flash) * I); circleHot:Show()
    if waveAge < 0.7 then                        -- the ring of rot a click sends out
        waveAge = waveAge + dt
        local k = min(waveAge / 0.7, 1)
        local e = 1 - (1 - k) * (1 - k)
        fx.disc(wave, sx, sy, 2 * RADIUS * S * (0.95 + 1.9 * wavePower * e) / 0.8, 1, 0, 1)
        wave:SetVertexColor(0.62, 1, 0.22, min(1, 0.8 * wavePower) * (1 - k) * (1 - k) * I)
        if k >= 1 then wave:Hide() else wave:Show() end
    end
    if fx.live then return end                   -- the game's own plague follows the circle

    -- Festering Wound: pustules swell on the turning ring, then burst: a small ring, a smear of filth, two globs
    bubbleIn = bubbleIn - dt * (1 + 4 * ch)
    if bubbleIn <= 0 then
        bubbleIn = rnd(0.3, 0.75)
        for _, b in ipairs(bubbles) do
            if b.age >= b.life + POP then
                b.age, b.life, b.th, b.size, b.r, b.burst = 0, rnd(0.55, 0.9), rnd(0, 2 * pi), rnd(4.5, 7.5), RADIUS * rnd(0.84, 1), false
                b.tex:Show()
                break
            end
        end
    end
    for _, b in ipairs(bubbles) do
        if b.age < b.life + POP then
            b.age = b.age + dt
            local th = b.th + a                  -- it rides the ring
            local bx, by = sx + b.r * S * cos(th), sy + b.r * S * sin(th)
            if b.age < b.life then
                local k = b.age / b.life
                local w = max(0.5, b.size * S * (1 - (1 - k) * (1 - k)) * (1 + 0.08 * sin(t * 17 + b.th)))
                fx.rect(b.tex, bx, by, w, w, 0, 1)
                b.tex:SetVertexColor(1, 1, 1, min(1, k / 0.2) * 0.95 * I)
            else
                if not b.burst then
                    b.burst = true
                    b.tex:Hide(); b.pop:Show()
                    addSplat(bx + 3 * S * cos(th), by + 3 * S * sin(th), rnd(12, 17))
                    for _ = 1, 2 do
                        addGlob(3, bx, by, (rnd(20, 60) * cos(th) + rnd(-20, 20)) * S, (rnd(20, 60) * sin(th) + rnd(0, 30)) * S, rnd(4, 6), rnd(0.45, 0.7))
                    end
                end
                local k = min((b.age - b.life) / POP, 1)
                local w = b.size * S * (1.5 + 1.6 * k) / 0.8
                fx.rect(b.pop, bx, by, w, w, 0, 1)
                b.pop:SetVertexColor(0.7, 1, 0.25, 0.75 * (1 - k) * I)
                if k >= 1 then b.pop:Hide() end
            end
        end
    end
    for _, p in ipairs(splats) do
        if p.age < p.life then
            p.age = p.age + dt
            local k = p.age / p.life
            if k >= 1 then
                p.tex:Hide()
            else
                local g = min(p.age / 0.07, 1)                   -- it lands in an instant, then runs down slowly
                local w = p.size * S * (0.3 + 0.7 * (1 - (1 - g) * (1 - g)))
                fx.rect(p.tex, p.x, p.y - 7 * S * p.age * p.age, w, w, sin(p.ang), cos(p.ang))
                p.tex:SetVertexColor(1, 1, 1, 0.85 * min(1, (1 - k) / 0.6) * I)
            end
        end
    end

    -- sludge: flung off the ring while the cursor moves, dripping from under it while it rests
    globAcc = globAcc + 11 * moveF * dt
    while globAcc >= 1 do
        globAcc = globAcc - 1
        local th = rnd(0, 2 * pi)
        addGlob((random() < 0.6) and 2 or 3, sx + RADIUS * S * cos(th), sy + RADIUS * S * sin(th),
                rnd(-45, 45) * S - fx.vx * 0.13, rnd(-10, 65) * S - fx.vy * 0.13, rnd(5, 8), rnd(0.5, 0.8))
    end
    if moveF < 0.06 then
        dripIn = dripIn - dt
        if dripIn <= 0 then
            dripIn = rnd(0.4, 0.85)
            local dx = rnd(-0.8, 0.8) * RADIUS
            addGlob(2, sx + dx * S, sy - sqrt(RADIUS * RADIUS - dx * dx) * S, 0, -4 * S, rnd(5.5, 7.5), rnd(0.7, 0.95))
        end
    end
    for _, g in ipairs(globs) do
        if g.age < g.life then
            g.age = g.age + dt
            local k = g.age / g.life
            if k >= 1 then
                g.tex:Hide()
            else
                g.vy = g.vy - 300 * S * dt
                g.x, g.y = g.x + g.vx * dt, g.y + g.vy * dt
                local w = g.size * S * min(1, 0.4 + k / 0.12)
                if g.pic == 2 then               -- a drop: its thin end trails, and it stretches as it speeds up
                    local sp = sqrt(g.vx * g.vx + g.vy * g.vy)
                    local ux, uy = 0, 1
                    if sp > 12 * S then ux, uy = -g.vx / sp, -g.vy / sp end
                    fx.rect(g.tex, g.x, g.y, w, w * (1.25 + min(sp / (500 * S), 0.6)), ux, uy)
                else
                    g.ang = g.ang + g.spin * dt
                    fx.rect(g.tex, g.x, g.y, w, w, sin(g.ang), cos(g.ang))
                end
                g.tex:SetVertexColor(1, 1, 1, min(1, (1 - k) / 0.3) * I)
            end
        end
    end

    -- Unholy Blight: the swarm. Every fly circles its own spot near the cursor and is pulled towards it like
    -- a weight on a spring, each with its own strength: the keen ones stay close, the slow ones string out.
    for _, f in ipairs(flies) do
        f.th = f.th + f.w * (1 + 0.6 * moveF + 2.2 * ch) * dt
        local rr = (f.r + 6 * sin(t * 0.9 + f.ph)) * S
        -- the last terms are the buzz: quick, small darts to the side
        local tx = sx + rr * cos(f.th) + (5 * sin(t * 2.3 + f.ph * 2) + 3 * sin(t * 9.1 + f.ph * 5)) * S
        local ty = sy + rr * 0.85 * sin(f.th) + (5 * cos(t * 1.9 + f.ph) + 3 * cos(t * 7.7 + f.ph * 3)) * S
        local k, c = f.om * f.om, 1.5 * f.om
        f.vx = (f.vx + (tx - f.x) * k * dt) / (1 + c * dt)
        f.vy = (f.vy + (ty - f.y) * k * dt) / (1 + c * dt)
        f.x, f.y = f.x + f.vx * dt, f.y + f.vy * dt
        local sp = sqrt(f.vx * f.vx + f.vy * f.vy)
        if sp > 8 * S then                       -- it faces the way it flies, and turns smoothly
            local q = min(1, dt * 12)
            local ux, uy = f.ux + (f.vx / sp - f.ux) * q, f.uy + (f.vy / sp - f.uy) * q
            local n = sqrt(ux * ux + uy * uy)
            if n > 0.001 then f.ux, f.uy = ux / n, uy / n end
        end
        if not L.off.flies then                  -- 1.2.1: off, a fly still moves (the miasma comes off it) but is not drawn
            local w = f.size * S
            fx.rect(f.glow, f.x, f.y, w * 2.4, w * 2.4, 0, 1)
            f.glow:SetVertexColor(0.4, 0.9, 0.1, 0.2 * I); f.glow:Show()
            fx.rect(f.body, f.x, f.y, w, w, f.ux, f.uy)
            f.body:SetVertexColor(1, 1, 1, I); f.body:Show()
            local span = w * 1.9                 -- the wings beat: only their width changes, around the joint
            fx.rect(f.wings, f.x + f.ux * w * 0.16, f.y + f.uy * w * 0.16, span * (0.62 + 0.38 * sin(t * f.flap + f.ph)), span, f.ux, f.uy)
            f.wings:SetVertexColor(1, 1, 1, 0.75 * I); f.wings:Show()
        end
        -- Virulent Plague: now and then it sheds a dull spore
        f.sporeIn = f.sporeIn - dt * (1 + 2 * min(sp / (300 * S), 1))
        if f.sporeIn <= 0 then
            f.sporeIn = rnd(1.0, 2.0)
            addSpore(f.x, f.y, rnd(-6, 6) * S - f.vx * 0.08, -rnd(4, 12) * S - f.vy * 0.08, rnd(2.5, 4), rnd(0.6, 1))
        end
    end
    for _, s in ipairs(spores) do
        if s.age < s.life then
            s.age = s.age + dt
            local k = s.age / s.life
            if k >= 1 then
                s.tex:Hide()
            else
                s.vx = s.vx * (1 - min(1, dt * 2))
                s.vy = s.vy + (-14 * S - s.vy) * min(1, dt * 2)
                s.x, s.y = s.x + s.vx * dt, s.y + s.vy * dt
                local w = s.size * S * (1 - 0.4 * k)
                fx.rect(s.tex, s.x, s.y, w, w, 0, 1)
                s.tex:SetVertexColor(0.66, 0.8, 0.2, min(1, k / 0.1) * (1 - k) * 0.6 * I)
            end
        end
    end

    -- Outbreak: miasma comes off one fly after another, hangs there, swells and thins away. Every other puff
    -- is a muddy brown instead of green, so the cloud looks foul and not like clean coloured fog.
    hazeIn = hazeIn - dt
    if hazeIn <= 0 then
        hazeIn = 0.085
        hazeFly = hazeFly % FLIES + 1
        local f = flies[hazeFly]
        local h = free(haze)
        if h then
            h.x, h.y, h.vx, h.vy = f.x, f.y, f.vx * 0.12 + rnd(-6, 6) * S, f.vy * 0.12 + rnd(-4, 8) * S
            h.s0, h.s1, h.life, h.age = rnd(18, 26) * S, rnd(52, 70) * S, rnd(1.0, 1.4), 0
            h.ang, h.spin, h.mud = rnd(0, 6.28), rnd(-0.6, 0.6), (hazeFly % 2 == 0)
            FX.cell(h.tex, (random() < 0.5) and 0 or 2, 2, 2)
            h.tex:Show()
        end
    end
    for _, h in ipairs(haze) do
        if h.age < h.life then
            h.age = h.age + dt
            local k = h.age / h.life
            if k >= 1 then
                h.tex:Hide()
            else
                local q = min(1, dt * 2)
                h.vx, h.vy = h.vx * (1 - q), h.vy * (1 - q)
                h.x, h.y = h.x + h.vx * dt, h.y + h.vy * dt
                h.ang = h.ang + h.spin * dt
                local w = h.s0 + (h.s1 - h.s0) * (1 - (1 - k) * (1 - k))
                fx.rect(h.tex, h.x, h.y, w, w, sin(h.ang), cos(h.ang))
                local al = 0.55 * min(1, k / 0.15) * (1 - k) ^ 1.3 * I
                if h.mud then h.tex:SetVertexColor(0.36, 0.33, 0.10, al) else h.tex:SetVertexColor(0.30, 0.56, 0.09, al) end
            end
        end
    end
end
