local ADDON, ns = ...

-- Frost Mage. No rune circle, no pictures of ice: the cursor is the heart of a small snowstorm, all of it cold light.
--   a snowflake of light turns on the cursor; the dot in its middle is the exact point a click lands on
--   snow whirls round it on a tilted orbit. Every flake keeps up with the cursor at its own pace, so a
--   moving cursor draws the whirl out into a tail, and it winds itself up again at rest          (Blizzard, Frozen Orb)
--   cold pours off the snowflake and sinks, the way the air does over ice: a moving picture, the
--   same flip-book of 32 frames the fire burns with, slowed down and turned to cold light       (Frostbolt)
--   a band of freezing wind is laid on the cursor's path. It flows, sinks, thins and is gone; cold spills
--   down out of it and snow falls from it, swaying                                              (Cone of Cold)
--   a click is a Frost Nova: a flash, splinters of ice light shot out all the way round, and the whirl
--   blown apart; while a button is held the whirl is drawn in and races, and the snowflake spins up  (Frost Nova, Ice Lance)
-- Everything is drawn as light, so pieces that overlap melt into one. Sizes are screen units at scale 1.

local sin, cos, sqrt, random, pi = math.sin, math.cos, math.sqrt, math.random, math.pi
local min, max, floor = math.min, math.max, math.floor
local FX = ns.fx

local FRAMES, FPS = 32, 15           -- the fire's flip-book, played slower: cold does not flicker, it rolls
local FLAKE   = 40                   -- the snowflake on the cursor, tip to tip
local WHIRL, MAX_COLD, MAX_SNOW, MAX_SHARD = 16, 34, 30, 14

local L = { key = "magefrost", name = "Frost (Mage)" , liveAware = true }
ns.AddLook(L, "MAGE", 64)
-- what the player can switch off, one by one (the settings window lists them)
L.parts = { { "flake", "Snowflake" }, { "whirl", "Whirling snow" }, { "cold", "Cold pouring off" }, { "trail", "Freezing wind on the path" }, { "snow", "Falling snow" }, { "shards", "Ice splinters on a click" } }
-- the game's own frost: the cold that gathers in a caster's hand before a Frostbolt
L.live = { { id = 166381 } }
ns.AddLook(L, "MAGE", "default")     -- clients without specializations

local shadow, glow, flake, flakeHot, hot, dot, trail
local head, whirl, colds, snow, shards = {}, {}, {}, {}, {}
local sx, sy = 0, 0                  -- middle of the snowflake: exactly the cursor's click point
local leanX, leanY = 0, -1           -- which way the cold pours off the cursor
local moveF, coldAcc, headIn, snowIn, snowAcc, spin, orbit, flash = 0, 0, 0, 0.2, 0, 0, 0, 0

local function rnd(a, b) return a + (b - a) * random() end

function L.Init(fx)
    shadow = fx.new("BACKGROUND", -8, "soft", "BLEND")
    glow   = fx.new("BACKGROUND", -6, "soft", "ADD")
    fx.part("trail")
    trail  = fx.newTrail({ tex = "magefrost_trail", blend = "ADD", layer = "BACKGROUND", sub = -4, time = 0.32, long = 140, width = 32, tile = 130,
                           head = 12, nose = 0.3, sag = 46, widen = 0.6, taper = 0.5, segs = 22, scroll = 55,
                           glow = { 0.30, 0.62, 1, 0.34, 2.4 } })
    -- magefrost_flip holds 32 frames of cold rolling off, eight across and four down, its root at the bottom middle of each frame
    fx.part("cold")
    for i = 1, MAX_COLD do colds[i] = { tex = fx.new("ARTWORK", 0, "magefrost_flip", "ADD"), life = 0, age = 1 } end
    for i = 1, 3 do head[i] = { tex = fx.new("ARTWORK", 1, "magefrost_flip", "ADD"), h = 62 - 11 * i, off = 11 * i, sway = 1.3 * i } end
    -- magefrost_snow holds four pictures, two by two: 0 snowflake, 1 six-pointed glint, 2 a flake of snow in the air, 3 splinter of ice light (tip up)
    fx.part("whirl")
    for i = 1, WHIRL do
        local w = { back = fx.new("BACKGROUND", -3, "magefrost_snow", "ADD"), front = fx.new("ARTWORK", 4, "magefrost_snow", "ADD"),
                    r = 20 + 5.5 * ((i * 7) % 6),                    -- how far out it circles
                    th = i * 2.4, ph = i * 1.7,
                    om = 8 + ((i * 5) % 7) * 1.7,                    -- how keenly it keeps up with the cursor
                    size = 7 + (i % 4) * 1.6, crisp = (i % 4 == 0),  -- every fourth one is a real little snowflake, and turns
                    x = 0, y = 0, vx = 0, vy = 0 }
        local pic = w.crisp and 0 or 2
        fx.cell(w.back, pic, 2, 2); fx.cell(w.front, pic, 2, 2)
        whirl[i] = w
    end
    fx.part("snow")
    for i = 1, MAX_SNOW do
        local s = { tex = fx.new("ARTWORK", 2, "magefrost_snow", "ADD"), life = 0, age = 1 }
        fx.cell(s.tex, 2, 2, 2)
        snow[i] = s
    end
    fx.part("flake")
    flake    = fx.new("ARTWORK", 5, "magefrost_snow", "ADD")
    flakeHot = fx.new("ARTWORK", 6, "magefrost_snow", "ADD")
    fx.cell(flake, 0, 2, 2); fx.cell(flakeHot, 1, 2, 2)
    hot = fx.new("ARTWORK", 7, "soft", "ADD")
    fx.part("shards")
    for i = 1, MAX_SHARD do
        local s = { tex = fx.new("OVERLAY", 1, "magefrost_snow", "ADD"), life = 0, age = 1 }
        fx.cell(s.tex, 3, 2, 2)
        shards[i] = s
    end
    fx.part()
    dot = fx.new("OVERLAY", 7, "frost_dot", "BLEND")
end

-- where flake w of the whirl wants to be: on a tilted orbit round the cursor. Returns the place and how near it is to the viewer (-1 .. 1).
local function seat(w, S, t, pull)
    local rr = (w.r + 4 * sin(t * 0.9 + w.ph)) * (1 - 0.4 * pull) * S
    local ex, ey = rr * cos(w.th), rr * 0.42 * sin(w.th)
    local tilt = 0.35 * sin(t * 0.31)
    local ct, st = cos(tilt), sin(tilt)
    return sx + ex * ct - ey * st, sy + ex * st + ey * ct, -sin(w.th)
end

function L.Reset(fx)
    sx, sy = fx.cx, fx.cy
    leanX, leanY, moveF, coldAcc, headIn, snowIn, snowAcc, flash = 0, -1, 0, 0, 0, 0.2, 0, 0
    trail:Hide()
    for _, w in ipairs(whirl) do                 -- the whirl starts wound up round the cursor
        w.x, w.y = seat(w, fx.scale, fx.t, 0)
        w.vx, w.vy = 0, 0
        w.back:Hide(); w.front:Hide()
    end
    for _, list in ipairs({ colds, snow, shards }) do
        for _, o in ipairs(list) do o.age, o.life = 1, 0; o.tex:Hide() end
    end
end

local function free(list)                -- 1.2.1: a pool whose part is switched off makes nothing
    if ns.PoolOff(list) then return end
    for _, o in ipairs(list) do if o.age >= o.life then return o end end
end
-- One roll of cold: rooted at (x, y), `h` long, pouring along (ux, uy). It drifts with (vx, vy) while it thins away.
local function addCold(x, y, vx, vy, ux, uy, h, life)
    local f = free(colds)
    if not f then return end
    f.x, f.y, f.vx, f.vy, f.ux, f.uy, f.h, f.life, f.age, f.off = x, y, vx, vy, ux, uy, h, life, 0, random(0, FRAMES - 1)
    f.tex:Show()
end
-- A flake of snow in the air: it falls slowly, swaying, and twinkles.
local function addSnow(x, y, vx, vy, size, life)
    local s = free(snow)
    if not s then return end
    s.x, s.y, s.vx, s.vy, s.size, s.life, s.age, s.ph = x, y, vx, vy, size, life, 0, rnd(0, 6.28)
    s.tex:Show()
end
-- A splinter of ice light, flying tip first.
local function addShard(x, y, vx, vy, len, life)
    local s = free(shards)
    if not s then return end
    s.x, s.y, s.vx, s.vy, s.len, s.life, s.age = x, y, vx, vy, len, life, 0
    s.tex:Show()
end
-- draws frame `n` of the flip-book as cold rooted at (x, y), pouring along (ux, uy)
local function cold(fx, tx, n, x, y, w, h, ux, uy)
    FX.cell(tx, floor(n) % FRAMES, 8, 4)
    fx.rect(tx, x + ux * h * 0.43, y + uy * h * 0.43, w, h, ux, uy)      -- the root is 7% above the frame's lower edge
end

-- A click. `power` is 1, or more for the click that ends a long hold.
function L.Click(fx, power)
    if fx.live then return end
    local S = fx.scale
    flash = min(1.3, power)
    for i = 1, 10 do                             -- splinters of ice light, all the way round
        local th = (i + rnd(-0.3, 0.3)) * 2 * pi / 10
        local v = rnd(300, 430) * S * power
        addShard(sx + cos(th) * 10 * S, sy + sin(th) * 10 * S, cos(th) * v, sin(th) * v, rnd(26, 36) * power, rnd(0.26, 0.38))
    end
    for _, w in ipairs(whirl) do                 -- the whirl is blown apart; every flake finds its way back
        local dx, dy = w.x - sx, w.y - sy
        local d = sqrt(dx * dx + dy * dy)
        if d < 1 then dx, dy, d = cos(w.th), sin(w.th), 1 end
        local v = rnd(380, 620) * S * power
        w.vx, w.vy = w.vx + dx / d * v, w.vy + dy / d * v
    end
    for _ = 1, 8 do                              -- and loose snow is thrown up
        local th, v = rnd(0, 2 * pi), rnd(60, 150) * S * power
        addSnow(sx + cos(th) * 12 * S, sy + sin(th) * 12 * S, cos(th) * v, sin(th) * v + 40 * S, rnd(6, 10), rnd(0.7, 1.1))
    end
end

function L.Update(fx, dt)
    local S, I, t = fx.scale, fx.intensity, fx.t

    sx, sy = fx.cx, fx.cy
    local ds = max(7, 8 * S)
    fx.rect(dot, sx, sy, ds, ds, 0, 1)
    dot:SetVertexColor(1, 1, 1, 1); dot:Show()
    if fx.live then return end                   -- the game's own frost is here: only the click point is drawn
    moveF = moveF + (min(fx.speed / 800, 1) - moveF) * min(1, dt * 6)
    local ch = fx.charge
    flash = flash * max(0, 1 - dt * 5)

    local breath = 0.5 + 0.5 * sin(t * 1.7)
    fx.disc(shadow, sx, sy, 78 * S, 1, 0, 1)
    shadow:SetVertexColor(0, 0.02, 0.08, 0.36 * I); shadow:Show()
    fx.disc(glow, sx, sy, (92 + 10 * breath + 22 * ch + 56 * flash) * S, 1, 0, 1)
    glow:SetVertexColor(0.22, 0.56, 1, min(1, 0.30 + 0.10 * breath + 0.22 * ch + 0.4 * flash) * I); glow:Show()

    -- the cold pours straight down at rest and is swept back while the cursor moves
    local gx, gy = 0, -(1 - 0.8 * moveF)
    if fx.speed > 1 then gx, gy = gx - fx.vx / fx.speed * moveF * 1.5, gy - fx.vy / fx.speed * moveF * 1.5 end
    local q = min(1, dt * 8)
    leanX, leanY = leanX + (gx - leanX) * q, leanY + (gy - leanY) * q
    local ll = sqrt(leanX * leanX + leanY * leanY)
    local ux, uy = 0, -1
    if ll > 0.01 then ux, uy = leanX / ll, leanY / ll end
    if not fx.canBend() then ux, uy = 0, 1 end   -- this client cannot turn pictures: the cold stands up like a pale flame
    if not L.off.cold then                   -- 1.2.1: not even worked out while off
        for i, h in ipairs(head) do
            local o = 0.12 * sin(t * (1.3 + 0.5 * i) + h.sway)
            local co, so = cos(o), sin(o)
            local hx, hy = ux * co - uy * so, ux * so + uy * co
            local hh = h.h * S * (1 + 0.4 * moveF + 0.5 * ch + 0.25 * flash)
            cold(fx, h.tex, t * FPS + h.off, sx - hx * 4 * S, sy - hy * 4 * S, hh * 1.05, hh, hx, hy)
            h.tex:SetVertexColor(1, 1, 1, 0.85 * I); h.tex:Show()
        end
    end
    headIn = headIn - dt
    if headIn <= 0 then                           -- rolls of cold keep breaking loose and sinking away
        headIn = rnd(0.10, 0.17)
        local out = rnd(12, 24) * S
        addCold(sx + ux * out + rnd(-4, 4) * S, sy + uy * out, ux * rnd(26, 50) * S - fx.vx * 0.04, uy * rnd(26, 50) * S - fx.vy * 0.04, ux, uy, rnd(22, 30), rnd(0.45, 0.65))
    end

    -- the snowflake on the cursor: it turns slowly; a held button spins it up, a click kicks it
    spin = spin + dt * (0.45 + 1.2 * moveF + 4.5 * ch + 5 * flash)
    local cs, sn = cos(spin), sin(spin)
    local size = (FLAKE + 3 * breath + 8 * ch + 18 * flash) * S
    fx.disc(flake, sx, sy, size, cs, sn, 1)
    flake:SetVertexColor(1, 1, 1, I); flake:Show()
    local tw = 0.5 + 0.5 * sin(t * 5.3)
    fx.disc(flakeHot, sx, sy, size * (1.25 + 0.15 * tw + 0.5 * flash), cos(-spin * 0.5), sin(-spin * 0.5), 1)
    flakeHot:SetVertexColor(0.8, 0.94, 1, min(1, 0.22 + 0.16 * tw + 0.45 * ch + 0.8 * flash) * I); flakeHot:Show()
    fx.disc(hot, sx, sy, (16 + 3 * breath + 6 * ch + 22 * flash) * S, 1, 0, 1)
    hot:SetVertexColor(0.85, 0.96, 1, 0.9 * I); hot:Show()

    -- Blizzard: the whirl. Every flake circles the cursor on a tilted orbit and is pulled to its place like a
    -- weight on a spring, each with its own strength: the keen ones stay close, the slow ones string out behind.
    orbit = dt * (2.0 + 1.4 * moveF + 6 * ch)
    if not L.off.whirl then                   -- 1.2.1: not even worked out while off
        for i, w in ipairs(whirl) do
            w.th = w.th + orbit * (0.8 + 0.05 * (i % 5))
            local tx, ty, depth = seat(w, S, t, ch)
            local k, c = w.om * w.om, 1.5 * w.om
            w.vx = (w.vx + (tx - w.x) * k * dt) / (1 + c * dt)
            w.vy = (w.vy + (ty - w.y) * k * dt) / (1 + c * dt)
            w.x, w.y = w.x + w.vx * dt, w.y + w.vy * dt
            local tex, other = w.front, w.back
            if depth < 0 then tex, other = w.back, w.front end                   -- the far half of the orbit passes behind the snowflake
            other:Hide()
            local twk = 0.75 + 0.25 * sin(t * 7 + w.ph * 3)
            local ws = w.size * (1 + 0.28 * depth) * (w.crisp and 1.7 or 1.5) * S
            local a = w.crisp and (t * 1.6 + w.ph) or 0
            fx.rect(tex, w.x, w.y, ws, ws, sin(a), cos(a))
            tex:SetVertexColor(0.86, 0.95, 1, (0.72 + 0.28 * depth) * twk * I); tex:Show()
        end
    end

    -- the band of freezing wind on the path, the cold that spills down out of it and the snow that falls from it
    trail:Update()
    local n = trail.n
    if n >= 3 and trail.len > 14 * S then
        local full = min(1, trail.len / (110 * S))
        coldAcc = coldAcc + 30 * full * dt
        while coldAcc >= 1 do
            coldAcc = coldAcc - 1
            local j = 1 + floor(random() ^ 1.4 * (n - 1))        -- more of it near the cursor, where the band is coldest
            local young = 1 - j / n
            local lean = rnd(-0.3, 0.3)
            local dx, dy = sin(lean), -cos(lean)
            if not fx.canBend() then dx, dy = 0, 1 end
            addCold(trail.x[j] + rnd(-4, 4) * S, trail.y[j] + 4 * S, rnd(-8, 8) * S, -rnd(14, 40) * S, dx, dy, rnd(20, 30) + 12 * young, rnd(0.5, 0.8))
        end
        snowAcc = snowAcc + 16 * full * dt
        while snowAcc >= 1 do
            snowAcc = snowAcc - 1
            local j = floor(rnd(0.1, 0.95) * n)
            addSnow(trail.x[j] + rnd(-8, 8) * S, trail.y[j] + rnd(-6, 6) * S, rnd(-14, 14) * S - fx.vx * 0.03, rnd(-10, 14) * S, rnd(5, 9), rnd(0.8, 1.3))
        end
    end
    for _, f in ipairs(colds) do
        if f.age < f.life then
            f.age = f.age + dt
            local k = f.age / f.life
            if k >= 1 then
                f.tex:Hide()
            else
                f.vx = f.vx * (1 - min(1, dt * 3))
                f.x, f.y = f.x + f.vx * dt, f.y + f.vy * dt
                local h = f.h * S * (0.6 + 0.4 * min(1, k / 0.2)) * (1 + 0.35 * k)       -- cold spreads as it thins
                cold(fx, f.tex, f.age * FPS + f.off, f.x, f.y, h * 1.05, h, f.ux, f.uy)
                f.tex:SetVertexColor(1 - 0.3 * k, 1 - 0.12 * k, 1, 0.8 * min(1, k / 0.15) * (1 - k) ^ 1.5 * I)
            end
        end
    end

    -- at rest snow keeps drifting down round the cursor
    snowIn = snowIn - dt * (1 + 4 * ch)
    if snowIn <= 0 then
        snowIn = rnd(0.16, 0.3)
        addSnow(sx + rnd(-34, 34) * S, sy + rnd(-6, 30) * S, rnd(-10, 10) * S - fx.vx * 0.05, rnd(-6, 8) * S - fx.vy * 0.05, rnd(5, 9), rnd(0.9, 1.4))
    end
    for _, s in ipairs(snow) do
        if s.age < s.life then
            s.age = s.age + dt
            local k = s.age / s.life
            if k >= 1 then
                s.tex:Hide()
            else
                s.vx = s.vx * (1 - min(1, dt * 2.2))
                s.vy = s.vy + (-34 * S - s.vy) * min(1, dt * 2.2)            -- whatever threw it, it ends up falling slowly
                s.x, s.y = s.x + s.vx * dt, s.y + s.vy * dt
                local w = s.size * S * (1.5 - 0.4 * k) * (0.85 + 0.3 * sin(t * 9 + s.ph))
                fx.rect(s.tex, s.x + 5 * S * sin(t * 2.6 + s.ph), s.y, w, w, 0, 1)
                s.tex:SetVertexColor(0.82, 0.93, 1, min(1, k / 0.1) * (1 - k) ^ 0.8 * I)
            end
        end
    end

    for _, s in ipairs(shards) do
        if s.age < s.life then
            s.age = s.age + dt
            local k = s.age / s.life
            if k >= 1 then
                s.tex:Hide()
            else
                local drag = 1 - min(1, dt * 3.2)
                s.vx, s.vy = s.vx * drag, s.vy * drag
                s.x, s.y = s.x + s.vx * dt, s.y + s.vy * dt
                local sp = sqrt(s.vx * s.vx + s.vy * s.vy)
                local vx, vy = 0, 1
                if sp > 1 then vx, vy = s.vx / sp, s.vy / sp end
                if not fx.canBend() then vx, vy = 0, 1 end
                local len = s.len * S * (1 - 0.3 * k)
                fx.rect(s.tex, s.x, s.y, len * 0.55, len, vx, vy)
                s.tex:SetVertexColor(0.9, 0.97, 1, min(1, k / 0.08) * (1 - k) * I)
            end
        end
    end
end
