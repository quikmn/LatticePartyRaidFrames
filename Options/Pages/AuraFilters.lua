local _, ns = ...
local W, O, U, T = ns.Widgets, ns.Options, ns.Util, ns.Theme
local A, CC = ns.Auras, ns.ClickCast

local function Rebuild() O:RebuildPage("aurafilters") end

-- One list: icon, name and ID per aura, buttons to move it to the other list or take it off.
local function ListSection(s, mode, title)
	local entries = A:ListEntries(mode)
	W.Header(s, title .. " (" .. #entries .. ")")
	local other = mode == "show" and "hide" or "show"
	W.List(s, {
		items = function() return entries end,
		empty = "Nothing here yet.",
		icon = function(e) return CC.SpellIcon(e.id) or "Interface\\Icons\\INV_Misc_QuestionMark" end,
		title = function(e) return e.name end,
		detail = function(e) return tostring(e.id) end,
		titleWidth = 180,
		buttons = {
			{ label = other == "hide" and "Never show" or "Always show", width = 100,
				onClick = function(e) A:SetListMode(e.id, other); Rebuild() end },
			{ label = "Remove", width = 76, style = "danger", onClick = function(e) A:SetListMode(e.id, nil); Rebuild() end },
		},
	})
end

O:RegisterPage("aurafilters", "Aura filters", nil, function(s)
	W.Header(s, "Aura filters", "Pick buffs and debuffs that always show, or never show, on your frames.",
		{ "filter", "whitelist", "blacklist", "always show", "never show", "hide" })
	W.Note(s, "|cffffffffAlways show|r puts the aura first in the buff or debuff row, even when someone else cast it. |cffffffffNever show|r hides it everywhere: icons, the boss slot and the dispel highlight.")
	W.Note(s, "Quick way: |cffffffffCtrl+Alt+Right-click|r a frame (out of combat) and pick one of that player's auras.")
	W.Note(s, "Buffs always work. For debuffs on friendly players the game only lets addons pick out a few spells by ID (such as Recently Bandaged); other debuffs keep showing as usual.", T.muted)

	-- Add by name or ID
	local status
	local row = CreateFrame("Frame")
	local box = W.EditBox(row, 180, 26)
	box:SetPoint("LEFT")
	local function add(mode)
		local ids = A:ResolveSpells(box:GetText())
		if #ids == 0 then
			status.text:SetText("|cffef5d5dNo spell found. Type a spell you know, like Flurry, or its ID, like 12966.|r")
			return
		end
		for _, id in ipairs(ids) do A:SetListMode(id, mode, true) end
		A:Refresh()
		box:SetText("")
		Rebuild()
	end
	local show = W.Button(row, "Always show", function() add("show") end, 110, "accent")
	show:SetPoint("LEFT", box, "RIGHT", 8, 0)
	local hide = W.Button(row, "Never show", function() add("hide") end, 110)
	hide:SetPoint("LEFT", show, "RIGHT", 6, 0)
	box:SetScript("OnEnterPressed", function() add("hide") end)
	W.Tooltip(box, "Spell name or ID", "A name you know picks up every rank. Several IDs can be separated by commas. Enter adds it to Never show.")
	s:Add(row, 26, 6)
	status = W.Note(s, " ")

	-- Pick from a player
	local pickStatus
	W.AddButton(s, W.Button(nil, "Pick from my target", function()
		local unit = UnitExists("target") and UnitCanAssist("player", "target") and "target" or "player"
		local list, err = A:CurrentAuras(unit)
		if not list then pickStatus.text:SetText("|cffef5d5d" .. err .. "|r") return end
		if #list == 0 then pickStatus.text:SetText("No auras on " .. (unit == "player" and "you" or "your target") .. " right now.") return end
		ns.UnitMenu:OpenAuras(unit)
	end, 170))
	pickStatus = W.Note(s, "Lists your target's auras, or your own when you have no friendly target.")

	ListSection(s, "show", "Always show", nil)
	ListSection(s, "hide", "Never show", nil)

	-- Share
	W.Header(s, "Share", "Plain text, one per line: |cffffffffshow 10060|r or |cffffffffhide Flurry|r. Lines starting with # are ignored.",
		{ "export", "import", "copy", "paste", "reset" })
	local area = W.TextArea(s.parent, s.width, 110)
	s:Add(area, 110)
	local msg
	local function import(replace)
		local n, bad = A:ImportLists(area.box:GetText(), replace)
		if n == 0 then
			msg.text:SetText("|cffef5d5dNothing to import. Paste lines like \"hide 12966\" into the box.|r")
			return
		end
		local skipped = ""
		if #bad > 0 then
			skipped = string.format(" %d line(s) skipped (unknown spell or missing show/hide): %s", #bad, ns.Escape(table.concat(bad, " / ")))
		end
		ns:Printf("Aura filters: %d spell(s) %s.%s", n, replace and "now make up the lists" or "added", skipped)
		Rebuild()
	end
	W.ButtonRow(s, { search = false,
		{ label = "Export", width = 100, onClick = function()
			area.box:SetText(A:ExportLists())
			area.box:HighlightText()
			area.box:SetFocus()
			msg.text:SetText("|cff62cf88The list is selected in the box. Press Ctrl+C to copy it.|r")
		end },
		{ label = "Add from text", width = 130, onClick = function() import(false) end },
	})
	W.ButtonRow(s, { search = false,
		{ label = "Replace with text", width = 160, confirm = true, onClick = function() import(true) end },
		{ label = "Reset to defaults", width = 160, confirm = true, onClick = function() A:ResetLists(); Rebuild() end },
	})
	msg = W.Note(s, " ")
end)
