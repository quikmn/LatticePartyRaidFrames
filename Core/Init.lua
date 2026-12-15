-- Khalia Raid Frames (folder KhaliaRaidFrames; "Lattice" until 0.11.11): core namespace, event dispatch, callbacks and combat-safe queue.
local ADDON, ns = ...

ns.name = ADDON
ns.title = "Khalia Raid Frames"
ns.version = (C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata(ADDON, "Version")) or "dev"

_G.KhaliaRaidFrames = ns -- handy for /dump and snippets; nothing secure hangs off this

-- Chat commands. The addon was called Lattice until 0.11.11, and /lattice and /lat still work for old macros, but only
-- when the other addon called Lattice (folder "Lattice") isn't installed: with it, those words are its own.
local function otherLatticeInstalled()
	local A = C_AddOns
	if not A then return false end
	if A.DoesAddOnExist then return A.DoesAddOnExist("Lattice") and true or false end
	if A.GetAddOnInfo then
		local name, _, _, _, reason = A.GetAddOnInfo("Lattice")
		return name ~= nil and reason ~= "MISSING"
	end
	return false
end
ns.SLASH = "/khalia"
ns.SLASH_ALIASES = { "/krf" }
if not otherLatticeInstalled() then
	ns.SLASH_ALIASES[#ns.SLASH_ALIASES + 1] = "/lattice"
	ns.SLASH_ALIASES[#ns.SLASH_ALIASES + 1] = "/lat"
end
ns.SLASHES = { ns.SLASH }
for _, word in ipairs(ns.SLASH_ALIASES) do ns.SLASHES[#ns.SLASHES + 1] = word end

------------------------------------------------------------------------
-- Printing
------------------------------------------------------------------------
local PREFIX = "|cff5aa9ffKhalia Raid Frames|r: "

function ns:Print(...)
	local out = {}
	for i = 1, select("#", ...) do
		out[#out + 1] = tostring((select(i, ...)))
	end
	DEFAULT_CHAT_FRAME:AddMessage(PREFIX .. table.concat(out, " "))
end

-- Text typed by the player (or pasted) shown in chat: a lone | would start an escape code.
function ns.Escape(text)
	return (tostring(text):gsub("|", "||"))
end

function ns:Printf(fmt, ...)
	DEFAULT_CHAT_FRAME:AddMessage(PREFIX .. string.format(fmt, ...))
end

------------------------------------------------------------------------
-- Events: ns:RegisterEvent(event, handler) with multiple handlers per event
------------------------------------------------------------------------
local eventFrame = CreateFrame("Frame")
local handlers = {}

eventFrame:SetScript("OnEvent", function(_, event, ...)
	local list = handlers[event]
	if not list then return end
	for i = 1, #list do
		list[i](event, ...)
	end
end)

function ns:RegisterEvent(event, handler)
	local list = handlers[event]
	if not list then
		list = {}
		handlers[event] = list
		eventFrame:RegisterEvent(event)
	end
	list[#list + 1] = handler
end

function ns:UnregisterEvent(event, handler)
	local list = handlers[event]
	if not list then return end
	for i = #list, 1, -1 do
		if list[i] == handler then table.remove(list, i) end
	end
	if #list == 0 then
		handlers[event] = nil
		eventFrame:UnregisterEvent(event)
	end
end

-- Drop every event handler (this copy stays idle), then listen to one event only.
function ns:StandDown(event, handler)
	for e in pairs(handlers) do eventFrame:UnregisterEvent(e) end
	wipe(handlers)
	if event then ns:RegisterEvent(event, handler) end
end

------------------------------------------------------------------------
-- Internal callbacks (settings changed, profile switched, ...)
------------------------------------------------------------------------
local callbacks = {}

function ns:Listen(message, fn)
	callbacks[message] = callbacks[message] or {}
	table.insert(callbacks[message], fn)
end

function ns:Fire(message, ...)
	local list = callbacks[message]
	if not list then return end
	for i = 1, #list do
		list[i](...)
	end
end

------------------------------------------------------------------------
-- Combat lockdown queue. Secure frames can't be touched in combat, so
-- anything that changes attributes, size or position goes through here.
-- Keyed so repeated requests collapse into one run.
------------------------------------------------------------------------
local pending, pendingOrder = {}, {}

function ns:RunOutOfCombat(key, fn)
	if not InCombatLockdown() then
		fn()
		return true
	end
	if not pending[key] then
		pendingOrder[#pendingOrder + 1] = key
	end
	pending[key] = fn
	return false
end

ns:RegisterEvent("PLAYER_REGEN_ENABLED", function()
	local order = pendingOrder
	pendingOrder = {}
	for i = 1, #order do
		local key = order[i]
		local job = pending[key]
		pending[key] = nil
		-- one job failing must not drop the rest (they would wait until the next fight ends)
		if job then
			local ok, err = pcall(job)
			if not ok then
				local handler = geterrorhandler and geterrorhandler()
				if handler then handler(err) end
			end
		end
	end
end)
