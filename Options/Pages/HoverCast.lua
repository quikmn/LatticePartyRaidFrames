local _, ns = ...
local W, O, U, T = ns.Widgets, ns.Options, ns.Util, ns.Theme
local HC, CC = ns.HoverCast, ns.ClickCast

local QUESTION = "Interface\\Icons\\INV_Misc_QuestionMark"

local MODIFIER_KEYS = { LSHIFT = true, RSHIFT = true, LCTRL = true, RCTRL = true, LALT = true, RALT = true }

-- A button that records the next key press (with modifiers) as a binding string.
local function KeyCapture(onKey)
	local IDLE = "Click, then press a key"
	local b = W.Button(nil, IDLE, nil, 220)
	local capturing = false
	local shown -- the key picked so far: cancelling puts it back on the button (the key is still picked)
	local function stop(text)
		capturing = false
		b:EnableKeyboard(false)
		b:SetScript("OnKeyDown", nil)
		if text then shown = text end
		b:SetText(shown or IDLE)
	end
	b:SetScript("OnClick", function()
		if InCombatLockdown() then return end
		capturing = true
		b:SetText("|cffffd100Press a key (Esc cancels)|r")
		b:EnableKeyboard(true)
		b:SetPropagateKeyboardInput(false)
		b:SetScript("OnKeyDown", function(_, key)
			if not capturing or MODIFIER_KEYS[key] then return end
			if key == "ESCAPE" then stop() return end
			local combo = (IsAltKeyDown() and "ALT-" or "") .. (IsControlKeyDown() and "CTRL-" or "")
				.. (IsShiftKeyDown() and "SHIFT-" or "") .. key
			stop(HC.Describe(combo))
			onKey(combo)
		end)
	end)
	b:SetScript("OnHide", function() if capturing then stop() end end)
	-- while it waits for a key it takes every key: never into a fight
	b:RegisterEvent("PLAYER_REGEN_DISABLED")
	b:SetScript("OnEvent", function() if capturing then stop() end end)
	b.IsCapturing = function() return capturing end
	return b
end

O:RegisterPage("hovercast", "Hover-casting", nil, function(s)
	W.Header(s, "Hover-casting", "Press a key to cast on whoever your mouse is over: a Lattice frame, another unit frame, or the player in the world. Saved per character.")
	W.Note(s, "For each key you choose who the spell is for (a friend, an enemy or either) and what happens when nobody fitting is under the mouse: use your target, use yourself, or do nothing. The key no longer does what it did before while it's bound here, so pick keys you don't need for anything else.")
	if InCombatLockdown() then
		W.Note(s, "|cffffcc66You're in combat. Changes apply when combat ends.|r")
	end

	W.Header(s, "Your keys")
	W.List(s, {
		items = function() return HC:List() end,
		empty = "No hover-cast keys yet. Add one below.",
		rowHeight = 40,
		icon = function(h) return h.action == "spell" and (CC.SpellIcon(h.value) or QUESTION) or nil end,
		-- the key on top, then the spell and who it lands on
		title = function(h) return HC.Describe(h.key) end,
		color = function() return T.accent end,
		detail = function(h)
			if h.action ~= "spell" then return "Macro" end
			local chain = { (h.side == "harm" and "enemy" or h.side == "any" and "anyone" or "friend") .. " under the mouse" }
			if h.fallback ~= false then chain[#chain + 1] = "target" end
			if h.self and h.side ~= "harm" then chain[#chain + 1] = "you" end
			local name = CC.SpellName(h.value) or ("Spell #" .. tostring(h.value))
			return name .. ": " .. table.concat(chain, ", then ")
		end,
		buttons = { { label = "Remove", width = 76, style = "danger", confirm = true, onClick = function(h)
			for i, other in ipairs(HC:List()) do
				if other == h then HC:Remove(i) break end
			end
			O:RebuildPage("hovercast")
		end } },
	})

	W.Header(s, "Cast on me", "A friendly spell lands on you when nobody fitting is under the mouse and you have no fitting target.",
		{ "self cast", "self", "myself", "fallback", "cast on me" })
	local draft -- the key being added (below)
	W.Toggle(s, {
		label = "New keys cast on me when nobody else fits", key = "general.hoverCastSelf",
		keywords = { "self cast", "self", "myself", "fallback", "default" },
		desc = "Turns the \"cast on me\" switch below on for each new key: a friendly spell then lands on you when nobody fitting is under the mouse and you have no fitting target. Enemy keys never cast on you. Keys you already have keep their own choice (remove and add a key to change it).",
		get = function() return ns.db.general.hoverCastSelf ~= false end,
		set = function(v)
			ns.db.general.hoverCastSelf = v and true or false
			if draft then draft.self = ns.db.general.hoverCastSelf end
		end,
	})
	W.Note(s, "This is where each new key's \"cast on me\" switch starts (below). Keys you already have keep their own choice. Enemy keys never cast on you.")

	W.Header(s, "Add a hover-cast key")
	draft = { key = nil, action = "spell", value = nil, fallback = true, side = "help", self = ns.db.general.hoverCastSelf ~= false, macro = "" }

	-- a setting row: "Key" on the left, the button that records it on the right
	local keyRow = CreateFrame("Frame")
	keyRow:SetParent(s.parent)
	keyRow.eluiRow = true
	local keyLabel = W.Text(keyRow, T.font, T.text)
	keyLabel:SetPoint("LEFT")
	keyLabel:SetText("Key")
	local capture = KeyCapture(function(combo) draft.key = combo end)
	capture:SetParent(keyRow)
	capture:SetPoint("RIGHT")
	s:Add(keyRow, 40, 0)

	W.Dropdown(s, { label = "Who it's for",
		desc = "Friend for heals and buffs, enemy for damage, either for spells that do both (Holy Shock, Dispel Magic).",
		items = { { value = "help", text = "A friend" }, { value = "harm", text = "An enemy" }, { value = "any", text = "Friend or enemy" } },
		get = function() return draft.side end,
		set = function(v)
			draft.side = v
			-- a spell picked for the other side (a heal on an enemy key) would never cast: clear it
			if draft.value and v ~= "any" then
				local fits = false
				for _, it in ipairs(O.SpellbookSpells(v)) do
					if it.value == draft.value then fits = true break end
				end
				if not fits then draft.value = nil end
			end
			s:RefreshAll()
		end })
	W.Dropdown(s, { label = "Spell (from your spellbook)", items = function() return O.SpellbookSpells(draft.side) end, width = 300,
		format = CC.SpellName,
		get = function() return draft.value end,
		set = function(v) draft.value = v; draft.action = "spell" end })

	local feedback -- the line under the add button (made below)
	W.Input(s, { label = "...or type a spell name or ID", desc = "Press Enter to pick it.", placeholder = "Flash Heal, or 2061",
		onEnter = function(text)
			local ids = ns.Auras:ResolveSpells(text)
			if ids[1] then
				draft.value = ids[#ids]
				draft.action = "spell"
				feedback.text:SetText(" ")
				s:RefreshAll()
			else
				feedback.text:SetText("|cffff7070No spell found. Type a spell you know, like Flash Heal, or its ID, like 2061.|r")
			end
		end,
	})

	W.Toggle(s, { label = "If nobody fitting is under the mouse, cast on my target",
		get = function() return draft.fallback end, set = function(v) draft.fallback = v end })
	W.Toggle(s, { label = "If there's still nobody, cast on me (friendly spells only)",
		disabled = function() return draft.side == "harm" end,
		get = function() return draft.self and draft.side ~= "harm" end, set = function(v) draft.self = v end })

	W.AddButton(s, W.Button(nil, "Add hover-cast key", function()
		if not draft.key then
			feedback.text:SetText("|cffff7070Click the key box and press a key first.|r")
			return
		end
		if not draft.value then
			feedback.text:SetText("|cffff7070Pick or type a spell first.|r")
			return
		end
		HC:Add({ key = draft.key, action = "spell", value = draft.value, fallback = draft.fallback, side = draft.side,
			self = draft.self and draft.side ~= "harm" })
		O:RebuildPage("hovercast")
	end, 170, "accent"))
	feedback = W.Note(s, " ")
end)
