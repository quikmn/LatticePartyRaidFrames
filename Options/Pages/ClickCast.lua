local _, ns = ...
local W, O, U, T = ns.Widgets, ns.Options, ns.Util, ns.Theme
local CC = ns.ClickCast

local function rgba(c) return c[1], c[2], c[3], c[4] or 1 end

-- Helpful, non-passive spells in the player's spellbook (highest rank per name).
-- Your spellbook's active spells, by name: side "help" = helpful ones (the default), "harm" = harmful ones, "any" = all.
local function SpellbookSpells(side)
	side = side or "help"
	local out, seen = {}, {}
	if not (C_SpellBook and C_SpellBook.GetNumSpellBookSkillLines) then return out end
	local bank = Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player or 0
	for line = 1, C_SpellBook.GetNumSpellBookSkillLines() do
		local info = C_SpellBook.GetSpellBookSkillLineInfo(line)
		if info then
			for slot = info.itemIndexOffset + 1, info.itemIndexOffset + info.numSpellBookItems do
				local item = C_SpellBook.GetSpellBookItemInfo(slot, bank)
				if item and item.spellID and item.name and not item.isPassive and not seen[item.name] then
					local helpful = C_SpellBook.IsSpellBookItemHelpful and C_SpellBook.IsSpellBookItemHelpful(slot, bank)
					local fits = side == "any" or side == "help" and helpful
					if side == "harm" then
						-- harmful spells, not everything that isn't helpful (that would list mounts, tracking, Hearthstone...)
						if C_SpellBook.IsSpellBookItemHarmful then
							fits = C_SpellBook.IsSpellBookItemHarmful(slot, bank)
						else
							fits = not helpful
						end
					end
					if fits then
						seen[item.name] = true
						out[#out + 1] = { value = item.spellID, text = item.name }
					end
				end
			end
		end
	end
	table.sort(out, function(a, b) return a.text < b.text end)
	if #out > 30 then for i = #out, 31, -1 do out[i] = nil end end
	return out
end

local function HelpfulSpells() return SpellbookSpells("help") end
O.HelpfulSpells = HelpfulSpells
O.SpellbookSpells = SpellbookSpells

local MOD_ITEMS = {
	{ value = "", text = "No modifier" }, { value = "shift", text = "Shift" }, { value = "ctrl", text = "Ctrl" },
	{ value = "alt", text = "Alt" }, { value = "ctrl-shift", text = "Ctrl + Shift" }, { value = "alt-shift", text = "Alt + Shift" },
	{ value = "alt-ctrl", text = "Alt + Ctrl" }, { value = "alt-ctrl-shift", text = "Alt + Ctrl + Shift" },
}

O:RegisterPage("clickcast", "Click-casting", nil, function(s)
	W.Header(s, "Click-casting", "Click a frame to cast on that player. Bindings are saved per character.")
	W.Note(s, "|cffffffffCtrl+Alt+Right-click|r opens Lattice's own frame menu (tank choice, aura filters) unless you bind it to something here.")
	if InCombatLockdown() then
		W.Note(s, "|cffffcc66You're in combat. Changes apply when combat ends.|r")
	end

	-- Current bindings
	W.Header(s, "Your bindings")
	W.List(s, {
		items = function() return ns.char.bindings end,
		empty = "No bindings yet. Add one below.",
		icon = function(b) return b.action == "spell" and (CC.SpellIcon(b.value) or "Interface\\Icons\\INV_Misc_QuestionMark") or nil end,
		title = function(b) return CC.Describe(b) end,
		color = function() return T.accent end,
		detail = function(b) return CC.DescribeAction(b) end,
		titleWidth = 150,
		buttons = { { label = "Remove", width = 76, style = "danger", confirm = true, onClick = function(b)
			for i, other in ipairs(ns.char.bindings) do
				if other == b then CC:Remove(i) break end
			end
			O:RebuildPage("clickcast")
		end } },
	})

	-- Add form
	W.Header(s, "Add a binding")
	local feedback -- the line under Add binding (made below)
	local draft = { button = 1, mods = "", action = "spell", value = nil, macro = "" }

	W.Dropdown(s, { label = "Mouse button", items = CC.BUTTONS,
		get = function() return draft.button end, set = function(v) draft.button = v end })
	W.Dropdown(s, { label = "Modifier", items = MOD_ITEMS,
		get = function() return draft.mods end, set = function(v) draft.mods = v end })
	W.Dropdown(s, { label = "Action", items = CC.ACTIONS,
		get = function() return draft.action end, set = function(v) draft.action = v end })

	local notSpell = function() return draft.action ~= "spell" end
	W.Dropdown(s, { label = "Spell (from your spellbook)", items = HelpfulSpells, width = 300,
		format = CC.SpellName, disabled = notSpell,
		get = function() return draft.value end,
		set = function(v) draft.value = v; draft.action = "spell"; s:RefreshAll() end })

	W.Input(s, { label = "...or type a spell name or ID", desc = "Press Enter to pick it.", placeholder = "Renew, or 139",
		onEnter = function(text)
			local ids = ns.Auras:ResolveSpells(text)
			if ids[1] then
				draft.value = ids[#ids] -- last match is usually the highest rank
				draft.action = "spell"
				feedback.text:SetText(" ")
				s:RefreshAll()
			else
				feedback.text:SetText("|cffff7070No spell found. Type a spell you know, like Renew, or its ID, like 139.|r")
			end
		end,
	})

	local macroRow = CreateFrame("Frame")
	macroRow:SetParent(s.parent)
	local macroLabel = W.Text(macroRow, T.font, T.text)
	macroLabel:SetPoint("TOPLEFT")
	macroLabel:SetText("Macro text, for Run macro (@mouseover is the player you clicked)")
	local macro = W.TextArea(macroRow, s.width, 60)
	macro:SetPoint("TOPLEFT", 0, -20)
	macro.box:SetScript("OnTextChanged", function(self) draft.macro = self:GetText() end)
	s:Add(macroRow, 82)

	W.AddButton(s, W.Button(nil, "Add binding", function()
		local binding = { button = draft.button, mods = draft.mods, action = draft.action }
		if draft.action == "spell" then
			if not draft.value then
				feedback.text:SetText("|cffff7070Pick or type a spell first.|r")
				return
			end
			binding.value = draft.value
		elseif draft.action == "macro" then
			if (draft.macro or "") == "" then
				feedback.text:SetText("|cffff7070Write the macro text first.|r")
				return
			end
			binding.value = draft.macro
		end
		CC:Add(binding)
		O:RebuildPage("clickcast")
	end, 140, "accent"))
	feedback = W.Note(s, " ")
	W.Note(s, "Adding a binding to a button and modifier that's already used replaces the old one.")
end)
