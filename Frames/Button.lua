-- Khalia: unit button visuals and updates.
--
-- Secure buttons (from the headers) only carry click attributes. Everything
-- visible lives on `btn.visual`, a plain child frame, so range fading
-- (a secret-driven alpha) never touches the protected button itself.
local _, ns = ...
local U, S = ns.Util, ns.Secret
local B = {}
ns.Buttons = B

B.all = {}       -- every real (secure) unit button
B.byUnit = {}    -- unit token -> { [btn] = true }

local issecret = S.IsSecret

local TEXTURES = {
	khalia   = "Interface\\AddOns\\KhaliaRaidFrames\\Media\\Bar",
	lattice  = "Interface\\AddOns\\KhaliaRaidFrames\\Media\\Bar", -- the same texture under its name before 0.12.0 (shared profile strings)
	flat     = "Interface\\Buttons\\WHITE8X8",
	smooth   = "Interface\\TargetingFrame\\UI-StatusBar",
	raid     = "Interface\\RaidFrame\\Raid-Bar-Hp-Fill",
}
B.TEXTURES = TEXTURES

local ROLE_TEX = "Interface\\LFGFrame\\UI-LFG-ICON-PORTRAITROLES"
local ROLE_COORDS = {
	TANK    = { 0, 19 / 64, 22 / 64, 41 / 64 },
	HEALER  = { 20 / 64, 39 / 64, 1 / 64, 20 / 64 },
	DAMAGER = { 20 / 64, 39 / 64, 22 / 64, 41 / 64 },
}
local READY_TEX = {
	ready    = "Interface\\RaidFrame\\ReadyCheck-Ready",
	notready = "Interface\\RaidFrame\\ReadyCheck-NotReady",
	waiting  = "Interface\\RaidFrame\\ReadyCheck-Waiting",
}

local function Appearance() return ns.db.appearance end

------------------------------------------------------------------------
-- Small helpers
------------------------------------------------------------------------
local function Utf8Sub(s, n)
	if not n or n <= 0 then return s end
	local count, i = 0, 1
	local len = #s
	while i <= len do
		count = count + 1
		if count > n then return s:sub(1, i - 1) end
		local c = s:byte(i)
		if c >= 240 then i = i + 4 elseif c >= 224 then i = i + 3 elseif c >= 192 then i = i + 2 else i = i + 1 end
	end
	return s
end

-- Show/hide a region from a value that may be a secret boolean.
local function ShowBool(region, value)
	if issecret(value) then
		region:Show()
		region:SetAlpha(S.PickNumber(value, 1, 0))
	else
		region:SetAlpha(1)
		region:SetShown(value and true or false)
	end
end
B.ShowBool = ShowBool

local function NewBar(parent, layer)
	local bar = CreateFrame("StatusBar", nil, parent)
	bar:SetStatusBarTexture(TEXTURES.flat)
	bar:SetMinMaxValues(0, 1)
	bar:SetValue(0)
	if layer then bar:SetFrameLevel(parent:GetFrameLevel() + layer) end
	return bar
end

local function NewBorderFrame(parent, level)
	local f = CreateFrame("Frame", nil, parent)
	f:SetAllPoints()
	f:SetFrameLevel(parent:GetFrameLevel() + (level or 5))
	f.border = U.Border(f, 1, 1, 1, 1, 1, "OVERLAY")
	f:Hide()
	return f
end

------------------------------------------------------------------------
-- Construction (shared by real and preview buttons)
------------------------------------------------------------------------
function B:Build(btn)
	local v = CreateFrame("Frame", nil, btn)
	v:SetAllPoints()
	btn.visual = v

	v.bg = U.Solid(v, "BACKGROUND", 0.06, 0.06, 0.07, 0.9)
	v.bg:SetAllPoints()
	-- low health warning: red behind the health bar, so only the missing part shows it
	v.low = U.Solid(v, "BACKGROUND", 0.85, 0.08, 0.08, 1, 1)
	v.low:Hide()

	-- Health + prediction overlays
	local health = NewBar(v, 1)
	health:SetClipsChildren(true)
	v.health = health

	v.healBar = NewBar(health, 1)
	v.healBar:SetStatusBarColor(0.30, 0.95, 0.55, 0.45)
	v.absorbBar = NewBar(health, 2)
	v.absorbBar:SetStatusBarColor(0.80, 0.90, 1.00, 0.55)
	v.healAbsorbBar = NewBar(health, 3)
	v.healAbsorbBar:SetStatusBarColor(0.55, 0.05, 0.10, 0.65)
	if v.healAbsorbBar.SetReverseFill then v.healAbsorbBar:SetReverseFill(true) end

	-- Power
	v.power = NewBar(v, 1)
	v.powerBg = U.Solid(v.power, "BACKGROUND", 0, 0, 0, 0.6)
	v.powerBg:SetAllPoints()

	-- Text + icons sit above the bars
	local over = CreateFrame("Frame", nil, v)
	over:SetAllPoints()
	over:SetFrameLevel(v:GetFrameLevel() + 6)
	v.over = over

	-- Name and health text sit above the aura icons too: the big dispel icon in the middle of the frame
	-- would otherwise cover who it is.
	local text = CreateFrame("Frame", nil, over)
	text:SetAllPoints()
	text:SetFrameLevel(over:GetFrameLevel() + 20)
	v.text = text
	v.name = text:CreateFontString(nil, "OVERLAY")
	v.name:SetWordWrap(false)
	v.status = text:CreateFontString(nil, "OVERLAY")
	v.healthText = text:CreateFontString(nil, "OVERLAY")

	v.role = over:CreateTexture(nil, "OVERLAY")
	v.role:SetTexture(ROLE_TEX)
	v.leader = over:CreateTexture(nil, "OVERLAY")
	v.leader:SetTexture("Interface\\GroupFrame\\UI-Group-LeaderIcon")
	v.raidIcon = over:CreateTexture(nil, "OVERLAY")
	v.raidIcon:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcons")
	v.ready = over:CreateTexture(nil, "OVERLAY")
	v.ready:Hide()
	v.rez = over:CreateTexture(nil, "OVERLAY")
	if not pcall(v.rez.SetAtlas, v.rez, "RaidFrame-Icon-Rez") then
		v.rez:SetTexture("Interface\\RaidFrame\\Raid-Icon-Rez")
	end
	v.rez:Hide()
	v.summon = over:CreateTexture(nil, "OVERLAY")
	v.summon:Hide()

	-- Borders: base, aggro, target, mouseover (dispel border is owned by Auras)
	v.baseBorder = U.Border(v, 1, 0, 0, 0, 1, "BORDER")
	v.aggro = NewBorderFrame(v, 7)
	v.aggro.border:SetColor(1, 0.25, 0.2, 1)
	v.target = NewBorderFrame(v, 8)
	v.hover = NewBorderFrame(v, 9)
	v.hover.border:SetColor(1, 1, 1, 0.35)

	if ns.Auras then ns.Auras:Build(btn) end
end

------------------------------------------------------------------------
-- Real secure buttons
------------------------------------------------------------------------
function B:Setup(btn)
	if btn.khaliaReady then return end
	btn.khaliaReady = true
	self:Build(btn)

	btn:RegisterForClicks("AnyUp")
	btn:HookScript("OnAttributeChanged", function(self, name, value)
		if name == "unit" then B:SetUnit(self, value) end
	end)
	btn:HookScript("OnEnter", function(self)
		local v = self.visual
		if Appearance().mouseoverHighlight then v.hover:Show() end
		local g = ns.db.general
		if self.unit and g.tooltips ~= false and (g.tooltipsInCombat ~= false or not InCombatLockdown()) then
			GameTooltip_SetDefaultAnchor(GameTooltip, self)
			GameTooltip:SetUnit(self.unit)
			GameTooltip:Show()
		end
	end)
	btn:HookScript("OnLeave", function(self)
		self.visual.hover:Hide()
		GameTooltip:Hide()
	end)
	btn:HookScript("OnShow", function(self) B:UpdateAll(self) end)
	btn:HookScript("PostClick", function(self, mouse) ns.UnitMenu:OnPostClick(self, mouse) end)

	ns.ClickCast:ApplyTo(btn)
	B.all[#B.all + 1] = btn
	self:ApplyLayout(btn)
	self:SetUnit(btn, btn:GetAttribute("unit"))
end

-- Smoothing is for one player's health changing, not for a button that just
-- switched to another player (roster reshuffles): jump straight to the value.
local SNAP = { "health", "power", "healBar", "absorbBar", "healAbsorbBar" }
local function SnapBars(v)
	for i = 1, #SNAP do
		local bar = v[SNAP[i]]
		if bar.SetToTargetValue then bar:SetToTargetValue() end
	end
end

function B:SetUnit(btn, unit)
	local old = btn.unit
	if old and B.byUnit[old] then B.byUnit[old][btn] = nil end
	btn.unit = unit
	if unit then
		B.byUnit[unit] = B.byUnit[unit] or {}
		B.byUnit[unit][btn] = true
		btn.calc = btn.calc or S.NewCalculator()
		self:UpdateAll(btn)
		if old ~= unit then SnapBars(btn.visual) end
	end
end

------------------------------------------------------------------------
-- Power bar visibility. Rules are per power type (which in Classic means per
-- class, and per form for druids), optionally limited to tanks or healers.
------------------------------------------------------------------------
-- rule: always | tank | tankheal | never. role: "TANK" | "HEALER" | ...
function B.PowerRuleAllows(rules, token, role)
	local rule = rules and (rules[token] or rules.OTHER) or "always"
	if rule == "never" then return false end
	if rule == "tank" then return role == "TANK" end
	if rule == "tankheal" then return role == "TANK" or role == "HEALER" end
	-- everyone but players whose role is set to damage (a shadow priest marked DPS): no role set still shows it
	if rule == "notdps" then return role ~= "DAMAGER" end
	return true
end

function B:WantsPower(btn)
	local L = btn.khaliaLayout or ns.db.layouts.party
	local A = Appearance()
	if not L.showPower or A.powerHeight <= 0 then return false end
	local unit = btn.unit
	if not unit or btn.fake or not UnitExists(unit) then return true end
	local _, token = UnitPowerType(unit)
	token = S.Plain(token, nil)
	if not token then return true end
	if token == "MANA" and A.manaHideClasses then
		local _, class = UnitClass(unit)
		class = S.Plain(class, nil)
		if class and A.manaHideClasses[class] then return false end
	end
	return B.PowerRuleAllows(A.powerRules, token, (ns.Roles:Role(unit)))
end

-- Health fills the frame; the power strip (when shown) takes the bottom edge.
-- Visual frames aren't protected, so this is fine in combat.
function B:SetPowerShown(btn, show)
	show = show and true or false
	if btn.powerShown == show then return false end
	btn.powerShown = show
	local v, A = btn.visual, Appearance()
	local inner = A.borderSize
	local ph = show and A.powerHeight or 0
	v.health:ClearAllPoints()
	v.health:SetPoint("TOPLEFT", inner, -inner)
	v.health:SetPoint("BOTTOMRIGHT", -inner, inner + (show and ph + 1 or 0))
	v.power:SetHeight(math.max(1, ph))
	v.power:SetShown(show)
	return true
end

function B:UpdatePowerVisibility(btn)
	if not btn.unit then return end
	if self:SetPowerShown(btn, self:WantsPower(btn)) and btn.powerShown then
		self:UpdatePowerColor(btn)
	end
end

-- Druid shapeshift (power type change): maybe show or hide the bar, then recolour.
function B:UpdateDisplayPower(btn)
	self:UpdatePowerVisibility(btn)
	self:UpdatePowerColor(btn)
end

------------------------------------------------------------------------
-- Layout (sizes, fonts, anchors) - safe to call any time (visuals aren't protected)
------------------------------------------------------------------------
function B:ApplyLayout(btn)
	local A = Appearance()
	local L = btn.khaliaLayout or ns.db.layouts.party
	local v = btn.visual
	local w, h = L.width, L.height
	local bs = A.borderSize
	local tex = TEXTURES[A.texture] or TEXTURES.flat

	v.bg:SetVertexColor(unpack(A.backgroundColor))
	v.baseBorder:SetColor(unpack(A.borderColor))
	v.baseBorder:SetSize(bs)
	v.baseBorder:SetShown(bs > 0)

	local inner = bs
	v.low:ClearAllPoints()
	v.low:SetAllPoints(v.health)
	v.health:SetStatusBarTexture(tex)
	v.power:ClearAllPoints()
	v.power:SetPoint("BOTTOMLEFT", inner, inner)
	v.power:SetPoint("BOTTOMRIGHT", -inner, inner)
	v.power:SetStatusBarTexture(tex)
	btn.powerShown = nil
	self:SetPowerShown(btn, self:WantsPower(btn))

	-- Prediction overlays start where the health fill ends.
	local healthW = math.max(1, w - 2 * inner)
	local fill = v.health:GetStatusBarTexture()
	local function overlay(bar, anchorTex)
		bar:ClearAllPoints()
		bar:SetPoint("TOPLEFT", anchorTex, "TOPRIGHT")
		bar:SetPoint("BOTTOMLEFT", anchorTex, "BOTTOMRIGHT")
		bar:SetWidth(healthW)
		bar:SetStatusBarTexture(tex)
	end
	overlay(v.healBar, fill)
	overlay(v.absorbBar, v.healBar:GetStatusBarTexture())
	v.healAbsorbBar:ClearAllPoints()
	v.healAbsorbBar:SetPoint("TOPRIGHT", fill, "TOPRIGHT")
	v.healAbsorbBar:SetPoint("BOTTOMRIGHT", fill, "BOTTOMRIGHT")
	v.healAbsorbBar:SetWidth(healthW)
	v.healAbsorbBar:SetStatusBarTexture(tex)

	-- Text
	local outline = A.nameOutline and "OUTLINE" or ""
	U.SetFont(v.name, A.nameSize, outline)
	v.name:ClearAllPoints()
	-- corners and edges sit a little in from the border
	local np = A.namePoint
	local nx = np:find("LEFT") and 3 or (np:find("RIGHT") and -3 or 0)
	local ny = np:find("BOTTOM") and 2 or (np:find("TOP") and -2 or 0)
	if np == "CENTER" and A.statusText ~= "none" then ny = 5 end
	v.name:SetPoint(np, v.health, np, nx, ny)
	v.name:SetWidth(w - 6)
	v.name:SetJustifyH(A.namePoint:find("LEFT") and "LEFT" or (A.namePoint:find("RIGHT") and "RIGHT" or "CENTER"))
	U.SetFont(v.status, A.statusSize, "OUTLINE")
	v.status:ClearAllPoints()
	v.status:SetPoint("CENTER", v.health, "CENTER", 0, -6)
	U.SetFont(v.healthText, A.statusSize, "OUTLINE")
	v.healthText:ClearAllPoints()
	v.healthText:SetPoint("CENTER", v.health, "CENTER", 0, -6)

	-- Icons
	local rs = A.roleIconSize
	v.role:SetSize(rs, rs)
	v.role:ClearAllPoints()
	v.role:SetPoint(A.roleIconPoint, v.health, A.roleIconPoint, A.roleIconPoint:find("LEFT") and 2 or -2, A.roleIconPoint:find("TOP") and -2 or 2)
	v.leader:SetSize(rs, rs)
	v.leader:ClearAllPoints()
	-- beside the role icon, on the side towards the middle of the frame (it used to sit on top of it)
	if A.roleIconPoint:find("RIGHT") then
		v.leader:SetPoint("RIGHT", v.role, "LEFT", -1, 0)
	else
		v.leader:SetPoint("LEFT", v.role, "RIGHT", 1, 0)
	end
	v.raidIcon:SetSize(A.raidIconSize, A.raidIconSize)
	v.raidIcon:ClearAllPoints()
	v.raidIcon:SetPoint(A.raidIconPoint, v.health, A.raidIconPoint, 0, A.raidIconPoint:find("TOP") and 2 or 0)
	local rc = math.min(w, h) * 0.6
	v.ready:SetSize(rc, rc)
	v.ready:ClearAllPoints()
	v.ready:SetPoint("CENTER", v.health)
	v.rez:SetSize(rc, rc)
	v.rez:ClearAllPoints()
	v.rez:SetPoint("CENTER", v.health)
	v.summon:SetSize(rc, rc)
	v.summon:ClearAllPoints()
	v.summon:SetPoint("CENTER", v.health)

	v.target.border:SetColor(unpack(A.targetHighlightColor))
	v.target.border:SetSize(math.max(1, bs + 1))
	v.aggro.border:SetSize(math.max(1, bs + 1))

	if ns.Auras then ns.Auras:Layout(btn) end
end

function B:ApplyLayoutAll()
	for _, btn in ipairs(self.all) do self:ApplyLayout(btn) end
	if ns.TestMode then ns.TestMode:Relayout() end
end

------------------------------------------------------------------------
-- Element updates (real units)
------------------------------------------------------------------------
local function IsGone(unit)
	return not UnitIsConnected(unit) or UnitIsDeadOrGhost(unit)
end

-- 0 = alive and online; bits for offline, dead, ghost.
local function GoneState(unit)
	return (UnitIsConnected(unit) and 0 or 1) + (UnitIsDeadOrGhost(unit) and 2 or 0)
		+ (UnitIsGhost and UnitIsGhost(unit) and 4 or 0)
end

-- The secret-value calls below run inside S.Try (a pcall). They are plain functions taking their arguments, not
-- closures made per call: health and range update many times a second across 40 frames.
local function ApplyGradient(bar, unit, curve)
	bar:SetStatusBarColor(UnitHealthPercent(unit, true, curve):GetRGB())
end

local function ApplyLowHealth(tex, unit, curve)
	tex:SetAlpha(UnitHealthPercent(unit, true, curve))
end

local function ApplyPercent(fs, unit, scale)
	fs:SetFormattedText("%d%%", UnitHealthPercent(unit, true, scale))
	fs:SetAlpha(1)
end

local function ApplyDeficit(fs, unit)
	local missing = UnitHealthMissing(unit, true)
	if AbbreviateNumbers then
		fs:SetFormattedText("-%s", AbbreviateNumbers(missing))
	else
		fs:SetFormattedText("-%d", missing)
	end
	local notFull = S.NotFullCurve()
	fs:SetAlpha(notFull and UnitHealthPercent(unit, true, notFull) or 1)
end

local function ApplyRange(v, unit, spell, outAlpha)
	v:SetAlpha(S.SpellRangeAlpha(unit, spell, outAlpha))
end

function B:UpdateHealthColor(btn)
	local unit, v, A = btn.unit, btn.visual, Appearance()
	if not unit then return end
	if btn.tankTarget then
		-- what a tank is fighting: red hostile, yellow neutral, green friendly
		local reaction = UnitReaction and S.Plain(UnitReaction(unit, "player"), nil)
		if reaction and reaction >= 5 then v.health:SetStatusBarColor(0.25, 0.75, 0.30)
		elseif reaction == 4 then v.health:SetStatusBarColor(0.90, 0.80, 0.20)
		else v.health:SetStatusBarColor(0.80, 0.18, 0.15) end
		v.bg:SetVertexColor(unpack(A.backgroundColor))
		return
	end
	local _, class = UnitClass(unit)
	class = S.Plain(class, nil)
	local r, g, b = U.ClassColor(class)
	if unit:find("pet", 1, true) then r, g, b = 0.35, 0.72, 0.38 end

	if not UnitIsConnected(unit) then
		v.health:SetStatusBarColor(0.35, 0.35, 0.35)
	elseif A.healthColor == "custom" then
		local c = A.customHealthColor
		v.health:SetStatusBarColor(c[1], c[2], c[3])
	elseif A.healthColor == "gradient" then
		local curve = S.HealthGradientCurve()
		local ok = curve and S.Try("health-gradient", ApplyGradient, v.health, unit, curve)
		if not ok then v.health:SetStatusBarColor(r, g, b) end
	else
		v.health:SetStatusBarColor(r, g, b)
	end

	local bgA = A.backgroundColor[4]
	if A.dimWhenGone and not UnitIsConnected(unit) then
		v.bg:SetVertexColor(0.18, 0.18, 0.18, bgA)
	elseif A.dimWhenGone and UnitIsDeadOrGhost(unit) then
		v.bg:SetVertexColor(0.30, 0.07, 0.07, bgA)
	elseif A.backgroundMode == "class" then
		v.bg:SetVertexColor(r * 0.25, g * 0.25, b * 0.25, bgA)
	else
		v.bg:SetVertexColor(unpack(A.backgroundColor))
	end
end

function B:UpdateHealth(btn)
	local unit, v = btn.unit, btn.visual
	if not unit then return end
	local maxHP = UnitHealthMax(unit)
	v.health:SetMinMaxValues(0, maxHP)
	if UnitIsDeadOrGhost(unit) or not UnitIsConnected(unit) then
		v.health:SetValue(0)
	else
		S.SetBar(v.health, UnitHealth(unit), true)
	end
	if Appearance().healthColor == "gradient" then self:UpdateHealthColor(btn) end
	self:UpdateHealthText(btn)
	self:UpdatePrediction(btn)
	self:UpdateLowHealth(btn)
end

-- Low health warning: the curve turns the (secret) health % into the red layer's alpha inside the client.
B.LOW_HEALTH_ALPHA = 0.7
function B:UpdateLowHealth(btn)
	local unit, v, A = btn.unit, btn.visual, Appearance()
	if not unit or not A.lowHealth or btn.tankTarget or IsGone(unit) then v.low:Hide() return end
	local curve = S.LowHealthCurve((A.lowHealthThreshold or 30) / 100, B.LOW_HEALTH_ALPHA)
	local ok = curve and S.Try("low-health", ApplyLowHealth, v.low, unit, curve)
	v.low:SetShown(ok and true or false)
end

function B:UpdatePrediction(btn)
	local unit, v, A = btn.unit, btn.visual, Appearance()
	if not unit then return end
	if (not A.healPrediction and not A.absorbs) or IsGone(unit) then
		v.healBar:Hide(); v.absorbBar:Hide(); v.healAbsorbBar:Hide()
		return
	end
	local maxHP = UnitHealthMax(unit)
	local heals, absorbs, healAbsorbs = S.HealPrediction(btn.calc, unit)
	v.healBar:SetMinMaxValues(0, maxHP)
	v.absorbBar:SetMinMaxValues(0, maxHP)
	v.healAbsorbBar:SetMinMaxValues(0, maxHP)
	S.SetBar(v.healBar, heals or 0, true)
	S.SetBar(v.absorbBar, absorbs or 0, true)
	S.SetBar(v.healAbsorbBar, healAbsorbs or 0, true)
	v.healBar:SetShown(A.healPrediction)
	v.absorbBar:SetShown(A.absorbs)
	v.healAbsorbBar:SetShown(A.absorbs)
end

function B:UpdateHealthText(btn)
	local unit, v, A = btn.unit, btn.visual, Appearance()
	local mode = A.statusText
	-- "AFK" (or Dead, Offline) sits in the same spot: the health text waits until it is gone
	if not unit or mode == "none" or IsGone(unit) or v.status:IsShown() then
		v.healthText:Hide()
		return
	end
	local ok
	if mode == "percent" then
		local scale = S.PercentCurve()
		ok = scale and S.Try("health-percent", ApplyPercent, v.healthText, unit, scale)
	elseif mode == "deficit" then
		ok = S.Try("health-deficit", ApplyDeficit, v.healthText, unit)
	end
	v.healthText:SetShown(ok and true or false)
end

function B:UpdatePower(btn)
	local unit, v = btn.unit, btn.visual
	if not unit or not v.power:IsShown() then return end
	local ptype = UnitPowerType(unit)
	v.power:SetMinMaxValues(0, UnitPowerMax(unit, ptype))
	S.SetBar(v.power, UnitPower(unit, ptype), true)
end

function B:UpdatePowerColor(btn)
	local unit, v = btn.unit, btn.visual
	if not unit then return end
	local ptype, token, ar, ag, ab = UnitPowerType(unit)
	local c = PowerBarColor and (PowerBarColor[token] or PowerBarColor[ptype])
	if not UnitIsConnected(unit) then
		v.power:SetStatusBarColor(0.35, 0.35, 0.35)
	elseif not Appearance().powerColorByType then
		v.power:SetStatusBarColor(0.30, 0.50, 0.85)
	elseif c then
		v.power:SetStatusBarColor(c.r, c.g, c.b)
	elseif ar then
		v.power:SetStatusBarColor(ar, ag, ab)
	else
		v.power:SetStatusBarColor(0.30, 0.50, 0.85)
	end
	self:UpdatePower(btn)
end

function B:UpdateName(btn)
	local unit, v, A = btn.unit, btn.visual, Appearance()
	if not unit then return end
	local name = UnitName(unit)
	if issecret(name) then
		v.name:SetText(name) -- can't shorten a secret string; display as-is
	else
		v.name:SetText(Utf8Sub(name or "?", A.nameLength))
	end
	local dim = A.dimWhenGone and IsGone(unit) and 0.55 or 1
	if A.nameClassColor then
		local _, class = UnitClass(unit)
		local r, g, b = U.ClassColor(S.Plain(class, nil))
		v.name:SetTextColor(r * dim, g * dim, b * dim)
	else
		v.name:SetTextColor(dim, dim, dim)
	end
end

local SUMMON_ATLAS = {
	Pending = "RaidFrame-Icon-SummonPending",
	Accepted = "RaidFrame-Icon-SummonAccepted",
	Declined = "RaidFrame-Icon-SummonDeclined",
}

-- Incoming summon (readable for group members; guarded in case it's ever secret).
local function SummonAtlas(unit)
	if not (C_IncomingSummon and C_IncomingSummon.HasIncomingSummon) then return nil end
	local has = S.Plain(C_IncomingSummon.HasIncomingSummon(unit), false)
	if not has then return nil end
	local status = S.Plain(C_IncomingSummon.IncomingSummonStatus(unit), nil)
	local SS = Enum.SummonStatus
	if not (SS and status) then return SUMMON_ATLAS.Pending end
	if status == SS.Accepted then return SUMMON_ATLAS.Accepted end
	if status == SS.Declined then return SUMMON_ATLAS.Declined end
	if status == SS.Pending then return SUMMON_ATLAS.Pending end
	return nil
end
B.SummonAtlas = SummonAtlas

function B:UpdateStatus(btn)
	local unit, v = btn.unit, btn.visual
	if not unit then return end
	local text
	if not UnitIsConnected(unit) then
		text = PLAYER_OFFLINE or "Offline"
	elseif UnitIsGhost and UnitIsGhost(unit) then
		text = "Ghost"
	elseif UnitIsDead(unit) then
		text = DEAD or "Dead"
	else
		local afk = S.Plain(UnitIsAFK(unit), false)
		if afk then text = "AFK" end
	end
	if text then
		v.status:SetText(text)
		v.status:Show()
		v.healthText:Hide()
	elseif v.status:IsShown() then
		v.status:Hide()
		self:UpdateHealthText(btn) -- back from AFK: the health text returns at once
	end
	local rez = UnitHasIncomingResurrection and S.Plain(UnitHasIncomingResurrection(unit), false)
	v.rez:SetShown(rez and UnitIsDeadOrGhost(unit) and true or false)

	local atlas = Appearance().summonIcon and not v.rez:IsShown() and SummonAtlas(unit)
	if atlas and pcall(v.summon.SetAtlas, v.summon, atlas) then
		v.summon:Show()
	else
		v.summon:Hide()
	end
end

-- The heal whose range decides the fade (40 yards), per class: the first one you know. Cached until spells change.
local RANGE_SPELLS = {
	PRIEST = { "Lesser Heal", "Heal", "Flash Heal" },
	DRUID = { "Healing Touch", "Rejuvenation" },
	SHAMAN = { "Healing Wave", "Lesser Healing Wave" },
	PALADIN = { "Holy Light", "Flash of Light" },
}
local rangeSpell
function B.RangeSpell()
	if rangeSpell == nil then
		rangeSpell = false
		local _, class = UnitClass("player")
		for _, name in ipairs(RANGE_SPELLS[class] or {}) do
			local ids = ns.Auras and ns.Auras:ResolveSpells(name, true) or {}
			if ids[1] then rangeSpell = ids[1]; break end
		end
	end
	return rangeSpell or nil
end
ns:RegisterEvent("SPELLS_CHANGED", function() rangeSpell = nil end)

function B:UpdateRange(btn)
	local unit, v = btn.unit, btn.visual
	if not unit then return end
	local G = ns.db.general
	if not G.rangeFade then
		v:SetAlpha(1)
		return
	end
	if not UnitIsConnected(unit) then
		v:SetAlpha(G.rangeAlpha)
		return
	end
	S.Try("range", ApplyRange, v, unit, G.rangeBySpell ~= false and B.RangeSpell() or nil, G.rangeAlpha)
end

function B:UpdateRole(btn)
	local unit, v, A = btn.unit, btn.visual, Appearance()
	if not unit or not A.roleIcon then v.role:Hide() return end
	-- Assigned role, or the guessed tank when the group has no roles (Modules/Roles.lua).
	local role = ns.Roles:Role(unit)
	local coords = ROLE_COORDS[role]
	if not coords or (role == "DAMAGER" and A.hideDamagerIcon) then
		v.role:Hide()
		return
	end
	v.role:SetTexCoord(coords[1], coords[2], coords[3], coords[4])
	v.role:Show()
end

function B:UpdateLeader(btn)
	local unit, v = btn.unit, btn.visual
	if not unit or not Appearance().leaderIcon then v.leader:Hide() return end
	local leader = S.Plain(UnitIsGroupLeader(unit), false)
	local assist = S.Plain(UnitIsGroupAssistant(unit), false) and IsInRaid()
	if leader then
		v.leader:SetTexture("Interface\\GroupFrame\\UI-Group-LeaderIcon")
		v.leader:Show()
	elseif assist then
		v.leader:SetTexture("Interface\\GroupFrame\\UI-Group-AssistantIcon")
		v.leader:Show()
	else
		v.leader:Hide()
	end
end

function B:UpdateRaidIcon(btn)
	local unit, v = btn.unit, btn.visual
	if not unit or not Appearance().raidIcon then v.raidIcon:Hide() return end
	v.raidIcon:Show()
	S.Try("raid-icon", S.SetRaidIcon, v.raidIcon, unit)
end

function B:UpdateTarget(btn)
	local unit, v = btn.unit, btn.visual
	if not unit or not Appearance().targetHighlight then v.target:Hide() return end
	ShowBool(v.target, UnitIsUnit(unit, "target"))
end

function B:UpdateAggro(btn)
	local unit, v = btn.unit, btn.visual
	local A = Appearance()
	if not unit or not A.aggroBorder or (A.aggroSkipTanks and ns.Roles:IsTank(unit)) then v.aggro:Hide() return end
	local status = UnitThreatSituation(unit)
	if issecret(status) or not status or status < 2 then
		v.aggro:Hide()
		return
	end
	-- 3 = tanking (red), 2 = has aggro but someone else is higher on threat (orange)
	v.aggro.border:SetColor(1, status == 3 and 0.15 or 0.6, 0.1, 1)
	v.aggro:Show()
end

-- Ready check state comes from event payloads (readable), cached per unit.
B.readyState = {}
function B:UpdateReady(btn)
	local unit, v = btn.unit, btn.visual
	local state = unit and B.readyState[unit]
	if not state or not Appearance().readyCheck then v.ready:Hide() return end
	v.ready:SetTexture(READY_TEX[state])
	v.ready:Show()
end

-- Health events: refresh the dead/offline look only when that state changes.
function B:UpdateGone(btn)
	local state = GoneState(btn.unit)
	if state == btn.goneState then return end
	btn.goneState = state
	self:UpdateStatus(btn)
	self:UpdateHealthColor(btn)
	self:UpdateName(btn)
	self:UpdatePrediction(btn)
end

function B:UpdateAll(btn)
	if not btn.unit or not btn.visual then return end
	if not UnitExists(btn.unit) then return end
	btn.goneState = GoneState(btn.unit)
	self:UpdateHealthColor(btn)
	self:UpdateHealth(btn)
	self:UpdatePowerVisibility(btn)
	self:UpdatePowerColor(btn)
	self:UpdateName(btn)
	self:UpdateStatus(btn)
	self:UpdateRange(btn)
	self:UpdateRole(btn)
	self:UpdateLeader(btn)
	self:UpdateRaidIcon(btn)
	self:UpdateTarget(btn)
	self:UpdateAggro(btn)
	self:UpdateReady(btn)
	if ns.Auras then ns.Auras:Update(btn) end
	if ns.MissingBuff then ns.MissingBuff:Update(btn) end
	if ns.FiveSecond then ns.FiveSecond:Update(btn) end
end

function B:UpdateAllButtons()
	for _, btn in ipairs(self.all) do
		if btn:IsVisible() then self:UpdateAll(btn) end
	end
end

------------------------------------------------------------------------
-- Events
------------------------------------------------------------------------
local function ForUnit(unit, fn)
	local set = unit and B.byUnit[unit]
	if not set then return end
	for btn in pairs(set) do
		if btn.unit == unit then fn(B, btn) end
	end
end

local function ForAll(fn)
	for _, btn in ipairs(B.all) do
		if btn.unit and btn:IsVisible() then fn(B, btn) end
	end
end

local unitEvents = {
	UNIT_HEALTH = B.UpdateHealth,
	UNIT_MAXHEALTH = B.UpdateHealth,
	UNIT_HEAL_PREDICTION = B.UpdatePrediction,
	UNIT_ABSORB_AMOUNT_CHANGED = B.UpdatePrediction,
	UNIT_HEAL_ABSORB_AMOUNT_CHANGED = B.UpdatePrediction,
	UNIT_POWER_UPDATE = B.UpdatePower,
	UNIT_MAXPOWER = B.UpdatePower,
	UNIT_DISPLAYPOWER = B.UpdateDisplayPower,
	UNIT_NAME_UPDATE = B.UpdateName,
	UNIT_CONNECTION = B.UpdateAll,
	UNIT_FLAGS = B.UpdateStatus,
	UNIT_THREAT_SITUATION_UPDATE = B.UpdateAggro,
	UNIT_IN_RANGE_UPDATE = B.UpdateRange,
	UNIT_PHASE = B.UpdateRange,
	INCOMING_RESURRECT_CHANGED = B.UpdateStatus,
	INCOMING_SUMMON_CHANGED = B.UpdateStatus,
	PLAYER_FLAGS_CHANGED = B.UpdateStatus,
}

function B:RegisterEvents()
	for event, fn in pairs(unitEvents) do
		ns:RegisterEvent(event, function(_, unit)
			ForUnit(unit, fn)
			if event == "UNIT_HEALTH" then
				ForUnit(unit, B.UpdateGone)
			elseif event == "UNIT_FLAGS" then
				ForUnit(unit, B.UpdateHealthColor)
				ForUnit(unit, B.UpdateName)
			end
		end)
	end
	ns:RegisterEvent("PLAYER_TARGET_CHANGED", function() ForAll(B.UpdateTarget) end)
	ns:RegisterEvent("RAID_TARGET_UPDATE", function() ForAll(B.UpdateRaidIcon) end)
	ns:RegisterEvent("PARTY_LEADER_CHANGED", function() ForAll(B.UpdateLeader) end)
	ns:RegisterEvent("PLAYER_ROLES_ASSIGNED", function() ForAll(B.UpdateRole) end)
	ns:Listen("RolesChanged", function()
		ForAll(B.UpdateRole)
		ForAll(B.UpdatePowerVisibility)
		ForAll(B.UpdateAggro)
	end)
	-- A raid filling up sends a burst of roster events; the full refresh of every frame (which also reads auras for
	-- the missing buff mark) runs once per burst. Buttons that got a new player update at once (SetUnit).
	local rosterPending = false
	ns:RegisterEvent("GROUP_ROSTER_UPDATE", function()
		ns.Headers:OnRosterChanged()
		if rosterPending then return end
		rosterPending = true
		C_Timer.After(0.1, function()
			rosterPending = false
			ForAll(B.UpdateAll)
		end)
	end)
	ns:RegisterEvent("PLAYER_ENTERING_WORLD", function() ForAll(B.UpdateAll) end)

	-- Ready check (payloads are readable)
	local readyGen = 0
	ns:RegisterEvent("READY_CHECK", function()
		readyGen = readyGen + 1
		wipe(B.readyState)
		for unit in pairs(B.byUnit) do B.readyState[unit] = "waiting" end
		ForAll(B.UpdateReady)
	end)
	ns:RegisterEvent("READY_CHECK_CONFIRM", function(_, unit, isReady)
		if not unit or issecret(isReady) then return end
		B.readyState[unit] = isReady and "ready" or "notready"
		-- The payload may name the unit differently from our button (raidN vs player).
		for token in pairs(B.byUnit) do
			if token ~= unit and UnitIsUnit(token, unit) then B.readyState[token] = B.readyState[unit] end
		end
		ForAll(B.UpdateReady)
	end)
	ns:RegisterEvent("READY_CHECK_FINISHED", function()
		for unit, state in pairs(B.readyState) do
			if state == "waiting" then B.readyState[unit] = "notready" end
		end
		ForAll(B.UpdateReady)
		local gen = readyGen
		C_Timer.After(6, function()
			if gen ~= readyGen then return end
			wipe(B.readyState)
			ForAll(B.UpdateReady)
		end)
	end)

	-- Tank targets ("raid3target"): the game sends no unit events for these, so they are polled.
	C_Timer.NewTicker(0.2, function()
		for _, btn in ipairs(B.all) do
			if btn.tankTarget and btn.unit and btn:IsVisible() then
				if UnitExists(btn.unit) then
					btn.visual:Show()
					B:UpdateAll(btn)
				else
					btn.visual:Hide()
				end
			end
		end
	end)

	-- Range has no reliable push for every case; poll lightly as a backstop.
	C_Timer.NewTicker(0.5, function()
		if not ns.db.general.rangeFade then return end
		ForAll(B.UpdateRange)
	end)
end
