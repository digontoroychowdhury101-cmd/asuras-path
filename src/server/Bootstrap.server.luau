--!strict
-- Script: ServerScriptService/AsurasPath/Bootstrap
-- Asura's Path master server entry. Brings services up in dependency order:
--   Environment -> LagCompensation -> ProfileStore (Persistence) -> CharacterService -> AIService
--   -> SanctuaryService -> OverworldService -> WorldService -> ColosseumService
-- SanctuaryService and OverworldService precede WorldService: their map folders suppress greybox
-- and their altar anchors receive the rest prompts.
-- then owns the player lifecycle: leased profile hydration, durable ranked-result recovery,
-- character admission, death/respawn telemetry and an ordered, deadline-bounded shutdown save.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("AsurasPath")
local Config = require(Shared:WaitForChild("Config") :: ModuleScript) :: any
local Validator = require(Shared.Shared.ConfigValidator) :: any
local Protocol = require(Shared.Shared.IntentProtocol)
local ShopCatalog = require(Shared.ShopCatalog) :: any
local GROUND_FIRST: boolean = (require(Shared.Shared.Overworld) :: any).GroundFirst
local Services = script.Parent:WaitForChild("Services")

local READY_ATTRIBUTE: string = Config.Names.ReadyAttribute
Workspace:SetAttribute(READY_ATTRIBUTE, false)
Workspace:SetAttribute("AsuraReady", false)

-- Dependency order. Each require is a hard dependency of the next layer.
local Environment = require(Services:WaitForChild("EnvironmentService") :: ModuleScript)
local Lag = require(Services:WaitForChild("LagCompensation") :: ModuleScript)
local ProfileStore = require(Services:WaitForChild("ProfileStore") :: ModuleScript)
local Persistence = require(Services:WaitForChild("PersistenceService") :: ModuleScript) :: any
local Characters = require(Services:WaitForChild("CharacterService") :: ModuleScript)
local AI = require(Services:WaitForChild("AIService") :: ModuleScript)
local Sanctuary = require(Services:WaitForChild("SanctuaryService") :: ModuleScript)
local OverworldWorld = require(Services:WaitForChild("OverworldService") :: ModuleScript)
local SliceDressing = require(Services:WaitForChild("SliceDressingService") :: ModuleScript) :: any
local BiomeDressing = require(Services:WaitForChild("BiomeDressingService") :: ModuleScript) :: any
local PerfBudget = require(Services:WaitForChild("PerfBudget") :: ModuleScript) :: any
local perf: any = nil
local WorldService = require(Services:WaitForChild("WorldService") :: ModuleScript)
local RoofFades = require(Services:WaitForChild("RoofFades") :: ModuleScript) :: any
local Townsfolk = require(Services:WaitForChild("TownsfolkService") :: ModuleScript) :: any
local Colosseum = require(Services:WaitForChild("ColosseumService") :: ModuleScript)
local Shop = require(Services:WaitForChild("ShopService") :: ModuleScript) :: any

local Magic = require(Services:WaitForChild("MagicService") :: ModuleScript)
local Loot = require(Services:WaitForChild("LootService") :: ModuleScript)
local RouteGates = require(Services:WaitForChild("RouteGates") :: ModuleScript)
local RegionGateService = require(Services:WaitForChild("RegionGateService") :: ModuleScript) :: any
local Dialogue = require(Services:WaitForChild("DialogueService") :: ModuleScript)
local Wagering = require(Services:WaitForChild("WagerService") :: ModuleScript)
local Presentation = require(Services:WaitForChild("PresentationService") :: ModuleScript)
local WeaponEffects = require(Services:WaitForChild("WeaponEffects") :: ModuleScript)
local Tutorial = require(Services:WaitForChild("TutorialService") :: ModuleScript)

type Bucket = Protocol.Bucket

local SHUTDOWN_BUDGET = 25
local FLUSH_BUDGET = 8
local LOAD_RETRY_DELAY = 2
local TURN_WAIT = 30 -- seconds a joining player waits, at most, for their own last leave on this server to finish
local ALTAR_GROUND_WAIT = 20 -- seconds a joining player waits, at most, for the overworld altars' ground

local connections: { RBXScriptConnection } = {}
local characterConnections: { [Player]: RBXScriptConnection } = {}
local disconnectors: { () -> () } = {}
local shopBudgets: { [number]: Bucket } = {}
local shopBusy: { [number]: boolean } = {}
local loading: { [Player]: boolean } = {}
local started: { [string]: boolean } = {}
local shuttingDown = false
local bootLoads: (() -> ())? = nil -- GROUND_FIRST: set while the server starts and records are already being read (EarlyLoad)

local net = Shared:WaitForChild("Net")
local shopRemote = net:WaitForChild("ShopIntent") :: RemoteEvent

local MarketplaceService: any = nil
pcall(function()
	MarketplaceService = game:GetService("MarketplaceService")
	MarketplaceService.ProcessReceipt = Shop.ProcessReceipt
end)

local function trace(problem: any): string
	return debug.traceback(tostring(problem), 2)
end

local function teardown()
 pcall(Presentation.Destroy)
 if started.Tutorial then pcall(Tutorial.Destroy) end
 if started.Dialogue then pcall(Dialogue.Destroy) end
 if started.Wagers then pcall(Wagering.Destroy) end
	for _, disconnect in disconnectors do
		pcall(disconnect)
	end
	table.clear(disconnectors)
	for _, connection in characterConnections do
		connection:Disconnect()
	end
	table.clear(characterConnections)
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
	if started.Arsenal then
		pcall(WeaponEffects.Destroy); pcall(Loot.Destroy); pcall(Magic.Destroy)
	end
	if started.Colosseum then
		pcall(Colosseum.Destroy)
	end
	if started.Townsfolk then
		pcall(Townsfolk.Stop)
	end
	if started.World then
		pcall(WorldService.Destroy)
	end
	if perf then
		pcall(perf.Stop, perf); perf = nil
	end
	if started.RegionGates then
		pcall(RegionGateService.Destroy)
	end
	if started.BiomeDressing then
		pcall(BiomeDressing.Destroy)
	end
	if started.SliceDressing then
		pcall(SliceDressing.Destroy)
	end
	if started.Overworld then
		pcall(OverworldWorld.Destroy)
	end
	if started.Sanctuary then
		pcall(Sanctuary.Destroy)
	end
	if started.AI then
		pcall(AI.Destroy)
	end
	if started.Characters then
		pcall(Characters.Destroy)
	end
	table.clear(started)
end

local function syncProfile(player: Player)
	if player.Parent and player:GetAttribute("AsuraClientReady") == true then
		shopRemote:FireClient(player, { action = "ProfileSync", profile = Persistence.PublicProfile(player.UserId) })
		Loot.Sync(player)
	end
end

-------------------------------------------------------------------------------------------------
-- Player lifecycle
-------------------------------------------------------------------------------------------------

-- Hydrates the leased profile (Souls section included), settles ranked results that finished
-- while the player was away, then admits their character to the world.
local function hydrate(player: Player)
	local userId = player.UserId
	if loading[player] or shuttingDown then
		return
	end
	loading[player] = true
	Characters.Await(userId, true) -- no body from the record of an old visit that is still being given back
	local profile: any = nil
	local refusal: string? = "Your warrior's record could not be safely loaded. Please rejoin shortly."
	local mine = Persistence.InTurn(userId, TURN_WAIT, function()
		if not player.Parent then return end -- left while waiting: nothing has been loaded for them
		local loaded, problem = pcall(Persistence.Load, userId)
		if not loaded then
			if not shuttingDown then warn("[Asura] Profile load refused for " .. userId .. ": " .. tostring(problem)) end
			return
		end
		if not player.Parent then
			Persistence.Unload(userId)
			return
		end
		local record = Persistence.Get(userId)
		if not record or type(record.souls) ~= "table" then
			warn("[Asura] Profile for " .. userId .. " has no Souls record")
			Persistence.Unload(userId)
			refusal = "Your warrior's record is incomplete. Please rejoin."
			return
		end
		-- Ranked inbox: a result committed elsewhere is applied exactly once before play resumes.
		local recovered = false
		for _ = 1, 3 do
			local ok, result = pcall(Colosseum.Recover, userId)
			recovered = ok and result
			if not ok then
				warn("[Asura] Ranked recovery failed for " .. userId .. ": " .. tostring(result))
			end
			if recovered or not player.Parent or shuttingDown then
				break
			end
			task.wait(LOAD_RETRY_DELAY)
		end
		if not recovered then
			warn("[Asura] Ranked recovery deferred for " .. userId .. "; it retries at the next queue entry")
		end
		profile, refusal = record, nil
	end)
	loading[player] = nil
	if not player.Parent or shuttingDown then
		return
	end
	if refusal then
		if not mine then warn("[Asura] The last leave of " .. userId .. " did not finish in time") end
		player:Kick(refusal)
		return
	end
	-- The overworld builds after the server is ready, so on a young server a returning warrior's altar may still be
	-- writing its ground. Wait (bounded) for that altar's tiles before the character spawns there; a Sanctuary altar,
	-- or any altar once the server has run a few seconds, returns at once.
	if GROUND_FIRST then
		-- Their ground is written before everything else, and the loading picture stays until it stands: nobody is set down over nothing.
		local world = profile.souls.world
		while player.Parent and not shuttingDown and not OverworldWorld.AskAltar(userId, if type(world) == "table" then world.activeAltar else nil) do
			task.wait(0.1)
		end
	elseif OverworldWorld and OverworldWorld.WaitSpawnGround then
		local world = profile.souls.world
		OverworldWorld.WaitSpawnGround(if type(world) == "table" then world.activeAltar else nil, ALTAR_GROUND_WAIT)
	end
	if not player.Parent or shuttingDown then
		return -- still awaited: the same player may already be loading again
	end
	Characters.Await(userId, false)
	Characters.RefreshRoster()
	syncProfile(player)
end

local function release(player: Player)
	local userId = player.UserId
	local connection = characterConnections[player]
	if connection then
		connection:Disconnect()
		characterConnections[player] = nil
	end
	-- All of it in one turn, joined before anything here can wait. Whatever breaks on the way, the record is given back.
	local function giveBack()
		local left, why = pcall(Colosseum.Disconnect, userId)
		if not left then warn("[Asura] Colosseum leave for " .. userId .. ": " .. tostring(why)) end
		local flushed, fault = pcall(WorldService.Flush, userId, FLUSH_BUDGET, player)
		if not flushed then warn("[Asura] Last save for " .. userId .. ": " .. tostring(fault)) end
		local ok, problem = Persistence.Unload(userId)
		if not ok and problem then
			warn("[Asura] Release for " .. userId .. ": " .. tostring(problem))
		end
	end
	if not Persistence.InTurn(userId, TURN_WAIT, giveBack) then giveBack() end
	shopBudgets[userId] = nil
	shopBusy[userId] = nil
end

-- Death and respawn: penalties live in WorldService and timing in CharacterService; the
-- bootstrap publishes the lifecycle so clients and analytics see one consistent record.
local function onCombatEvent(event: any, _point: Vector3?)
	if event.Kind ~= "KO" then
		return
	end
	local player = Players:GetPlayerByUserId(event.Target)
	if not player then
		return
	end
	player:SetAttribute("AsuraDowned", true)
	if not Characters.IsInDuel(event.Target) then
		player:SetAttribute("AsuraDeaths", (tonumber(player:GetAttribute("AsuraDeaths")) or 0) + 1)
	end
end

local function onEntityAdded(id: number, kind: Characters.EntityKind)
	if kind ~= "Player" then
		return
	end
	local player = Players:GetPlayerByUserId(id)
	if player then
		player:SetAttribute("AsuraDowned", false)
	end
end

local function watchCharacters(player: Player)
	if characterConnections[player] then return end
	characterConnections[player] = player.CharacterAdded:Connect(function()
		player:SetAttribute("AsuraDowned", false)
	end)
end

-------------------------------------------------------------------------------------------------
-- Account remote (settings, cosmetics, style rolls, receipts)
-------------------------------------------------------------------------------------------------

local function onShop(player: Player, payload: any)
	if not Protocol.Shop(payload) then
		return
	end
	local userId = player.UserId
	if payload.action == "GetProfile" then
		player:SetAttribute("AsuraClientReady", true)
	end
	if not Persistence.Get(userId) then
		shopRemote:FireClient(player, { action = "ShopError", err = "Profile unavailable" })
		return
	end
	local clock = os.clock()
	local budget = shopBudgets[userId]
	if not budget then
		budget = { tokens = Config.Network.ShopBurst, time = clock }
		shopBudgets[userId] = budget
	end
	if shopBusy[userId] or not Protocol.Take(budget, clock, 1, Config.Network.ShopPerSecond, Config.Network.ShopBurst) then
		return
	end
	shopBusy[userId] = true
	local handled, problem = xpcall(function(): boolean
		local action: string = payload.action
		if action == "GetProfile" then
			syncProfile(player)
		elseif action == "SaveSettings" then
			local saved, err = Shop.SaveSettings(userId, payload.settings)
			shopRemote:FireClient(player, { action = "SettingsResult", ok = saved, err = err, profile = Persistence.PublicProfile(userId) })
		elseif action == "BuyCosmetic" then
			local ok, err = Shop.BuyCosmetic(userId, payload.itemId)
			shopRemote:FireClient(player, { action = "BuyResult", ok = ok, err = err, profile = Persistence.PublicProfile(userId) })
		elseif action == "EquipCosmetic" then
			local ok, err = Shop.EquipCosmetic(userId, payload.itemId)
			local profile = Persistence.PublicProfile(userId)
			shopRemote:FireClient(player, { action = "EquipResult", ok = ok, err = err, profile = profile })
			if ok and profile and profile.equippedCosmetics then
				Characters.UpdateCosmetics(userId, profile.equippedCosmetics.Trunks, profile.equippedCosmetics.Gloves, profile.equippedCosmetics)
			end
		elseif action == "EquipStyle" then
			local ok, err = false, "Finish your duel and leave the queue before changing style"
			if Colosseum.CanEquip(userId) and Characters.CanSetStyle(userId) then
				ok, err = Shop.EquipStyle(userId, payload.styleName)
				if ok then
					Characters.SetPlayerStyle(userId, payload.styleName)
				end
			end
			shopRemote:FireClient(player, { action = "EquipStyleResult", ok = ok, err = err, profile = Persistence.PublicProfile(userId) })
		elseif action == "BuyBundle" then
			if not Config.Features.PaidPurchases or not Config.Release.PurchasesIntegrationPassed then
				shopRemote:FireClient(player, { action = "BuyBundleResult", ok = false, err = "Purchases are not enabled" })
				return false
			end
			local bundle = ShopCatalog.Bundles[payload.bundleId]
			if bundle and MarketplaceService and not RunService:IsStudio() then
				pcall(function()
					MarketplaceService:PromptProductPurchase(player, bundle.productId)
				end)
			end
		end
		return true
	end, trace)
	shopBusy[userId] = nil
	Characters.RefreshProgression(userId)
	if not handled then
		warn("[Asura] Account operation failed: " .. tostring(problem))
		shopRemote:FireClient(player, { action = "ShopError", err = "Your record is unavailable. Please retry shortly." })
	end
end

-------------------------------------------------------------------------------------------------
-- Shutdown
-------------------------------------------------------------------------------------------------

-- Ordered so nothing is lost: duels settle (ranked journals close), live world state (essence,
-- gourd charges, bloodstains) commits through the serial queues, then every lease is released.
local function shutdown()
	if shuttingDown then
		return
	end
	shuttingDown = true
	Persistence.StopLoading()
	Workspace:SetAttribute(READY_ATTRIBUTE, false)
	Workspace:SetAttribute("AsuraReady", false)
	local deadline = os.clock() + SHUTDOWN_BUDGET
	local steps: { { Name: string, Run: () -> () } } = {
		{ Name = "Colosseum", Run = function()
			Colosseum.Close(deadline)
		end },
		{ Name = "Spectator wagers", Run = function()
   Wagering.Close(deadline)
  end },
		{ Name = "World", Run = function()
			WorldService.FlushAll(math.min(FLUSH_BUDGET, math.max(deadline - os.clock(), 0)))
		end },
		{ Name = "Persistence", Run = function()
			Persistence.Close(deadline)
		end },
	}
	for _, item in steps do
		local ok, problem = xpcall(function(): boolean
			item.Run()
			return true
		end, trace)
		if not ok then
			warn("[Asura] Shutdown step " .. item.Name .. " failed: " .. tostring(problem))
		end
	end
end

-------------------------------------------------------------------------------------------------
-- Startup
-------------------------------------------------------------------------------------------------

-- Boot timing: each step's seconds, so the loading screen's wait can be traced to the step that holds it.
local bootStarted = os.clock()
local bootLast = bootStarted
local bootSteps: { { any } } = {}
local function mark(step: string)
	local now = os.clock()
	table.insert(bootSteps, { step, now - bootLast })
	bootLast = now
end

local ok, problem = xpcall(function(): boolean
	Validator.Validate(Config)
	Environment.Apply()
	assert(type(Lag.MAX_REWIND) == "number" and Lag.MAX_REWIND > 0, "LagCompensation rewind budget missing")
	assert(getmetatable(Persistence.Engine) == ProfileStore, "Persistence must run on the ProfileStore engine")

	mark("Validate")
	Persistence.Start()
	if GROUND_FIRST then
		local EarlyLoad = require(Services:WaitForChild("EarlyLoad") :: ModuleScript)
		bootLoads = EarlyLoad.start(Players, Persistence, function(userId: number, profile: any)
			Characters.Await(userId, true)
			local world = type(profile.souls) == "table" and profile.souls.world
			OverworldWorld.AskAltar(userId, if type(world) == "table" then world.activeAltar else nil)
		end)
		game:BindToClose(function() -- closed before it stood: the records read so far are given back
			if bootLoads then Persistence.Close() end
		end)
	end
	mark("Persistence")
	Characters.Start()
	started.Characters = true
	mark("Characters")
	AI.Start()
	if RunService:IsStudio() then require(Services:WaitForChild("FoeTrial") :: ModuleScript).Start() end -- /monk
	started.AI = true
	mark("AI")
	Sanctuary.Start()
	started.Sanctuary = true
	mark("Sanctuary")
	-- MonasteryService and CampaignWorld (the old corridor) are retired from the runtime; their sources stay for review.
	OverworldWorld.Start() -- Map_Overworld blockout and background terrain; before WorldService so its folder suppresses greybox
	started.Overworld = true
	mark("Overworld")
	SliceDressing.Start()
	started.SliceDressing = true
	BiomeDressing.Start()
	started.BiomeDressing = true
	mark("Dressing")
	WorldService.Start()
	started.World = true
	mark("World")
	local roofed, roofProblem = pcall(RoofFades.Start) -- walk-in roofs the camera passes through and fades; Map_Overworld exists by now
	if not roofed then warn("[Asura] Roof fades skipped: " .. tostring(roofProblem)) end
	Townsfolk.Start() -- Qasr Melh residents; after WorldService, which registers the WorldGeometry group they walk on
	started.Townsfolk = true
	started.Arsenal = true
	mark("RoofsTownsfolk")
	Magic.Start(); Loot.Start(); WeaponEffects.Start()
	RouteGates.Start()
	RegionGateService.Start() -- R5 sealing pillars at the main-road region borders (advisory; blocks nothing)
	started.RegionGates = true
	Colosseum.Start()
 Dialogue.Start();started.Dialogue=true
	mark("CombatAndDialogue")
 local witnessStarted,witnessError=pcall(function() local witness=require(Services:WaitForChild("WitnessService",10) :: ModuleScript);witness.Start();table.insert(disconnectors,witness.Destroy) end);if not witnessStarted then warn("[Asura] Witness service startup failed: "..tostring(witnessError)) end
	-- Expansion M1-03: the grave-robber camp and its ledger (after WorldService).
	local campStarted, campError = pcall(function()
		local camp = require(Services:WaitForChild("GraveRobberCampService", 10) :: ModuleScript) :: any
		camp.Start()
		table.insert(disconnectors, camp.Destroy)
	end)
	if not campStarted then warn("[Asura] Grave-robber camp startup failed: " .. tostring(campError)) end
	-- Expansion M3-01: the three hidden walls (after WorldService and CharacterService).
	local wallsStarted, wallsError = pcall(function()
		local walls = require(Services:WaitForChild("HiddenWallService", 10) :: ModuleScript) :: any
		walls.Start()
		table.insert(disconnectors, walls.Destroy)
	end)
	if not wallsStarted then warn("[Asura] Hidden walls startup failed: " .. tostring(wallsError)) end
	-- Expansion M3-02: the five easter eggs and their notices (after WorldService).
	local eggsStarted, eggsError = pcall(function()
		local eggs = require(Services:WaitForChild("EasterEggService", 10) :: ModuleScript) :: any
		eggs.Start()
		table.insert(disconnectors, eggs.Destroy)
	end)
	if not eggsStarted then warn("[Asura] Easter eggs startup failed: " .. tostring(eggsError)) end
	-- ROUTE_STUDY 7.1: the finds read in place, first the slate on the ossuary lookout (after WorldService).
	local findsStarted, findsError = pcall(function()
		local finds = require(Services:WaitForChild("FindService", 10) :: ModuleScript) :: any
		finds.Start()
		table.insert(disconnectors, finds.Destroy)
	end)
	if not findsStarted then warn("[Asura] Finds startup failed: " .. tostring(findsError)) end
	-- Expansion M3-03: the six crows' posts (after WorldService); the crows themselves are client-side.
	local crowsStarted, crowsError = pcall(function()
		local crows = require(Services:WaitForChild("WitnessBirdService", 10) :: ModuleScript) :: any
		crows.Start()
		table.insert(disconnectors, crows.Destroy)
	end)
	if not crowsStarted then warn("[Asura] Witness birds startup failed: " .. tostring(crowsError)) end
	-- Expansion M3-04: the odd-corner rooms and their puzzles (after WorldService).
	local cornersStarted, cornersError = pcall(function()
		local corners = require(Services:WaitForChild("OddCornerService", 10) :: ModuleScript) :: any
		corners.Start()
		table.insert(disconnectors, corners.Destroy)
	end)
	if not cornersStarted then warn("[Asura] Odd corners startup failed: " .. tostring(cornersError)) end
	mark("ExpansionServices")
 Tutorial.Start();started.Tutorial=true
	-- The new opening (OpeningRules, switch off by default): optional, like the expansion services.
	local openingStarted, openingError = pcall(function()
		local opening = require(Services:WaitForChild("OpeningService", 10) :: ModuleScript) :: any
		opening.Start()
		table.insert(disconnectors, opening.Destroy)
	end)
	if not openingStarted then warn("[Asura] Opening startup failed: " .. tostring(openingError)) end
 Wagering.Start(Colosseum);started.Wagers=true
	started.Colosseum = true
	local presented, presentationError = pcall(Presentation.Start)
	if not presented then warn("[Asura AV] Dressing skipped: " .. tostring(presentationError)) end
	perf = PerfBudget.Boot({ Characters = Characters, Overworld = OverworldWorld }) -- nil outside Studio unless Perf.Enabled
	mark("TutorialPresentation")

	table.insert(disconnectors, Characters.Subscribe(onCombatEvent))
	table.insert(disconnectors, Characters.OnEntityAdded(onEntityAdded))
	table.insert(connections, Players.PlayerAdded:Connect(function(player: Player)
		watchCharacters(player)
		hydrate(player)
	end))
	table.insert(connections, Players.PlayerRemoving:Connect(release))
	if bootLoads then
		bootLoads()
		bootLoads = nil
	end
	table.insert(connections, shopRemote.OnServerEvent:Connect(onShop))
	-- Customisation screen (LookIntent): after Persistence, Characters and the shop remote. Optional, like the
	-- expansion services: a place without the module boots without the screen.
	-- Deferred so its timed waits never hold up BindToClose or the players already in the server.
	task.spawn(function()
		local lookStarted, lookError = pcall(function()
			local look = require(Services:WaitForChild("LookService", 10) :: ModuleScript) :: any
			table.insert(disconnectors, look.Start(net, Persistence, Characters, ShopCatalog.Cosmetics, Players))
		end)
		if not lookStarted then warn("[Asura] Look service startup failed: " .. tostring(lookError)) end
	end)
	game:BindToClose(shutdown)
	for _, player in Players:GetPlayers() do
		watchCharacters(player)
		task.spawn(hydrate, player)
	end

	task.defer(function() local ok, err = pcall(function() require(Services:WaitForChild("PartyService", 10) :: ModuleScript).Start(script) end) if not ok then warn("[Asura] Party service startup failed: " .. tostring(err)) end end)
	mark("Players")
	local bootTotal = os.clock() - bootStarted
	local slowest = table.clone(bootSteps)
	table.sort(slowest, function(a, b) return a[2] > b[2] end)
	local parts = {}
	for i = 1, math.min(5, #slowest) do
		table.insert(parts, string.format("%s %.2fs", slowest[i][1], slowest[i][2]))
	end
	local everyStep = {}
	for _, step in bootSteps do
		table.insert(everyStep, string.format("%s=%.3f", step[1], step[2]))
	end
	Workspace:SetAttribute("AsuraBootSeconds", bootTotal)
	Workspace:SetAttribute("AsuraBootSteps", table.concat(everyStep, ";"))
	print(string.format("[Asura] Boot %.2fs to ready; slowest: %s", bootTotal, table.concat(parts, ", ")))
	Workspace:SetAttribute(READY_ATTRIBUTE, true)
	Workspace:SetAttribute("AsuraReady", true)
	local rings = Colosseum.GetRings()
	print(string.format(
		"[Asura's Path] Server ready: 60 Hz authority, %.0f ms rewind budget, %d Colosseum rings; ranked league %s.",
		Lag.MAX_REWIND * 1000,
		#rings,
		if not Colosseum.RankedOpen() then "sealed (release gate)"
			elseif RunService:IsStudio() and not (Config.Features.Matchmaking and Config.Release.RankedIntegrationPassed) then "open (development)"
			else "open"
	))
	return true
end, trace)

if not ok then
	Workspace:SetAttribute(READY_ATTRIBUTE, false)
	Workspace:SetAttribute("AsuraReady", false)
	teardown()
	if bootLoads then pcall(Persistence.Close) end
	error("[Asura's Path] Server startup failed.\n" .. tostring(problem), 0)
end

script.Destroying:Connect(teardown)
