--!nonstrict
-- Studio-only boss QA probe (server Script). Built only into a throwaway Rojo place copy for Play verification.
-- Usage: enter Play in Studio, wait until ServerStorage attribute BossQAReady is true, then set ServerStorage
-- attribute BossQACmd to "op arg xNONCE" (arg and xNONCE optional) and read the reply from BossQAResult.
-- Parameters (top of file):
--   BOSS_ID: roster boss id passed to AIService and WorldDefinitions.Bosses (and default look key).
--   LOOK:    AsuraLookKey attribute matched on the live boss model.
--   GATE:    fog gate id in WorldDefinitions.FogGates used by the enter op.
-- Never saves the place, never uploads assets, and never publishes.

local BOSS_ID = "GrandmasterShen"
local LOOK = BOSS_ID
local GATE = "Gate_AshColosseum"

local Run = game:GetService("RunService")
if not Run:IsStudio() then return end

local SSS = game:GetService("ServerScriptService")
local Players = game:GetService("Players")
local Characters = require(SSS.AsurasPath.Services.CharacterService)
local AI = require(SSS.AsurasPath.Services.AIService)
local World = require(game:GetService("ReplicatedStorage").AsurasPath.Shared.WorldDefinitions)

local function parseCommand(text: string): (string?, string?, string?)
	local trimmed = string.match(text or "", "^%s*(.-)%s*$") or ""
	if trimmed == "" then
		return nil, nil, nil
	end
	local matchedBody, nonce = string.match(trimmed, "^(.-)%s+x(%S+)$")
	local body: string
	if matchedBody then
		body = matchedBody
	else
		if string.match(trimmed, "^x%d*$") then
			return nil, nil, nil
		end
		body = trimmed
	end
	local op, arg = string.match(body, "^(%S+)%s+(.+)$")
	if not op then
		op = body
	end
	if op == "" or op == "x" then
		return nil, nil, nil
	end
	return op, arg, nonce
end

local function isNewNonce(nonce: string?, lastNonce: string?): boolean
	if nonce == nil then
		return true
	end
	if lastNonce == nil then
		return true
	end
	if nonce == lastNonce then
		return false
	end
	local cur, prev = tonumber(nonce), tonumber(lastNonce)
	if cur and prev then
		return cur > prev
	end
	return true
end

local function coerceArg(raw: string?): any
	if raw == nil then
		return nil
	end
	local n = tonumber(raw)
	if n ~= nil then
		return n
	end
	if raw == "true" then
		return true
	elseif raw == "false" then
		return false
	end
	return raw
end

local moves, cues = {}, {}
local seen = {}

local function own()
	local p = Players:GetPlayers()[1]
	return p and Characters.GetEntity(p.UserId)
end

local function boss()
	for _, e in Characters.Entities() do
		if e.Kind == "Enemy" and e.Model:GetAttribute("AsuraLookKey") == LOOK then
			return e
		end
	end
	return nil
end

local function actorSkinSummary(): string
	local rows = {}
	for _, e in Characters.Entities() do
		local st = e.Model:GetAttribute("AsuraSkinStatus")
		if e.Kind == "Enemy" or st ~= nil then
			table.insert(rows, e.Model.Name .. "=" .. tostring(st))
		end
	end
	table.sort(rows)
	return if #rows > 0 then table.concat(rows, ",") else "none"
end

local originalCue = Characters.Cue
Characters.Cue = function(kind, source, payload)
	if kind == "BossIntro" or kind == "BossEnrage" or kind == "BossDefeated" or kind == "BossReset" or kind == "FogGateSealed" or kind == "BossFinish" or kind == "BossPhase" then
		table.insert(cues, string.format("%.2f %s", Characters.Now(), kind))
	end
	return originalCue(kind, source, payload)
end

local protect = false
Run.Heartbeat:Connect(function()
	local me = own()
	if me and protect then
		me.Fighter.KOProtected = true
	end
	local e = boss()
	if e and e.Fighter.Move then
		local key = string.format("%.3f", e.Fighter.MoveStart)
		if not seen[key] then
			seen[key] = true
			table.insert(moves, string.format("%.2f P%s %s %s deflect=%s",
				Characters.Now(), tostring(e.Model:GetAttribute("AsuraBossPhase")), e.Fighter.Move.Id,
				tostring(e.Fighter.Move.Kind), tostring(e.Fighter.Move.Deflectable)))
		end
	end
end)

local ops = {}

function ops.enter()
	local gate = World.FogGates[GATE]
	if not gate then return "no gate " .. GATE end
	local me = own()
	if not me then return "no player" end
	local c = gate.Trigger.Center
	Characters.Teleport(me.Id, CFrame.new(c.X, c.Y + 3, c.Z))
	return "placed at the gate trigger " .. tostring(c)
end

function ops.spawn()
	local me = own()
	if not me then return "no player" end
	local id = AI.SpawnBoss(BOSS_ID, { me.Id })
	return "spawned " .. tostring(id)
end

function ops.protect(on)
	protect = on == true
	return "protect " .. tostring(protect)
end

-- Seeded player death by the boss: exercises the retry and reset path.
function ops.die()
	local me, e = own(), boss()
	if not me then return "no player" end
	if not e then return "no " .. LOOK end
	protect = false
	me.Fighter.KOProtected = false
	Characters.ApplyArea(e.Id, me.Id, me.Fighter.ActiveHP + 5, 0, true)
	return "player " .. me.Fighter.State
end

function ops.heal()
	local me = own()
	if not me then return "no player" end
	Characters.RestoreFighter(me.Id)
	return "healed"
end

function ops.skip()
	local me = own()
	if not me then return "no player" end
	return Characters.PushIntent(me.Id, "Skip")
end

function ops.moves()
	return table.concat(moves, "\n")
end

function ops.cues()
	return table.concat(cues, "\n")
end

function ops.status()
	local e, me = boss(), own()
	local skins = actorSkinSummary()
	if not e then
		return string.format("no %s; player at %s skins=%s", LOOK, tostring(me and me.Root.Position), skins)
	end
	local skin = e.Model:FindFirstChild("AsuraBossSkin")
	local mp, bones = 0, 0
	if skin then
		for _, d in skin:GetDescendants() do
			if d:IsA("MeshPart") then
				mp += 1
			elseif d:IsA("Bone") then
				bones += 1
			end
		end
	end
	local playerPos = me and me.Root.Position
	local dist = if playerPos then (e.Root.Position - playerPos).Magnitude else -1
	return string.format(
		"t=%.2f boss=%s %s state=%s move=%s hp=%.0f/%.0f phase=%s skinstatus=%s template=%s mp=%d bones=%d scale=%.2f bosspos=%s playerpos=%s dist=%.1f actors=%s",
		Characters.Now(), BOSS_ID, e.Model.Name, e.Fighter.State, tostring(e.Fighter.Move and e.Fighter.Move.Id),
		e.Fighter.ActiveHP, e.Fighter.MaxHP, tostring(e.Model:GetAttribute("AsuraBossPhase")),
		tostring(e.Model:GetAttribute("AsuraSkinStatus")), tostring(skin and skin:GetAttribute("Template")),
		mp, bones, e.Model:GetScale(), tostring(e.Root.Position), tostring(playerPos), dist, skins
	)
end

-- Seeded: take the boss's health down to `fraction` of this form's maximum.
function ops.damage(fraction)
	local e, me = boss(), own()
	if not e then return "none" end
	if not me then return "no player" end
	local frac = if type(fraction) == "number" then fraction else 0.5
	Characters.ApplyArea(me.Id, e.Id, math.max(1, e.Fighter.ActiveHP - e.Fighter.MaxHP * frac), 0, true)
	return string.format("hp %.0f state %s", e.Fighter.ActiveHP, e.Fighter.State)
end

-- Seeded: prime HP to 1 above the target phase's HPFraction (default phase 2) so the next damage crosses it.
-- AIService exposes no direct phase-force API; WorldDefinitions.phaseFor triggers on ActiveHP / MaxHP <= HPFraction.
function ops.phase(targetPhase)
	local e, me = boss(), own()
	if not e then return "no " .. LOOK end
	if not me then return "no player" end
	local idx = if type(targetPhase) == "number" then math.floor(targetPhase) else 2
	local def = World.Bosses[BOSS_ID]
	local phaseDef = def and def.Phases[idx]
	if not phaseDef then return "no phase " .. tostring(idx) end
	if phaseDef.HPFraction == nil then return "phase " .. tostring(idx) .. " has no HPFraction" end
	local targetHp = e.Fighter.MaxHP * phaseDef.HPFraction + 1
	local deal = e.Fighter.ActiveHP - targetHp
	if deal > 0 then
		Characters.ApplyArea(me.Id, e.Id, deal, 0, true)
	end
	return string.format("hp %.0f/%.0f phase=%s threshold=%.2f",
		e.Fighter.ActiveHP, e.Fighter.MaxHP, tostring(e.Model:GetAttribute("AsuraBossPhase")), phaseDef.HPFraction)
end

function ops.posture()
	local e, me = boss(), own()
	if not e then return "none" end
	if not me then return "no player" end
	Characters.ApplyArea(me.Id, e.Id, 1, e.Fighter.PostureCapacity + 50, true)
	return "posture state " .. e.Fighter.State
end

function ops.face(distance)
	local e, me = boss(), own()
	if not e then return "none" end
	if not me then return "no player" end
	local look = e.Root.CFrame.LookVector * Vector3.new(1, 0, 1)
	local dir = if look.Magnitude > 1e-4 then look.Unit else Vector3.zAxis
	local spot = e.Root.Position + dir * (if type(distance) == "number" then distance else 14)
	Characters.Teleport(me.Id, CFrame.lookAt(Vector3.new(spot.X, e.Root.Position.Y + 1, spot.Z), e.Root.Position))
	return "faced"
end

function ops.hold(seconds)
	local dur = if type(seconds) == "number" then seconds else 30
	AI.Hold(BOSS_ID, Characters.Now() + dur)
	return "held"
end

-- Despawn the boss through AIService.DespawnBoss. Neither AIService nor WorldService exports a dedicated
-- ResetBoss function; when a fog-gate fight is active, WorldService's gate tick sees IsBossPresent == false
-- and runs its local endFight(gateId, false) reset path.
function ops.reset()
	AI.DespawnBoss(BOSS_ID)
	return "reset " .. BOSS_ID
end

local lastNonce: string? = nil
local store = game:GetService("ServerStorage")
store:GetAttributeChangedSignal("BossQACmd"):Connect(function()
	local raw = store:GetAttribute("BossQACmd")
	local op, rawArg, nonce = parseCommand(if type(raw) == "string" then raw else "")
	if not op then
		store:SetAttribute("BossQAResult", "no op")
		return
	end
	if not isNewNonce(nonce, lastNonce) then
		return
	end
	if nonce ~= nil then
		lastNonce = nonce
	end
	local arg = coerceArg(rawArg)
	local fn = ops[op]
	if not fn then
		store:SetAttribute("BossQAResult", "no op")
		return
	end
	task.spawn(function()
		local ok, result = pcall(fn, arg)
		store:SetAttribute("BossQAResult", if ok then tostring(result) else "ERR " .. tostring(result))
	end)
end)

store:SetAttribute("BossQAReady", true)
