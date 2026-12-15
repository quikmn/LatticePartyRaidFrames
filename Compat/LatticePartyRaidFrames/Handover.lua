-- Lattice became Khalia Raid Frames (folder KhaliaRaidFrames) in 0.12.0. The game keeps saved settings per addon
-- folder, so this stand-in sits in the old folder: the game reads the old settings file for it (LatticeDB), and it
-- hands that table to Khalia Raid Frames in KhaliaRaidFrames_LatticeHandover, a name nobody else uses. It then puts
-- the global LatticeDB back to what it was before (another addon owns that name). Khalia Raid Frames adopts the
-- settings and turns this folder off; until it does, they stay saved here under the new name.
local ADDON = ...
local before = rawget(_G, "LatticeDB") -- the other addon's, when it loaded first

local function ours(sv)
	return type(sv) == "table" and type(sv.schema) == "number" and type(sv.profiles) == "table" and type(sv.chars) == "table"
end

local f = CreateFrame("Frame")
f:RegisterEvent("ADDON_LOADED")
f:SetScript("OnEvent", function(self, _, name)
	if name ~= ADDON then return end
	self:UnregisterEvent("ADDON_LOADED")
	local keep = rawget(_G, "KhaliaRaidFrames_LatticeHandover")
	if type(keep) ~= "table" then keep = {} end
	local sv = rawget(_G, "LatticeDB")
	if sv ~= before and ours(sv) and keep.settings == nil and not keep.done then keep.settings = sv end
	KhaliaRaidFrames_LatticeHandover = keep
	LatticeDB = before
end)
