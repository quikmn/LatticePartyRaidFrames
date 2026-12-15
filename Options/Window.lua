-- Khalia options: the settings window is an EverlookUI app window (Libs\EverlookUI), the same as every EverlookDB
-- addon's: a title bar that drags it, a sidebar with line icons (the page shown in Khalia blue), the pages as rounded
-- cards, the settings search in the sidebar, AI help and Report a bug, Undo, a profile picker in the footer. It is
-- drawn inside the /edb home as tabs too. Nothing in it is secure or taints: plain frames, Escape through the
-- library's key handler (never UISpecialFrames), no combat log.
--
-- ns.Options keeps the calls the pages, chat and the frame menu use (RegisterPage, Bind, Open, RebuildPage...).
local ADDON, ns = ...
local U = ns.Util
local EUI = LibStub("EverlookUI-1")
local Options = {}
ns.Options = Options

ns.FEEDBACK_URL = "https://everlookdb.com/khalia.html#feedback"

-- The line icon of each page in the sidebar.
local ICONS = {
	general = "gear", layout = "grid", appearance = "palette", auras = "sparkle", aurafilters = "funnel",
	clickcast = "mouse", hovercast = "cursor", profiles = "user",
}

local app = EUI:NewApp({
	name = "Khalia Raid Frames", frameName = "Khalia", addon = ADDON, slash = ns.SLASH, aliases = ns.SLASH_ALIASES,
	tagline = "Party and raid frames. Ctrl+Alt+Right-click a frame: tank choice and aura picker.",
	aiAbout = "Khalia Raid Frames draws party and raid frames for WoW Forever: health, power, auras and dispel highlights, click-casting "
		.. "and hover-casting, tank frames and profiles. Its settings window opens with /khalia; every setting below can also be "
		.. "changed with a chat command.",
	siteURL = "https://everlookdb.com/khalia.html", feedbackURL = ns.FEEDBACK_URL,
	accent = ns.ACCENT, settingsPanel = false,
	searchTop = true, -- the settings search in the title bar, top centre
	-- narrow: the pages are built for this width, the sidebar is as wide as its longest name
	width = 660, height = 540,
	position = function() return KhaliaRaidFramesDB end,
	buttons = {
		{ label = "Preview frames", icon = "eye", desc = "Made-up frames, so you can try settings while solo.",
			text = function() return ns.TestMode:IsActive() and "Stop preview" or "Preview frames" end,
			onClick = function() ns.TestMode:Toggle() end },
		{ label = "Unlock frames", icon = "lock", desc = "Drag the party, raid, pet and tank blocks where you want them.",
			text = function() return ns.Mover:IsUnlocked() and "Lock frames" or "Unlock frames" end,
			onClick = function() ns.Mover:Toggle() end },
	},
	-- a preview nobody asked for ends with the window; one you started yourself stays, and so does the one that
	-- comes with unlocked frames (it ends when they lock: closing the window mid-move leaves nothing half done)
	onHide = function()
		if ns.TestMode:IsActive() and not ns.TestMode.manual and not ns.Mover:IsUnlocked() then ns.TestMode:Stop() end
	end,
})
ns.app = app

-- the profile picker in the footer, as in the other EverlookDB addons (the Profiles page has the rest)
app:Profiles({
	label = "Profile", desc = "The active profile: every setting except click-casting and hover-casting.",
	items = function()
		local items = {}
		for _, name in ipairs(ns.Profiles:List()) do items[#items + 1] = { value = name, text = name } end
		return items
	end,
	get = function() return ns.Database:ActiveName() end,
	set = function(name) ns.Profiles:Switch(name) end,
})

-- the sidebar buttons follow the state, whatever changed it (slash command, combat, the other button)
ns:Listen("PreviewChanged", function() app:RefreshButtons() end)
ns:Listen("MoverChanged", function() app:RefreshButtons() end)

-- builder(stack, page) fills the page; called once, when it is first shown or searched.
function Options:RegisterPage(id, title, icon, builder)
	local page = { id = id, title = title }
	app:Section(id, title, function(stack, _, s)
		page.stack = stack
		builder(stack, page)
	end, { icon = icon or ICONS[id] })
end

-- Binding helper: Options.Bind("appearance.nameSize", "appearance", { label = ..., ... })
-- Values are always read from the *current* profile (ns.db can change on profile switch).
-- The path is the setting's key for chat and AI help (opt.key), unless opt.key names another.
function Options.Bind(path, scope, opt)
	opt = opt or {}
	opt.key = opt.key or path
	opt.get = function() return U.Get(ns.db, path) end
	opt.set = function(v)
		U.Set(ns.db, path, v)
		ns:ApplySettings(scope)
	end
	return opt
end

function Options:Open(pageId) app:Open(pageId) end
function Options:Toggle() app:Toggle() end
function Options:IsShown() return app:IsShown() end
function Options:ShowPage(id) if app.window then app:ShowSection(id) end end
function Options:RebuildPage(id) app:RebuildSection(id) end
function Options:RebuildAll() for _, id in ipairs(app.order) do app:RebuildSection(id) end end
function Options:RefreshCurrent() app:Refresh() end
function Options:Search(text) return app:Search(text) end
function Options:StopSearch() app:StopSearch() end
function Options:SearchEntries() return app:SearchEntries() end
function Options:OpenSearch(text) app:OpenSearch(text) end

-- Every page built (hidden), the window made if it wasn't: what AI help and chat read the settings from.
-- Returns the search entries of every page (the controls with their page and heading).
function Options:AllEntries()
	if not app.window then app:CreateWindow() end
	app:EnsureSearchIndex()
	return app:SearchEntries()
end
