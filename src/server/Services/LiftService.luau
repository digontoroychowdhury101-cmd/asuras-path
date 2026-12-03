--!strict
-- ModuleScript: ServerScriptService/AsurasPath/Services/LiftService
-- Expansion M2-04, the Lift (DESIGN EX-43; the rules are Shared/LiftRules). WorldService starts this service and hands it
-- every player knockout through Service.Fell, after the death is recorded and the carried Essence has dropped where the
-- player fell.
-- Down: with a party friend near and no Lift spent this fight, CharacterService holds the respawn (HoldRespawn) and an
-- unseen marker with a "Lift" prompt stands where the player fell. The Lift LocalScript hides the prompt on every client
-- but the fallen player's party friends' (as HiddenWalls does); the server checks the party anyway. The fallen player's
-- client shows the time left (the AsuraDownEnds attribute) and a give-up button (Net.LiftRemote).
-- Lift: the server times the hold from PromptButtonHoldBegan and re-checks the friend's range every sweep; Triggered
-- lifts only when the server's own clock agrees. The player wakes where they fell at half health with the Qi they fell
-- with. The Essence stays on the ground, the gourd is not refilled and the region does not reset.
-- Return: giving up, the timer ending, or no friend left to help wakes the player at their altar and runs WorldService's
-- return (gourd refill, region reset, altar shelter), as a knockout with no friend near does after PlayerDelay.
-- Nothing here is saved: the down state and the lifted-once flag are server memory.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("AsurasPath")
local Rules = require(Shared.Shared.LiftRules)
local InputMap = require(Shared.Shared.InputMap) :: any
local Characters = require(script.Parent:WaitForChild("CharacterService") :: ModuleScript) :: any
local Party = require(script.Parent:WaitForChild("PartyService") :: ModuleScript) :: any

export type Context = {
	InBossFight: (userId: number) -> boolean,
	Leaving: (userId: number) -> boolean,
	InCombat: (userId: number) -> boolean,
}

local REMOTE = "LiftRemote"
local DOWN_ATTRIBUTE = "AsuraDownEnds" -- on the fallen Player: when the down timer ends, CharacterService clock
local FOR_ATTRIBUTE = "AsuraLiftFor" -- on the prompt: the fallen player's UserId
local PARTY_ATTRIBUTE = "AsuraLiftParty" -- on the prompt: their party id
local FALLBACK = 2 -- CharacterService wakes the player itself this long after the timer, should a sweep be missed
local SWEEP = 0.1 -- seconds between sweeps
local GROUND_PROBE = 40 -- studs below the fall that must hold ground
local ROOT_HEIGHT = 3 -- a standing root above the ground; the marker, the reach check and the wake use this point
local PHANTOM = -999999 -- the Studio probe's unseen friend
local PROBE_PARTY = "LiftProbe"

local Service = {}

local context: Context? = nil
local running = false
local state = Rules.new()
local returns: { [number]: () -> () } = {}
local markers: { [number]: BasePart } = {}
local qiAtFall: { [number]: number } = {}
local lifting: { [number]: number } = {} -- fallen id -> Qi to restore once the lifted body spawns
local phantoms: { [number]: boolean } = {}
local connections: { RBXScriptConnection } = {}
local disconnectors: { () -> () } = {}
local sinceSweep = 0

local function ctx(): Context
	return assert(context, "LiftService is not started")
end

local function standing(userId: number): Vector3?
	local e = Characters.GetEntity(userId)
	if not e or e.Fighter.State == "KO" or e.Respawning then
		return nil
	end
	return e.Root.Position
end

local function snapshot(player: Player): Rules.Member
	local userId = player.UserId
	local position = standing(userId)
	return {
		userId = userId, partyId = Party.PartyIdOf(userId), position = position, alive = position ~= nil,
		inDuel = Characters.IsInDuel(userId), inBossFight = ctx().InBossFight(userId),
		leaving = player.Parent ~= Players or ctx().Leaving(userId),
	}
end

local function phantomAt(partyId: string, position: Vector3): Rules.Member
	return { userId = PHANTOM, partyId = partyId, position = position, alive = true,
		inDuel = false, inBossFight = false, leaving = false }
end

local function everyone(): { Rules.Member }
	local list: { Rules.Member } = {}
	for _, player in Players:GetPlayers() do
		table.insert(list, snapshot(player))
	end
	for userId in phantoms do
		local down = state.downs[userId]
		if down then
			table.insert(list, phantomAt(down.partyId, down.position))
		end
	end
	return list
end

-- Where a standing body would be above the ground under the fall, or nil over the void. A body knocked out mid-air or
-- sliding away still gets its prompt and its wake point on the ground below where it fell.
local function standPoint(position: Vector3): Vector3?
	local ignore: { Instance } = {}
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(ignore, player.Character)
		end
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignore
	params.IgnoreWater = true
	local hit = Workspace:Raycast(position, Vector3.new(0, -GROUND_PROBE, 0), params)
	return if hit then hit.Position + Vector3.new(0, ROOT_HEIGHT, 0) else nil
end

local function markerFolder(): Instance
	local root = Workspace:FindFirstChild("AsurasPath") or Workspace
	local folder = root:FindFirstChild("Lifts")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "Lifts"
		folder.Parent = root
	end
	return folder :: Instance
end

local function lowerMarker(userId: number)
	local marker = markers[userId]
	markers[userId] = nil
	if marker then
		marker:Destroy()
	end
end

local function clearTimer(userId: number)
	local player = Players:GetPlayerByUserId(userId)
	if player then
		player:SetAttribute(DOWN_ATTRIBUTE, nil)
	end
end

-- Back to the altar: the respawn goes ahead now, at the altar, and WorldService's return runs once.
local function sendHome(userId: number)
	lowerMarker(userId)
	clearTimer(userId)
	qiAtFall[userId] = nil
	Characters.HoldRespawn(userId, Characters.Now(), nil)
	local back = returns[userId]
	returns[userId] = nil
	if back then
		local ok, problem = pcall(back)
		if not ok then
			warn("[LiftService] Altar return failed: " .. tostring(problem))
		end
	end
end

-- After Rules.finish: wake the player where they fell, facing the friend who lifted them.
local function wake(userId: number, at: Vector3, toward: Vector3?)
	local face = if toward then Vector3.new(toward.X, at.Y, toward.Z) else nil
	local spawn = if face and (face - at).Magnitude > 0.1 then CFrame.lookAt(at, face) else CFrame.new(at)
	lifting[userId] = qiAtFall[userId] or 0
	if not Characters.HoldRespawn(userId, Characters.Now(), spawn) then
		-- The body is already waking elsewhere (lost to the void): treat it as the altar return it is.
		lifting[userId] = nil
		Rules.returned(state, userId)
		sendHome(userId)
		return
	end
	lowerMarker(userId)
	clearTimer(userId)
	returns[userId] = nil
	qiAtFall[userId] = nil
end

-- A body that is no longer down (respawning, or already standing) cannot be lifted.
local function liftable(userId: number): boolean
	local e = Characters.Entities()[userId]
	return e ~= nil and e.Fighter.State == "KO" and not e.Respawning
end

local function tryLift(fallenId: number, lifter: Rules.Member): boolean
	local down = state.downs[fallenId]
	if not down or not liftable(fallenId) or not Rules.finish(state, fallenId, lifter, Characters.Now()) then
		return false
	end
	wake(fallenId, down.position, lifter.position)
	return true
end

local function raiseMarker(player: Player, down: Rules.Down): BasePart
	local userId = player.UserId
	local part = Instance.new("Part")
	part.Name = "Lift_" .. tostring(userId)
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Transparency = 1
	part.Size = Vector3.new(1, 1, 1)
	part.CFrame = CFrame.new(down.position)

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "LiftPrompt"
	prompt.ActionText = "Lift"
	prompt.ObjectText = player.DisplayName
	prompt.HoldDuration = Rules.HOLD_SECONDS
	prompt.MaxActivationDistance = Rules.PROMPT_DISTANCE
	prompt.RequiresLineOfSight = false
	prompt:SetAttribute(FOR_ATTRIBUTE, userId)
	prompt:SetAttribute(PARTY_ATTRIBUTE, down.partyId)
	InputMap.applyPrompt(prompt)
	CollectionService:AddTag(prompt, Rules.PromptTag)
	-- These connections end with the prompt.
	prompt.PromptButtonHoldBegan:Connect(function(lifter: Player)
		if running then
			Rules.beginHold(state, userId, snapshot(lifter), Characters.Now())
		end
	end)
	prompt.PromptButtonHoldEnded:Connect(function(lifter: Player)
		if running then
			Rules.endHold(state, userId, lifter.UserId, Characters.Now())
		end
	end)
	prompt.Triggered:Connect(function(lifter: Player)
		if running then
			tryLift(userId, snapshot(lifter))
		end
	end)
	prompt.Parent = part
	part.Parent = markerFolder()
	return part
end

-- WorldService.onPlayerDeath, at the knockout. True when the player is held down: the service then owns `onReturn` and
-- runs it only if the player returns to the altar. False leaves the knockout exactly as before.
function Service.Fell(userId: number, position: Vector3, onReturn: () -> ()): boolean
	if not running then
		return false
	end
	local player = Players:GetPlayerByUserId(userId)
	local e = Characters.GetEntity(userId)
	if not player or not e then
		return false
	end
	local victim = snapshot(player)
	local members = everyone()
	local stand = standPoint(position)
	if phantoms[userId] then
		victim.partyId = victim.partyId or PROBE_PARTY
		table.insert(members, phantomAt(victim.partyId :: string, stand or position))
	end
	local down = Rules.fall(state, victim, stand or position, stand ~= nil, members, Characters.Now())
	if not down then
		return false
	end
	local raised, marker = pcall(raiseMarker, player, down)
	if not raised or not Characters.HoldRespawn(userId, down.endsAt + FALLBACK, nil) then
		if raised then
			marker:Destroy()
		else
			warn("[LiftService] Lift marker failed: " .. tostring(marker))
		end
		Rules.giveUp(state, userId)
		return false
	end
	markers[userId] = marker
	returns[userId] = onReturn
	qiAtFall[userId] = e.Fighter.Qi
	player:SetAttribute(DOWN_ATTRIBUTE, down.endsAt)
	return true
end

-- The fallen player's own give-up (Net.LiftRemote).
function Service.GiveUp(player: Player): boolean
	if not running or not Rules.giveUp(state, player.UserId) then
		return false
	end
	sendHome(player.UserId)
	return true
end

-- A held player leaving the server (or the server closing) takes the altar return now, so the gourd refill is saved as
-- it is on a knockout with no friend near. WorldService calls this before its leaving flush; the PlayerRemoving
-- handler below calls it too, whichever runs first.
function Service.Leaving(userId: number)
	if not Rules.giveUp(state, userId) then
		return
	end
	sendHome(userId)
end

function Service.IsDown(userId: number): boolean
	return state.downs[userId] ~= nil
end

function Service.WasLifted(userId: number): boolean
	return state.lifted[userId] == true
end

local function sweep(now: number)
	for _, userId in Rules.expire(state, now) do
		sendHome(userId)
	end
	if next(state.downs) ~= nil then
		local members = everyone()
		for _, userId in Rules.forsaken(state, members) do
			sendHome(userId)
		end
		Rules.recheck(state, members)
	end
	for userId in table.clone(state.lifted) do
		Rules.combat(state, userId, ctx().InCombat(userId), now)
	end
end

local function onSpawned(userId: number, kind: string)
	if kind ~= "Player" then
		return
	end
	local qi = lifting[userId]
	if qi ~= nil then
		lifting[userId] = nil
		-- CharacterService restored the fresh body in full before this listener; the Lift gives back half health only.
		local e = Characters.Entities()[userId]
		if e then
			local f = e.Fighter
			f.RecoverableHP = 0
			f.ActiveHP = f.MaxHP * Rules.HEALTH
			f.Qi = math.min(qi, f.MaxQi)
		end
		return
	end
	if state.downs[userId] then
		-- CharacterService woke the body on its own (the fallback past the timer, or a body lost to the void).
		Rules.giveUp(state, userId)
		sendHome(userId)
	end
	Rules.returned(state, userId)
end

local function liftRemote(): RemoteEvent
	local net = Shared:WaitForChild("Net")
	local remote = net:FindFirstChild(REMOTE)
	if not remote then
		-- Declared in default.project.json; made here for a place synced without Rojo.
		remote = Instance.new("RemoteEvent")
		remote.Name = REMOTE
		remote.Parent = net
	end
	return remote :: RemoteEvent
end

function Service.Start(startContext: Context)
	if running then
		return
	end
	context = startContext
	running = true
	sinceSweep = 0
	table.insert(disconnectors, Characters.OnStep(function(now: number, dt: number)
		sinceSweep += dt
		if sinceSweep + 1e-6 < SWEEP then
			return
		end
		sinceSweep = 0
		sweep(now)
	end))
	table.insert(disconnectors, Characters.OnCharacterSpawned(onSpawned))
	table.insert(connections, liftRemote().OnServerEvent:Connect(function(player: Player, payload: unknown)
		if type(payload) == "table" and (payload :: any).action == "GiveUp" then
			Service.GiveUp(player)
		end
	end))
	table.insert(connections, Players.PlayerRemoving:Connect(function(player: Player)
		local userId = player.UserId
		Service.Leaving(userId)
		Rules.forget(state, userId)
		lowerMarker(userId)
		returns[userId] = nil
		qiAtFall[userId] = nil
		lifting[userId] = nil
		phantoms[userId] = nil
	end))
end

function Service.Destroy()
	-- Everyone still down takes the altar return: the timer attribute clears and the gourd refill runs.
	for userId in table.clone(state.downs) do
		Rules.giveUp(state, userId)
		sendHome(userId)
	end
	running = false
	for _, disconnect in disconnectors do
		disconnect()
	end
	table.clear(disconnectors)
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
	for userId in table.clone(markers) do
		lowerMarker(userId)
	end
	state = Rules.new()
	table.clear(returns)
	table.clear(qiAtFall)
	table.clear(lifting)
	table.clear(phantoms)
	context = nil
end

-- Studio probe only (tools/probes/m2_04_lift.luau). An unseen friend stands beside this player's next falls, so one
-- player can check the down state, the timer and giving up; ProbeLift completes that friend's hold. Refused outside
-- Studio.
function Service.ProbeFriend(userId: number, on: boolean): boolean
	if not RunService:IsStudio() then
		return false
	end
	phantoms[userId] = if on then true else nil
	return true
end

function Service.ProbeLift(userId: number): boolean
	local down = state.downs[userId]
	if not RunService:IsStudio() or not phantoms[userId] or not down then
		return false
	end
	local friend = phantomAt(down.partyId, down.position)
	local now = Characters.Now()
	return Rules.beginHold(state, userId, friend, now - Rules.HOLD_SECONDS) and tryLift(userId, friend)
end

return table.freeze(Service)
