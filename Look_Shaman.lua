local ADDON, ns = ...

-- Shaman, every spec. The cursor is a crackling ball of lightning:
--   a small white-blue heart with arcs of lightning that flicker round it, every one new every few hundredths
--   of a second, and two orbs of lightning circling it                                         (Lightning Shield)
--   in a move, a bolt of lightning runs back along the last bit of the path; it is new every frame or two and
--   gone the moment the cursor stops                                                            (Lightning Bolt)
--   a click throws lightning from the cursor to a point near it and on from there, three jumps (Chain Lightning)
--   holding a button brings a third orb and makes them spin faster; letting go after a long hold throws a
--   longer chain
local sin, cos, sqrt, random = math.sin, math.cos, math.sqrt, math.random
local min, max, pi, floor = math.min, math.max, math.pi, math.floor

local MAX_BEAM = 84                      -- pieces of lightning on screen at once
local PATH_LEN, PATH_AGE, PATH_N = 110, 0.18, 8

local L = { key = "shaman", name = "Shaman" }
ns.AddLook(L, "SHAMAN", "default")
-- what the player can switch off, one by one (the settings window lists them)
L.parts = { { "orbs", "Lightning orbs" }, { "arcs", "Arcs round the heart" }, { "bolt", "Lightning on the path" }, { "chain", "Chain lightning on a click" } }

local glow, core, star, dot
local beams, orbs, nodes = {}, {}, {}
local used = 0
local sx, sy, orbA, jitT, arcT, chainT, chainP, chainN, flick = 0, 0, 0, 0, 0, 9, 1, 0, 1
local jit = {}                           -- sideways offsets of the path bolt's points, renewed every few hundredths
local arcs = {}                          -- the arcs round the heart: angle, reach, bends
local chain = {}                         -- the chain's points
local PX, PY, PD = {}, {}, {}            -- the path bolt's points and how far back each one is

local function rnd(a, b) return a + (b - a) * random() end

function L.Init(fx)
    glow = fx.new("BACKGROUND", -6, "soft", "ADD")
    for i = 1, MAX_BEAM do beams[i] = fx.new("ARTWORK", (i % 2 == 0) and 2 or 1, "beam", "ADD") end
    fx.part("orbs")
    for i = 1, 3 do orbs[i] = { glow = fx.new("ARTWORK", 3, "soft", "ADD"), hot = fx.new("ARTWORK", 4, "holy_glint", "ADD") } end
    fx.part()
    core = fx.new("ARTWORK", 5, "soft", "ADD")
    star = fx.new("ARTWORK", 6, "holy_glint", "ADD")
    fx.part("chain")
    for i = 1, 5 do nodes[i] = fx.new("OVERLAY", 1, "soft", "ADD") end
    fx.part()
    dot = fx.new("OVERLAY", 7, "dot", "BLEND")
    for i = 1, 3 do arcs[i] = { a = 0, r = 0 } end
    for i = 1, PATH_N do jit[i] = 0 end
    for i = 0, 5 do chain[i] = { 0, 0 } end
end

function L.Reset(fx)
    sx, sy, chainT = fx.cx, fx.cy, 9
    for _, b in ipairs(beams) do b:Hide() end
    for _, o in ipairs(orbs) do o.glow:Hide(); o.hot:Hide() end
    for _, n in ipairs(nodes) do n:Hide() end
end

-- one piece of lightning from (x1, y1) to (x2, y2): a wide blue glow and a thin white core over it
local function piece(fx, x1, y1, x2, y2, w, al, S)
    local dx, dy = x2 - x1, y2 - y1
    local d = sqrt(dx * dx + dy * dy)
    if d < 0.5 or used + 2 > MAX_BEAM then return end
    local ux, uy = dx / d, dy / d
    local mx, my, l = (x1 + x2) * 0.5, (y1 + y2) * 0.5, d + w * 0.6
    used = used + 1
    local g = beams[used]
    fx.rect(g, mx, my, w * 3.2, l + w, ux, uy); g:SetVertexColor(0.35, 0.6, 1, 0.55 * al); g:Show()
    used = used + 1
    local c = beams[used]
    fx.rect(c, mx, my, w, l, ux, uy); c:SetVertexColor(0.85, 0.93, 1, al); c:Show()
end
-- a jagged bolt between two points, `n` pieces, bent sideways at random by up to `bend`
local function bolt(fx, x1, y1, x2, y2, n, bend, w, al, S)
    local dx, dy = x2 - x1, y2 - y1
    local d = sqrt(dx * dx + dy * dy)
    if d < 1 then return end
    local px, py = -dy / d, dx / d
    local lx, ly = x1, y1
    for i = 1, n do
        local k = i / n
        local off = (i < n) and rnd(-bend, bend) or 0
        local x, y = x1 + dx * k + px * off, y1 + dy * k + py * off
        piece(fx, lx, ly, x, y, w * (1 - 0.35 * k), al, S)
        lx, ly = x, y
    end
end

function L.Click(fx, power)
    if L.off.chain then return end
    local S = fx.scale
    chainT, chainP = 0, power
    chainN = (power > 1) and 5 or 3
    chain[0][1], chain[0][2] = sx, sy
    local a = rnd(0, 2 * pi)
    for i = 1, chainN do
        a = a + rnd(-1.1, 1.1)
        local d = rnd(55, 100) * S
        chain[i][1], chain[i][2] = chain[i - 1][1] + cos(a) * d, chain[i - 1][2] + sin(a) * d
    end
end

function L.Update(fx, dt)
    local S, I, t = fx.scale, fx.intensity, fx.t
    sx, sy = fx.cx, fx.cy
    local ch, sp = fx.charge, fx.speed
    used = 0
    local ds = max(5, 6 * S)
    fx.rect(dot, sx, sy, ds, ds, 0, 1); dot:SetVertexColor(1, 1, 1, 1); dot:Show()
    -- the light flickers, as lightning does
    flick = 0.75 + 0.25 * random()
    local cf = (chainT < 0.1) and (1 - chainT / 0.1) or 0

    fx.disc(glow, sx, sy, (80 + 20 * flick + 60 * cf + 30 * ch) * S, 1, 0, 1)
    glow:SetVertexColor(0.3, 0.55, 1, (0.16 + 0.08 * flick + 0.4 * cf + 0.12 * ch) * I); glow:Show()
    local cs = (20 + 5 * flick + 14 * cf) * S
    fx.rect(core, sx, sy, cs, cs, 0, 1); core:SetVertexColor(0.6, 0.8, 1, 0.8 * I); core:Show()
    local ss = (20 + 6 * flick + 10 * ch) * S
    local sa = t * 3 + flick
    fx.rect(star, sx, sy, ss, ss, cos(sa), sin(sa)); star:SetVertexColor(0.9, 0.96, 1, I); star:Show()

    -- the arcs round the heart, new every 0.05 - 0.1 s
    arcT = arcT - dt
    if arcT <= 0 then
        arcT = rnd(0.05, 0.1)
        for _, a in ipairs(arcs) do a.a, a.r, a.on = rnd(0, 2 * pi), rnd(14, 28) * (1 + 0.5 * ch), random() < 0.8 end
    end
    for _, a in ipairs(arcs) do
        if a.on and not L.off.arcs then
            bolt(fx, sx + cos(a.a) * 4 * S, sy + sin(a.a) * 4 * S, sx + cos(a.a) * a.r * S, sy + sin(a.a) * a.r * S, 3, 4 * S, 1.6 * S, 0.9 * I, S)
        end
    end

    -- Lightning Shield: two orbs circling (three while a button is held)
    orbA = orbA + dt * (2.2 + 4 * ch)
    for i, o in ipairs(orbs) do
        if i <= 2 or ch > 0.1 then
            local a = orbA + (i - 1) * 2 * pi / ((ch > 0.1) and 3 or 2)
            local r = (28 + 4 * sin(t * 2 + i)) * S
            local x, y = sx + cos(a) * r, sy + sin(a) * r * 0.55
            local front = 0.75 + 0.25 * sin(a)
            local al = ((i <= 2) and 1 or min(1, ch * 2)) * I
            local gs = (16 + 4 * flick) * S * front
            fx.rect(o.glow, x, y, gs, gs, 0, 1); o.glow:SetVertexColor(0.4, 0.65, 1, 0.8 * al); o.glow:Show()
            local hs = (12 + 3 * flick) * S * front
            fx.rect(o.hot, x, y, hs, hs, cos(t * 4 + i), sin(t * 4 + i)); o.hot:SetVertexColor(0.9, 0.95, 1, al); o.hot:Show()
            -- now and then a spark jumps from the orb to the heart
            if random() < dt * 3 and not L.off.orbs then bolt(fx, x, y, sx, sy, 3, 4 * S, 1.2 * S, 0.7 * I, S) end
        else
            o.glow:Hide(); o.hot:Hide()
        end
    end

    -- the bolt back along the path: the last PATH_LEN units, only points younger than PATH_AGE
    local n = fx.pathCount()
    if n > 1 and sp > 60 and not L.off.bolt then
        local m, run = 1, 0
        PX[1], PY[1], PD[1] = sx, sy, 0
        local lx, ly = sx, sy
        local cap = PATH_LEN * S
        for i = 1, min(n - 1, 60) do
            local x, y, pt = fx.pathPoint(i)
            if t - pt > PATH_AGE then break end
            local dx, dy = x - lx, y - ly
            local d = sqrt(dx * dx + dy * dy)
            if d > 0 then
                m = m + 1
                if run + d >= cap then
                    local k = (cap - run) / d
                    PX[m], PY[m], PD[m] = lx + dx * k, ly + dy * k, cap; run = cap; break
                end
                run = run + d
                PX[m], PY[m], PD[m] = x, y, run
                lx, ly = x, y
            end
        end
        if run > 14 * S and m >= 2 then
            jitT = jitT - dt
            if jitT <= 0 then jitT = 0.045; for i = 1, PATH_N do jit[i] = rnd(-1, 1) end end
            local strength = min(1, (run - 14 * S) / (40 * S)) * min(1, sp / 400) * I
            local px, py, k = sx, sy, 2
            for i = 1, PATH_N do
                -- the point seg * i back along the path, and which way the path runs there
                local want = run * i / PATH_N
                while k < m and PD[k] < want do k = k + 1 end
                local d = PD[k] - PD[k - 1]
                local f = (d > 0) and (want - PD[k - 1]) / d or 0
                local dx, dy = PX[k] - PX[k - 1], PY[k] - PY[k - 1]
                local x, y = PX[k - 1] + dx * f, PY[k - 1] + dy * f
                if d > 0 and i < PATH_N then
                    x, y = x - dy / d * jit[i] * 7 * S, y + dx / d * jit[i] * 7 * S
                end
                local fadeK = 1 - (i - 1) / PATH_N
                piece(fx, px, py, x, y, (2.6 * fadeK + 0.6) * S, strength * fadeK, S)
                px, py = x, y
            end
        end
    end

    -- Chain Lightning
    if chainT < 0.34 then
        chainT = chainT + dt
        local k = min(1, chainT / 0.34)
        for i = 1, chainN do
            local appear = (i - 1) * 0.06
            if chainT >= appear then
                local al = (1 - k) * (0.6 + 0.4 * random()) * I
                local a, b = chain[i - 1], chain[i]
                bolt(fx, a[1], a[2], b[1], b[2], 6, 9 * S, 2.6 * S * chainP, al, S)
                local nd = nodes[i]
                if nd then
                    local s = (26 + 10 * random()) * S
                    fx.rect(nd, b[1], b[2], s, s, 0, 1); nd:SetVertexColor(0.5, 0.75, 1, al); nd:Show()
                end
            elseif nodes[i] then nodes[i]:Hide() end
        end
        for i = chainN + 1, #nodes do nodes[i]:Hide() end
    else
        for _, nd in ipairs(nodes) do nd:Hide() end
    end

    for i = used + 1, MAX_BEAM do beams[i]:Hide() end
end
