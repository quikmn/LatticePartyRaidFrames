-- Lattice: the palette and type scale, EverlookUI's (Libs\EverlookUI) with Lattice's blue accent, so the settings
-- window, the mover boxes and the 5Sr bar look like the rest of the EverlookDB family.
local _, ns = ...

local EUI = LibStub("EverlookUI-1")
ns.ACCENT = { 0.353, 0.663, 1.000 } -- #5aa9ff
ns.Theme = EUI.MakeTheme(ns.ACCENT)
