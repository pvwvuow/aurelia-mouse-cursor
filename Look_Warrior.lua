local ADDON, ns = ...

-- Warrior, every spec: a blade, and a click that cuts the screen.
--   the cursor is the point of a sword: steel, its root red hot and burning away. Its tip is the click point.
--   It has weight: a move leans it back, it overshoots and settles; a slow breath of heat runs along its edges
--   and an ember lifts off its root now and then                                                  (Rage)
--   a swing of the mouse leaves the short bright sweep of a blade                              (the swing)
--   a click is a blow: the blade stabs in, a star of light bursts at the point and the screen is CUT: a white-hot
--   gash is torn open through the point in a few hundredths of a second, glows, cools from white to orange to red,
--   and for a moment leaves a dark scar; sparks fly the way the blade went           (Heroic Strike, Mortal Strike)
--   blows one after another are a combo: the first cuts down to the right, the second down to the left across it,
--   the third is a long heavy cleave straight across
--   holding a button builds rage: the blade trembles and burns; letting go after a long hold is an execute, two
--   heavy cuts in a cross                                                                             (Execute)
-- Sizes are screen units at scale 1.
local sin, cos, sqrt, random, exp, pi = math.sin, math.cos, math.sqrt, math.random, math.exp, math.pi
local min, max = math.min, math.max

local BLADE_W, BLADE_H = 23, 46          -- the blade's picture; its tip is 4% below the picture's upper edge
local REST = 0.44                        -- how far it leans to the left of straight up, at rest (radians)
local GROW, LIFE = 0.055, 0.64           -- a cut is torn open in this long, and is gone after this long
local MAX_CUT, MAX_SPARK, MAX_EMBER = 4, 40, 10

local L = { key = "warrior", name = "Warrior" }
ns.AddLook(L, "WARRIOR", "default")
-- what the player can switch off, one by one (the settings window lists them)
L.parts = { { "blade", "Blade" }, { "trail", "Sweep of the blade" }, { "cuts", "Cuts on a click" }, { "sparks", "Sparks and embers" }, { "burst", "Flash on a click" } }

local shadow, heat, blade, bladeHot, flare, burst, trail, dot
local cuts, sparks, embers = {}, {}, {}
local sx, sy, lean, leanV, stab, stabV, flash, flashX, flashY, flashA, flashBig = 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1
local combo, lastHit, emberAcc, shake, rage = 0, -9, 0, 0, 0

local function rnd(a, b) return a + (b - a) * random() end
local function free(list)                -- 1.2.1: a pool whose part is switched off makes nothing
    if ns.PoolOff(list) then return end
    for _, p in ipairs(list) do if p.age >= p.life then return p end end
end

function L.Init(fx)
    fx.part("trail")
    trail = fx.newTrail({ tex = "light_trail", blend = "ADD", layer = "BACKGROUND", sub = -6, time = 0.13, long = 110, width = 15, tile = 120,
                          head = 8, nose = 0.3, sag = 0, widen = 0.2, taper = 0.75, segs = 20, scroll = 0, smooth = true, short = 24, full = 80,
                          rgb = { 1, 0.86, 0.78 }, glow = { 1, 0.22, 0.08, 0.22, 2.2 } })
    fx.part("cuts")
    for i = 1, MAX_CUT do
        cuts[i] = { back = fx.new("BACKGROUND", -3, "war_slash_core", "BLEND"), body = fx.new("BACKGROUND", -2, "war_slash", "ADD"),
                    core = fx.new("BACKGROUND", -1, "war_slash_core", "ADD"), age = 1, life = 0 }
    end
    fx.part("blade")
    shadow   = fx.new("ARTWORK", 0, "soft", "BLEND")
    heat     = fx.new("ARTWORK", 1, "soft", "ADD")
    fx.part("sparks")
    for i = 1, MAX_EMBER do embers[i] = { tex = fx.new("ARTWORK", 2, "soft", "ADD"), life = 0, age = 1 } end
    fx.part("blade")
    blade    = fx.new("ARTWORK", 3, "war_blade", "BLEND")
    bladeHot = fx.new("ARTWORK", 4, "war_blade_hot", "ADD")
    fx.part("sparks")
    for i = 1, MAX_SPARK do sparks[i] = { tex = fx.new("ARTWORK", 5, "beam", "ADD"), life = 0, age = 1 } end
    fx.part("burst")
    burst    = fx.new("ARTWORK", 6, "soft", "ADD")
    flare    = fx.new("ARTWORK", 7, "flare", "ADD")
    fx.part()
    dot = fx.new("OVERLAY", 7, "dot", "BLEND")      -- the click point, for a player who switched the blade off
end

function L.Reset(fx)
    sx, sy, lean, leanV, stab, stabV, flash, combo, lastHit, emberAcc, shake, rage = fx.cx, fx.cy, 0, 0, 0, 0, 0, 0, -9, 0, 0, 0
    trail:Hide()
    for _, c in ipairs(cuts) do c.age, c.life = 1, 0; c.back:Hide(); c.body:Hide(); c.core:Hide() end
    for _, l in ipairs({ sparks, embers }) do for _, p in ipairs(l) do p.age, p.life = 1, 0; p.tex:Hide() end end
    flare:Hide(); burst:Hide()
end

-- the colour of hot steel as it cools: 0 white hot, 1 a dull red
local function heatColor(k)
    if k < 0.2 then local q = k / 0.2; return 1, 0.96 - 0.16 * q, 0.82 - 0.42 * q end
    if k < 0.55 then local q = (k - 0.2) / 0.35; return 1, 0.8 - 0.42 * q, 0.4 - 0.3 * q end
    local q = (k - 0.55) / 0.45; return 1 - 0.3 * q, 0.38 - 0.28 * q, 0.1 - 0.05 * q
end

-- a cut through (x, y) along the angle `a`, `len` long, starting `wait` seconds from now
local function cut(fx, x, y, a, len, wide, wait)
    local c = cuts[1]
    for _, k in ipairs(cuts) do
        if k.age >= k.life then c = k; break end
        if k.age > c.age then c = k end                -- none free: the oldest makes way
    end
    c.dx, c.dy = cos(a), sin(a)
    c.x0, c.y0 = x - c.dx * len * 0.52, y - c.dy * len * 0.52
    c.len, c.wide, c.age, c.life, c.hit, c.px, c.py = len, wide, -wait, LIFE, false, x, y
end

function L.Click(fx, power)
    local S, t = fx.scale, fx.t
    combo = (t - lastHit < 0.7) and (combo % 3) + 1 or 1
    lastHit = t
    stab, stabV = -9, 0                              -- drawn back; the spring drives it home
    rage = min(1, rage + 0.3)
    if power > 1 then                                -- Execute: two heavy cuts in a cross
        cut(fx, sx, sy, -0.66 + rnd(-0.08, 0.08), 150 * S, 1.15, 0)
        cut(fx, sx, sy, pi + 0.66 + rnd(-0.08, 0.08), 150 * S, 1.15, 0.08)
        combo = 0
    elseif combo == 1 then
        cut(fx, sx, sy, -0.70 + rnd(-0.1, 0.1), 100 * S, 1, 0)                 -- down to the right
    elseif combo == 2 then
        cut(fx, sx, sy, pi + 0.70 + rnd(-0.1, 0.1), 100 * S, 1, 0)            -- down to the left, across the first
    else
        cut(fx, sx, sy, ((random() < 0.5) and 0 or pi) + rnd(-0.12, 0.12), 150 * S, 1.2, 0)    -- the cleave
    end
end

-- the moment a cut lands: the star of light, the sparks, the jolt
local function land(fx, c, S)
    local heavy = c.wide > 1.05
    flash, flashX, flashY, flashA, flashBig = 1, c.px, c.py, c, heavy and 1.5 or 1
    shake = heavy and 0.16 or 0.1
    for _ = 1, heavy and 16 or 9 do
        local s = free(sparks)
        if s then
            local b = rnd(-0.45, 0.45)
            local ux, uy = c.dx * cos(b) - c.dy * sin(b), c.dx * sin(b) + c.dy * cos(b)
            local v = rnd(160, 520) * S * (heavy and 1.2 or 1)
            local back = (random() < 0.25) and -0.5 or 1         -- a few fly back the other way
            s.x, s.y, s.vx, s.vy, s.age, s.life, s.len = c.px, c.py, ux * v * back, uy * v * back + 70 * S, 0, rnd(0.28, 0.55), rnd(7, 13)
        end
    end
end

function L.Update(fx, dt)
    local S, I, t = fx.scale, fx.intensity, fx.t
    sx, sy = fx.cx, fx.cy
    local ch = fx.charge
    trail:Update()
    if L.off.blade then
        local ds = max(5, 6 * S)
        fx.rect(dot, sx, sy, ds, ds, 0, 1); dot:SetVertexColor(1, 1, 1, 1); dot:Show()
    else
        dot:Hide()
    end
    rage = max(0, rage - dt * 0.45)
    local breath = 0.5 + 0.5 * sin(t * 2.3)
    local hot = min(1, 0.10 + 0.14 * breath + 0.45 * rage + 0.8 * ch)

    -- the cuts lie under the blade
    for _, c in ipairs(cuts) do
        if c.age < c.life then
            c.age = c.age + dt
            if c.age >= c.life then
                c.back:Hide(); c.body:Hide(); c.core:Hide()
            elseif c.age >= 0 then
                local g = min(1, c.age / GROW)
                g = 1 - (1 - g) * (1 - g)
                if g >= 0.5 and not c.hit then c.hit = true; land(fx, c, S) end
                if L.off.cuts then c.age = max(c.age, c.hit and c.life or c.age)    -- 1.2.1: off, only the moment it lands (the flash and the sparks) is kept
                else
                local l = c.len * g
                local mx, my = c.x0 + c.dx * l * 0.5, c.y0 + c.dy * l * 0.5      -- torn open from its start
                local k = c.age / c.life
                local cool = min(1, max(0, (c.age - 0.07) / 0.42))
                local w = c.len * 0.25 * c.wide * (1 - 0.5 * cool) * (0.3 + 0.7 * g)      -- thin while it is being torn open, thinner as it cools
                local r, gg, b = heatColor(cool)
                local al = max(0, 1 - max(0, (c.age - 0.26) / 0.36)) ^ 1.4
                -- the dark of the wound under the light: it goes when the light goes, never after it
                fx.rect(c.back, mx, my, c.len * 0.25 * c.wide * 2.1 * (0.3 + 0.7 * g), l, -c.dx, -c.dy)
                c.back:SetVertexColor(0, 0, 0, 0.8 * al ^ 0.6 * I); c.back:Show()
                if al > 0.01 then
                    fx.rect(c.body, mx, my, w, l, -c.dx, -c.dy)
                    c.body:SetVertexColor(r, gg, b, al * I); c.body:Show()
                else
                    c.body:Hide()
                end
                local ca = 1 - min(1, c.age / 0.24)
                if ca > 0.01 then
                    fx.rect(c.core, mx, my, w, l, -c.dx, -c.dy)
                    c.core:SetVertexColor(1, 0.97, 0.88, ca * I); c.core:Show()
                else
                    c.core:Hide()
                end
                end
            end
        end
    end

    -- the blade. It leans back from a move and settles with a little overshoot; a blow stabs it in.
    local wantLean = max(-0.5, min(fx.vx / 1700, 0.5))
    leanV = leanV + ((wantLean - lean) * 110 - leanV * 11) * dt
    lean = lean + leanV * dt
    stabV = stabV + (-stab * 900 - stabV * 34) * dt
    stab = stab + stabV * dt
    shake = max(0, shake - dt)
    local jit = (1.3 * ch + 22 * shake) * S
    local jx, jy = jit * (random() - 0.5), jit * (random() - 0.5)
    local ang = REST + lean
    local ux, uy = -sin(ang), cos(ang)                   -- the way the blade points
    local bh, bw = BLADE_H * S, BLADE_W * S
    local tipX, tipY = sx + ux * stab * S + jx, sy + uy * stab * S + jy
    local cx, cy = tipX - ux * bh * 0.46, tipY - uy * bh * 0.46
    if not L.off.blade then                      -- 1.2.1: off, only where it is (the sparks start there) is worked out
        fx.rect(shadow, cx + 2 * S, cy - 3 * S, bh * 1.05, bh * 1.25, ux, uy)
        shadow:SetVertexColor(0.03, 0, 0, 0.4 * I); shadow:Show()
        local hs = (34 + 26 * hot) * S
        fx.rect(heat, cx - ux * bh * 0.2, cy - uy * bh * 0.2, hs, hs * 1.3, ux, uy)
        heat:SetVertexColor(1, 0.2, 0.05, (0.14 + 0.36 * hot) * I); heat:Show()
        fx.rect(blade, cx, cy, bw, bh, ux, uy); blade:SetVertexColor(1, 1, 1, I); blade:Show()
        fx.rect(bladeHot, cx, cy, bw, bh, ux, uy); bladeHot:SetVertexColor(1, 1, 1, min(1, hot + 0.5 * flash) * I); bladeHot:Show()
    end

    -- embers lift off its root
    emberAcc = emberAcc + dt * (0.9 + 5 * rage + 16 * ch)
    while emberAcc >= 1 do
        emberAcc = emberAcc - 1
        local e = free(embers)
        if e then
            local d = rnd(0.62, 0.92) * bh
            e.x, e.y, e.vx, e.vy, e.age, e.life, e.ph = tipX - ux * d + rnd(-3, 3) * S, tipY - uy * d + rnd(-3, 3) * S, rnd(-10, 10) * S, rnd(22, 48) * S, 0, rnd(0.5, 0.85), rnd(0, 6.28)
        end
    end
    for _, e in ipairs(embers) do
        if e.age < e.life then
            e.age = e.age + dt
            local k = e.age / e.life
            if k >= 1 then e.tex:Hide() else
                e.x, e.y = e.x + (e.vx + 9 * S * sin(t * 6 + e.ph)) * dt, e.y + e.vy * dt
                local w = (4.2 + 1.5 * sin(t * 19 + e.ph)) * S * (1 - 0.5 * k)
                fx.rect(e.tex, e.x, e.y, w, w, 0, 1)
                local r, g, b = heatColor(0.25 + 0.75 * k)
                e.tex:SetVertexColor(r, g, b, min(1, k / 0.12) * (1 - k) * I); e.tex:Show()
            end
        end
    end

    -- sparks: streaks of hot steel that fall and cool
    for _, s in ipairs(sparks) do
        if s.age < s.life then
            s.age = s.age + dt
            local k = s.age / s.life
            if k >= 1 then s.tex:Hide() else
                s.vy = s.vy - 950 * S * dt
                s.vx = s.vx * (1 - min(1, dt * 1.6))
                s.x, s.y = s.x + s.vx * dt, s.y + s.vy * dt
                local v = sqrt(s.vx * s.vx + s.vy * s.vy)
                if v > 1 then
                    local l = s.len * S * min(2, 0.5 + v / (380 * S)) * (1 - 0.5 * k)
                    fx.rect(s.tex, s.x - s.vx / v * l * 0.5, s.y - s.vy / v * l * 0.5, 2.8 * S * (1 - 0.4 * k), l, s.vx / v, s.vy / v)
                    local r, g, b = heatColor(k)
                    s.tex:SetVertexColor(r, g, b, (1 - k * k) * I); s.tex:Show()
                else
                    s.tex:Hide()
                end
            end
        end
    end

    -- the star of light where the blow landed, its long ray along the cut
    flash = flash * exp(-dt * 11)
    if flash > 0.02 and not L.off.burst then     -- 1.2.1: not even worked out while off
        local c = flashA
        local fs = (95 + 45 * (1 - flash)) * S * flashBig
        fx.rect(flare, flashX, flashY, fs, fs, -c.dy, c.dx)
        flare:SetVertexColor(1, 0.9, 0.7, min(1, flash * 1.2) * I); flare:Show()
        local bs = (56 + 30 * (1 - flash)) * S * flashBig
        fx.rect(burst, flashX, flashY, bs, bs, 0, 1)
        burst:SetVertexColor(1, 0.45, 0.15, 0.55 * flash * I); burst:Show()
    else
        flare:Hide(); burst:Hide()
    end
end
