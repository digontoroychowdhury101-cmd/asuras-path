--!strict
-- ModuleScript: ServerScriptService/AsurasPath/Services/OpeningService
-- The new opening's first slice (OpeningRules), behind its switch. For a newcomer, after the prologue: an endgame kit
-- is loaned in memory, the Bell Warden (stand-in rig) faces them at the Gateway Glade, they fight for up to 90 s with
-- both held above 0 HP, both fall, the thread lifts the player, and they wake at the Glade with their own (empty) kit.
-- The player attribute OpeningRules.Beat names the beat for OpeningController. Skip ends it at once; Replay runs it for
-- anyone. Nothing of the loan is written: the hooks answer from memory and refuse every saving action, and the only
-- write is the OpeningDone story flag after the loan is gone.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local TweenService = game:GetService("TweenService")
local HttpService = game:GetService("HttpService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("AsurasPath")
local Rules = require(Shared.Shared.OpeningRules)
local Overworld = require(Shared.Shared.Overworld) :: any
local Budget = require(Shared.Shared.IntentProtocol)
local Characters = require(script.Parent:WaitForChild("CharacterService") :: ModuleScript)
local EnemyAppearance = require(script.Parent:WaitForChild("EnemyAppearance") :: ModuleScript) :: any
local Skin = require(script.Parent:WaitForChild("BossSkin") :: ModuleScript) :: any
local Persistence = require(script.Parent:WaitForChild("PersistenceService") :: ModuleScript) :: any
local PreStream = require(script.Parent:WaitForChild("PreStream") :: ModuleScript)
local ProfileStore = require(script.Parent:WaitForChild("ProfileStore") :: ModuleScript) :: any
local hasTelemetry, Telemetry = pcall(function() return require(script.Parent:FindFirstChild("Telemetry") :: ModuleScript) :: any end)

local Opening = {}
Opening.Attribute = Rules.Beat
Opening.Remote = "OpeningIntent"

type Run = { Player: Player, Lane: number, Friend: number?, Replay: boolean, Skipped: boolean, Left: boolean,
	NextSwing: number, GuardUntil: number, Before: string?, Lift: Attachment? }
local loans: { [number]: { Stats: any } } = {}
local runs: { [number]: Run } = {}
local buckets: { [number]: Budget.Bucket } = {}
local connections: { RBXScriptConnection } = {}
local base: any = nil -- CharacterService hooks before ours; set on the first loan, so an unused switch changes nothing
local rng = Random.new()

local function enabled(): boolean
	return Rules.enabled(Workspace:GetAttribute(Rules.Attribute))
end

local function funnel(player: Player, step: string)
	if hasTelemetry and Telemetry.openingStep then Telemetry.openingStep(player, Rules.Funnel[step], step) end
end

local function ground(x: number, z: number): Vector3
	return Vector3.new(x, Overworld.heightAt(x, z) + 3, z)
end

-- The whole profile as JSON, so loan-on and loan-off can be compared byte for byte (nil if it cannot encode).
-- lastSaveTime is left out: an autosave during the opening stamps it (Studio, 14 Dec: the only changed field).
local function snapshot(userId: number): string?
	local ok, text = pcall(function()
		local record = table.clone(Persistence.Get(userId))
		record.lastSaveTime = nil
		return HttpService:JSONEncode(record)
	end)
	return if ok then text else nil
end

local function hold(run: Run, seconds: number): boolean
	local finish = os.clock() + seconds
	while os.clock() < finish and not run.Skipped and run.Player.Parent do task.wait(0.1) end
	return not run.Skipped and run.Player.Parent ~= nil
end

local function protect(id: number?, on: boolean)
	local e = id and Characters.GetEntity(id)
	if e then e.Fighter.KOProtected = on end
end

-- The stand-in's scripted fighting: close in, face, mix light and heavy swings with short guards.
local function drive(run: Run)
	local friend, me = run.Friend and Characters.GetEntity(run.Friend), Characters.GetEntity(run.Player.UserId)
	if not friend or not me or not run.Friend then return end
	local id, now, to = run.Friend, os.clock(), me.Root.Position
	Characters.Face(id, to)
	Characters.SetGuard(id, now < run.GuardUntil)
	if (to - friend.Root.Position).Magnitude > 6 then
		Characters.MoveTo(id, to)
	elseif now >= run.NextSwing and now >= run.GuardUntil then
		Characters.StopMoving(id)
		if rng:NextNumber() < 0.25 then
			run.GuardUntil = now + 0.8
		else
			Characters.PushIntent(id, if rng:NextNumber() < 0.2 then "Heavy" else "Light")
		end
		run.NextSwing = now + rng:NextNumber(0.5, 1.1)
	end
end

-- The stand-in Warden (Rules.StandIn): that mob's robes and production skin over the rig, no default face, darkened to
-- read as a robed figure. A skin that fails to bind leaves the robes, which are the skin's own fallback.
local function dress(id: number?)
	local e = id and Characters.GetEntity(id)
	local model = e and e.Model
	if not model then return end
	model:SetAttribute("AsuraStockBody", true) -- he holds a sword; the Monk's new body has bare-handed moves and other wrists
	EnemyAppearance.Apply(model, Rules.StandIn)
	model:SetAttribute("AsuraLookKey", Rules.StandIn)
	pcall(Skin.attach, model)
	for _, item in model:GetDescendants() do
		if item:IsA("Decal") and item.Parent and item.Parent.Name == "Head" then
			item:Destroy()
		elseif item:IsA("BasePart") and item.Name ~= "AsuraWeapon" then
			item.Color = item.Color:Lerp(Color3.new(), 0.35)
		end
	end
end

local function floored(id: number?): boolean
	local e = id and Characters.GetEntity(id)
	return e ~= nil and e.Fighter.ActiveHP <= 1
end

local function finish(run: Run)
	local player, id = run.Player, run.Player.UserId
	local woke = not run.Left and player.Parent ~= nil -- a skip still wakes at the Glade; leaving does not
	protect(id, false)
	if run.Friend then Characters.DespawnEnemy(run.Friend) end
	player:SetAttribute(Rules.Foe, nil)
	loans[id] = nil
	local me = Characters.GetEntity(id)
	if run.Lift then run.Lift:Destroy(); run.Lift = nil end -- takes its AlignPosition with it
	if me and player.Parent then
		local stats = base.Stats and base.Stats(id)
		if stats then Characters.ApplyStats(id, stats, true); player:SetAttribute("AsuraMaxQi", stats.MaxQi) end
		Characters.RestoreFighter(id) -- the duel's lowered ceiling and wounds were the loan's, not the player's
		local main = if base.Loadout then (base.Loadout(id)) else nil
		Characters.ForceWeapon(id, (main or "Jian") :: any)
		local at = ground(Rules.WakeAt.X, Rules.WakeAt.Z)
		Characters.Teleport(id, CFrame.lookAt(at, Vector3.new(at.X, at.Y, Rules.Arena.FaceZ)))
	end
	if run.Before then player:SetAttribute("AsuraOpeningUnchanged", snapshot(id) == run.Before) end -- QA reads it
	if woke then
		funnel(player, "ThreadWake")
		player:SetAttribute(Opening.Attribute, "Wake")
		if not run.Replay then
			pcall(Persistence.Transaction, id, function(p: any)
				p.souls.world.story = p.souls.world.story or {}
				p.souls.world.story[Rules.Flag] = true
			end)
		end
		task.wait(Rules.Wake)
	end
	runs[id] = nil
	if player.Parent then player:SetAttribute(Opening.Attribute, nil) end
end

local function play(run: Run)
	local player, id = run.Player, run.Player.UserId
	local x = Rules.Arena.X + run.Lane * Rules.Arena.Lane
	local mine, theirs = ground(x, Rules.Arena.Z + Rules.Arena.Gap / 2), ground(x, Rules.Arena.Z - Rules.Arena.Gap / 2)
	while player.Parent and PreStream.Ground and not PreStream.Ground(id, mine) do
		task.wait(0.1) -- a skip waits too: it wakes beside this same ground
	end
	run.Before = snapshot(id)
	loans[id] = { Stats = ProfileStore.DeriveStats(Rules.loanView()) }
	Characters.ApplyStats(id, loans[id].Stats, true)
	player:SetAttribute("AsuraMaxQi", loans[id].Stats.MaxQi) -- the Qi plate's maximum; WorldService mirrors the real one
	Characters.ForceWeapon(id, Rules.Loan.Main :: any)
	funnel(player, "LoanOn")
	Characters.Teleport(id, CFrame.lookAt(mine, theirs))
	run.Friend = Characters.SpawnEnemy({ Name = Rules.FriendName, Weapon = Rules.Loan.Main :: any,
		CFrame = CFrame.lookAt(theirs, mine), Stats = loans[id].Stats })
	dress(run.Friend)
	player:SetAttribute(Rules.Foe, run.Friend)
	protect(id, true); protect(run.Friend, true)
	for _, who in { id, run.Friend } do Characters.Cinematic(who :: number, Rules.Cutscene) end
	player:SetAttribute(Opening.Attribute, "Cutscene")
	if not hold(run, Rules.Cutscene) then return finish(run) end
	funnel(player, "CutsceneEnd"); funnel(player, "DuelStart")
	player:SetAttribute(Opening.Attribute, "Duel")
	local started = os.clock()
	repeat
		protect(id, true); protect(run.Friend, true) -- re-applied, so a tutorial ring or a respawn never clears it
		drive(run)
		task.wait(0.2)
	until run.Skipped or not player.Parent or not run.Friend or not Characters.GetEntity(run.Friend)
		or Rules.duelOver(os.clock() - started, floored(id), floored(run.Friend))
	if run.Skipped or not player.Parent then return finish(run) end
	funnel(player, "DuelEnd")
	local hush = Rules.Fall + Rules.Thread + 1
	Characters.Cinematic(id, hush)
	if run.Friend then Characters.Cinematic(run.Friend, hush) end
	player:SetAttribute(Opening.Attribute, "Fall")
	if not hold(run, Rules.Fall) then return finish(run) end
	local me = Characters.GetEntity(id)
	if me then -- a constraint, not an anchor: the player's client keeps its root (anchoring drops network ownership)
		local at = Instance.new("Attachment")
		at.Name = "OpeningLift"
		local hold = Instance.new("AlignPosition")
		hold.Mode, hold.Attachment0, hold.Position = Enum.PositionAlignmentMode.OneAttachment, at, me.Root.Position
		hold.MaxForce, hold.Responsiveness = 1e7, 25
		hold.Parent = at
		at.Parent = me.Root
		run.Lift = at
		TweenService:Create(hold, TweenInfo.new(Rules.Thread, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut),
			{ Position = me.Root.Position + Vector3.new(0, Rules.Lift, 0) }):Play()
	end
	player:SetAttribute(Opening.Attribute, "Thread")
	hold(run, Rules.Thread)
	finish(run)
end

local function begin(player: Player, replay: boolean)
	local id = player.UserId
	local profile = Persistence.Get(id)
	if runs[id] or not enabled() or not profile or not Characters.GetEntity(id) then return end
	if not replay and not Rules.due(profile.souls) then return end
	if not base then
		base = Characters.GetHooks()
		Characters.SetHooks(Rules.wrap(base, function(userId: number) return loans[userId] end))
	end
	local taken: { [number]: boolean } = {}
	for _, r in runs do taken[r.Lane] = true end
	local lane = 0
	while taken[lane] do lane += 1 end
	local run: Run = { Player = player, Lane = lane, Friend = nil, Replay = replay, Skipped = false, Left = false, NextSwing = 0, GuardUntil = 0, Before = nil, Lift = nil }
	runs[id] = run
	task.spawn(function()
		local ok, err = pcall(play, run)
		if not ok then
			warn("[OpeningService] " .. tostring(err))
			if runs[id] == run then run.Left = true; finish(run) end
		end
	end)
end

local function handle(player: Player, packet: any)
	local id = player.UserId
	buckets[id] = buckets[id] or { tokens = 4, time = os.clock() }
	if type(packet) ~= "table" or not Budget.Take(buckets[id], os.clock(), 1, 1, 4) then return end
	if packet.action == "Begin" or packet.action == "Replay" then
		begin(player, packet.action == "Replay")
	elseif packet.action == "Skip" and runs[id] then
		runs[id].Skipped = true
	end
end

function Opening.Start()
	local net = Shared:WaitForChild("Net")
	local remote = net:FindFirstChild(Opening.Remote) :: RemoteEvent?
	if not remote then
		local made = Instance.new("RemoteEvent") -- made here, so default.project.json needs no entry
		made.Name = Opening.Remote
		made.Parent = net
		remote = made
	end
	table.insert(connections, (remote :: RemoteEvent).OnServerEvent:Connect(handle))
	table.insert(connections, Players.PlayerRemoving:Connect(function(player: Player)
		buckets[player.UserId] = nil
		local run = runs[player.UserId]
		if run then run.Skipped, run.Left = true, true end
	end))
end

function Opening.Destroy()
	for _, c in connections do c:Disconnect() end
	table.clear(connections)
	for _, run in runs do run.Skipped = true end
	if base then Characters.SetHooks(base); base = nil end
end

return Opening
