--!nonstrict
-- Studio QA, server, during Play. Run with execute_luau after starting RdEncounterSample on the client.
-- Measures server instances and memory around repeated monk fights and player respawns. Set
-- _G.AsuraRdLoopN for a custom run count (default 3). Read _G.AsuraRdLoopResult when AsuraRdLoopBusy clears.
-- Evidence type: seeded Studio diagnostic; the fight is the live AI and VFX.
local RunService = game:GetService("RunService")
if not RunService:IsStudio() or not RunService:IsServer() then return end

local Players = game:GetService("Players")
local Stats = game:GetService("Stats")
local Http = game:GetService("HttpService")
local PHASE = "AsuraRdLoopPhase"
local FIGHT_TIMEOUT = 40
local RESPAWN_TIMEOUT = 30
local WEAPON = "Jian"

assert(not _G.AsuraRdLoopBusy, "an encounter loop is already running")
local n = _G.AsuraRdLoopN
if n == nil then n = 3 end
assert(type(n) == "number" and n >= 1 and n < math.huge and n % 1 == 0, "set _G.AsuraRdLoopN to a positive integer")
_G.AsuraRdLoopBusy, _G.AsuraRdLoopResult = true, nil

local function readStat(read: () -> number)
	local ok, value = pcall(read)
	if ok and type(value) == "number" and math.abs(value) < math.huge then return value end
	return nil
end

local function snapshot()
	return {
		workspaceDescendants = #workspace:GetDescendants(),
		instanceCount = readStat(function() return Stats.InstanceCount end),
		totalMemoryMb = readStat(function() return Stats:GetTotalMemoryUsageMb() end),
	}
end

local function recordAfter(row)
	row.after = snapshot()
	row.deltas = {}
	for name, before in row.before do
		local after = row.after[name]
		if after ~= nil then row.deltas[name] = after - before end
	end
end

local function publishPhase(phase)
	workspace:SetAttribute(PHASE, phase)
	-- Give the client time to receive the phase and sample before changing the scene.
	task.wait(1)
end

local function spawnFrame(actor)
	local look = actor.Root.CFrame.LookVector
	local forward = Vector3.new(look.X, 0, look.Z).Unit
	local ahead = actor.Root.Position + forward * 10
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { actor.Model }
	params.RespectCanCollide = true
	local hit = workspace:Raycast(ahead + Vector3.new(0, 6, 0), Vector3.new(0, -18, 0), params)
	assert(hit and hit.Normal.Y >= 0.95, "stand on flat ground with clear space 10 studs ahead")
	local position = hit.Position + Vector3.new(0, 3, 0)
	return CFrame.lookAt(position, position - forward)
end

task.spawn(function()
	task.wait()
	local result = { n = n, iterations = {} }
	local Characters, enemyId, restorePlayer, activeRow
	local function despawnMonk()
		if enemyId then
			Characters.DespawnEnemy(enemyId)
			enemyId = nil
		end
	end

	local ok, problem = pcall(function()
		assert(workspace:GetAttribute("AsuraReady") == true, "wait for AsuraReady during Play")
		local players = Players:GetPlayers()
		assert(#players == 1, "run the encounter loop with one player")
		local player = players[1]
		local id = player.UserId
		Characters = require(game:GetService("ServerScriptService").AsurasPath.Services.CharacterService)
		local World = require(game:GetService("ReplicatedStorage").AsurasPath.Shared.WorldDefinitions)
		local mob = World.Mobs.CorruptWanderingMonk

		local function currentActor()
			local actor = Characters.GetEntity(id)
			if actor and actor.Model == player.Character and actor.Fighter.State ~= "KO" then return actor end
			return nil
		end

		local actor = assert(currentActor(), "wait for the player character to spawn")
		assert(not actor.Duel, "leave the duel before running S3")
		local start = actor.Model:GetPivot()
		result.startPosition = { x = start.X, y = start.Y, z = start.Z }

		for i = 1, n do
			local row = { i = i, ok = false }
			activeRow = row
			table.insert(result.iterations, row)
			row.before = snapshot()
			publishPhase(string.format("i%d_before", i))
			actor = assert(currentActor(), "player character unavailable before the fight")
			local oldModel = actor.Model
			local at = spawnFrame(actor)
			local fighter = actor.Fighter
			local originalWeapon, originalStyle, originalProtection = fighter.Weapon, actor.Style, fighter.KOProtected
			restorePlayer = function()
				fighter.KOProtected = originalProtection
				if originalWeapon ~= WEAPON and Characters.GetEntity(id) == actor then
					Characters.ForceWeapon(id, originalWeapon)
					actor.Style = originalStyle
				end
			end
			if originalWeapon ~= WEAPON then Characters.ForceWeapon(id, WEAPON) end
			fighter.KOProtected = true

			-- AIService uses the definition to register the live mob after SpawnEnemy.
			enemyId = assert(Characters.SpawnEnemy({
				Name = mob.Name,
				Weapon = mob.Weapon,
				CFrame = at,
				Stats = mob.Stats,
				Definition = mob.Id,
				BodyColor = mob.BodyColor,
			}), "could not spawn the monk")
			local enemy = assert(Characters.GetEntity(enemyId), "spawned monk has no live body")
			local started = os.clock()
			local elapsed = 0
			while enemy.Fighter.State ~= "KO" and elapsed < FIGHT_TIMEOUT do
				assert(Characters.GetEntity(enemyId) == enemy, "monk disappeared before KO")
				assert(currentActor() == actor and actor.Model == oldModel, "player character changed during the fight")
				fighter.ActiveHP, fighter.RecoverableHP, fighter.PermanentDeficit = fighter.MaxHP, 0, 0
				fighter.Posture, fighter.Stamina = 0, fighter.MaxStamina
				local offset = enemy.Root.Position - actor.Root.Position
				local flat = Vector3.new(offset.X, 0, offset.Z)
				local aim = if flat.Magnitude > 0.01 then flat.Unit else Vector3.zero
				Characters.PushIntent(id, "Light", nil, aim.X, aim.Z)
				task.wait(math.min(0.45, FIGHT_TIMEOUT - elapsed))
				elapsed = os.clock() - started
			end
			if enemy.Fighter.State == "KO" then
				row.killSeconds = elapsed
				row.reason = "monk defeated"
			else
				row.reason = "fight timeout"
				despawnMonk()
			end

			task.wait(3)
			assert(currentActor() == actor and actor.Model == oldModel, "player character changed before the seeded KO")
			restorePlayer()
			restorePlayer = nil
			actor.Humanoid.Health = 0
			local deadline = os.clock() + RESPAWN_TIMEOUT
			local respawned
			repeat
				task.wait(0.1)
				respawned = currentActor()
			until (respawned and respawned.Model ~= oldModel) or os.clock() >= deadline or player.Parent ~= Players
			assert(respawned and respawned.Model ~= oldModel, "player respawn timed out or player left")
			local newModel = respawned.Model
			task.wait(4)
			assert(currentActor() == respawned and respawned.Model == newModel, "respawned character unavailable for return teleport")
			Characters.Teleport(id, start)
			task.wait(1)
			row.ok = row.killSeconds ~= nil
			if enemyId and Characters.GetActor(enemyId) then
				row.ok, row.reason = false, "monk corpse remained after respawn"
			end
			recordAfter(row)
			publishPhase(string.format("i%d_after", i))
			despawnMonk()
			activeRow = nil
		end
	end)
	if not ok then
		result.error = tostring(problem)
		if activeRow then
			activeRow.ok = false
			activeRow.reason = if activeRow.reason == "fight timeout" then "fight timeout. " .. result.error else result.error
		end
	end
	local cleaned, cleanupError = pcall(despawnMonk)
	local restored, restoreError = true, nil
	if restorePlayer then restored, restoreError = pcall(restorePlayer) end
	if not cleaned then result.despawnError = tostring(cleanupError) end
	if not restored then result.restoreError = tostring(restoreError) end
	if activeRow and activeRow.before and not activeRow.after then recordAfter(activeRow) end

	publishPhase("done")
	workspace:SetAttribute(PHASE, nil)
	local encoded, payload = pcall(Http.JSONEncode, Http, result)
	_G.AsuraRdLoopResult = if encoded then payload else '{"error":"could not encode encounter loop result"}'
	_G.AsuraRdLoopBusy = false
end)

return "started S3 encounter loop"
