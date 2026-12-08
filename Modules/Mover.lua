-- Lattice: anchor frames that position the group headers; drag to move when unlocked.
local _, ns = ...
local U, T = ns.Util, ns.Theme
local Mover = {}
ns.Mover = Mover

local anchors = {}
local unlocked = false

-- key: "party" or "raid". Position stored in ns.db.positions[key]. free: carries no secure frames, so it is placed
-- at once even in combat (the 5-second rule ring).
function Mover:GetAnchor(key, label, free)
	if anchors[key] then return anchors[key] end
	local a = CreateFrame("Frame", "LatticeAnchor_" .. key, UIParent)
	a:SetSize(120, 40)
	a:SetMovable(true)
	a:SetClampedToScreen(true)
	a.key = key
	a.free = free

	local overlay = CreateFrame("Frame", nil, a)
	overlay:SetAllPoints()
	overlay:SetFrameStrata("DIALOG")
	local bg = U.Solid(overlay, "BACKGROUND", T.accent[1], T.accent[2], T.accent[3], 0.25)
	bg:SetAllPoints()
	U.Border(overlay, 1, T.accent[1], T.accent[2], T.accent[3], 0.9)
	local text = overlay:CreateFontString(nil, "OVERLAY")
	U.SetFont(text, 12, "OUTLINE")
	text:SetPoint("CENTER")
	text:SetText("Lattice: " .. (label or key) .. "\n|cffaaaaaadrag to move|r")
	a.label = text
	overlay:Hide()
	a.overlay = overlay

	-- The overlay takes the drag: it sits above the unit frames (DIALOG strata), so a box with frames in it
	-- (party) can be grabbed anywhere, not just where no frame covers it.
	overlay:EnableMouse(true)
	overlay:RegisterForDrag("LeftButton")
	overlay:SetScript("OnDragStart", function()
		if (unlocked or a.solo) and not InCombatLockdown() then
			a:StartMoving()
			a.moving = true
		end
	end)
	overlay:SetScript("OnDragStop", function() Mover:StopDrag(a) end)
	anchors[key] = a
	self:RestorePosition(a)
	return a
end

-- End a drag and keep where the box was dropped. Also run when the frames lock while a box is still held
-- (combat starting): the box carries the secure headers, so it must not keep moving into combat.
function Mover:StopDrag(a)
	if not a.moving then return end
	a.moving = nil
	a:StopMovingOrSizing()
	self:SavePosition(a)
end

function Mover:SavePosition(a)
	local point, _, relPoint, x, y = a:GetPoint(1)
	ns.db.positions[a.key] = { point = point, relPoint = relPoint, x = math.floor(x + 0.5), y = math.floor(y + 0.5) }
end

function Mover:RestorePosition(a)
	local pos = ns.db.positions[a.key] or ns.Defaults.positions[a.key]
	if a.free then
		a:ClearAllPoints()
		a:SetPoint(pos.point, UIParent, pos.relPoint, pos.x, pos.y)
		return
	end
	ns:RunOutOfCombat("anchor-pos-" .. a.key, function()
		a:ClearAllPoints()
		a:SetPoint(pos.point, UIParent, pos.relPoint, pos.x, pos.y)
	end)
end

function Mover:RestoreAll()
	for _, a in pairs(anchors) do self:RestorePosition(a) end
end

-- Size the anchor to the header so the drag box covers the frames.
function Mover:FitAnchor(key, w, h)
	local a = anchors[key]
	if a then
		ns:RunOutOfCombat("anchor-size-" .. key, function()
			a:SetSize(math.max(60, w or 60), math.max(24, h or 24))
		end)
	end
end

function Mover:IsUnlocked() return unlocked end

-- Party and raid frames share one spot and never show together: while unlocked only the box of the one in use
-- shows (the preview's size, else whether you are in a raid), so the two boxes never sit on top of each other.
function Mover:RaidInUse()
	if ns.TestMode and ns.TestMode:IsActive() then return (ns.TestMode.size or 5) > 5 end
	return IsInRaid and IsInRaid() and true or false
end

-- An anchor can say when it has nothing to move (a.wanted() false: its box stays hidden while unlocked).
local function Wanted(a) return not a.wanted or a.wanted() and true or false end

local function ShowOverlay(a)
	a.overlay:SetShown((unlocked or a.solo) and Wanted(a))
end

function Mover:RefreshOverlays()
	for _, a in pairs(anchors) do ShowOverlay(a) end
end

-- Move one box on its own (the 5-second rule ring), without unlocking the frames. Combat locks it again.
function Mover:SetSolo(key, on)
	local a = anchors[key]
	if not a then return false end
	if on and InCombatLockdown() then
		ns:Print("Can't move it in combat.")
		return false
	end
	a.solo = on and true or nil
	if not on then self:StopDrag(a) end
	ShowOverlay(a)
	ns:Fire("MoverChanged", unlocked)
	return true
end

function Mover:IsSolo(key) return anchors[key] and anchors[key].solo or false end

-- on = true unlocks, false locks. quiet: no chat line (combat locking prints its own).
function Mover:SetUnlocked(on, quiet)
	on = on and true or false
	if on and InCombatLockdown() then
		ns:Print("Can't move frames in combat.")
		return
	end
	if on == unlocked then
		if not quiet then ns:Print(on and "Frames are already unlocked." or "Frames are already locked.") end
		return
	end
	unlocked = on
	for _, a in pairs(anchors) do
		if not on and not a.solo then self:StopDrag(a) end
		ShowOverlay(a)
	end
	-- Show preview frames while unlocked so there's something to see when solo.
	-- The preview takes the size of your group (a raid previews the raid frames, so their box shows), not the size
	-- picked last in the settings.
	if on and not ns.TestMode:IsActive() then
		local inRaid = IsInRaid and IsInRaid()
		ns.TestMode:Start(inRaid and math.max(10, GetNumGroupMembers and GetNumGroupMembers() or 10) or 5)
		self.startedPreview = true
	elseif not on and self.startedPreview then
		-- the preview unlocking started ends with it; one you started yourself meanwhile stays
		if not ns.TestMode.manual then ns.TestMode:Stop() end
		self.startedPreview = false
	end
	if not quiet then
		ns:Print(on and "Frames unlocked: drag the boxes, then click Lock frames or press Escape."
			or "Frames locked.")
	end
	ns:Fire("MoverChanged", on)
end

function Mover:Toggle()
	self:SetUnlocked(not unlocked)
end

ns:RegisterEvent("PLAYER_REGEN_DISABLED", function()
	for key, a in pairs(anchors) do
		if a.solo then Mover:SetSolo(key, false) end
	end
	if unlocked then
		Mover:SetUnlocked(false, true)
		ns:Print("Frames locked: combat started.")
	end
end)

-- joining or leaving a raid while unlocked swaps the party box for the raid box
ns:RegisterEvent("GROUP_ROSTER_UPDATE", function()
	if unlocked then Mover:RefreshOverlays() end
end)

------------------------------------------------------------------------
-- The way out, on screen. While the frames are unlocked, a box is moved on its own or the preview is up, a small
-- panel says so and has the button that ends it; Escape ends it too. So it never takes a chat command or finding
-- the settings window again to get back. Plain frames only (nothing secure); the keyboard is the library's Escape
-- handler, which lets go of it in combat (combat ends these modes anyway, above and in TestMode).
------------------------------------------------------------------------
local panel

-- What is going on: "move" (frames unlocked, or a box moved on its own), "preview", or nil.
function Mover:Mode()
	if unlocked then return "move" end
	for _, a in pairs(anchors) do
		if a.solo then return "move" end
	end
	if ns.TestMode and ns.TestMode:IsActive() then return "preview" end
	return nil
end

-- End what is going on: moving first; a preview you started yourself is left for a second go. True when something ended.
function Mover:EndMode()
	local mode = self:Mode()
	if mode == "move" then
		for key, a in pairs(anchors) do
			if a.solo then self:SetSolo(key, false) end
		end
		if unlocked then self:SetUnlocked(false, true) end
	elseif mode == "preview" then
		ns.TestMode:Stop()
	end
	return mode ~= nil
end

local function MakePanel()
	local EUI = LibStub("EverlookUI-1")
	local p = CreateFrame("Frame", "LatticeModePanel", UIParent)
	p.eluiTheme = T
	p:SetSize(240, 84)
	p:SetPoint("TOP", UIParent, "TOP", 0, -150)
	p:SetFrameStrata("FULLSCREEN_DIALOG")
	p:SetClampedToScreen(true)
	p:EnableMouse(true)
	p:SetMovable(true)
	p:RegisterForDrag("LeftButton")
	p:SetScript("OnDragStart", function(self) self:StartMoving() end)
	p:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
	U.Solid(p, "BACKGROUND", T.bg[1], T.bg[2], T.bg[3], 0.96):SetAllPoints()
	local top = U.Solid(p, "ARTWORK", T.accent[1], T.accent[2], T.accent[3], 1)
	top:SetHeight(2)
	top:SetPoint("TOPLEFT")
	top:SetPoint("TOPRIGHT")
	U.Border(p, 1, T.border[1], T.border[2], T.border[3], 1)
	p.text = EUI.Text(p, T.fontSmall, T.text)
	p.text:SetPoint("TOP", 0, -10)
	p.text:SetWidth(224)
	p.text:SetJustifyH("CENTER")
	p.text:SetWordWrap(false)
	p.button = EUI.Button(p, "Lock frames", function() Mover:EndMode() end, 130, "accent")
	p.button:SetPoint("TOP", 0, -30)
	p.hint = EUI.Text(p, T.fontSmall, T.muted)
	p.hint:SetPoint("BOTTOM", 0, 8)
	p.hint:SetWidth(224)
	p.hint:SetJustifyH("CENTER")
	p.hint:SetWordWrap(false)
	p:Hide()
	-- Escape does what the button does; the panel itself goes when nothing is going on any more (UpdatePanel)
	p.eluiEscape = function() return Mover:EndMode() end
	EUI.CloseOnEscape(p)
	return p
end

function Mover:UpdatePanel()
	local mode = self:Mode()
	if not mode then
		if panel then panel:Hide() end
		return
	end
	panel = panel or MakePanel()
	if mode == "move" then
		panel.text:SetText(unlocked and "Lattice: drag the boxes to move the frames" or "Lattice: drag the box to move it")
		panel.button:SetText(unlocked and "Lock frames" or "Lock")
		panel.hint:SetText("Escape locks too")
	else
		panel.text:SetText("Lattice: made-up frames (yours are hidden)")
		panel.button:SetText("Stop preview")
		panel.hint:SetText("Escape stops it too")
	end
	panel:Show()
end

function Mover:Panel() return panel end

ns:Listen("MoverChanged", function() Mover:UpdatePanel() end)
ns:Listen("PreviewChanged", function() Mover:UpdatePanel() end)
