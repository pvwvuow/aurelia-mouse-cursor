-- The part of the fake game that knows where things are: anchors, sizes, text, colours, levels. With it a window can be
-- laid out as the game would, checked (does every text fit, does anything overlap) and written out to be drawn.
local M = __methods
SCREEN_W, SCREEN_H = 1366, 768
UIParent._w, UIParent._h = SCREEN_W, SCREEN_H
SAFETY = 1                                 -- text is measured this much wider when a layout is checked

local function parent(o) return rawget(o, "_parent") end
function M.GetParent(s) return parent(s) end
function M.SetParent(s, p) s._parent = p end
function M.SetScale(s, x) assert(type(x) == "number", "SetScale: a number"); s._scale = x end
function M.GetScale(s) return rawget(s, "_scale") or 1 end
function M.Raise(s) s._raised = (rawget(s, "_raised") or 0) + 1 end
function M.SetPoint(s, point, a, b, c, d)
  local rel, rp, x, y
  if type(a) == "number" or a == nil and b == nil then rel, rp, x, y = nil, point, a or 0, b or 0             -- ("TOPLEFT") or ("TOPLEFT", x, y)
  elseif type(b) == "string" then rel, rp, x, y = a, b, c or 0, d or 0                                         -- (point, frame, relPoint, x, y)
  else rel, rp, x, y = a, point, b or 0, c or 0 end                                                            -- (point, frame, x, y)
  assert(type(point) == "string", "SetPoint: no point")
  if rel == nil then rel = parent(s) end
  assert(type(rel) == "table", "SetPoint: nothing to anchor to")
  s._pts = rawget(s, "_pts") or {}
  for i, p in ipairs(s._pts) do if p[1] == point then table.remove(s._pts, i); break end end                    -- a point is set once: the new one replaces it
  s._pts[#s._pts + 1] = { point, rel, rp, x, y }
end
function M.ClearAllPoints(s) s._pts = {} end
function M.SetAllPoints(s, rel)
  rel = (type(rel) == "table") and rel or parent(s)
  s._pts = { { "TOPLEFT", rel, "TOPLEFT", 0, 0 }, { "BOTTOMRIGHT", rel, "BOTTOMRIGHT", 0, 0 } }
end
function M.GetPoint(s, i)
  local p = rawget(s, "_pts") and s._pts[i or 1]
  if not p then return nil end
  return p[1], p[2], p[3], p[4], p[5]
end
function M.GetNumPoints(s) return rawget(s, "_pts") and #s._pts or 0 end
function M.SetSize(s, w, h) assert(type(w) == "number" and type(h) == "number", "SetSize: numbers"); s._w, s._h, s._sw, s._sh = w, h, w, h end
function M.SetWidth(s, w) assert(type(w) == "number", "SetWidth: a number"); s._w, s._sw = w, w end
function M.SetHeight(s, h) assert(type(h) == "number", "SetHeight: a number"); s._h, s._sh = h, h end
function M.SetShown(s, on) if on then s:Show() else s:Hide() end end
function M.CreateTexture(s, name, layer, template, sub)
  local t = __NEWOBJ("Texture", s); t._shown = true; t._layer, t._sub = layer or "ARTWORK", sub or 0
  return t
end
function M.CreateFontString(s, name, layer, template)
  local t = __NEWOBJ("FontString", s); t._shown = true; t._layer, t._sub = layer or "ARTWORK", 0
  t._font, t._fsize, t._tcol, t._jh, t._jv, t._wrap = "Fonts\\FRIZQT__.TTF", 12, { 1, 1, 1, 1 }, "CENTER", "MIDDLE", true
  return t
end
function M.SetFont(s, font, size, flags)
  assert(type(font) == "string" and type(size) == "number", "SetFont: a file and a size")
  if NO_FONT and NO_FONT[font] then return false end
  s._font, s._fsize = font, size
  return true
end
function M.GetFont(s) return rawget(s, "_font") or "Fonts\\FRIZQT__.TTF", rawget(s, "_fsize") or 12, "" end
function M.SetText(s, x) assert(x == nil or type(x) == "string" or type(x) == "number", "SetText: not text"); s._text = tostring(x or "") end
function M.SetTextColor(s, r, g, b, a) assert(type(r) == "number" and type(g) == "number" and type(b) == "number", "SetTextColor: numbers"); s._tcol = { r, g, b, a or 1 } end
function M.SetJustifyH(s, j) assert(j == "LEFT" or j == "CENTER" or j == "RIGHT", "SetJustifyH: " .. tostring(j)); s._jh = j end
function M.SetJustifyV(s, j) assert(j == "TOP" or j == "MIDDLE" or j == "BOTTOM", "SetJustifyV: " .. tostring(j)); s._jv = j end
function M.SetWordWrap(s, on) s._wrap = on and true or false end
function M.SetColorTexture(s, r, g, b, a) assert(type(r) == "number" and type(g) == "number" and type(b) == "number", "SetColorTexture: numbers"); s._solid = { r, g, b, a or 1 } end
function M.SetTexture(s, file) s._tfile = file; s._solid = nil end
function M.SetTexCoord(s, ...)
  local n = select("#", ...)
  assert(n == 4 or n == 8, "SetTexCoord: four or eight numbers")
  for i = 1, n do assert(type((select(i, ...))) == "number", "SetTexCoord: numbers") end
  if n == 4 then s._uv4 = { ... } else s._uv4 = nil end
  s._uv = { ... }
end
function M.SetBlendMode(s, m) assert(m == "ADD" or m == "BLEND" or m == "DISABLE" or m == "MOD" or m == "ALPHAKEY", "SetBlendMode: " .. tostring(m)); s._blend = m end
function M.SetRotation(s, r) assert(type(r) == "number", "SetRotation: a number"); s._rot = r end
function M.GetCenter(s) local l, b, w, h = RECT(s); if not l then return nil end return l + w / 2, b + h / 2 end
function M.SetHighlightTexture(s, file) s._hl = file end
function M.SetVertexColor(s, r, g, b, a) assert(type(r) == "number" and type(g) == "number" and type(b) == "number", "SetVertexColor: numbers"); s._vc = { r, g, b, a or 1 } end
function M.SetFrameLevel(s, n) assert(type(n) == "number", "SetFrameLevel: a number"); s._level = n end
function M.GetFrameLevel(s)
  local l = rawget(s, "_level")
  if l then return l end
  local p = parent(s)
  return p and (p:GetFrameLevel() + 1) or 0
end
function M.SetFrameStrata(s, st) s._strata = st end
function M.HookScript(s, name, fn)
  local old = s._scripts[name]
  s._scripts[name] = old and function(...) old(...); fn(...) end or fn
end
function M.SetMinMaxValues(s, lo, hi) s._lo, s._hi = lo, hi end
function M.GetMinMaxValues(s) return rawget(s, "_lo") or 0, rawget(s, "_hi") or 0 end
function M.SetValueStep(s, st) s._step = st end
function M.SetValue(s, v)
  assert(type(v) == "number", "SetValue: a number")
  local lo, hi = rawget(s, "_lo"), rawget(s, "_hi")
  if lo and v < lo then v = lo end
  if hi and v > hi then v = hi end
  if rawget(s, "_valSet") and s._val == v then return end
  s._val, s._valSet = v, true
  if s._scripts.OnValueChanged then s._scripts.OnValueChanged(s, v, false) end
end
function M.SetThumbTexture(s, file) s._thumb = s:CreateTexture(nil, "OVERLAY"); s._thumb:SetTexture(file); s._thumb._isThumb = true end
function M.GetThumbTexture(s) return rawget(s, "_thumb") end
function M.IsMouseOver() return false end
function M.Click(s) if s._scripts.OnClick then s._scripts.OnClick(s, "LeftButton") end end
GameFontNormal = { GetFont = function() return "Fonts\\FRIZQT__.TTF", 12, "" end }
STANDARD_TEXT_FONT = "Fonts\\FRIZQT__.TTF"

-- ------------------------------------------------------------------ measuring text
local function plain(t) return (tostring(t or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local function family(fs) return (rawget(fs, "_font") or ""):find("MORPHEUS") and "title" or "body" end
function TEXT_WIDTH(str, size, fam)
  local tab, w = FONTW[fam or "body"], 0
  for i = 1, #str do
    local c = str:byte(i)
    w = w + (tab[c - 31] or tab[1] * 1.6)
  end
  return w * size
end
local function lines(fs, width)                    -- the text broken into lines the way the game would, for a given width
  local out = {}
  local size, fam = fs._fsize, family(fs)
  for para in (plain(fs._text) .. "\n"):gmatch("(.-)\n") do
    if not width or not fs._wrap then out[#out + 1] = para
    else
      local cur = ""
      for word in para:gmatch("%S+") do
        local try = (cur == "") and word or (cur .. " " .. word)
        if cur ~= "" and TEXT_WIDTH(try, size, fam) * SAFETY > width then out[#out + 1] = cur; cur = word else cur = try end
      end
      out[#out + 1] = cur
    end
  end
  return out
end
function M.GetStringWidth(s) return TEXT_WIDTH(plain(s._text), s._fsize, family(s)) end

-- ------------------------------------------------------------------ where everything is
local FRAC = { TOPLEFT = { 0, 1 }, TOP = { 0.5, 1 }, TOPRIGHT = { 1, 1 }, LEFT = { 0, 0.5 }, CENTER = { 0.5, 0.5 }, RIGHT = { 1, 0.5 },
               BOTTOMLEFT = { 0, 0 }, BOTTOM = { 0.5, 0 }, BOTTOMRIGHT = { 1, 0 } }
local memo
local function rect(o)                             -- left, bottom, width, height; nil when it has no place
  if o == UIParent then return 0, 0, SCREEN_W, SCREEN_H end
  local m = memo[o]
  if m then return m[1], m[2], m[3], m[4] end
  if m == false then error("anchors go round in a circle") end
  memo[o] = false
  if rawget(o, "_isThumb") then                    -- a slider's thumb: the slider puts it where its value is
    local p = parent(o)
    local sl, sb, sw, sh = rect(p)
    local lo, hi = rawget(p, "_lo") or 0, rawget(p, "_hi") or 1
    local frac = (hi > lo) and ((p._val - lo) / (hi - lo)) or 0
    local w, h = rawget(o, "_sw") or 16, rawget(o, "_sh") or 16
    memo[o] = { sl + frac * (sw - w), sb + (sh - h) / 2, w, h }
    return memo[o][1], memo[o][2], w, h
  end
  local pts = rawget(o, "_pts")
  if not pts or #pts == 0 then memo[o] = { nil }; return nil end
  local xs, ys = {}, {}
  for _, p in ipairs(pts) do
    local rl, rb, rw, rh = rect(p[2])
    if not rl then memo[o] = { nil }; return nil end
    local fp, fr = assert(FRAC[p[1]], "no such point " .. tostring(p[1])), assert(FRAC[p[3]], "no such point " .. tostring(p[3]))
    xs[#xs + 1] = { fp[1], rl + fr[1] * rw + p[4] }
    ys[#ys + 1] = { fp[2], rb + fr[2] * rh + p[5] }
  end
  local function solve(list, size)
    for i = 2, #list do
      if list[i][1] ~= list[1][1] then
        local w = (list[i][2] - list[1][2]) / (list[i][1] - list[1][1])
        return list[1][2] - list[1][1] * w, w, true
      end
    end
    return list[1][2] - list[1][1] * (size or 0), size or 0, false
  end
  local isText = (o._kind == "FontString")
  local l, w, wFixed = solve(xs, rawget(o, "_sw"))
  if isText and not wFixed and not rawget(o, "_sw") then
    local widest = 0
    for _, ln in ipairs(lines(o, nil)) do
      widest = math.max(widest, TEXT_WIDTH(ln, o._fsize, family(o))) end
    w = widest * SAFETY
    l = xs[1][2] - xs[1][1] * w
  end
  local hh = rawget(o, "_sh")
  if isText and not hh then
    local n = #lines(o, (wFixed or rawget(o, "_sw")) and w or nil)
    o._lines = n
    hh = n * o._fsize * 1.22
  end
  local b, h = solve(ys, hh)
  o._free = isText and not wFixed and not rawget(o, "_sw") or nil
  memo[o] = { l, b, w, h }
  return l, b, w, h
end
function RECT(o) memo = memo or {}; return rect(o) end
local function chain(o, f) local p = o; while p do if f(p) then return true end; p = parent(p) end return false end
local function visible(o) return not chain(o, function(p) return not p._shown end) end
local function under(o, root) return chain(o, function(p) return p == root end) end
local function alphaOf(o) local a = 1; local p = o; while p do a = a * (rawget(p, "_alpha") or 1); p = parent(p) end return a end
local function owner(o) local p = o; while p and (p._kind == "Texture" or p._kind == "FontString") do p = parent(p) end return p end
local LAYER = { BACKGROUND = 1, BORDER = 2, ARTWORK = 3, OVERLAY = 4, HIGHLIGHT = 5 }

-- every visible piece of a window, in the order the game draws them
function LAYOUT(root)
  memo = {}
  local list = {}
  for _, o in ipairs(ALL) do
    if under(o, root) and visible(o) then
      local l, b, w, h = rect(o)
      if l then
        local own = owner(o)
        list[#list + 1] = { o = o, l = l, b = b, w = w, h = h, level = own and own:GetFrameLevel() or 0,
                            layer = LAYER[rawget(o, "_layer") or ""] or 0, sub = rawget(o, "_sub") or 0, seq = o._seq, alpha = alphaOf(o) }
      end
    end
  end
  table.sort(list, function(a, c)
    if a.level ~= c.level then return a.level < c.level end
    if a.layer ~= c.layer then return a.layer < c.layer end
    if a.sub ~= c.sub then return a.sub < c.sub end
    return a.seq < c.seq
  end)
  return list
end

-- What is wrong with a window as it stands now: a list of plain sentences, empty when all is well. Text is measured
-- 12% wider than the stand-in font, since the game's own font is not the same.
function PROBLEMS(root, tag)
  SAFETY = 1.12
  local list = LAYOUT(root)
  SAFETY = 1
  local out = {}
  local function bad(msg) out[#out + 1] = (tag and (tag .. ": ") or "") .. msg end
  local rl, rb, rw, rh = RECT(root)
  local texts, hits = {}, {}
  for _, it in ipairs(list) do
    local o = it.o
    local what = o._kind .. (o._kind == "FontString" and (" \"" .. plain(o._text):sub(1, 40) .. "\"") or "")
    if it.w < 0 or it.h < 0 then bad(what .. " has a size below nothing") end
    if it.l < rl - 0.5 or it.b < rb - 0.5 or it.l + it.w > rl + rw + 0.5 or it.b + it.h > rb + rh + 0.5 then
      if not rawget(o, "_isThumb") then bad(what .. " sticks out of the window") end
    end
    if o._kind == "FontString" and plain(o._text) ~= "" then
      local need = 0
      for _, ln in ipairs(lines(o, nil)) do need = math.max(need, TEXT_WIDTH(ln, o._fsize, family(o)) * 1.12) end
      if not o._wrap and need > it.w + 0.5 then bad(what .. " is cut short: it needs " .. math.floor(need) .. " and has " .. math.floor(it.w)) end
      local own = owner(o)
      if own and own ~= root then
        local ol, ob, ow, oh = RECT(own)
        -- a text inside its button must fit it; a name that stands beside or under a button (a medallion) is free
        local inside = ol and it.l < ol + ow - 0.5 and ol < it.l + it.w - 0.5 and it.b < ob + oh - 0.5 and ob < it.b + it.h - 0.5
        if inside and (it.l < ol - 0.5 or it.l + it.w > ol + ow + 0.5) and (own._kind == "Button") then bad(what .. " is wider than its button") end
      end
      texts[#texts + 1] = it
    end
    if o._kind == "Button" or o._kind == "Slider" then hits[#hits + 1] = it end
  end
  local function cross(a, c) return a.l < c.l + c.w - 0.5 and c.l < a.l + a.w - 0.5 and a.b < c.b + c.h - 0.5 and c.b < a.b + a.h - 0.5 end
  for i = 1, #texts do
    for j = i + 1, #texts do
      if cross(texts[i], texts[j]) then bad("\"" .. plain(texts[i].o._text):sub(1, 30) .. "\" lies on \"" .. plain(texts[j].o._text):sub(1, 30) .. "\"") end
    end
  end
  for i = 1, #hits do
    for j = i + 1, #hits do
      local a, c = hits[i].o, hits[j].o
      if cross(hits[i], hits[j]) and not under(a, c) and not under(c, a) then bad("two things to click lie on each other") end
    end
  end
  return out
end

-- the window written out for the script that draws it
local function num(v) return string.format("%.3f", v) end
local function arr(t) local o = {}; for i, v in ipairs(t) do o[i] = num(v) end return "[" .. table.concat(o, ",") .. "]" end
local function str(s) return '"' .. tostring(s):gsub("\\", "\\\\"):gsub('"', '\\"'):gsub("\n", "\\n") .. '"' end
function DUMP(root, path)
  local list = LAYOUT(root)
  local rl, rb, rw, rh = RECT(root)
  local out = {}
  for _, it in ipairs(list) do
    local o = it.o
    local f = { '"l":' .. num(it.l), '"b":' .. num(it.b), '"w":' .. num(it.w), '"h":' .. num(it.h), '"a":' .. num(it.alpha) }
    if o._kind == "Texture" then
      if rawget(o, "_solid") then f[#f + 1] = '"solid":' .. arr(o._solid)
      elseif rawget(o, "_tfile") then f[#f + 1] = '"file":' .. str(o._tfile) end
      if rawget(o, "_vc") then f[#f + 1] = '"vc":' .. arr(o._vc) end
      if rawget(o, "_uv4") then f[#f + 1] = '"uv":' .. arr(o._uv4) end
      if rawget(o, "_blend") == "ADD" then f[#f + 1] = '"add":true' end
      if rawget(o, "_solid") or rawget(o, "_tfile") then out[#out + 1] = "{" .. table.concat(f, ",") .. "}" end
    elseif o._kind == "FontString" and (o._text or "") ~= "" then
      local wrapW = (o._wrap and (rawget(o, "_sw") or #(rawget(o, "_pts") or {}) > 1)) and it.w or nil
      local ls = lines(o, wrapW)
      local q = {}
      for i, ln in ipairs(ls) do q[i] = str(ln) end
      f[#f + 1] = '"text":' .. str(o._text); f[#f + 1] = '"lines":[' .. table.concat(q, ",") .. "]"
      f[#f + 1] = '"size":' .. num(o._fsize); f[#f + 1] = '"fam":' .. str(family(o)); f[#f + 1] = '"col":' .. arr(o._tcol)
      f[#f + 1] = '"jh":' .. str(o._jh); f[#f + 1] = '"jv":' .. str(o._jv); f[#f + 1] = '"free":' .. (rawget(o, "_free") and "true" or "false")
      out[#out + 1] = "{" .. table.concat(f, ",") .. "}"
    end
  end
  local fh = assert(io.open(path, "w"))
  fh:write('{"root":[' .. num(rl) .. "," .. num(rb) .. "," .. num(rw) .. "," .. num(rh) .. '],"items":[\n' .. table.concat(out, ",\n") .. "\n]}\n")
  fh:close()
end
GameTooltip = __NEWOBJ("GameTooltip")
GameTooltip._shown = false
function GameTooltip.SetText(s, t) s._text = t end
