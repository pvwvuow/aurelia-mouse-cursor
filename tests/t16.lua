-- 0.27: the classes that only other versions of the game have: Monk, Demon Hunter, Evoker
local CLASS = { "Monk", "MONK" }
local down = false
local function boot()
  dofile("tests/env.lua")
  function UnitClass() return CLASS[1], CLASS[2] end
  function IsMouseButtonDown(b) return b == "LeftButton" and down end
  function GetCursorPosition() return 600, 400 end
  AureliaCursorDB = nil; LOAD("."); LOGIN(); FRAME_TICKS(40)
end
local function key() local l = NS.ActiveLook(); return l and l.key end
for _, c in ipairs({ { "Monk", "MONK", "monk" }, { "Demon Hunter", "DEMONHUNTER", "demonhunter" }, { "Evoker", "EVOKER", "evoker" } }) do
  CLASS = c; boot()
  assert(key() == c[3], c[1] .. " gets its own cursor: " .. tostring(key()))
  assert(AureliaCursorFrame._alpha > 0.9 and VISIBLE_TEX_COUNT(NS.ActiveLook()) >= 4, c[1] .. " draws")
  local rest = VISIBLE_TEX_COUNT(NS.ActiveLook())
  down = true; FRAME_TICKS(2); down = false; FRAME_TICKS(3)
  assert(VISIBLE_TEX_COUNT(NS.ActiveLook()) > rest, c[1] .. " answers a click: " .. rest .. " -> " .. VISIBLE_TEX_COUNT(NS.ActiveLook()))
  FRAME_TICKS(400)
  assert(VISIBLE_TEX_COUNT(NS.ActiveLook()) <= rest + 12, c[1] .. " settles again")
  SlashCmdList.AURELIACURSOR("look " .. c[3]); assert(NS.GetDB().look == c[3] and LAST():find(c[1], 1, true), LAST())
  assert(NS.label[c[3]] == c[1])
end
-- the evoker's breath: as strong as the parts of the ring that were full when the button was let go
CLASS = { "Evoker", "EVOKER" }; boot()
local L = NS.looks.evoker
local function shown(file) local n = 0; for _, tx in ipairs(L.textures) do if tx.on and tostring(tx._tfile or tx._file or ""):find(file, 1, true) then n = n + 1 end end return n end
local function hold(sec) down = true; FRAME_TICKS(math.floor(sec * 60)); down = false; FRAME_TICKS(2) end
FRAME_TICKS(60); assert(shown("evo_arc") == 0 and shown("scope_ring") == 0, "at rest: no ring in parts, no rings")
down = true; FRAME_TICKS(12); assert(shown("evo_arc") == 3, "held: the three parts show: " .. shown("evo_arc")); down = false; FRAME_TICKS(2)
assert(shown("scope_ring") == 1, "a short click: one ring (the click itself)"); FRAME_TICKS(120)
for want, sec in ipairs({ 0.26, 0.45, 0.66 }) do                     -- the charge fills in 0.7 s: 0.28, 0.56, 0.84 of it
  hold(sec); FRAME_TICKS(14)
  local n = shown("scope_ring")
  -- the click of pressing the button gave one ring at the start, long gone by now; what is here is the breath
  assert(n == math.max(1, want), "let go with " .. want .. " part(s) full: " .. n .. " ring(s)")
  FRAME_TICKS(150); assert(shown("scope_ring") == 0 and shown("evo_arc") == 0, "all gone again")
end
hold(1.5); FRAME_TICKS(14); assert(shown("scope_ring") == 3, "a long hold: three, and only once: " .. shown("scope_ring"))
io.write("T16 ok\n")
