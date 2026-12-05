local ADDON, ns = ...

-- Priest, every spec: a halo. An emblem of light round the click point; its middle is open, so the game's own
-- arrow can lie on it.
--   a ring of light with a crown of sixteen rays, which stands still; behind it a wheel of fine rays turns slowly,
--   and the whole breathes                                                                              (Holy)
--   motes of light lift off the ring and drift up; a soft white ribbon follows a move
--   a click is a Holy Nova: the halo jumps, a star of light bursts at the point, the fine rays shoot out and a
--   ring of light runs out; motes scatter                                                          (Holy Nova)
--   holding a button raises a shield of glass round the cursor; letting go after a long hold bursts it into
--   light                                                                                  (Power Word: Shield)
-- Sizes are screen units at scale 1.
local sin, cos, sqrt, random, exp, pi = math.sin, math.cos, math.sqrt, math.random, math.exp, math.pi
local min, max = math.min, math.max

local HALO = 76                      -- the halo's picture: its ring is 0.47 of the way out, its long rays reach the edge
local RING_R = HALO * 0.5 * 0.47
local MAX_MOTE = 28

local L = { key = "priest", name = "Priest" }
ns.AddLook(L, "PRIEST", "default")
-- what the player can switch off, one by one (the settings window lists them)
L.parts = { { "halo", "Halo" }, { "rays", "Wheel of rays" }, { "motes", "Motes of light" }, { "trail", "Ribbon of light" }, { "nova", "Holy Nova on a click" }, { "shield", "Shield while a button is held" } }

local shadow, glow, rays, burst, halo, haloHot, bubble, nova, novaSoft, flare, dot, trail
local motes = {}
local bump, bumpV, flash, spin, moveF, moteAcc = 0, 0, 0, 0, 0, 0
local novaT, novaP, burstA, popT, spent = 9, 1, 0, 9, false

local function rnd(a, b) return a + (b - a) * random() end
local function free(list)                -- 1.2.1: a pool whose part is switched off makes nothing
    if ns.PoolOff(list) then return end
    for _, p in ipairs(list) do if p.age >= p.life then return p end end
end

function L.Init(fx)
    shadow   = fx.new("BACKGROUND", -8, "soft", "BLEND")
    fx.part("nova")
    novaSoft = fx.new("BACKGROUND", -7, "ring", "ADD")
    fx.part()
    glow     = fx.new("BACKGROUND", -6, "soft", "ADD")
    fx.part("trail")
    trail = fx.newTrail({ tex = "light_trail", blend = "ADD", layer = "BACKGROUND", sub = -4, time = 0.24, long = 120, width = 18,
                          tile = 120, head = 12, nose = 0.3, sag = -20, widen = 0.4, taper = 0.55, segs = 24, scroll = 30,
                          rgb = { 1, 0.95, 0.85 }, short = 14, full = 70, glow = { 1, 0.92, 0.75, 0.16, 2.2 } })
    fx.part("nova")
    nova    = fx.new("BACKGROUND", -2, "scope_ring", "ADD")
    fx.part("rays")
    rays    = fx.new("ARTWORK", 0, "priest_rays", "ADD")
    burst   = fx.new("ARTWORK", 1, "priest_rays", "ADD")
    fx.part("halo")
    halo    = fx.new("ARTWORK", 2, "priest_halo", "BLEND")
    haloHot = fx.new("ARTWORK", 3, "priest_halo", "ADD")
    fx.part("shield")
    bubble  = fx.new("ARTWORK", 4, "bubble", "ADD")
    fx.part("motes")
    for i = 1, MAX_MOTE do motes[i] = { tex = fx.new("ARTWORK", 5, "holy_glint", "ADD"), life = 0, age = 1 } end
    fx.part("nova")
    flare   = fx.new("ARTWORK", 6, "flare", "ADD")
    fx.part()
    dot = fx.new("OVERLAY", 7, "dot", "BLEND")
end

function L.Reset(fx)
    bump, bumpV, flash, moveF, moteAcc, novaT, popT, spent = 0, 0, 0, 0, 0, 9, 9, false
    trail:Hide()
    for _, m in ipairs(motes) do m.age, m.life = 1, 0; m.tex:Hide() end
    nova:Hide(); novaSoft:Hide(); burst:Hide(); bubble:Hide(); flare:Hide(); haloHot:Hide()
end

local function mote(x, y, vx, vy, rise, size, life)
    local m = free(motes)
    if m then m.x, m.y, m.vx, m.vy, m.rise, m.size, m.life, m.age, m.ph = x, y, vx, vy, rise, size, life, 0, rnd(0, 6.28) end
end

function L.Click(fx, power)
    local S = fx.scale
    bumpV = bumpV + 1.4 * power
    flash = min(1.4, power)
    novaT, novaP, burstA = 0, power, spin
    for _ = 1, (power > 1) and 16 or 9 do
        local a, v = rnd(0, 2 * pi), rnd(70, 170) * S * power
        mote(fx.cx + cos(a) * RING_R * S, fx.cy + sin(a) * RING_R * S, cos(a) * v, sin(a) * v, rnd(10, 24) * S, rnd(6, 10), rnd(0.5, 0.85))
    end
    if power > 1 then popT, spent = 0, true end          -- the shield bursts
end

function L.Update(fx, dt)
    local S, I, t = fx.scale, fx.intensity, fx.t
    local sx, sy = fx.cx, fx.cy
    local ch, sp = fx.charge, fx.speed
    trail:Update()
    moveF = moveF + (min(sp / 700, 1) - moveF) * min(1, dt * 8)
    local breath = 0.5 + 0.5 * sin(t * 1.6)
    if ch < 0.02 then spent = false end
    local hold = spent and 0 or max(0, (ch - 0.12) / 0.88)
    bumpV = bumpV + (-bump * 420 - bumpV * 22) * dt
    bump = bump + bumpV * dt
    flash = flash * exp(-dt * 8)

    fx.rect(shadow, sx, sy, 104 * S, 104 * S, 0, 1)
    shadow:SetVertexColor(0.05, 0.03, 0, 0.32 * I); shadow:Show()
    local gs = (86 + 10 * breath + 24 * hold + 40 * min(1, flash)) * S
    fx.rect(glow, sx, sy, gs, gs, 0, 1)
    glow:SetVertexColor(1, 0.82, 0.45, min(1, 0.16 + 0.07 * breath + 0.15 * hold + 0.4 * flash) * I); glow:Show()

    -- the wheel of fine rays turns slowly behind the halo; the halo itself stands still
    spin = spin + dt * (0.22 + 1.3 * hold)
    if spin > 2 * pi then spin = spin - 2 * pi end
    local size = HALO * S * (1 + 0.08 * bump + 0.02 * breath)
    fx.disc(rays, sx, sy, size * (0.98 + 0.05 * breath), cos(spin), sin(spin), 1)
    rays:SetVertexColor(1, 0.92, 0.7, min(1, 0.2 + 0.14 * breath + 0.35 * hold) * (1 - 0.4 * moveF) * I); rays:Show()
    fx.rect(halo, sx, sy, size, size, 0, 1)
    halo:SetVertexColor(1, 1, 1, (0.96 - 0.15 * moveF) * I); halo:Show()
    local hot = min(1, 0.10 * breath + 0.9 * flash + 0.45 * hold)
    if hot > 0.02 then
        fx.rect(haloHot, sx, sy, size, size, 0, 1); haloHot:SetVertexColor(1, 1, 1, hot * I); haloHot:Show()
    else
        haloHot:Hide()
    end

    -- Holy Nova: a ring of light runs out, the fine rays shoot out with it
    if novaT < 0.42 then
        novaT = novaT + dt
        local k = min(1, novaT / 0.42)
        local e = 1 - (1 - k) ^ 2.5
        local d = (40 + (120 + 40 * novaP) * e) * S
        fx.rect(nova, sx, sy, d / 0.906, d / 0.906, 0, 1)
        nova:SetVertexColor(1, 0.95, 0.75, (1 - k) ^ 1.4 * I); nova:Show()
        fx.rect(novaSoft, sx, sy, d / 0.8, d / 0.8, 0, 1)
        novaSoft:SetVertexColor(1, 0.8, 0.4, (1 - k) ^ 2 * 0.28 * I); novaSoft:Show()
        local q = min(1, novaT / 0.3)
        if q < 1 then
            local bs = size * (1.0 + 0.85 * (1 - (1 - q) ^ 2))
            fx.disc(burst, sx, sy, bs, cos(burstA), sin(burstA), 1)
            burst:SetVertexColor(1, 0.95, 0.78, (1 - q) ^ 1.3 * 0.85 * I); burst:Show()
        else
            burst:Hide()
        end
    else
        nova:Hide(); novaSoft:Hide(); burst:Hide()
    end
    if flash > 0.02 then
        local fs = (60 + 60 * min(1, flash)) * S
        fx.rect(flare, sx, sy, fs, fs, 0, 1)
        flare:SetVertexColor(1, 0.96, 0.82, min(1, flash) * I); flare:Show()
    else
        flare:Hide()
    end

    -- Power Word: Shield: a ball of glass round the cursor while a button is held; it bursts when let go
    if popT < 0.28 then
        popT = popT + dt
        local k = min(1, popT / 0.28)
        local bs = 92 * S * (1 + 0.45 * (1 - (1 - k) ^ 2))
        fx.rect(bubble, sx, sy, bs, bs, 0, 1)
        bubble:SetVertexColor(1, 0.93, 0.7, (1 - k) ^ 1.6 * I); bubble:Show()
    elseif hold > 0.01 then
        local e = 1 - (1 - hold) ^ 2
        local bs = (62 + 30 * e) * S * (1 + 0.012 * sin(t * 7))
        fx.rect(bubble, sx, sy, bs, bs, 0, 1)
        bubble:SetVertexColor(1, 0.9, 0.62, min(1, 0.2 + 0.8 * hold) * I); bubble:Show()
    else
        bubble:Hide()
    end

    -- motes of light lift off the ring
    moteAcc = moteAcc + dt * (1.6 + 7 * hold)
    while moteAcc >= 1 do
        moteAcc = moteAcc - 1
        local a = rnd(0, 2 * pi)
        mote(sx + cos(a) * RING_R * S, sy + sin(a) * RING_R * S, rnd(-8, 8) * S, rnd(6, 14) * S, rnd(16, 30) * S, rnd(5, 8), rnd(0.8, 1.3))
    end
    for _, m in ipairs(motes) do
        if m.age < m.life then
            m.age = m.age + dt
            local k = m.age / m.life
            if k >= 1 then m.tex:Hide() else
                local drag = min(1, dt * 3)
                m.vx, m.vy = m.vx * (1 - drag), m.vy + (m.rise - m.vy) * drag
                m.x, m.y = m.x + (m.vx + 7 * S * sin(t * 3 + m.ph)) * dt, m.y + m.vy * dt
                local w = m.size * S * (0.75 + 0.35 * sin(t * 13 + m.ph))
                fx.rect(m.tex, m.x, m.y, w, w, 0, 1)
                m.tex:SetVertexColor(1, 0.95, 0.75, min(1, k / 0.12) * (1 - k) * I); m.tex:Show()
            end
        end
    end

    local ds = max(5, 6 * S)
    fx.rect(dot, sx, sy, ds, ds, 0, 1); dot:SetVertexColor(1, 1, 1, 1); dot:Show()
end
