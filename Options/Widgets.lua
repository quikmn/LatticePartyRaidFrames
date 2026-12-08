-- Lattice options: the widgets are EverlookUI's (Libs\EverlookUI), the family's rounded cards, switches, sliders,
-- dropdowns and buttons. This file only fits them to how Lattice's pages call them:
--   opt.key       the setting's key for chat and AI help (Options.Bind sets it); the search knows it too
--   f.setting     { type, opt } on every bound control: AI help reads the settings from the controls (Options/AIHelp.lua)
--   W.Header(stack, text, sub, keywords)   a heading the settings search finds by its keywords
local _, ns = ...
local EUI = LibStub("EverlookUI-1")
local W = {}
ns.Widgets = W

W.Text = EUI.Text
W.Tooltip = EUI.Tooltip
W.Button = EUI.Button
W.ConfirmButton = EUI.ConfirmButton
W.EditBox = EUI.EditBox
W.TextArea = EUI.TextArea
W.ScrollPage = EUI.ScrollPage
W.ClosePopup = EUI.ClosePopup
W.CloseOnEscape = EUI.CloseOnEscape -- not UISpecialFrames (that list taints Blizzard's Escape handling)
-- called through the table, so a test can stand in for it
function W.OpenPopup(...) return EUI.OpenPopup(...) end

-- A plain stack (the app's pages get a card stack from EverlookUI; this one is for tests and odd places).
function W.Stack(parent, width) return EUI.Stack(parent, width, ns.Theme) end

-- The search and chat know a control by its key.
local function keyed(opt)
	if opt.key and not opt.searchKey then opt.searchKey = opt.key end
	return opt
end

local function bound(kind, make)
	return function(stack, opt)
		local f = make(stack, keyed(opt))
		f.setting = { type = kind, opt = opt }
		return f
	end
end
W.Toggle = bound("bool", EUI.Toggle)
W.Slider = bound("number", EUI.Slider)
W.Dropdown = bound("choice", EUI.Dropdown)
W.Color = bound("color", EUI.Color)
W.Input = EUI.Input
W.List = EUI.List
W.ButtonRow = EUI.ButtonRow

-- A heading; with `keywords` the settings search finds the section by them (a section of buttons and lists).
function W.Header(stack, text, sub, keywords)
	local f = EUI.Header(stack, text, sub)
	if keywords and rawget(f, "eluiKind") == "heading" then
		f.searchInfo = { label = text, desc = sub, keywords = keywords }
		if stack.app then stack.app:IndexWidget(stack, f) end
	end
	return f
end

function W.Note(stack, text, color) return EUI.Note(stack, text, color) end

-- A button on a line of its own, at its own width (not stretched across the card).
function W.AddButton(stack, button, height)
	local row = CreateFrame("Frame")
	row:SetParent(stack.parent)
	button:SetParent(row)
	button:ClearAllPoints()
	button:SetPoint("LEFT", row, "LEFT", 0, 0)
	if button.Refresh then function row:Refresh() button:Refresh() end end
	stack:Add(row, height or 26, 12)
	return button
end

-- A picture across the top of a page (a 4:1 image): as wide as the page, at most maxH tall, outside the cards.
-- When the page is wider or narrower than 4:1 at that height it is cropped (top and bottom, or the sides), never
-- stretched.
function W.Banner(stack, path, maxH)
	local f = CreateFrame("Frame")
	f.eluiKind = "heading" -- full width, not in a card
	local t = f:CreateTexture(nil, "ARTWORK")
	t:SetTexture(path)
	t:SetAllPoints(f)
	f.texture = t
	maxH = maxH or 130
	f.eluiMeasure = function(_, width)
		width = math.max(1, width)
		local h = math.floor(math.min(width / 4, maxH) + 0.5)
		local r = (width / h) / 4
		if r >= 1 then
			local fr = 1 / r
			local top = (1 - fr) * 0.55 -- a touch more off the sky than off the ground
			t:SetTexCoord(0, 1, top, top + fr)
		else
			local l = (1 - r) / 2
			t:SetTexCoord(l, l + r, 0, 1)
		end
		return h
	end
	stack:Add(f, f.eluiMeasure(f, stack.outer or stack.width), 8)
	return f
end
