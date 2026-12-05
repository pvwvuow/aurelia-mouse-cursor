local ADDON, ns = ...

-- Fire Mage. No rune circle: the cursor is a living flame.
--   a flame burning on the cursor; the dot at its white-hot root is the exact point a click lands on  (Fireball)
--   it leans back like a comet when it is moved                                                       (Pyroblast)
--   a band of fire is laid on the cursor's path. It flows, rises, cools from white to red, tears apart and goes out (Flamestrike, Ignite)
--   flames keep licking up out of that band, and embers fly from it                                   (Hot Streak)
--   a click is a Fire Blast: a flash, a ring of flames thrown out all the way round and a shower of embers;
--   while a button is held the flame on the cursor burns taller and hotter                            (Fire Blast, Combustion)
-- Every flame is a moving picture: a flip-book of 32 frames of fire burning, drawn as light, so flames that
-- overlap melt into one fire. Sizes are screen units at scale 1.

local sin, cos, sqrt, random, pi = math.sin, math.cos, math.sqrt, math.random, math.pi
local min, max, floor = math.min, math.max, math.floor
local FX = ns.fx

local FRAMES, FPS = 32, 26
local MAX_FLAME, MAX_EMBER = 50, 30

local L = { key = "fire", name = "Fire" , liveAware = true }
ns.AddLook(L, "MAGE", 63)
-- what the player can switch off, one by one (the settings window lists them)
L.parts = { { "flame", "Flame on the cursor" }, { "trail", "Fire on the path" }, { "flames", "Flames that lick up" }, { "embers", "Embers" } }
-- the game's own fire: the swirling fire of a Fire Blast on its way, with its own trail of flame
L.live = { { id = 166159 } }

local shadow, glow, hot, dot, trail
local head, flames, embers = {}, {}, {}
local sx, sy = 0, 0                  -- root of the flame: exactly the cursor's click point
local leanX, leanY = 0, 1            -- which way the flame on the cursor points
local moveF, flameAcc, headIn, emberIn, flash = 0, 0, 0, 0.2, 0

local function rnd(a, b) return a + (b - a) * random() end

function L.Init(fx)
    shadow = fx.new("BACKGROUND", -8, "soft", "BLEND")
    glow   = fx.new("BACKGROUND", -6, "soft", "ADD")
    fx.part("trail")
    trail  = fx.newTrail({ tex = "fire_trail", blend = "ADD", layer = "BACKGROUND", sub = -4, time = 0.30, long = 150, width = 34, tile = 130,
                           head = 12, nose = 0.3, sag = -75, widen = 0.5, taper = 0.55, segs = 22, scroll = 95,
                           glow = { 1, 0.36, 0.04, 0.42, 2.4 } })
    -- fire_flip holds 32 frames of one flame burning, eight across and four down, its root at the bottom middle of each frame
    fx.part("flames")
    for i = 1, MAX_FLAME do flames[i] = { tex = fx.new("ARTWORK", 0, "fire_flip", "ADD"), life = 0, age = 1 } end
    fx.part("flame")
    for i = 1, 3 do head[i] = { tex = fx.new("ARTWORK", 2, "fire_flip", "ADD"), h = 74 - 14 * i, off = 11 * i, sway = 1.3 * i } end
    hot = fx.new("ARTWORK", 3, "soft", "ADD")
    fx.part("embers")
    for i = 1, MAX_EMBER do embers[i] = { tex = fx.new("OVERLAY", 1, "soft", "ADD"), life = 0, age = 1 } end
    fx.part()
    dot = fx.new("OVERLAY", 7, "fire_dot", "BLEND")
end

function L.Reset(fx)
    sx, sy = fx.cx, fx.cy
    leanX, leanY, moveF, flameAcc, headIn, emberIn, flash = 0, 1, 0, 0, 0, 0.2, 0
    trail:Hide()
    for _, o in ipairs(flames) do o.age, o.life = 1, 0; o.tex:Hide() end
    for _, o in ipairs(embers) do o.age, o.life = 1, 0; o.tex:Hide() end
end

local function free(list)                -- 1.2.1: a pool whose part is switched off makes nothing
    if ns.PoolOff(list) then return end
    for _, o in ipairs(list) do if o.age >= o.life then return o end end
end
-- One flame: rooted at (x, y), `h` tall, pointing along (ux, uy). It drifts with (vx, vy) while it burns out.
local function addFlame(x, y, vx, vy, ux, uy, h, life)
    local f = free(flames)
    if not f then return end
    f.x, f.y, f.vx, f.vy, f.ux, f.uy, f.h, f.life, f.age, f.off = x, y, vx, vy, ux, uy, h, life, 0, random(0, FRAMES - 1)
    f.tex:Show()
end
local function addEmber(x, y, vx, vy)
    local e = free(embers)
    if not e then return end
    e.x, e.y, e.vx, e.vy, e.size, e.life, e.age, e.ph = x, y, vx, vy, rnd(3, 5.5), rnd(0.5, 1.0), 0, rnd(0, 6.28)
    e.tex:Show()
end
-- draws frame `n` of the flip-book as a flame rooted at (x, y)
local function flame(fx, tx, n, x, y, w, h, ux, uy)
    FX.cell(tx, floor(n) % FRAMES, 8, 4)
    fx.rect(tx, x + ux * h * 0.43, y + uy * h * 0.43, w, h, ux, uy)      -- the root is 7% above the frame's lower edge
end

-- A click. `power` is 1, or more for the click that ends a long hold.
function L.Click(fx, power)
    if fx.live then return end
    local S = fx.scale
    flash = min(1.3, power)
    for i = 1, 11 do                             -- a ring of flames, each pointing away from the cursor
        local th = (i + rnd(-0.35, 0.35)) * 2 * pi / 11
        local cx, cy = cos(th), sin(th)
        local v = rnd(110, 200) * S * power
        addFlame(sx + cx * 8 * S, sy + cy * 8 * S, cx * v, cy * v, cx, cy, rnd(30, 44) * power, rnd(0.3, 0.46))
    end
    for _ = 1, 9 do                              -- and a shower of embers
        local th, v = rnd(0, 2 * pi), rnd(140, 330) * S * power
        addEmber(sx, sy, cos(th) * v, sin(th) * v + 60 * S)
    end
end

function L.Update(fx, dt)
    local S, I, t = fx.scale, fx.intensity, fx.t

    sx, sy = fx.cx, fx.cy
    local ds = max(7, 8 * S)
    fx.rect(dot, sx, sy, ds, ds, 0, 1)
    dot:SetVertexColor(1, 1, 1, 1); dot:Show()
    if fx.live then return end                   -- the game's own fire burns here: only the click point is drawn
    moveF = moveF + (min(fx.speed / 800, 1) - moveF) * min(1, dt * 6)

    local flick = 0.5 + 0.3 * sin(t * 9.1) + 0.2 * sin(t * 23.7 + 1)
    local ch = fx.charge
    flash = flash * max(0, 1 - dt * 5)
    fx.disc(shadow, sx, sy, 70 * S, 1, 0, 1)
    shadow:SetVertexColor(0.05, 0.01, 0, 0.35 * I); shadow:Show()
    fx.disc(glow, sx, sy, (96 + 14 * flick + 26 * ch + 60 * flash) * S, 1, 0, 1)
    glow:SetVertexColor(1, 0.40, 0.06, min(1, 0.34 + 0.14 * flick + 0.22 * ch + 0.4 * flash) * I); glow:Show()
    fx.disc(hot, sx, sy, (20 + 3 * flick + 8 * ch + 26 * flash) * S, 1, 0, 1)
    hot:SetVertexColor(1, 0.88, 0.55, 0.95 * I); hot:Show()

    -- the flame on the cursor points up at rest and is swept back while it moves
    local gx, gy = 0, 1 - 0.8 * moveF
    if fx.speed > 1 then gx, gy = gx - fx.vx / fx.speed * moveF * 1.5, gy - fx.vy / fx.speed * moveF * 1.5 end
    local q = min(1, dt * 10)
    leanX, leanY = leanX + (gx - leanX) * q, leanY + (gy - leanY) * q
    local ll = sqrt(leanX * leanX + leanY * leanY)
    local ux, uy = 0, 1
    if ll > 0.01 then ux, uy = leanX / ll, leanY / ll end
    if not L.off.flame then                   -- 1.2.1: not even worked out while off
        for i, h in ipairs(head) do
            local o = 0.10 * sin(t * (2.1 + 0.7 * i) + h.sway)
            local co, so = cos(o), sin(o)
            local hx, hy = ux * co - uy * so, ux * so + uy * co
            local hh = h.h * S * (1 + 0.35 * moveF + 0.6 * ch + 0.25 * flash)
            flame(fx, h.tex, t * FPS + h.off, sx - hx * 5 * S, sy - hy * 5 * S, hh * 0.9, hh, hx, hy)
            h.tex:SetVertexColor(1, 1, 1, I); h.tex:Show()
        end
    end
    headIn = headIn - dt
    if headIn <= 0 then                           -- tongues of flame keep breaking loose from it
        headIn = rnd(0.07, 0.13)
        local up = rnd(14, 26) * S                -- they leave from the upper half of the flame, not from beside it
        addFlame(sx + ux * up + rnd(-3, 3) * S, sy + uy * up, ux * rnd(40, 75) * S - fx.vx * 0.04, uy * rnd(40, 75) * S - fx.vy * 0.04, ux, uy, rnd(20, 28), rnd(0.3, 0.45))
    end

    -- the band of fire on the path, and the flames that lick up out of it
    trail:Update()
    local n = trail.n
    if n >= 3 and trail.len > 14 * S then
        flameAcc = flameAcc + 52 * min(1, trail.len / (110 * S)) * dt
        while flameAcc >= 1 do
            flameAcc = flameAcc - 1
            local j = 1 + floor(random() ^ 1.4 * (n - 1))        -- more of them near the cursor, where the band is hottest
            local young = 1 - j / n
            local lean = rnd(-0.3, 0.3)
            addFlame(trail.x[j] + rnd(-4, 4) * S, trail.y[j] - 5 * S, rnd(-10, 10) * S, rnd(20, 55) * S, sin(lean), cos(lean),
                     rnd(22, 32) + 14 * young, rnd(0.35, 0.6))
            if random() < 0.22 then addEmber(trail.x[j], trail.y[j], rnd(-40, 40) * S - fx.vx * 0.06, rnd(30, 110) * S) end
        end
    end
    for _, f in ipairs(flames) do
        if f.age < f.life then
            f.age = f.age + dt
            local k = f.age / f.life
            if k >= 1 then
                f.tex:Hide()
            else
                f.vx = f.vx * (1 - min(1, dt * 3))
                f.x, f.y = f.x + f.vx * dt, f.y + f.vy * dt
                local h = f.h * S * (0.55 + 0.45 * min(1, k / 0.2)) * (1 - 0.35 * k)
                flame(fx, f.tex, f.age * FPS + f.off, f.x, f.y, h * 0.9, h, f.ux, f.uy)
                f.tex:SetVertexColor(1, 1 - 0.35 * k, 1 - 0.6 * k, 0.9 * min(1, k / 0.12) * (1 - k) ^ 1.7 * I)     -- it cools as it dies
            end
        end
    end

    emberIn = emberIn - dt * (1 + 5 * ch)
    if emberIn <= 0 then
        emberIn = rnd(0.14, 0.32)
        addEmber(sx + rnd(-8, 8) * S, sy + rnd(4, 18) * S, rnd(-30, 30) * S - fx.vx * 0.1, rnd(50, 120) * S - fx.vy * 0.1)
    end
    for _, e in ipairs(embers) do
        if e.age < e.life then
            e.age = e.age + dt
            local k = e.age / e.life
            if k >= 1 then
                e.tex:Hide()
            else
                e.vx = e.vx * (1 - min(1, dt * 1.5))
                e.vy = e.vy + (30 * S - e.vy) * min(1, dt * 1.6)
                e.x, e.y = e.x + e.vx * dt, e.y + e.vy * dt
                local w = e.size * S * (1 - 0.5 * k) * (0.8 + 0.4 * sin(t * 31 + e.ph))
                fx.rect(e.tex, e.x + 3 * S * sin(t * 5 + e.ph), e.y, w, w, 0, 1)
                e.tex:SetVertexColor(1, 0.72 - 0.3 * k, 0.25 - 0.2 * k, min(1, k / 0.08) * (1 - k) ^ 0.7 * I)
            end
        end
    end
end
