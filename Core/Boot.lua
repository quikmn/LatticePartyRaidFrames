-- Khalia: startup, settings-change plumbing, slash commands. Loaded last.
local ADDON, ns = ...

-- Options pages call this after changing a value. `scope` says what to rebuild.
--   "layout"     sizes/positions/sorting (secure: deferred out of combat)
--   "appearance" colours, fonts, icons (visual only: immediate)
--   "auras"      aura containers (deferred out of combat)
--   "clickcast"  button attributes (deferred out of combat)
--   "all"
local queued, timerRunning = {}, false

-- Coalesce rapid changes (slider drags) into one rebuild a moment later.
function ns:ApplySettings(scope)
	scope = scope or "all"
	if scope == "appearance" then
		ns:ApplySettingsNow(scope)
		return
	end
	queued[scope] = true
	if timerRunning then return end
	timerRunning = true
	C_Timer.After(0.15, function()
		timerRunning = false
		local scopes = queued
		queued = {}
		if scopes.all then
			ns:ApplySettingsNow("all")
		else
			for s in pairs(scopes) do ns:ApplySettingsNow(s) end
		end
	end)
end

function ns:ApplySettingsNow(scope)
	if scope == "layout" or scope == "all" then
		ns.Headers:ApplyAll()
	end
	if scope == "appearance" or scope == "layout" or scope == "all" then
		ns.Buttons:ApplyLayoutAll()
		ns.Buttons:UpdateAllButtons()
		if ns.FiveSecondWidget then ns.FiveSecondWidget:Apply() end
	end
	if scope == "auras" or scope == "all" then
		ns.Auras:Refresh()
		if ns.MissingBuff then ns.MissingBuff:UpdateAll() end
	end
	if scope == "clickcast" or scope == "all" then
		ns.ClickCast:ApplyAll()
	end
	if ns.TestMode then ns.TestMode:Relayout() end
end

ns:Listen("ProfileChanged", function()
	ns.Mover:RestoreAll()
	ns:ApplySettingsNow("all")
	if ns.Options and ns.Options.RebuildAll then ns.Options:RebuildAll() end
end)

-- Until 0.11.11 this addon was called Lattice: folder LatticePartyRaidFrames, settings in the global LatticeDB. Another
-- addon owns that name (its folder is "Lattice", its settings LatticeDB, its command /lattice), so everything here is
-- Khalia now and the old names are left alone. The game keeps saved settings per folder, so a new folder starts
-- empty; the settings come over like this:
--   * the release ships a tiny stand-in in the old folder (Compat/LatticePartyRaidFrames). It loads just before this
--     addon (OptionalDeps), the game reads the old settings file for it, and it hands the table over in
--     KhaliaRaidFrames_LatticeHandover and takes its hands off LatticeDB. We adopt the table and turn the stand-in off.
--   * if the whole old addon is still installed instead, we copy its settings, turn it off and stay idle until /reload
--     (one set of frames at a time).
local OLD_FOLDER, ANCIENT_FOLDER = "LatticePartyRaidFrames", "Lattice"
local Handover = {}
ns.Handover = Handover

local function addonLoaded(name)
	return (C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded(name)) and true or false
end
local function turnOff(name)
	if C_AddOns and C_AddOns.DisableAddOn then pcall(C_AddOns.DisableAddOn, name) end
end

-- Is this table the old addon's saved settings? (The other Lattice's LatticeDB must never be taken.)
function Handover.IsOurs(sv)
	return type(sv) == "table" and type(sv.schema) == "number" and type(sv.profiles) == "table" and type(sv.chars) == "table"
end

-- Returns "moved" (settings adopted), "idle" (the whole old addon is running: stay out of its way until /reload) or nil.
function Handover:Run()
	-- the very first folder name, "Lattice", when it is ours and not the other author's addon
	if addonLoaded(ANCIENT_FOLDER) and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata(ANCIENT_FOLDER, "Author") == "quikmn" then
		turnOff(ANCIENT_FOLDER)
		return "idle"
	end
	if not addonLoaded(OLD_FOLDER) then return nil end
	local standIn = rawget(_G, "KhaliaRaidFrames_LatticeHandover")
	if type(standIn) == "table" then
		local moved
		if KhaliaRaidFramesDB == nil and Handover.IsOurs(standIn.settings) then
			KhaliaRaidFramesDB = standIn.settings
			moved = true
		end
		if type(KhaliaRaidFramesDB) == "table" then
			standIn.settings, standIn.done = nil, true
			turnOff(OLD_FOLDER)
		end
		return moved and "moved" or nil
	end
	local old = rawget(_G, "LatticeDB")
	if KhaliaRaidFramesDB == nil and Handover.IsOurs(old) then KhaliaRaidFramesDB = ns.Util.CopyTable(old) end
	turnOff(OLD_FOLDER)
	return "idle"
end

ns:RegisterEvent("ADDON_LOADED", function(_, name)
	if name ~= ADDON then return end
	local result = Handover:Run()
	if result == "idle" then
		ns.oldCopy = true
		-- idle: the other modules' handlers would run with no settings loaded
		ns:StandDown("PLAYER_LOGIN", function()
			ns:Print("Lattice is now Khalia Raid Frames. The old copy was turned off and your settings are kept: type /reload to finish.")
		end)
		return
	end
	ns.Database:Initialize()
	ns.ClickCast:Sort()
	if result == "moved" then
		ns:RegisterEvent("PLAYER_LOGIN", function()
			ns:Print("Lattice is now Khalia Raid Frames. Your settings came along; " .. ns.SLASH .. " opens them.")
		end)
	end
end)

ns:RegisterEvent("PLAYER_LOGIN", function()
	ns.Buttons:RegisterEvents()
	ns.Roles:Enable()
	ns.Headers:Create()
	ns.Headers:HideBlizzard()
	ns.Profiles:ApplySpecProfile()
	-- priests: a Prayer of Mending icon in the top-right corner, once
	if ns.Auras and ns.Auras.AddMending then pcall(ns.Auras.AddMending, ns.Auras) end
	if ns.Profiles:HasSpecs() then
		ns:RegisterEvent("PLAYER_SPECIALIZATION_CHANGED", function(_, unit)
			if unit == "player" then ns.Profiles:ApplySpecProfile() end
		end)
	end
	-- Click-cast spells are stored by ID and cast by name; refresh names once spells load.
	ns:RegisterEvent("SPELLS_CHANGED", function() ns.ClickCast:ApplyAll() end)
end)

------------------------------------------------------------------------
-- Slash commands
------------------------------------------------------------------------
-- Feedback link: EverlookUI's link window (addons can't open a browser; never a StaticPopup, which taints Blizzard's
-- dialogs). /khalia (also /krf): the chat-command pattern every EverlookDB addon shares; the app and its settings
-- window are made in Options/Window.lua.
local app = ns.app
function ns.ShowFeedback() return app:ShowFeedback() end
-- AI help and chat know the settings window's settings (Options/AIHelp.lua); changes made in combat wait for it to end.
app:ProvideSettings(function() return ns.AIHelp.Settings() end, { combat = "queue" })
app:AiExtra(function() return ns.AIHelp.Extra() end)

app:Movable({ what = "the frames", get = function() return not ns.Mover:IsUnlocked() end,
	set = function(locked) ns.Mover:SetUnlocked(not locked) end })
app:StatusLines(function() ns.Status() end) -- why frames are or aren't visible

local function auraList(cmd, arg)
	local ids = ns.Auras:ResolveSpells(arg)
	if arg == "" then ns:Print("Name a spell, like /khalia " .. cmd .. " flurry, or give its ID, like /khalia " .. cmd .. " 12966.") return end
	if #ids == 0 then ns:Print("No spell found for \"" .. ns.Escape(arg) .. "\". Use a spell you know, or its ID, like /khalia " .. cmd .. " 12966.") return end
	for _, id in ipairs(ids) do ns.Auras:SetListMode(id, cmd ~= "unlist" and cmd or nil, true) end
	ns.Auras:Refresh()
	if ns.Options:IsShown() then ns.Options:RebuildPage("aurafilters") end
	ns:Printf("%s: %s", table.concat(ids, ", "), cmd == "unlist" and "off the filters" or ns.Auras.LIST_MODES[cmd]:lower())
end

app:Command("preview", "preview [5|10|20|25|40]", "show fake frames", function(arg)
	local n = tonumber(arg)
	if n then
		ns.TestMode.manual = true
		ns.TestMode:Start(n)
	else
		ns.TestMode:Toggle()
	end
end, { "test" })
app:Command("probe", "probe", "which unit data is secret right now", function() ns.Probe() end)
app:Command("tank", "tank [name]", "mark a player as tank (no name: your target)", function(arg) ns.TankCommand("tank", arg) end)
app:Command("notank", "notank [name]", "never treat a player as tank", function(arg) ns.TankCommand("notank", arg) end)
app:Command("autotank", "autotank [name]", "guess again for that player", function(arg) ns.TankCommand("autotank", arg) end)
app:Command("tanks", "tanks", "who counts as tank, and why", function() ns.ListTanks() end)
app:Command("lifetap", "lifetap", "turn the Life Tap groan on or off", function()
	local g = ns.db.general
	g.lifeTapSound = not g.lifeTapSound
	ns:Printf("Life Tap groan: %s", g.lifeTapSound and "on" or "off")
	if g.lifeTapSound then
		local ok, what = ns.LifeTap:Play()
		ns:Printf("Played %s: %s", tostring(what), ok and "yes" or "no (is your game sound on?)")
		if g.lifeTapCustom and what == "the game's grunt" then
			ns:Printf("Your own sound wasn't found: Interface\\Khalia\\lifetap.ogg needs a full game restart after it's added.")
		end
	end
end)
app:Command("show", "show <spell>", "always show an aura (name or ID)", function(arg) auraList("show", arg) end)
app:Command("hide", "hide <spell>", "never show an aura", function(arg) auraList("hide", arg) end)
app:Command("unlist", "unlist <spell>", "take an aura off the filters", function(arg) auraList("unlist", arg) end)
app:Command("debug", "debug", "debug messages on or off", function()
	ns.db.debug = not ns.db.debug
	ns:Print("debug " .. (ns.db.debug and "on" or "off"))
end)
app:Command("feedback", "feedback", "a link for bugs and ideas", function() ns.ShowFeedback() end, { "bug" })
-- /khalia 5sr: on/off (no word: flip), or who it shows for; the 5Sr bar: widget on|off, move, lock
local FIVE_WHO = { me = "only you", healers = "you and healers", all = "everyone who uses mana" }
local function barCommand(arg)
	local FW = ns.FiveSecondWidget
	local word, rest = arg:match("^(%S+)%s*(.-)$")
	if word == "move" or word == "unlock" then
		if FW:SetMoving(true) then ns:Print("5Sr bar: drag it, then type /khalia 5sr lock.") end
	elseif word == "lock" then
		FW:SetMoving(false)
		ns:Print("5Sr bar: locked.")
	elseif word == "widget" or word == "bar" or word == "ring" then
		local C = ns.db.appearance.fiveSecond.widget
		if rest == "" or rest == "toggle" then FW:SetEnabled(not C.enabled)
		elseif rest == "on" or rest == "off" then FW:SetEnabled(rest == "on")
		else
			ns:Print("|cffff6666Unknown choice \"" .. ns.Escape(rest) .. "\".|r Example: /khalia 5sr widget on (or off)")
			return true
		end
		app:Refresh()
		ns:Print("5Sr bar: " .. (C.enabled and "on" or "off"))
	else
		return false
	end
	return true
end

app:Command("5sr", "5sr [on|off|me|healers|all|widget on|off|move|lock]", "the 5-second rule: on, off, who it shows for; the 5Sr bar: widget on/off, move, lock", function(arg)
	local C = ns.db.appearance.fiveSecond
	arg = (arg or ""):gsub("^%s+", ""):gsub("%s+$", "")
	if barCommand(arg) then return end
	if arg == "" or arg == "toggle" then C.enabled = not C.enabled
	elseif arg == "on" then C.enabled = true
	elseif arg == "off" then C.enabled = false
	elseif FIVE_WHO[arg] then C.enabled, C.who = true, arg
	else
		ns:Print("|cffff6666Unknown choice \"" .. ns.Escape(arg) .. "\".|r Example: /khalia 5sr healers (or on, off, me, all)")
		return
	end
	ns:ApplySettings("appearance")
	app:Refresh()
	ns:Print("5-second rule: " .. (C.enabled and ("on, for " .. (FIVE_WHO[C.who] or C.who)) or "off"))
end, { "fsr" })

-- /khalia and /krf; /lattice and /lat stay for old macros unless the other Lattice addon is installed (they are its words)
for i, word in ipairs(ns.SLASHES) do _G["SLASH_KHALIARAIDFRAMES" .. i] = word end
SlashCmdList.KHALIARAIDFRAMES = function(msg)
	if ns.oldCopy then ns:Print("Type /reload first: the old copy was just turned off.") return end
	app:HandleSlash((msg or ""):lower()) -- names and spells match without case
end

-- /khalia tank, notank or autotank [name]. Names match without case; no name = target.
function ns.TankCommand(cmd, arg)
	local unit = ns.Roles:FindUnit(arg)
	if not unit then
		ns:Print(arg ~= "" and ("No group member called " .. ns.Escape(arg) .. ".") or "Target a group member or give a name, like /khalia tank Thrall.")
		return
	end
	local value = (cmd == "tank" and "tank") or (cmd == "notank" and "notank") or nil
	ns.Roles:SetOverride(unit, value)
	local name = ns.Secret.Plain(UnitName(unit), unit)
	ns:Print(name .. ": " .. (value == "tank" and "always tank" or value == "notank" and "never tank" or "guessed again"))
end

function ns.ListTanks()
	local any = false
	for _, unit in ipairs(ns.Roles:Roster()) do
		if UnitExists(unit) and ns.Roles:IsTank(unit) then
			any = true
			local why = ns.Roles:Override(ns.Roles.Key(unit)) and "set by you" or ns.Roles:Reason(unit) or "assigned role"
			ns:Print("  " .. tostring(ns.Secret.Plain(UnitName(unit), unit)) .. " (" .. why .. ")")
		end
	end
	if not any then ns:Print("No tank found. /khalia tank <name> sets one.") end
end

-- Why aren't frames showing? Dumps header and button state.
function ns.Status()
	local H = ns.Headers
	ns:Printf("status: inGroup=%s inRaid=%s members=%s layout=%s buttons=%d preview=%s",
		tostring(IsInGroup()), tostring(IsInRaid()), tostring(GetNumGroupMembers()),
		tostring(H.activeLayout), #ns.Buttons.all, tostring(ns.TestMode:IsActive()))
	if ns.Database.namelessLeft then
		ns:Print("  Settings saved as \"" .. ns.Database.namelessLeft .. "\" (no realm: the game didn't say it) can't be told apart from"
			.. " another character of that name, so they are kept as they are.")
	end
	local function dump(label, hdr)
		if not hdr then ns:Print("  " .. label .. ": NOT CREATED") return end
		local units, n = {}, 0
		for child in H.Children(hdr) do
			n = n + 1
			local u = child:GetAttribute("unit")
			if u and child:IsShown() then units[#units + 1] = u end
		end
		local p = hdr:GetParent()
		ns:Printf("  %s: shown=%s visible=%s alpha=%.2f parent=%s children=%d units=[%s] size=%dx%d",
			label, tostring(hdr:IsShown()), tostring(hdr:IsVisible()), hdr:GetAlpha(),
			p and (p:GetName() or "?") or "nil", n, table.concat(units, ","),
			hdr:GetWidth() or 0, hdr:GetHeight() or 0)
	end
	dump("party", H.party)
	dump("raid combined", H.raidCombined)
	local b = ns.Buttons.all[1]
	if b then
		ns:Printf("  button1: unit=%s shown=%s visual=%s alpha=%.2f",
			tostring(b:GetAttribute("unit")), tostring(b:IsShown()), tostring(b.visual and b.visual:IsShown()),
			b.visual and b.visual:GetAlpha() or -1)
	end
	ns:Printf("  auras: enabled=%s containersAvailable=%s rev=%d", tostring(ns.db.auras.enabled),
		tostring(ns.Auras:Available()), ns.Auras.rev)
	for _, btn in ipairs(ns.Buttons.all) do
		if btn.unit and btn:IsVisible() then
			local shown = 0
			for _, c in ipairs(btn.auraContainers or {}) do
				if c:IsShown() then shown = shown + 1 end
			end
			ns:Printf("    %s: containers=%d shown=%d built=%s", btn.unit, #(btn.auraContainers or {}), shown,
				tostring(btn.auraRev == ns.Auras.rev))
		end
	end
	if ns.Auras.lastError then ns:Print("  last aura error: " .. ns.Auras.lastError) end
end

-- In-game check of the assumptions this addon is built on.
function ns.Probe()
	local function s(v) return issecretvalue and issecretvalue(v) and "|cffff8080secret|r" or ("|cff80ff80" .. tostring(v) .. "|r") end
	local u = IsInRaid() and "raid1" or (IsInGroup() and "party1" or "player")
	ns:Printf("probe on %s (in combat: %s)", u, tostring(InCombatLockdown()))
	ns:Print("  UnitHealth", s(UnitHealth(u)), " UnitHealthMax", s(UnitHealthMax(u)))
	local inR, chk = UnitInRange(u)
	ns:Print("  UnitInRange", s(inR), s(chk), " GetRaidTargetIndex", s(GetRaidTargetIndex(u)))
	ns:Print("  UnitName", s((UnitName(u))), " role", s(UnitGroupRolesAssigned(u)), " threat", s(UnitThreatSituation(u)))
	if IsInRaid() then
		local _, _, sub = GetRaidRosterInfo(1)
		ns:Print("  GetRaidRosterInfo subgroup", s(sub))
	end
	if C_Secrets then
		ns:Print("  ShouldAurasBeSecret", tostring(C_Secrets.ShouldAurasBeSecret and C_Secrets.ShouldAurasBeSecret()))
	end
	ns:Print("  aura containers available:", tostring(ns.Auras:Available()))
	ns:Print("  heal calculator:", tostring(type(CreateUnitHealPredictionCalculator) == "function"))
end

------------------------------------------------------------------------
-- Addon compartment (minimap addon list)
------------------------------------------------------------------------
function KhaliaRaidFrames_OnCompartmentClick(_, button)
	if button == "RightButton" then
		ns.Mover:Toggle()
	else
		ns.Options:Toggle()
	end
end

function KhaliaRaidFrames_OnCompartmentEnter(_, frame)
	GameTooltip:SetOwner(frame, "ANCHOR_LEFT")
	GameTooltip:AddLine("Khalia Raid Frames")
	GameTooltip:AddLine("|cffffffffClick|r settings   |cffffffffRight-click|r unlock frames", 0.8, 0.8, 0.8)
	GameTooltip:Show()
end

function KhaliaRaidFrames_OnCompartmentLeave()
	GameTooltip:Hide()
end
