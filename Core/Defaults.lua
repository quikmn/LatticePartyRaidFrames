-- Lattice: default profile. Saved profiles only store differences from this.
local _, ns = ...

local function layout(o)
	local base = {
		width = 84, height = 44,
		spacing = 2, groupSpacing = 8,
		orientation = "VERTICAL",     -- units stack down; groups go side by side
		sortMethod = "INDEX",         -- INDEX | NAME
		groupBy = "NONE",             -- NONE | ROLE | CLASS | GROUP
		innerSort = "TANK",           -- raid, one column per group: order inside each group (TANK | NONE | ROLE | CLASS)
		mode = "groups",              -- raid: groups (one column per group) | combined
		unitsPerColumn = 5,           -- combined mode
		groupsPerLine = 8,            -- groups mode: wrap after N groups
		collapseEmptyGroups = true,
		showPlayer = true, showSolo = false, -- party only
		showPower = true,
	}
	for k, v in pairs(o or {}) do base[k] = v end
	return base
end

ns.Defaults = {
	general = {
		enabled = true,
		lifeTapSound = false,  -- a groan when a warlock Life Taps (Modules/LifeTap.lua)
		lifeTapCustom = false, -- play Interface\Lattice\lifetap.ogg instead of the game's grunt
		hideBlizzard = true,
		largeRaidLayout = true,
		largeRaidThreshold = 25,
		rangeFade = true,
		rangeAlpha = 0.35,
		rangeBySpell = true,           -- fade by your heal's range (40 yd) instead of the game's rough check
		smoothBars = true,
		tooltips = true,
		tooltipsInCombat = true,       -- the player tooltip in combat too (Blizzard's frames show it)
		showPets = false,              -- pet frames (hunter, warlock, ...) in their own movable block
		guessTank = true,              -- no roles assigned: guess the tank (Modules/Roles.lua)
		tankFrames = true,             -- a block with each tank (and what it targets), in raids
		tankTargets = true,
		tankFramesInParty = false,
		-- hover-casting: a new key's "cast on me" switch starts on (friendly spells land on you when nobody fitting
		-- is under the mouse and you have no fitting target). Profiles saved by 0.7.2 or earlier keep it off (Database.lua).
		hoverCastSelf = true,
	},

	layouts = {
		party  = layout({ width = 116, height = 48, groupBy = "ROLE", showSolo = false }),
		raid   = layout({ width = 90, height = 42 }),
		raid40 = layout({ width = 74, height = 34, showPower = false }),
	},

	positions = {
		-- below the tanks box (60 + 4 rows), so unlocked boxes don't overlap; party and raid share the spot, only
		-- one of them shows at a time
		party = { point = "TOPLEFT", relPoint = "TOPLEFT", x = 30, y = -240 },
		raid  = { point = "TOPLEFT", relPoint = "TOPLEFT", x = 30, y = -240 },
		pets  = { point = "TOPLEFT", relPoint = "TOPLEFT", x = 30, y = -520 },
		tanks = { point = "TOPLEFT", relPoint = "TOPLEFT", x = 30, y = -60 },
		fiveSecond = { point = "CENTER", relPoint = "CENTER", x = 0, y = -140 }, -- the 5Sr bar
	},

	appearance = {
		texture = "lattice",           -- lattice | flat | smooth | raid
		healthColor = "class",         -- class | custom | gradient (gradient = by health %, via color curve)
		customHealthColor = { 0.18, 0.80, 0.44, 1 },
		backgroundColor = { 0.07, 0.07, 0.08, 0.92 },
		backgroundMode = "dark",       -- dark | class (dim class color behind missing health)
		borderColor = { 0, 0, 0, 1 },
		borderSize = 1,
		powerHeight = 6,           -- thick enough to read a healer's mana at a glance
		powerColorByType = true,
		-- Who gets a power bar, by power type: always | tank | tankheal (tanks and healers) | never.
		-- Druids switch live: mana in caster form, rage in Bear Form, energy in Cat Form.
		powerRules = { MANA = "always", RAGE = "tank", ENERGY = "never", OTHER = "always" },
		-- classes whose mana bar stays hidden whatever the Mana rule says (their mana matters little to the group)
		manaHideClasses = { MAGE = true, WARLOCK = true, HUNTER = true },
		-- 5-second rule (Modules/FiveSecond.lua): who = me | healers (you and healers) | all (everyone with mana)
		fiveSecond = {
			enabled = true, who = "healers", seconds = false,
			countColor = { 0.40, 0.72, 1.00, 1 },
			regenColor = { 0.35, 0.90, 0.55, 1 },
			-- the 5Sr bar you place anywhere (Modules/FiveSecondWidget.lua): yours only, mana users only
			widget = {
				enabled = true, combatOnly = true, width = 120, height = 10, mp5 = true,
				fillColor = { 0.24, 0.42, 0.62, 1 },     -- muted blue while counting up
				brightColor = { 0.42, 0.80, 1.00, 1 },   -- mana coming back
			},
		},

		nameSize = 10,                 -- small, in the bottom-left corner: the middle stays free for health and debuffs
		nameOutline = true,
		nameClassColor = false,
		nameLength = 4,
		namePoint = "BOTTOMLEFT",

		statusText = "deficit",        -- none | percent | deficit (shown via secret-safe APIs only)
		statusSize = 11,

		targetHighlight = true,
		targetHighlightColor = { 1, 1, 1, 0.9 },
		mouseoverHighlight = true,
		aggroBorder = true,
		aggroSkipTanks = false,        -- no aggro border on (guessed) tanks: they're meant to have it

		healPrediction = true,
		absorbs = true,
		lowHealth = false,             -- missing health turns red below lowHealthThreshold %
		lowHealthThreshold = 30,

		roleIcon = true,  roleIconSize = 12, roleIconPoint = "TOPLEFT",
		leaderIcon = true,
		raidIcon = true,  raidIconSize = 14, raidIconPoint = "TOP",
		readyCheck = true,
		summonIcon = true,
		dimWhenGone = true,            -- grey/red tint for offline and dead players
		hideDamagerIcon = true,
	},

	auras = {}, -- filled in by Frames/Auras.lua (needs Forever aura API details)
}
