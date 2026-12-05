local ADDON, ns = ...

-- Paladin, every spec. The cursor is carried by the Light, and all of it is in motion:
--   one wing of light beating at its side: spread wide at rest, swept back and beating fast in flight      (Avenging Wrath)
--   between them a small star of light that breathes; the click point sits in its middle
--   a ribbon of light laid on the cursor's path. It rises, opens into strands and ends in sparks             (Holy Light)
--   motes of light that keep rising from between the wings and out of the ribbon
--   a click brings the hammer down on the cursor at once: a flash, a cross of light that shoots out and is
--   gone, and a burst of sparks                                                                              (Hammer of Justice, Judgement)
--   while a button is held the wings are raised and spread, and the star between them burns brighter         (Divine Shield, Avenging Wrath)
-- There is no circle or seal in this look: the wings carry it.
-- Everything is drawn as light (added to what is behind it); nothing is a solid picture standing on the screen.
-- Sizes are screen units at scale 1.

local sin, cos, sqrt, random, pi = math.sin, math.cos, math.sqrt, math.random, math.pi
local min, max = math.min, math.max

local STAR    = 30                       -- the star between the wings, edge to edge
local WING    = 54                       -- a wing's picture (square); its root is at ROOT_X, ROOT_Y of the picture, from the upper left
local ROOT_X, ROOT_Y = 0.074, 0.619
local HAM_W, HAM_H, HAM_FOOT = 60, 120, 0.949     -- the hammer; its striking face is HAM_FOOT of the way down its picture
local FALL, FADE = 0.09, 0.42            -- seconds the hammer takes to fall, and to fade after the blow
local MAX_MOTE = 40

local L = { key = "paladin", name = "Paladin", liveAware = true }
ns.AddLook(L, "PALADIN", "default")      -- one look for the whole class
-- what the player can switch off, one by one (the settings window lists them)
L.parts = { { "wing", "Wing of light" }, { "star", "Star of light" }, { "trail", "Ribbon of light" }, { "motes", "Rising motes" }, { "hammer", "Hammer on a click" }, { "cross", "Flash and cross on a click" }, { "shaft", "Shaft of light from above" } }

local shadow, glow, beam, core, star, starHot, flashTex, hammer, dot, trail, crossH, crossV
local wings, motes = {}, {}
local sx, sy = 0, 0                      -- middle of the star: exactly the cursor's click point
local moveF, beatT, tilt, flash, crossAge = 0, 0, 0, 0, nil
local strike, hit, moteIn, trailAcc, blow = 9, true, 0, 0, 1
local moteDt = 0                         -- 1.2.2: time the motes have not been moved for (see the end of L.Update)

local function rnd(a, b) return a + (b - a) * random() end

function L.Init(fx)
    shadow = fx.new("BACKGROUND", -8, "soft", "BLEND")
    glow   = fx.new("BACKGROUND", -7, "soft", "ADD")
    fx.part("shaft")                     -- 1.2.0: the shaft can be switched off too
    beam   = fx.new("BACKGROUND", -6, "soft", "ADD")
    fx.part("trail")
    trail  = fx.newTrail({ tex = "holy_trail", blend = "ADD", layer = "BACKGROUND", sub = -4, time = 0.30, long = 130, width = 26, tile = 120,
                           head = 12, nose = 0.3, sag = -42, widen = 0.45, taper = 0.5, segs = 40, scroll = 36, smooth = true, short = 24, full = 80,
                           glow = { 1, 0.74, 0.26, 0.20, 2.4 } })
    -- 0.18: one wing only, on the right of the cursor. It is drawn twice: itself, and a fainter one a moment behind
    -- it in the beat, so a beat leaves light behind
    fx.part("wing")
    for i = 1, 2 do
        wings[i] = { tex = fx.new("ARTWORK", (i == 1) and 0 or 1, "holy_wing", "ADD"), side = 1, echo = (i == 1) }
    end
    fx.part("star")
    core    = fx.new("ARTWORK", 2, "soft", "ADD")
    star    = fx.new("ARTWORK", 3, "holy_glint", "ADD")
    starHot = fx.new("ARTWORK", 4, "holy_glint", "ADD")
    fx.part("motes")
    for i = 1, MAX_MOTE do motes[i] = { tex = fx.new("OVERLAY", 1, "holy_glint", "ADD"), life = 0, age = 1 } end
    fx.part("cross")
    crossH = fx.new("OVERLAY", 2, "soft", "ADD")
    crossV = fx.new("OVERLAY", 2, "soft", "ADD")
    flashTex = fx.new("OVERLAY", 3, "soft", "ADD")
    fx.part("hammer")
    hammer   = fx.new("OVERLAY", 4, "holy_hammer", "ADD")
    fx.part()
    dot      = fx.new("OVERLAY", 7, "dot", "BLEND")
end

function L.Reset(fx)
    sx, sy = fx.cx, fx.cy
    moveF, tilt, flash, strike, hit, moteIn, trailAcc = 0, 0, 0, 9, true, 0, 0
    crossAge, moteDt = nil, 0
    trail:Hide()
    for _, m in ipairs(motes) do m.age, m.life = 1, 0; m.tex:Hide() end
    hammer:Hide(); flashTex:Hide(); crossH:Hide(); crossV:Hide()
end

local function addMote(x, y, vx, vy, size, life, rise)
    if ns.PoolOff(motes) then return end         -- 1.2.1: switched off, none are made
    for _, m in ipairs(motes) do
        if m.age >= m.life then
            m.x, m.y, m.vx, m.vy, m.size, m.life, m.age, m.ph, m.rise = x, y, vx, vy, size, life, 0, rnd(0, 6.28), rise
            m.tex:Show()
            return
        end
    end
end

-- A click: the hammer comes down. `power` is 1, or more for the click that ends a long hold. A click made while
-- the hammer is still on its way down changes nothing; one made after the blow starts the next.
function L.Click(fx, power)
    if fx.live then return end
    if strike < FALL then return end
    strike, hit, blow = 0, false, power
end

function L.Update(fx, dt)
    local S, I, t = fx.scale, fx.intensity, fx.t
    fx.lap("dot/shadow/glow/shaft")              -- 1.2.2: /mca profile times these parts one by one

    sx, sy = fx.cx, fx.cy
    local ds = max(6, 7 * S)                     -- the click point
    fx.rect(dot, sx, sy, ds, ds, 0, 1)
    dot:SetVertexColor(1, 1, 1, 1); dot:Show()
    if fx.live then return end                   -- the game's own effect is here: only the click point is drawn
    moveF = moveF + (min(fx.speed / 800, 1) - moveF) * min(1, dt * 6)
    flash = flash * max(0, 1 - dt * 5.5)
    local pulse = 0.5 + 0.5 * sin(t * 2.1)
    local ch = fx.charge

    fx.disc(shadow, sx, sy, 104 * S, 1, 0, 1)
    shadow:SetVertexColor(0.05, 0.03, 0, 0.34 * I); shadow:Show()
    fx.disc(glow, sx, sy, (112 + 12 * pulse + 60 * flash) * S, 1, 0, 1)
    glow:SetVertexColor(1, 0.78, 0.34, min(1, 0.15 + 0.07 * pulse + 0.45 * flash + 0.16 * ch) * I); glow:Show()
    -- a shaft of light from above. It fades while the cursor flies
    if not L.off.shaft then                      -- 1.2.1: parts that are off are not even worked out
        fx.rect(beam, sx, sy + 74 * S, (24 + 6 * pulse) * S, 196 * S, 0, 1)
        beam:SetVertexColor(1, 0.90, 0.60, min(1, 0.16 + 0.07 * pulse + 0.35 * flash + 0.3 * ch) * (1 - 0.8 * moveF) * I); beam:Show()
    end

    fx.lap("star")
    -- the star between the wings: a soft heart of light and a four-pointed glint over it. It breathes, twinkles
    -- a little, shrinks in flight and flares under the hammer
    if not L.off.star then
        local tw = 0.5 + 0.5 * sin(t * 6.3)
        local cs = (34 + 5 * pulse + 30 * flash + 14 * ch) * S
        fx.rect(core, sx, sy, cs, cs, 0, 1)
        core:SetVertexColor(1, 0.86, 0.50, min(1, 0.55 + 0.15 * pulse + 0.3 * flash + 0.3 * ch) * I); core:Show()
        local size = (STAR + 4 * pulse + 2 * tw + 26 * flash + 14 * ch) * (1 - 0.25 * moveF) * S
        fx.rect(star, sx, sy, size, size, 0, 1)
        star:SetVertexColor(1, 0.97, 0.86, (0.80 + 0.20 * pulse) * I); star:Show()
        fx.rect(starHot, sx, sy, size * 1.7, size * 1.7, 0, 1)
        starHot:SetVertexColor(1, 0.88, 0.55, min(1, 0.10 + 0.14 * tw + 0.6 * flash + 0.45 * ch) * (1 - 0.5 * moveF) * I); starHot:Show()
    end

    fx.lap("wings")
    -- the wings. `raise` turns a wing about its root: 0 is level, more is higher. At rest they beat slowly and wide;
    -- in flight they are swept up and back, narrower, and beat fast. The pair leans into a sideways flight.
    beatT = beatT + dt * (2.6 + 9 * moveF)
    tilt = tilt + (max(-0.4, min(-fx.vx / 1500, 0.4)) - tilt) * min(1, dt * 7)
    local bend = fx.canBend()
    if not L.off.wing then
        for _, w in ipairs(wings) do
            local ph = beatT - (w.echo and 0.55 or 0)
            local beat = sin(ph)
            local raise = 0.05 + (0.30 - 0.12 * moveF - 0.18 * ch) * beat + 0.62 * moveF + 0.42 * ch * (1 - moveF)
            local a = -w.side * raise + tilt
            if not bend then a = 0 end               -- this client cannot turn pictures: the wings stay level
            local ux, uy = sin(a), cos(a)
            local rx, ry = uy, -ux                   -- the turned picture's right axis
            local span = WING * S * (1 - 0.20 * moveF + 0.12 * ch) * (w.echo and 1.07 or 1)
            local high = WING * S * (1 + 0.06 * beat + 0.12 * ch) * (w.echo and 1.07 or 1)
            local fxr = (w.side > 0) and ROOT_X or (1 - ROOT_X)
            local rootX, rootY = sx + w.side * 5 * S, sy + 1 * S
            local cx = rootX - rx * (fxr - 0.5) * span - ux * (0.5 - ROOT_Y) * high
            local cy = rootY - ry * (fxr - 0.5) * span - uy * (0.5 - ROOT_Y) * high
            fx.rect(w.tex, cx, cy, span, high, ux, uy)
            local al = w.echo and (0.24 + 0.22 * moveF + 0.2 * ch) or min(1, 0.74 + 0.26 * flash + 0.2 * ch)
            w.tex:SetVertexColor(1, 1, 1, al * (0.85 + 0.15 * pulse) * I); w.tex:Show()
        end
    end

    fx.lap("ribbon")
    -- the ribbon of light on the path, and the sparks that leave it
    trail:Update()
    local n = trail.n
    if n >= 3 and trail.len > 14 * S then
        trailAcc = trailAcc + 26 * min(1, trail.len / (110 * S)) * dt
        while trailAcc >= 1 do
            trailAcc = trailAcc - 1
            local j = 1 + math.floor(random() * (n - 1))
            addMote(trail.x[j] + rnd(-6, 6) * S, trail.y[j] + rnd(-4, 6) * S, rnd(-14, 14) * S, rnd(18, 50) * S, rnd(9, 15), rnd(0.5, 0.9), 34)
        end
    end
    fx.lap("new motes")
    moteIn = moteIn - dt * (1 + 3 * ch)
    if moteIn <= 0 then                          -- motes rising from between the wings
        moteIn = rnd(0.06, 0.14)
        local a, r = rnd(0, 6.28), rnd(6, 24) * S
        addMote(sx + cos(a) * r, sy + sin(a) * r * 0.6, rnd(-10, 10) * S - fx.vx * 0.05, rnd(30, 70) * S, rnd(10, 17), rnd(0.8, 1.3), 46)
    end

    fx.lap("hammer/cross/flash")
    -- the hammer: a click calls it down (L.Click)
    if strike < FALL + FADE then
        strike = strike + dt
        local drop, al
        if strike < FALL then
            local k = strike / FALL
            drop, al = 150 * S * (1 - k * k), min(1, 0.35 + k * 2)       -- it speeds up as it falls
        else
            drop = 0
            al = (1 - (strike - FALL) / FADE)
            al = (al > 0) and al * al or 0
            if not hit then
                hit, flash = true, min(1.2, blow)
                crossAge = 0
                for _ = 1, 14 do
                    local a, v = rnd(0, 6.28), rnd(120, 280) * S * blow
                    addMote(sx, sy, cos(a) * v, sin(a) * v * 0.8 + 30 * S, rnd(11, 18), rnd(0.45, 0.8), 0)
                end
            end
        end
        local h = HAM_H * S
        fx.rect(hammer, sx, sy + drop + (HAM_FOOT - 0.5) * h, HAM_W * S, h, 0, 1)
        hammer:SetVertexColor(1, 1, 1, al * I)
        if al > 0.004 then hammer:Show() else hammer:Hide() end
    else
        hammer:Hide()
    end
    -- the blow throws a cross of light: a long bar along the ground and a shorter one upright. Both shoot out,
    -- thin and are gone in under half a second
    if crossAge and L.off.cross then crossAge = nil end
    if crossAge then
        crossAge = crossAge + dt
        local k = crossAge / 0.42
        if k >= 1 then
            crossAge = nil; crossH:Hide(); crossV:Hide()
        else
            local out = 1 - (1 - k) * (1 - k)
            local al = (1 - k) * (1 - k) * I
            fx.rect(crossH, sx, sy, (20 - 12 * k) * S, (90 + 250 * out) * S, 1, 0)
            crossH:SetVertexColor(1, 0.90, 0.58, al); crossH:Show()
            fx.rect(crossV, sx, sy + 14 * out * S, (18 - 11 * k) * S, (70 + 150 * out) * S, 0, 1)
            crossV:SetVertexColor(1, 0.90, 0.58, 0.9 * al); crossV:Show()
        end
    end
    if flash > 0.01 and not L.off.cross then
        fx.disc(flashTex, sx, sy, (60 + 80 * (1 - flash)) * S, 1, 0, 1)
        flashTex:SetVertexColor(1, 0.95, 0.78, 0.7 * flash * I); flashTex:Show()
    else
        flashTex:Hide()
    end

    fx.lap("motes")
    -- 1.2.2: the motes drift slowly, so they are moved about 30 times a second and not at every drawing (the
    -- hammer's burst, which flies fast, at every drawing). On a fast screen that is half their cost or less.
    moteDt = moteDt + dt
    local dt = moteDt
    -- 1.2.3: 1 / 45, it was 1 / 32. A look drawn 36 times a second (sparing mode at 144 frames a second) moved its
    -- motes at every second drawing only, 18 times a second.
    if dt < 1 / 45 and strike >= FALL + FADE then dt = 0 else moteDt = 0 end
    if dt <= 0 then return end                   -- 1.2.3: not this time: the forty of them are not even gone through
    for _, m in ipairs(motes) do
        if m.age < m.life then
            m.age = m.age + dt
            local k = m.age / m.life
            if k >= 1 then
                m.tex:Hide()
            else
                m.vx = m.vx * (1 - min(1, dt * 2.4))
                m.vy = m.vy + (m.rise * S - m.vy) * min(1, dt * 2.2)    -- whatever threw it, it ends up rising gently
                m.x, m.y = m.x + m.vx * dt, m.y + m.vy * dt
                local w = m.size * S * (0.75 + 0.45 * sin(t * 17 + m.ph)) * (1 - 0.35 * k)
                fx.rect(m.tex, m.x + 2.5 * S * sin(t * 4 + m.ph), m.y, w, w, 0, 1)
                m.tex:SetVertexColor(1, 0.95 - 0.12 * k, 0.78 - 0.3 * k, min(1, k / 0.1) * (1 - k) ^ 0.8 * I)
            end
        end
    end
end
