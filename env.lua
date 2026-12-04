dofile("tests/fontw.lua")
dofile("tests/envkinds.lua")
-- a very small fake of the game, enough to load AureliaCursor and drive its window
local FRAMES = {}
local function newObj(kind, parent)
  local o = { _kind = kind, _parent = parent, _shown = true, _scripts = {}, _text = "", _alpha = 1, _w = 100, _h = 100, _val = 0 }
  o._seq = #FRAMES + 1
  setmetatable(o, { __index = function(t, k)
    if type(k) ~= "string" or k:sub(1, 1) == "_" then return nil end
    if ABSENT and ABSENT[k] then return nil end          -- a game version that does not have this
    local kind = rawget(t, "_kind")
    local allowed = KIND_METHODS[kind]
    if allowed and not allowed[k] then return nil end    -- as in the game: this kind of thing has no such method
    local m = rawget(_G, "__methods")[k]
    if m then return m end
    if REAL_METHODS[k] then return NOOP end
    return nil                                           -- a field that was never set, as in the game
  end })
  FRAMES[#FRAMES + 1] = o
  return o
end
__NEWOBJ = newObj
__methods = {
  Show = function(s) if not s._shown then s._shown = true; if s._scripts.OnShow then s._scripts.OnShow(s) end end end,
  Hide = function(s) if s._shown then s._shown = false; if s._scripts.OnHide then s._scripts.OnHide(s) end end end,
  IsShown = function(s) return s._shown end, IsVisible = function(s) return s._shown end,
  SetScript = function(s, n, f) s._scripts[n] = f end, GetScript = function(s, n) return s._scripts[n] end,
  CreateTexture = function(s) local t = newObj("Texture", s); t._shown = true; return t end,
  CreateFontString = function(s) return newObj("FontString", s) end,
  SetText = function(s, x) s._text = x end, GetText = function(s) return s._text end,
  SetAlpha = function(s, a) s._alpha = a end, GetAlpha = function(s) return s._alpha end,
  SetSize = function(s, w, h) s._w, s._h = w, h end, GetSize = function(s) return s._w, s._h end,
  SetWidth = function(s, w) s._w = w end, SetHeight = function(s, h) s._h = h end, GetWidth = function(s) return s._w end, GetHeight = function(s) return s._h end,
  GetEffectiveScale = function() return 1 end,
  SetValue = function(s, v) s._val = v end, GetValue = function(s) return s._val end,
  GetThumbTexture = function(s) return newObj("Texture", s) end,
  SetColorTexture = function() end,
  SetVertexOffset = function() end,
  RegisterEvent = function(s, e) s._events = s._events or {}; s._events[e] = true end,
  SetModel = function(s, id) s._model = id end,
  GetModelFileID = function(s) return s._model and not __BADMODEL[s._model] and s._model or nil end,
  SetTransform = function() end, ClearTransform = function() end, ClearModel = function(s) s._model = nil end,
  SetFrameStrata = function() end, SetFrameLevel = function() end, SetAllPoints = function() end,
}
__BADMODEL = {}
UIParent = newObj("Frame")
function CreateFrame(kind, name, parent) local f = newObj(kind, parent); if name then _G[name] = f end; return f end
UISpecialFrames = {}
dofile("tests/envui.lua")
Minimap = __NEWOBJ("Frame", UIParent); Minimap._shown = true; Minimap:SetSize(140, 140); Minimap:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -20, -20)
function GetMinimapShape() return "ROUND" end
function GetCursorPosition() return 500, 400 end
function UnitClass() return "Hunter", "HUNTER" end
function UnitAffectingCombat() return false end
function IsMouselooking() return false end
function GetCursorInfo() return nil end
function SpellIsTargeting() return false end
function SetCursor() end
function CreateVector3D() return { SetXYZ = function() end } end
SlashCmdList = {}
PRINTED = {}
function print(...) local t = {} for i = 1, select("#", ...) do t[#t + 1] = tostring((select(i, ...))) end PRINTED[#PRINTED + 1] = table.concat(t, " ") end
function LAST() return PRINTED[#PRINTED] end

function LOAD(dir)
  NS = {}
  -- the files the game loads: the ones the .toc names, in its order
  local files = {}
  for line in io.lines(dir .. "/MouseCursorAurelia.toc") do
    local f = line:match("^%s*([%w_]+%.lua)%s*$")
    if f then files[#files + 1] = f end
  end
  for _, f in ipairs(files) do
    local chunk = assert(loadfile(dir .. "/" .. f))
    chunk("MouseCursorAurelia", NS)
  end
end
ALL = FRAMES
function FRAME_NAMED(name) return _G[name] end
function EVENT_FRAME()
  for i = #FRAMES, 1, -1 do local f = FRAMES[i]; if rawget(f, "_events") and f._events.PLAYER_LOGIN and f._events.PLAYER_ENTERING_WORLD then return f end end
end
function LOGIN()                       -- every frame that asked for it hears of the login, in the order they were made
  for i = 1, #FRAMES do
    local f = FRAMES[i]
    if rawget(f, "_events") and f._events.PLAYER_LOGIN and f._scripts.OnEvent then f._scripts.OnEvent(f, "PLAYER_LOGIN") end
  end
end
function FRAME_TICKS(n, dt)
  for i = 1, n do
    local host = AureliaCursorFrame
    if host._scripts.OnUpdate then host._scripts.OnUpdate(host, dt or 0.016) end
  end
end
function VISIBLE_TEX_COUNT(look)
  local n = 0
  for _, tx in ipairs(look.textures or {}) do if tx._shown then n = n + 1 end end
  return n
end
