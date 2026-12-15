-- Khalia: a groan when a warlock in your group (or you) casts Life Tap. Off by default; General > Fun.
-- The sound is a pained grunt from the game itself, or your own file: put lifetap.ogg (or .mp3) in
-- World of Warcraft\_forever_\Interface\Khalia\ and restart the game once so it finds it.
local _, ns = ...
local LT = {}
ns.LifeTap = LT
local S = ns.Secret

-- every Life Tap in the client (ranks 1-6 and the later versions)
LT.SPELLS = {}
for _, id in ipairs({ 1454, 1455, 1456, 1477, 4090, 11687, 11688, 11689, 28830, 31818, 468029 }) do LT.SPELLS[id] = true end
LT.GAME_SOUND = 540728 -- sound/character/human/male/humanmalewoundcrita.ogg
-- Interface\Lattice is where the file went before 0.12.0: still found there
LT.CUSTOM = { "Interface\\Khalia\\lifetap.ogg", "Interface\\Khalia\\lifetap.mp3",
	"Interface\\Lattice\\lifetap.ogg", "Interface\\Lattice\\lifetap.mp3" }

local function InGroup(unit)
	if unit == "player" then return true end
	if type(unit) ~= "string" then return false end
	return unit:match("^party%d$") or unit:match("^raid%d+$")
end

local seen = {}  -- castGUID -> true: one cast fires for several unit tokens (player, party1, raid3)

function LT:Play()
	local g = ns.db and ns.db.general
	if g and g.lifeTapCustom then
		for _, path in ipairs(LT.CUSTOM) do
			if PlaySoundFile(path, "Master") then return true, path end
		end
	end
	return PlaySoundFile(LT.GAME_SOUND, "Master"), "the game's grunt"
end

function LT:OnCast(unit, castGUID, spellID)
	local g = ns.db and ns.db.general
	if not (g and g.lifeTapSound) then return end
	if not InGroup(unit) then return end
	-- other players' spell IDs reach addons as secret values on Forever: read the ID from the cast's GUID then
	-- ("Cast-3-4170-0-1-<spellID>-...")
	spellID = S.Plain(spellID, nil)
	if type(spellID) ~= "number" and ns.FiveSecond then spellID = ns.FiveSecond.SpellFromCast(castGUID) end
	if not (spellID and LT.SPELLS[spellID]) then return end
	castGUID = S.Plain(castGUID, nil)
	if castGUID then
		if seen[castGUID] then return end
		seen[castGUID] = true
	end
	LT:Play()
end

ns:RegisterEvent("UNIT_SPELLCAST_SUCCEEDED", function(_, unit, castGUID, spellID)
	LT:OnCast(unit, castGUID, spellID)
end)
-- forget old casts now and then
ns:RegisterEvent("PLAYER_REGEN_ENABLED", function() wipe(seen) end)
