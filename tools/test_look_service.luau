--!nonstrict
-- LookService (src/server/LookService.luau) on mocks: a fake remote, persistence, character service, clock and
-- timer queue. Covers the LookIntent protocol: Open, Preview without a save, the preview rate limit and its
-- trailing preview, Apply, Cancel, Forget and dropped packets. No Roblox and no Lune APIs.
-- Run from the project root: python3 tools/lune_compat.py tools/test_look_service.luau
local Rules = require("../src/shared/LookRules")
local LookService = require("../src/server/LookService")

local passed, failed = 0, 0
local function check(name: string, condition: any)
	if condition then passed += 1 else failed += 1; print("FAIL " .. name) end
end

local function look(skin, hair, wrap, accessory)
	return { Skin = skin, Hair = hair, Wrap = wrap, Accessory = accessory }
end
local SAVED = look("Skin_Tan", "Hair_Crop", "Wrap_White", "Accessory_None")
local OTHER = look("Skin_Deep", "Hair_Sweep", "Wrap_Crimson", "Accessory_None")
local LOCKED = look("Skin_Tan", "Hair_Crop", "Wrap_Gold", "Accessory_None")

local CATALOG = {
	Skin_Tan = { id = "Skin_Tan", slot = "Skin" },
	Skin_Deep = { id = "Skin_Deep", slot = "Skin" },
	Skin_Light = { id = "Skin_Light", slot = "Skin" },
	Hair_Crop = { id = "Hair_Crop", slot = "Hair" },
	Hair_Sweep = { id = "Hair_Sweep", slot = "Hair" },
	Wrap_White = { id = "Wrap_White", slot = "Wrap" },
	Wrap_Crimson = { id = "Wrap_Crimson", slot = "Wrap" },
	Wrap_Gold = { id = "Wrap_Gold", slot = "Wrap" },
	Accessory_None = { id = "Accessory_None", slot = "Accessory" },
	Trunks_Black = { id = "Trunks_Black", slot = "Trunks" },
	Gloves_Red = { id = "Gloves_Red", slot = "Gloves" },
}

local function world()
	local w = { now = 0, timers = {}, sent = {}, dressed = {}, writes = 0, profiles = {}, warnings = {} }
	w.Remote = {
		FireClient = function(_, player, packet)
			table.insert(w.sent, { player = player, packet = packet })
		end,
	}
	w.Persistence = {
		Get = function(id)
			return w.profiles[id]
		end,
		Transaction = function(id, mutate)
			local live = w.profiles[id]
			if not live then return false, "Profile session unavailable" end
			-- Mutate a copy, as the store does, and keep it only when the callback succeeds.
			local copy = table.clone(live)
			copy.equippedCosmetics = table.clone(live.equippedCosmetics)
			copy.ownedCosmetics = table.clone(live.ownedCosmetics)
			if w.loseOwnership then copy.ownedCosmetics[w.loseOwnership] = nil end
			local ok, err = pcall(mutate, copy)
			if not ok then return false, (string.gsub(tostring(err), "^.-:%d+: ", "")) end
			w.writes += 1
			w.profiles[id] = copy
			return true, nil
		end,
	}
	w.Characters = {
		UpdateCosmetics = function(userId, trunks, gloves, cosmetics)
			table.insert(w.dressed, { userId = userId, trunks = trunks, gloves = gloves, cosmetics = cosmetics })
		end,
	}
	local nextId = 0
	w.service = LookService.new({
		Remote = w.Remote,
		Persistence = w.Persistence,
		Characters = w.Characters,
		Cosmetics = CATALOG,
		Clock = function() return w.now end,
		Delay = function(seconds, callback)
			nextId += 1
			local timer = { id = nextId, at = w.now + seconds, callback = callback }
			table.insert(w.timers, timer)
			return timer
		end,
		Cancel = function(timer)
			timer.cancelled = true
		end,
		Warn = function(text)
			table.insert(w.warnings, text)
			if not w.quiet then print("WARN " .. text) end
		end,
	})
	function w.live()
		local count = 0
		for _, t in w.timers do
			if not t.cancelled and not t.fired then count += 1 end
		end
		return count
	end
	-- Moves the fake clock forward, firing due timers in order.
	function w.advance(seconds)
		local target = w.now + seconds
		while true do
			local due = nil
			for _, t in w.timers do
				if not t.cancelled and not t.fired and t.at <= target and (due == nil or t.at < due.at) then due = t end
			end
			if not due then break end
			w.now = math.max(w.now, due.at)
			due.fired = true
			due.callback()
		end
		w.now = target
	end
	function w.addPlayer(userId)
		w.profiles[userId] = {
			equippedCosmetics = { Trunks = "Trunks_Black", Gloves = "Gloves_Red", Taunt = "Taunt_Bow", Skin = "Skin_Tan",
				Hair = "Hair_Crop", Wrap = "Wrap_White", Accessory = "Accessory_None" },
			ownedCosmetics = { Skin_Tan = true, Skin_Deep = true, Hair_Crop = true, Hair_Sweep = true, Wrap_White = true,
				Wrap_Crimson = true, Accessory_None = true, Trunks_Black = true, Gloves_Red = true, Taunt_Bow = true },
		}
		return { UserId = userId, Name = "P" .. userId }
	end
	function w.clear()
		table.clear(w.sent)
		table.clear(w.dressed)
	end
	return w
end

local function lastDress(w)
	local d = w.dressed[#w.dressed]
	return d and d.cosmetics
end
local function lookOf(cosmetics)
	return cosmetics and look(cosmetics.Skin, cosmetics.Hair, cosmetics.Wrap, cosmetics.Accessory)
end

-- Open.
do
	local w = world()
	local p = w.addPlayer(1)
	w.service:Handle(p, { action = "Open" })
	local reply = w.sent[1] and w.sent[1].packet
	check("Open replies once", #w.sent == 1 and w.sent[1].player == p)
	check("Open sends LookState with the saved look", reply and reply.action == "LookState" and Rules.same(reply.look, SAVED))
	local owned = reply and reply.owned or {}
	local count = 0
	for _ in owned do count += 1 end
	check("Open lists owned look cosmetics only", count == 7 and owned.Skin_Deep and owned.Wrap_Crimson
		and owned.Trunks_Black == nil and owned.Gloves_Red == nil and owned.Taunt_Bow == nil and owned.Wrap_Gold == nil)
	check("Open does not dress or write", #w.dressed == 0 and w.writes == 0)
	w.profiles[1].equippedCosmetics.Hair = nil
	w.clear()
	w.service:Handle(p, { action = "Open" })
	check("Open fills a missing slot from the defaults", Rules.same(w.sent[1].packet.look, SAVED))
	local ghost = { UserId = 99 }
	w.clear()
	w.service:Handle(ghost, { action = "Open" })
	local missing = w.sent[1] and w.sent[1].packet
	check("Open without a profile replies Profile unavailable", missing and missing.action == "LookResult"
		and missing.kind == "Open" and missing.ok == false and missing.err == "Profile unavailable")
end

-- Preview re-dresses without saving.
do
	local w = world()
	local p = w.addPlayer(1)
	w.service:Handle(p, { action = "Preview", look = OTHER })
	local dressed = w.dressed[1]
	check("Preview dresses the rig once", #w.dressed == 1 and dressed.userId == 1 and dressed.trunks == nil and dressed.gloves == nil)
	check("Preview dresses the chosen look", Rules.same(lookOf(dressed.cosmetics), OTHER))
	check("Preview keeps trunks, gloves and taunt", dressed.cosmetics.Trunks == "Trunks_Black" and dressed.cosmetics.Gloves == "Gloves_Red"
		and dressed.cosmetics.Taunt == "Taunt_Bow")
	check("Preview sends no reply on success", #w.sent == 0)
	check("Preview writes nothing", w.writes == 0 and w.profiles[1].equippedCosmetics.Skin == "Skin_Tan")
	w.clear()
	w.service:Handle(p, { action = "Open" })
	check("after a preview, Open still shows the saved look", Rules.same(w.sent[1].packet.look, SAVED))
	w.clear()
	w.service:Handle({ UserId = 77 }, { action = "Preview", look = OTHER })
	check("Preview without a profile is dropped", #w.sent == 0 and #w.dressed == 0)
end

-- Rejected preview re-dresses the saved look.
do
	local w = world()
	local p = w.addPlayer(1)
	w.service:Handle(p, { action = "Preview", look = LOCKED })
	local reply = w.sent[1] and w.sent[1].packet
	check("unowned preview replies a refusal", reply and reply.action == "LookResult" and reply.kind == "Preview" and reply.ok == false
		and reply.err == "Not yet earned: Wrap" and Rules.same(reply.look, SAVED))
	check("unowned preview dresses the saved look", #w.dressed == 1 and Rules.same(lookOf(lastDress(w)), SAVED))
	w.clear()
	w.service:Handle(p, { action = "Preview", look = look("Skin_Tan", "Trunks_Black", "Wrap_White", "Accessory_None") })
	reply = w.sent[1] and w.sent[1].packet
	check("wrong-slot preview refused", reply and reply.ok == false and reply.err == "Unknown look: Hair")
	check("no write on refused previews", w.writes == 0)
end

-- Rate limit with one trailing preview.
do
	local w = world()
	local p = w.addPlayer(1)
	local choices = {}
	for i = 1, 10 do
		local skin = ({ "Skin_Tan", "Skin_Deep", "Skin_Light" })[(i % 3) + 1]
		w.profiles[1].ownedCosmetics.Skin_Light = true
		local l = look(skin, if i % 2 == 0 then "Hair_Sweep" else "Hair_Crop", "Wrap_Crimson", "Accessory_None")
		table.insert(choices, l)
		w.service:Handle(p, { action = "Preview", look = l })
	end
	check("a burst shows six previews at once", #w.dressed == Rules.Limits.PreviewBurst)
	check("one timer for the overflow", #w.timers == 1 and w.live() == 1)
	check("the overflow sends no reply", #w.sent == 0)
	w.advance(0.1)
	check("nothing before a token refills", #w.dressed == 6)
	w.advance(0.2)
	check("the trailing preview shows once a token is free", #w.dressed == 7)
	check("the trailing preview is the last look chosen", Rules.same(lookOf(lastDress(w)), choices[10]))
	check("no timer left after the trailing preview", w.live() == 0)
	w.advance(5)
	check("the trailing preview shows only once", #w.dressed == 7)
	check("rate-limited previews write nothing", w.writes == 0)

	-- A newer pending preview replaces the older and still uses one timer.
	local w2 = world()
	local p2 = w2.addPlayer(2)
	for _ = 1, 6 do w2.service:Handle(p2, { action = "Preview", look = SAVED }) end
	w2.service:Handle(p2, { action = "Preview", look = OTHER })
	w2.service:Handle(p2, { action = "Preview", look = LOCKED })
	w2.service:Handle(p2, { action = "Preview", look = OTHER })
	check("pending previews share one timer", #w2.timers == 1)
	w2.advance(1)
	check("only the newest pending preview is shown", #w2.dressed == 7 and Rules.same(lookOf(lastDress(w2)), OTHER) and #w2.sent == 0)

	-- A preview that gets a token after the refill replaces the pending one and cancels its timer.
	local w3 = world()
	local p3 = w3.addPlayer(3)
	for _ = 1, 7 do w3.service:Handle(p3, { action = "Preview", look = SAVED }) end
	w3.now += 0.3 -- the clock moves, the timer has not fired yet
	w3.service:Handle(p3, { action = "Preview", look = OTHER })
	check("an in-limit preview clears the pending one", #w3.dressed == 7 and w3.live() == 0)
	w3.advance(2)
	check("the cleared pending preview never shows", #w3.dressed == 7 and Rules.same(lookOf(lastDress(w3)), OTHER))

	-- A refused trailing preview still replies and re-dresses the saved look.
	local w4 = world()
	local p4 = w4.addPlayer(4)
	for _ = 1, 6 do w4.service:Handle(p4, { action = "Preview", look = OTHER }) end
	w4.service:Handle(p4, { action = "Preview", look = LOCKED })
	w4.advance(1)
	local r = w4.sent[1] and w4.sent[1].packet
	check("a refused trailing preview replies and shows the saved look", r and r.kind == "Preview" and r.ok == false
		and Rules.same(lookOf(lastDress(w4)), SAVED))
end

-- Apply.
do
	local w = world()
	local p = w.addPlayer(1)
	w.service:Handle(p, { action = "Apply", look = OTHER })
	local saved = w.profiles[1].equippedCosmetics
	check("Apply writes once", w.writes == 1)
	check("Apply saves all four slots", Rules.same(lookOf(saved), OTHER))
	check("Apply keeps trunks, gloves and taunt", saved.Trunks == "Trunks_Black" and saved.Gloves == "Gloves_Red" and saved.Taunt == "Taunt_Bow")
	local reply = w.sent[1] and w.sent[1].packet
	check("Apply replies ok with the saved look", #w.sent == 1 and reply.action == "LookResult" and reply.kind == "Apply"
		and reply.ok == true and reply.err == nil and Rules.same(reply.look, OTHER))
	check("Apply dresses the saved look", Rules.same(lookOf(lastDress(w)), OTHER))

	w.clear()
	w.now += 0.5
	w.service:Handle(p, { action = "Apply", look = SAVED })
	reply = w.sent[1] and w.sent[1].packet
	check("Apply within the gap is Too soon", reply and reply.kind == "Apply" and reply.ok == false and reply.err == "Too soon")
	check("Too soon writes nothing", w.writes == 1 and Rules.same(lookOf(w.profiles[1].equippedCosmetics), OTHER))

	w.clear()
	w.now += 0.6
	w.service:Handle(p, { action = "Apply", look = SAVED })
	reply = w.sent[1] and w.sent[1].packet
	check("Apply after the gap writes again", w.writes == 2 and reply.ok == true and Rules.same(reply.look, SAVED))

	w.clear()
	w.now += 2
	w.service:Handle(p, { action = "Apply", look = SAVED })
	reply = w.sent[1] and w.sent[1].packet
	check("Apply of the saved look replies ok without a write", w.writes == 2 and reply.ok == true and Rules.same(reply.look, SAVED))
end

-- Apply of an unowned look.
do
	local w = world()
	local p = w.addPlayer(1)
	w.service:Handle(p, { action = "Preview", look = OTHER })
	w.clear()
	w.service:Handle(p, { action = "Apply", look = LOCKED })
	local reply = w.sent[1] and w.sent[1].packet
	check("unowned Apply refused", reply and reply.kind == "Apply" and reply.ok == false and reply.err == "Not yet earned: Wrap"
		and Rules.same(reply.look, SAVED))
	check("unowned Apply writes nothing", w.writes == 0 and Rules.same(lookOf(w.profiles[1].equippedCosmetics), SAVED))
	check("unowned Apply returns the rig to the saved look", Rules.same(lookOf(lastDress(w)), SAVED))

	-- Ownership lost between the check and the write: the transaction's assert stops it.
	w.clear()
	w.now += 2
	w.loseOwnership = "Wrap_Crimson"
	w.service:Handle(p, { action = "Apply", look = OTHER })
	reply = w.sent[1] and w.sent[1].packet
	check("ownership re-checked inside the transaction", reply and reply.ok == false and reply.err == "Not yet earned: Wrap" and w.writes == 0)
	check("a failed transaction returns the rig to the saved look", Rules.same(lookOf(lastDress(w)), SAVED) and Rules.same(reply.look, SAVED))
	w.loseOwnership = nil

	local ghost = { UserId = 55 }
	w.clear()
	w.service:Handle(ghost, { action = "Apply", look = OTHER })
	reply = w.sent[1] and w.sent[1].packet
	check("Apply without a profile replies Profile unavailable", reply and reply.kind == "Apply" and reply.ok == false
		and reply.err == "Profile unavailable" and #w.dressed == 0)
end

-- Apply clears a pending preview.
do
	local w = world()
	local p = w.addPlayer(1)
	for _ = 1, 7 do w.service:Handle(p, { action = "Preview", look = SAVED }) end
	check("a preview is pending", w.live() == 1)
	w.service:Handle(p, { action = "Apply", look = OTHER })
	check("Apply cancels the pending preview", w.live() == 0)
	w.advance(2)
	check("the cancelled preview never re-dresses over the applied look", Rules.same(lookOf(lastDress(w)), OTHER))
end

-- Cancel.
do
	local w = world()
	local p = w.addPlayer(1)
	for _ = 1, 7 do w.service:Handle(p, { action = "Preview", look = OTHER }) end
	w.clear()
	w.service:Handle(p, { action = "Cancel" }) -- the preview bucket is empty: Cancel must still run
	local reply = w.sent[1] and w.sent[1].packet
	check("Cancel replies ok with the saved look", reply and reply.action == "LookResult" and reply.kind == "Cancel" and reply.ok == true
		and Rules.same(reply.look, SAVED))
	check("Cancel dresses the saved look", #w.dressed == 1 and Rules.same(lookOf(lastDress(w)), SAVED))
	check("Cancel clears the pending preview", w.live() == 0)
	w.advance(2)
	check("nothing re-dresses after Cancel", #w.dressed == 1)
	check("Cancel writes nothing", w.writes == 0)
	w.clear()
	w.service:Handle({ UserId = 42 }, { action = "Cancel" })
	check("Cancel without a profile is dropped", #w.sent == 0 and #w.dressed == 0)
end

-- Cancel ignores the preview bucket and the busy guard; Open has its own bucket.
do
	local w = world()
	local p = w.addPlayer(1)
	for _ = 1, 6 do w.service:Handle(p, { action = "Preview", look = OTHER }) end
	w.clear()
	w.service:Handle(p, { action = "Open" })
	check("Open still answers when the preview bucket is empty", w.sent[1] and w.sent[1].packet.action == "LookState")
	w.clear()
	w.service:Handle(p, { action = "Cancel" })
	check("Cancel runs when the preview bucket is empty", w.sent[1] and w.sent[1].packet.kind == "Cancel" and #w.dressed == 1)
	w.clear()
	for _ = 1, 3 do w.service:Handle(p, { action = "Open" }) end
	local refused = w.sent[#w.sent] and w.sent[#w.sent].packet
	check("a fourth Open in a burst is refused as Too soon", #w.sent == 3 and refused.kind == "Open" and refused.ok == false and refused.err == "Too soon")
	w.clear()
	w.service.busy[p] = true
	w.service:Handle(p, { action = "Cancel" })
	check("Cancel runs while the player is busy", w.sent[1] and w.sent[1].packet.kind == "Cancel")
	w.service:Handle(p, { action = "Preview", look = OTHER })
	check("Preview is dropped while the player is busy", #w.dressed == 1)
	w.service.busy[p] = nil
end

-- Over-limit previews and too-soon Applies read no profile.
do
	local w = world()
	local p = w.addPlayer(1)
	for _ = 1, 6 do w.service:Handle(p, { action = "Preview", look = OTHER }) end
	local reads = 0
	local get = w.Persistence.Get
	w.Persistence.Get = function(id) reads += 1; return get(id) end
	for _ = 1, 20 do w.service:Handle(p, { action = "Preview", look = OTHER }) end
	check("over-limit previews read no profile", reads == 0)
	w.Persistence.Get = get
end

-- Forget.
do
	local w = world()
	local p = w.addPlayer(1)
	for _ = 1, 7 do w.service:Handle(p, { action = "Preview", look = OTHER }) end
	check("pending before Forget", w.live() == 1)
	w.service:Forget(p)
	check("Forget cancels the timer", w.live() == 0)
	local before = #w.dressed
	w.advance(5)
	check("Forget drops the pending preview", #w.dressed == before)
	check("a preview never saved leaves the saved look", Rules.same(lookOf(w.profiles[1].equippedCosmetics), SAVED) and w.writes == 0)
	w.clear()
	w.service:Handle(p, { action = "Open" })
	check("a rejoin starts with a full bucket and the saved look", #w.sent == 1 and Rules.same(w.sent[1].packet.look, SAVED))
end

-- Destroy.
do
	local w = world()
	local p = w.addPlayer(1)
	for _ = 1, 7 do w.service:Handle(p, { action = "Preview", look = OTHER }) end
	w.service:Destroy()
	check("Destroy cancels timers", w.live() == 0)
	w.clear()
	w.service:Handle(p, { action = "Open" })
	check("a destroyed service ignores packets", #w.sent == 0 and #w.dressed == 0)
end

-- Malformed packets are dropped with no reply, no dress and no write.
do
	local w = world()
	local p = w.addPlayer(1)
	local bad = {
		nil, "Open", 5, {}, { action = "Buy" }, { action = "Open", look = SAVED }, { action = "Preview" },
		{ action = "Preview", look = { Skin = "Skin_Tan" } }, { action = "Apply", look = SAVED, extra = 1 },
		{ action = "Apply", look = look("Skin_Tan", "Hair_Crop", "Wrap_White", 3) },
		{ action = "Preview", look = look(string.rep("a", 65), "Hair_Crop", "Wrap_White", "Accessory_None") },
	}
	for i = 1, 11 do
		w.service:Handle(p, bad[i])
	end
	check("malformed packets get no reply", #w.sent == 0)
	check("malformed packets dress nothing", #w.dressed == 0)
	check("malformed packets write nothing", w.writes == 0)
	check("malformed packets spend no token", (function()
		for _ = 1, 6 do w.service:Handle(p, { action = "Preview", look = OTHER }) end
		return #w.dressed == 6 and w.live() == 0
	end)())
end

-- Only Apply writes: every other path across a mixed session.
do
	local w = world()
	local p = w.addPlayer(1)
	local steps = {
		{ action = "Open" }, { action = "Preview", look = OTHER }, { action = "Preview", look = LOCKED },
		{ action = "Cancel" }, { action = "Preview", look = OTHER },
	}
	for _, step in steps do
		w.service:Handle(p, step)
		w.advance(0.5)
	end
	for _ = 1, 9 do w.service:Handle(p, { action = "Preview", look = OTHER }) end
	w.advance(3)
	w.service:Forget(p)
	check("no write on any path except Apply", w.writes == 0)
end

-- A handler error releases the busy guard and is not fatal.
do
	local w = world()
	local p = w.addPlayer(1)
	local real = w.Characters.UpdateCosmetics
	w.Characters.UpdateCosmetics = function() error("rig gone") end
	w.quiet = true
	w.service:Handle(p, { action = "Preview", look = OTHER })
	w.quiet = false
	check("the handler error is reported", #w.warnings == 1 and string.find(w.warnings[1], "rig gone", 1, true) ~= nil)
	w.Characters.UpdateCosmetics = real
	w.service:Handle(p, { action = "Preview", look = OTHER })
	check("the next request runs after a handler error", #w.dressed == 1)
end

print(string.format("look service: %d passed, %d failed", passed, failed))
if failed > 0 then error("look service checks failed") end
