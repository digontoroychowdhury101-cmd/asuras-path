--!strict
-- ModuleScript: ServerScriptService/AsurasPath/Services/LookService
-- Server half of the customisation screen. Serves the LookIntent remote: Open sends the saved look
-- and the owned appearance cosmetics, Preview re-dresses the live rig without saving, Apply writes
-- the four look slots in one transaction, Cancel puts the rig back in the saved look.
-- The service takes its remote, persistence, character service, catalog, clock and timer through
-- `deps`, so tools/test_look_service.luau drives it without Roblox.
local hasScript = pcall(function()
	return script.Parent
end)
-- Timed waits: a place synced without the rules module must fail this require, not stall the boot.
local function shared(): Instance
	local root = game:GetService("ReplicatedStorage"):WaitForChild("AsurasPath", 10)
	local folder = root and root:WaitForChild("Shared", 10)
	local rules = folder and folder:WaitForChild("LookRules", 10)
	assert(rules, "LookRules is missing from ReplicatedStorage.AsurasPath.Shared")
	return rules
end
local Rules: any = if hasScript then require(shared() :: ModuleScript) else require("../shared/LookRules")

local LookService = {}
LookService.__index = LookService

-- Matches ProfileSchema.Default.equippedCosmetics; fills a slot an old record lacks.
LookService.Defaults = table.freeze({ Skin = "Skin_Tan", Hair = "Hair_Crop", Wrap = "Wrap_White", Accessory = "Accessory_None" })

-- Shortest wait before a deferred preview retries for a token, so float rounding cannot spin.
local MIN_RETRY = 0.05

export type Deps = {
	Remote: any,
	Persistence: any,
	Characters: any,
	Cosmetics: { [string]: any },
	Clock: () -> number,
	Delay: (number, () -> ()) -> any,
	Cancel: (any) -> (),
	Warn: ((string) -> ())?, -- defaults to warn
}

type State = {
	deps: Deps,
	buckets: { [any]: any },
	opens: { [any]: any },
	pending: { [any]: any },
	timers: { [any]: any },
	busy: { [any]: boolean },
	lastApply: { [any]: number },
	destroyed: boolean,
}

function LookService.new(deps: Deps)
	local self: State = {
		deps = deps,
		buckets = {},
		opens = {},
		pending = {},
		timers = {},
		busy = {},
		lastApply = {},
		destroyed = false,
	}
	return setmetatable(self, LookService)
end

local function trace(problem: any): string
	return debug.traceback(tostring(problem), 2)
end

local function note(self: any, text: string)
	local sink = self.deps.Warn or warn
	sink(text)
end

local function reply(self: any, player: any, packet: { [string]: any })
	-- A player who left between the request and the reply must not abort the handler.
	pcall(self.deps.Remote.FireClient, self.deps.Remote, player, packet)
end

local function savedLook(profile: any): any
	return Rules.saved(profile and profile.equippedCosmetics, LookService.Defaults)
end

-- The owned cosmetics whose catalog slot is one of the four look slots.
local function ownedLooks(self: any, profile: any): { [string]: boolean }
	local owned = {}
	local slots = {}
	for _, slot in Rules.Slots do slots[slot] = true end
	if type(profile.ownedCosmetics) ~= "table" then return owned end
	for id, has in profile.ownedCosmetics do
		local item = self.deps.Cosmetics[id]
		if has == true and type(item) == "table" and slots[item.slot] then owned[id] = true end
	end
	return owned
end

local function dress(self: any, player: any, profile: any, look: any)
	self.deps.Characters.UpdateCosmetics(player.UserId, nil, nil, Rules.merge(profile.equippedCosmetics, look))
end

local function bucketFor(self: any, player: any): any
	local bucket = self.buckets[player]
	if not bucket then
		bucket = { tokens = Rules.Limits.PreviewBurst, time = self.deps.Clock() }
		self.buckets[player] = bucket
	end
	return bucket
end

local function take(self: any, player: any): boolean
	return Rules.take(bucketFor(self, player), self.deps.Clock(), Rules.Limits.PreviewPerSecond, Rules.Limits.PreviewBurst)
end

local function clearPending(self: any, player: any)
	self.pending[player] = nil
	local timer = self.timers[player]
	if timer ~= nil then
		self.timers[player] = nil
		pcall(self.deps.Cancel, timer)
	end
end

-- Dresses the rig in an allowed preview, or answers a refusal and dresses the saved look.
local function showPreview(self: any, player: any, profile: any, look: any)
	local ok, err = Rules.allowed(look, self.deps.Cosmetics, profile.ownedCosmetics)
	if ok then
		dress(self, player, profile, look)
		return
	end
	local saved = savedLook(profile)
	dress(self, player, profile, saved)
	reply(self, player, { action = "LookResult", kind = "Preview", ok = false, err = err, look = saved })
end

local schedule: (any, any) -> ()

-- Timer body for a deferred preview: shows the newest pending look once a token is free.
local function flush(self: any, player: any)
	self.timers[player] = nil
	local look = self.pending[player]
	if self.destroyed or look == nil or self.busy[player] then return end
	if not take(self, player) then
		schedule(self, player)
		return
	end
	self.pending[player] = nil
	local profile = self.deps.Persistence.Get(player.UserId)
	if not profile then return end
	self.busy[player] = true
	local done, problem = xpcall(function(): boolean
		showPreview(self, player, profile, look)
		return true
	end, trace)
	self.busy[player] = nil
	if not done then note(self, "[Asura] Deferred look preview failed: " .. tostring(problem)) end
end

schedule = function(self: any, player: any)
	if self.timers[player] ~= nil then return end
	local bucket = bucketFor(self, player)
	local wait = math.max(MIN_RETRY, (1 - bucket.tokens) / Rules.Limits.PreviewPerSecond)
	self.timers[player] = self.deps.Delay(wait, function()
		flush(self, player)
	end)
end

local function apply(self: any, player: any, look: any)
	local userId = player.UserId
	clearPending(self, player)
	local now = self.deps.Clock()
	local last = self.lastApply[player]
	if last ~= nil and now - last < Rules.Limits.ApplyGap then
		-- No profile read here: a spamming client must not buy a profile copy per packet.
		reply(self, player, { action = "LookResult", kind = "Apply", ok = false, err = "Too soon" })
		return
	end
	local profile = self.deps.Persistence.Get(userId)
	if not profile then
		reply(self, player, { action = "LookResult", kind = "Apply", ok = false, err = "Profile unavailable" })
		return
	end
	self.lastApply[player] = now
	local cosmetics = self.deps.Cosmetics
	local ok, err = Rules.allowed(look, cosmetics, profile.ownedCosmetics)
	if ok and not Rules.same(look, if type(profile.equippedCosmetics) == "table" then profile.equippedCosmetics else nil) then
		-- Ownership is checked again on the record being written; a failed assert writes nothing.
		ok, err = self.deps.Persistence.Transaction(userId, function(p: any)
			local allowed, refusal = Rules.allowed(look, cosmetics, p.ownedCosmetics)
			assert(allowed, refusal)
			assert(type(p.equippedCosmetics) == "table", "Profile has no cosmetics")
			for _, slot in Rules.Slots do
				p.equippedCosmetics[slot] = look[slot]
			end
		end)
	end
	-- The transaction yields; the player may have left or the service stopped meanwhile.
	local after = self.deps.Persistence.Get(userId) or profile
	local saved = savedLook(after)
	if not self.destroyed then
		dress(self, player, after, saved)
	end
	reply(self, player, { action = "LookResult", kind = "Apply", ok = ok == true, err = if ok then nil else err, look = saved })
end

local function handle(self: any, player: any, action: string, look: any)
	local userId = player.UserId
	if action == "Open" then
		local bucket = self.opens[player]
		if not bucket then
			bucket = { tokens = Rules.Limits.OpenBurst, time = self.deps.Clock() }
			self.opens[player] = bucket
		end
		if not Rules.take(bucket, self.deps.Clock(), Rules.Limits.OpenPerSecond, Rules.Limits.OpenBurst) then
			reply(self, player, { action = "LookResult", kind = "Open", ok = false, err = "Too soon" })
			return
		end
		local profile = self.deps.Persistence.Get(userId)
		if not profile then
			reply(self, player, { action = "LookResult", kind = "Open", ok = false, err = "Profile unavailable" })
			return
		end
		reply(self, player, { action = "LookState", look = savedLook(profile), owned = ownedLooks(self, profile) })
	elseif action == "Preview" then
		if take(self, player) then
			clearPending(self, player)
			local profile = self.deps.Persistence.Get(userId)
			if not profile then return end
			showPreview(self, player, profile, look)
		else
			-- Over the limit: keep only the newest look and show it when a token frees up.
			self.pending[player] = look
			schedule(self, player)
		end
	elseif action == "Apply" then
		apply(self, player, look)
	end
end

-- Cancel is never limited or refused for being busy: it only drops the pending preview and dresses
-- the saved look, so repeating it is harmless, and a dropped Cancel would leave an unsaved look on
-- the rig for everyone to see.
local function cancel(self: any, player: any)
	clearPending(self, player)
	local profile = self.deps.Persistence.Get(player.UserId)
	if not profile then return end
	local saved = savedLook(profile)
	dress(self, player, profile, saved)
	reply(self, player, { action = "LookResult", kind = "Cancel", ok = true, look = saved })
end

-- Entry for one LookIntent packet. Malformed packets, packets from a player who has left and
-- packets other than Cancel from a busy player are dropped.
function LookService.Handle(self: any, player: any, raw: any)
	if self.destroyed then return end
	if typeof(player) == "Instance" and player.Parent == nil then return end
	local action, look = Rules.packet(raw)
	if action == nil then return end
	if action == "Cancel" then
		local done, problem = xpcall(cancel, trace, self, player)
		if not done then note(self, "[Asura] Look cancel failed: " .. tostring(problem)) end
		return
	end
	if self.busy[player] then return end
	self.busy[player] = true
	local done, problem = xpcall(function(): boolean
		handle(self, player, action :: string, look)
		return true
	end, trace)
	self.busy[player] = nil
	if not done then
		note(self, "[Asura] Look request failed: " .. tostring(problem))
	end
end

-- Drops everything held for a player who left. An unsaved preview is gone with them.
function LookService.Forget(self: any, player: any)
	clearPending(self, player)
	self.buckets[player] = nil
	self.opens[player] = nil
	self.busy[player] = nil
	self.lastApply[player] = nil
end

function LookService.Destroy(self: any)
	self.destroyed = true
	for player in self.timers do
		clearPending(self, player)
	end
	table.clear(self.pending)
	table.clear(self.buckets)
	table.clear(self.opens)
	table.clear(self.lastApply)
end

-- Bootstrap entry. Uses Net.LookIntent, or makes it when a place was synced without Rojo, and
-- returns a stop function for Bootstrap's disconnectors.
function LookService.Start(net: Instance, persistence: any, characters: any, cosmetics: { [string]: any }, players: Players): () -> ()
	local remote = net:FindFirstChild(Rules.Remote)
	if remote == nil then
		local made = Instance.new("RemoteEvent")
		made.Name = Rules.Remote
		made.Parent = net
		remote = made
	end
	assert(remote and remote:IsA("RemoteEvent"), "Net." .. Rules.Remote .. " is not a RemoteEvent")
	local event = remote :: RemoteEvent
	local service = LookService.new({
		Remote = event,
		Persistence = persistence,
		Characters = characters,
		Cosmetics = cosmetics,
		Clock = os.clock,
		Delay = function(seconds: number, callback: () -> ()): any
			return task.delay(seconds, callback)
		end,
		Cancel = function(thread: any)
			task.cancel(thread)
		end,
	})
	local intents = event.OnServerEvent:Connect(function(player: Player, raw: any)
		service:Handle(player, raw)
	end)
	local leaving = players.PlayerRemoving:Connect(function(player: Player)
		service:Forget(player)
	end)
	return function()
		intents:Disconnect()
		leaving:Disconnect()
		service:Destroy()
	end
end

return LookService
