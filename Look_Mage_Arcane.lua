local ADDON, ns = ...

-- Arcane Mage. No rune circle here: the cursor is a focus of arcane light.
--   a four-pointed arcane star; the small hole in its middle is the exact point a click lands on
--   four Arcane Charges circling it like a tilted orbit, swinging behind when the cursor moves  (Arcane Charges)
--   after-images of the star left where it has just been, gone in a blink                      (Blink, Slipstream)
--   Arcane Missiles: they peel off the charges, swing wide and home in on the cursor. A fast cursor outruns
--   them; the moment it slows they catch up and burst on it                                    (Arcane Missiles, Barrage)
--   a click is an Arcane Explosion: the star flares, a ghost of it bursts outwards, and every charge lets a
--   missile go at once; while a button is held the charges are drawn in and race, and the star spins up (Arcane Explosion, Evocation)
-- Nothing is laid on the cursor's path. Sizes are screen units at scale 1.

local sin, cos, sqrt, random, pi = math.sin, math.cos, math.sqrt, math.random, math.pi
local min, max = math.min, math.max
local FX = ns.fx

local STAR   = 54                    -- the star's picture, point to point
local ORBIT  = 30                    -- how far out the charges circle
local CHARGES, MAX_ECHO, MAX_MISSILE, MAX_BURST = 4, 12, 12, 6

local L = { key = "arcane", name = "Arcane" , liveAware = true }
ns.AddLook(L, "MAGE", 62)
-- what the player can switch off, one by one (the settings window lists them)
L.parts = { { "star", "Arcane star" }, { "charges", "Arcane Charges" }, { "missiles", "Arcane Missiles" }, { "echo", "After-images" } }
-- the game's own Arcane Missile orb
L.live = { { id = 963808 } }

local shadow, glow, star, starHot, dot
local charges, echoes, missiles, bursts = {}, {}, {}, {}
local sx, sy = 0, 0                  -- the star's hole: exactly the cursor's click point
local ox, oy, ovx, ovy = 0, 0, 0, 0  -- middle of the charges' orbit: it follows the cursor on a spring
local moveF, spin, orbit, flash = 0, 0, 0, 0
local lastX, lastY, echoDist, missIn, idleIn, nextCharge = 0, 0, 0, 0, 1, 1

local function rnd(a, b) return a + (b - a) * random() end

function L.Init(fx)
    shadow = fx.new("BACKGROUND", -8, "soft", "BLEND")
    fx.part("echo")
    for i = 1, MAX_ECHO do echoes[i] = { tex = fx.new("BACKGROUND", -6, "arcane_star", "ADD"), life = 0, age = 1 } end
    fx.part()
    glow = fx.new("BACKGROUND", -5, "soft", "ADD")
    -- arcane_bits holds four pictures, two by two: 0 charge, 1 missile (head up), 2 burst, 3 small star
    fx.part("charges")
    for i = 1, CHARGES do
        local c = { back = fx.new("BACKGROUND", -3, "arcane_bits", "BLEND"), front = fx.new("ARTWORK", 3, "arcane_bits", "BLEND"), x = 0, y = 0 }
        fx.cell(c.back, 0, 2, 2); fx.cell(c.front, 0, 2, 2)
        charges[i] = c
    end
    fx.part("star")
    star    = fx.new("ARTWORK", 0, "arcane_star", "BLEND")
    starHot = fx.new("ARTWORK", 1, "arcane_star", "ADD")
    fx.part("missiles")
    for i = 1, MAX_MISSILE do
        local m = { tex = fx.new("OVERLAY", 1, "arcane_bits", "BLEND"), life = 0, age = 1 }
        fx.cell(m.tex, 1, 2, 2)
        missiles[i] = m
    end
    for i = 1, MAX_BURST do
        local b = { tex = fx.new("OVERLAY", 2, "arcane_bits", "ADD"), life = 0, age = 1 }
        fx.cell(b.tex, 2, 2, 2)
        bursts[i] = b
    end
    fx.part()
    dot = fx.new("OVERLAY", 7, "arcane_dot", "BLEND")
end

function L.Reset(fx)
    sx, sy = fx.cx, fx.cy
    ox, oy, ovx, ovy = sx, sy, 0, 0
    moveF, flash, lastX, lastY, echoDist, missIn, idleIn = 0, 0, sx, sy, 0, 0, 1
    for _, e in ipairs(echoes) do e.age, e.life = 1, 0; e.tex:Hide() end
    for _, m in ipairs(missiles) do m.age, m.life = 1, 0; m.tex:Hide() end
    for _, b in ipairs(bursts) do b.age, b.life = 1, 0; b.tex:Hide() end
end

local function free(list)                -- 1.2.1: a pool whose part is switched off makes nothing
    if ns.PoolOff(list) then return end
    for _, o in ipairs(list) do if o.age >= o.life then return o end end
end
local function launch(vx, vy)
    local m = free(missiles)
    if not m then return end
    local c = charges[nextCharge]
    nextCharge = nextCharge % CHARGES + 1
    m.x, m.y, m.vx, m.vy, m.life, m.age = c.x, c.y, vx, vy, 1.5, 0
    m.tex:Show()
end
local function burst(x, y)
    flash = min(1, flash + 0.45)
    local b = free(bursts)
    if not b then return end
    b.dx, b.dy, b.life, b.age, b.ang = x - sx, y - sy, 0.24, 0, rnd(0, 6.28)
    b.tex:Show()
end

-- A click. `power` is 1, or more for the click that ends a long hold.
function L.Click(fx, power)
    if fx.live then return end
    local S = fx.scale
    flash = 1
    burst(sx, sy)
    local e = free(echoes)                       -- a ghost of the star that bursts outwards
    if e then e.x, e.y, e.cs, e.sn, e.life, e.age, e.grow = sx, sy, cos(spin), sin(spin), 0.42, 0, 1.3 * power; e.tex:Show() end
    for _ = 1, CHARGES do                        -- every charge lets a missile go, straight away from the star
        local c = charges[nextCharge]
        local dx, dy = c.x - sx, c.y - sy
        local d = sqrt(dx * dx + dy * dy)
        if d < 1 then dx, dy, d = 0, 1, 1 end
        local v = rnd(250, 330) * S * power
        launch(dx / d * v, dy / d * v)
    end
end

function L.Update(fx, dt)
    local S, I, t = fx.scale, fx.intensity, fx.t

    sx, sy = fx.cx, fx.cy
    local ds = max(6, 7 * S)                     -- the click point, inside the star's hole
    fx.rect(dot, sx, sy, ds, ds, 0, 1)
    dot:SetVertexColor(1, 1, 1, 1); dot:Show()
    if fx.live then return end                   -- the game's own orb is here: only the click point is drawn
    moveF = moveF + (min(fx.speed / 800, 1) - moveF) * min(1, dt * 6)
    flash = flash * max(0, 1 - dt * 7)

    local pulse = 0.5 + 0.5 * sin(t * 2.4)
    local ch = fx.charge
    fx.disc(shadow, sx, sy, 84 * S, 1, 0, 1)
    shadow:SetVertexColor(0.03, 0, 0.08, 0.42 * I); shadow:Show()
    fx.disc(glow, sx, sy, (74 + 10 * pulse + 30 * flash + 16 * ch) * S, 1, 0, 1)
    glow:SetVertexColor(0.62, 0.30, 1, min(1, 0.30 + 0.14 * pulse + 0.4 * flash + 0.25 * ch) * I); glow:Show()
    spin = spin + dt * (0.3 + 1.5 * moveF + 4.5 * ch)       -- the star turns slowly, faster while it moves or a button is held
    local cs, sn = cos(spin), sin(spin)
    local size = STAR * S * (1 + 0.04 * pulse + 0.10 * flash + 0.06 * ch)
    fx.disc(star, sx, sy, size, cs, sn, 1)
    star:SetVertexColor(1, 1, 1, I); star:Show()
    fx.disc(starHot, sx, sy, size, cs, sn, 1)
    starHot:SetVertexColor(1, 0.8, 1, min(1, 0.15 + 0.25 * pulse + 0.5 * flash + 0.5 * ch) * I); starHot:Show()

    -- Blink: after-images of the star, left where it was and gone in a third of a second
    local dx, dy = sx - lastX, sy - lastY
    echoDist = echoDist + sqrt(dx * dx + dy * dy)
    lastX, lastY = sx, sy
    if echoDist >= 22 * S then
        echoDist = 0
        local e = free(echoes)
        if e then e.x, e.y, e.cs, e.sn, e.life, e.age, e.grow = sx, sy, cs, sn, 0.34, 0, 0; e.tex:Show() end
    end
    for _, e in ipairs(echoes) do
        if e.age < e.life then
            e.age = e.age + dt
            local k = e.age / e.life
            if k >= 1 then
                e.tex:Hide()
            else
                fx.disc(e.tex, e.x, e.y, STAR * S * (1 - 0.35 * k + e.grow * (1 - (1 - k) * (1 - k))), e.cs, e.sn, 1)
                e.tex:SetVertexColor(0.72, 0.45, 1, ((e.grow > 0) and 0.85 or 0.5) * (1 - k) ^ 1.5 * I)
            end
        end
    end

    -- Arcane Charges: a tilted orbit whose middle follows the cursor on a spring, so the charges swing behind
    -- a moving cursor. The half of the orbit that is "behind" the star is drawn under it, smaller and dimmer.
    ovx = (ovx + (sx - ox) * 320 * dt) / (1 + 27 * dt)
    ovy = (ovy + (sy - oy) * 320 * dt) / (1 + 27 * dt)
    ox, oy = ox + ovx * dt, oy + ovy * dt
    orbit = orbit + dt * (2.3 + 2.2 * moveF + 6 * ch)
    local tilt = t * 0.37
    local ct, st = cos(tilt), sin(tilt)
    for i, c in ipairs(charges) do
        local th = orbit + (i - 1) * 2 * pi / CHARGES
        local ex, ey = ORBIT * S * (1 - 0.3 * ch) * cos(th), ORBIT * S * (1 - 0.3 * ch) * 0.40 * sin(th)
        c.x, c.y = ox + ex * ct - ey * st, oy + ex * st + ey * ct
        if not L.off.charges then                -- 1.2.1: off, only where it is (the missiles start there) is worked out
            local depth = -sin(th)               -- 1 nearest to the viewer, -1 farthest
            local w = (14 + 3.5 * depth) * S
            local tx, other = c.front, c.back
            if depth < 0 then tx, other = c.back, c.front end
            other:Hide()
            fx.rect(tx, c.x, c.y, w, w, sin(t * 3 + i), cos(t * 3 + i))
            tx:SetVertexColor(1, 1, 1, (0.8 + 0.2 * depth) * I); tx:Show()
        end
    end

    -- Arcane Missiles
    if moveF > 0.12 then
        missIn = missIn - dt
        if missIn <= 0 and fx.speed > 1 then
            missIn = rnd(0.15, 0.24)
            local wx, wy = fx.vx / fx.speed, fx.vy / fx.speed
            local side = (random() < 0.5) and 1 or -1
            local out, back = rnd(150, 230) * S * side, rnd(40, 110) * S
            launch(-wy * out - wx * back, wx * out - wy * back)        -- off to one side and a little backwards
        end
    else
        idleIn = idleIn - dt
        if idleIn <= 0 then                      -- at rest: now and then one loops out and comes home
            idleIn = rnd(1.0, 1.7)
            local th = rnd(0, 2 * pi)
            launch(rnd(200, 260) * S * cos(th), rnd(200, 260) * S * sin(th))
        end
    end
    for _, m in ipairs(missiles) do
        if m.age < m.life then
            m.age = m.age + dt
            local ddx, ddy = sx - m.x, sy - m.y
            local d = sqrt(ddx * ddx + ddy * ddy)
            local sp = sqrt(m.vx * m.vx + m.vy * m.vy)
            if m.age >= m.life then
                m.tex:Hide()
            elseif m.age > 0.14 and d < max(9 * S, sp * dt) then
                m.age = m.life; m.tex:Hide()
                burst(m.x, m.y)
            else
                local vmax = (280 + 560 * min(m.age / 0.5, 1)) * S               -- it gathers speed
                local q = min(1, dt * (2.5 + 10 * min(m.age / 0.5, 1)))          -- and steers harder as it goes
                if d > 0.01 then
                    m.vx = m.vx + (ddx / d * vmax - m.vx) * q
                    m.vy = m.vy + (ddy / d * vmax - m.vy) * q
                end
                m.x, m.y = m.x + m.vx * dt, m.y + m.vy * dt
                sp = sqrt(m.vx * m.vx + m.vy * m.vy)
                local ux, uy = 0, 1
                if sp > 1 then ux, uy = m.vx / sp, m.vy / sp end
                local h = (26 + min(sp / (60 * S), 10)) * S
                fx.rect(m.tex, m.x - ux * h * 0.3, m.y - uy * h * 0.3, h, h, ux, uy)     -- its head is at (x, y)
                m.tex:SetVertexColor(1, 1, 1, min(1, m.age / 0.06) * min(1, (m.life - m.age) / 0.25) * I)
            end
        end
    end
    for _, b in ipairs(bursts) do
        if b.age < b.life then
            b.age = b.age + dt
            local k = b.age / b.life
            if k >= 1 then
                b.tex:Hide()
            else
                local w = (18 + 26 * (1 - (1 - k) * (1 - k))) * S
                fx.rect(b.tex, sx + b.dx, sy + b.dy, w, w, sin(b.ang), cos(b.ang))       -- it rides along with the cursor
                b.tex:SetVertexColor(1, 1, 1, (1 - k) * I)
            end
        end
    end
end
