--!nonstrict
-- Studio-only stage for tools/qa/boss_proof_take.py: opens a court boss's fight round the player and makes one moment happen, so it can
-- be filmed. Injected during Play, never saved; nobody is felled, so no reward falls. Workspace attribute ProofGo, "<command>:<who>":
-- open:<boss id>, break:<look> (his stance breaks), finish:<look> (the player's finisher into it), guard:<look> (three lights on his
-- raised guard), chase:<look> (the player keeps 34 studs ahead of him for 7 s), cast:<look>_<move id> (that named attack), blows:<look> (his claw and his bite, each with the player in front and then
-- slipping behind him in the windup; says what each cost), rest:<boss id> (this Play's list of felled bosses names him, as after a win), end:<boss id>. ProofState says what happened.
if not game:GetService("RunService"):IsStudio() then return end
local Players = game:GetService("Players")
local Services = game:GetService("ServerScriptService").AsurasPath.Services
local Characters, AI, Attacks = require(Services.CharacterService), require(Services.AIService), require(Services.BossAttackService)
local Catalog = require(game:GetService("ReplicatedStorage").AsurasPath.Shared.BossAttackCatalog)
local Overworld = require(game:GetService("ReplicatedStorage").AsurasPath.Shared.Overworld)
local World = require(game:GetService("ReplicatedStorage").AsurasPath.Shared.WorldDefinitions)
local hurt = 0 -- what the player has lost since it was last set to 0

-- The stage opens the fight without the gate, so no fight is registered and WorldService puts a player it finds in the court back
-- outside the door (24 Dec 2026: Pipeline's listening Play stood 144 studs from Voss for that reason). That one move is refused here.
do
	local teleport = Characters.Teleport
	Characters.Teleport = function(id, at)
		for _, court in Overworld.Courts do
			local out = court.Gate and court.Gate.Outside
			if id > 0 and out and (at.Position - Vector3.new(out.X, out.Y, out.Z)).Magnitude < 1 then return end
		end
		return teleport(id, at)
	end
end

local function me() local p = Players:GetPlayers()[1]; return p, p and Characters.GetEntity(p.UserId) end
local function foe(look)
	for _, e in Characters.Entities() do
		if e.Kind == "Enemy" and e.Model:GetAttribute("AsuraLookKey") == look and e.Fighter.State ~= "KO" then return e end
	end
	return nil
end
local function say(text) workspace:SetAttribute("ProofState", text) end
local function flat(v) return Vector3.new(v.X, 0, v.Z) end
-- While `act` runs he and his brother start nothing of their own (film 251: a Twin's blow broke the player before he could strike).
local function held(e, act)
	local boss, busy = e.Model:GetAttribute("AsuraEncounter"), true
	for _, o in Characters.Entities() do if o.Model:GetAttribute("AsuraEncounter") == boss then Attacks.cancel(o.Id) end end
	task.spawn(function() while busy do AI.Hold(boss, Characters.Now() + 0.5); task.wait() end end)
	act()
	busy = false
end
-- The player in front of him, `gap` studs from his root, looking at him.
local function face(own, e, gap)
	local way = flat(e.Root.CFrame.LookVector).Unit
	local at = e.Root.Position + way * gap
	Characters.Teleport(own.Id, CFrame.lookAt(Vector3.new(at.X, own.Root.Position.Y, at.Z), Vector3.new(e.Root.Position.X, own.Root.Position.Y, e.Root.Position.Z)))
	return -way
end

local go = {}
function go.open(id)
	local player, own = me()
	local court = Overworld.Courts[id]
	if court then
		Characters.Teleport(own.Id, CFrame.new(court.Arena.Center.X, court.Floor + 3, court.Arena.Center.Z + 45))
		task.wait(1)
	else -- no court yet (Drust): his reserved site, once its ground has been built
		local s = World.Bosses[id].Spawn
		local spot, over = Vector3.new(s.X, s.Y + 1, s.Z + 30), os.clock() + 90
		repeat
			Characters.Teleport(own.Id, CFrame.lookAt(spot, Vector3.new(s.X, spot.Y, s.Z)))
			pcall(player.RequestStreamAroundAsync, player, spot, 5)
			task.wait(0.5)
		until workspace:Raycast(Vector3.new(s.X, s.Y + 4, s.Z), Vector3.new(0, -14, 0)) or os.clock() > over
	end
	player:SetAttribute("AsuraEncounter", id)
	local boss = AI.SpawnBoss(id, { own.Id })
	local e = boss and Characters.GetEntity(boss)
	if e then e.Model:AddTag("ProofBoss") end
	say("open " .. tostring(boss))
end
go["break"] = function(look)
	local _, own = me()
	local e = foe(look)
	if not e then say("nobody to break"); return end
	held(e, function()
	face(own, e, 7 * e.Model:GetScale() ^ 0.5)
	task.wait(0.8)
	local over = os.clock() + 3 -- a blow into a dash's safe moment passes him by, so it is tried until it takes
	while e.Fighter.State ~= "StanceBroken" and os.clock() < over do
		Characters.ApplyArea(own.Id, e.Id, 1, 999, true)
		task.wait(0.1)
	end
	task.wait(1.2)
	end)
	say("broke " .. look .. " " .. e.Fighter.State)
end
function go.finish(look)
	go["break"](look)
	local _, own = me()
	local e = foe(look)
	if not e then return end
	task.wait(0.1) -- past the end of the one-second fall: he must still be on his knee
	local shown = tostring(e.Model:GetAttribute("AsuraAnimationPlaying"))
	local way = face(own, e, 4)
	task.wait(0.15)
	Characters.PushIntent(own.Id, "Heavy", nil, way.X, way.Z)
	task.wait(0.3)
	say("finished " .. look .. " " .. e.Fighter.State .. " " .. shown)
end
function go.guard(look)
	local _, own = me()
	local e = foe(look)
	if not e then say("nobody to guard"); return end
	local seen = {}
	held(e, function()
	for _ = 1, 3 do
		local way = face(own, e, 4)
		Characters.SetGuard(e.Id, true)
		task.wait(0.1)
		Characters.PushIntent(own.Id, "Light", nil, way.X, way.Z)
		local over = os.clock() + 1.2
		while os.clock() < over do
			Characters.SetGuard(e.Id, true)
			seen[e.Fighter.State] = true
			task.wait()
		end
	end
	end)
	say("guarded " .. look .. " " .. tostring(seen.Blockstun == true))
end
function go.chase(look)
	local _, own = me()
	local over = os.clock() + 7
	while os.clock() < over do
		local e = foe(look)
		if not e then say("nobody to chase"); return end
		local away = flat(own.Root.Position - e.Root.Position)
		if away.Magnitude < 24 then -- a step round the court's middle, so he never meets a wall
			local home = Overworld.Courts[e.Model:GetAttribute("AsuraEncounter")].Arena.Center
			local toHome = flat(Vector3.new(home.X, 0, home.Z) - e.Root.Position)
			local way = if toHome.Magnitude > 20 then toHome.Unit else flat(e.Root.CFrame.LookVector).Unit
			local at = e.Root.Position + way * 34
			Characters.Teleport(own.Id, CFrame.lookAt(Vector3.new(at.X, own.Root.Position.Y, at.Z), Vector3.new(e.Root.Position.X, own.Root.Position.Y, e.Root.Position.Z)))
		end
		task.wait(0.1)
	end
	say("chased " .. look)
end
function go.cast(who)
	local look, id = string.match(who, "^(%a+)_(%a+)$")
	local _, own = me()
	local e, move = foe(look), nil
	for _, list in Catalog do for _, m in if type(list) == "table" then list else {} do if type(m) == "table" and m.Id == id then move = m end end end
	if not e or not move then say("nothing to cast " .. who); return end
	face(own, e, 14 * math.max(1, e.Model:GetScale() / 2)) -- 40 studs from Skarn
	task.wait(0.3)
	Attacks.start(e.Id, move, own.Id, { [own.Id] = true }, Characters.Now())
	say("cast " .. id)
end
function go.blows(look)
	local _, own = me()
	local e = foe(look)
	if not e then say("nobody to strike"); return end
	local boss = e.Model:GetAttribute("AsuraEncounter")
	local told, busy = {}, true
	-- He is held (no walking, no moves of his own), so his attack is stepped here as his mind would.
	task.spawn(function() while busy do AI.Hold(boss, Characters.Now() + 1); Attacks.step(e.Id, Characters.Now()); task.wait() end end)
	for _, id in { "FeralClaws", "RidgeMaw" } do
		local move
		for _, m in Catalog.Baize do if m.Id == id then move = m end end
		for _, side in { "front", "behind" } do
			face(own, e, 5.5 * e.Model:GetScale())
			task.wait(0.8)
			hurt = 0
			Attacks.start(e.Id, move, own.Id, { [own.Id] = true }, Characters.Now())
			if side == "behind" then
				task.wait(move.Windup * 0.5)
				local at = e.Root.Position - flat(e.Root.CFrame.LookVector).Unit * 7 * e.Model:GetScale()
				Characters.Teleport(own.Id, CFrame.lookAt(Vector3.new(at.X, own.Root.Position.Y, at.Z), Vector3.new(e.Root.Position.X, own.Root.Position.Y, e.Root.Position.Z)))
				task.wait(move.Windup * 0.5 + 1)
			else
				task.wait(move.Windup + 1)
			end
			table.insert(told, string.format("%s %s %.0f", id, side, hurt))
		end
	end
	busy = false
	say("blows " .. table.concat(told, ", "))
end
function go.rest(id)
	local player, own = me()
	local court = Overworld.Courts[id]
	player:SetAttribute("AsuraEncounter", nil)
	Characters.Teleport(own.Id, CFrame.new(court.Arena.Center.X, court.Floor + 3, court.Arena.Center.Z + 30))
	task.wait(6)
	player:SetAttribute("AsuraBosses", tostring(player:GetAttribute("AsuraBosses") or "") .. "," .. id)
	say("rests " .. id)
end
go["end"] = function(id)
	AI.DespawnBoss(id)
	me():SetAttribute("AsuraEncounter", nil)
	say("cleared")
end
workspace:GetAttributeChangedSignal("ProofGo"):Connect(function()
	local command, who = string.match(tostring(workspace:GetAttribute("ProofGo")), "^(%a+):([%w_]+)")
	if go[command] then go[command](who) end
end)

while true do
	task.wait()
	local _, own = me()
	if own and own.Fighter.State ~= "KO" then hurt += own.Fighter.MaxHP - own.Fighter.ActiveHP; own.Fighter.KOProtected, own.Fighter.ActiveHP = true, own.Fighter.MaxHP end
	for _, e in Characters.Entities() do -- his form and his life outlast the film
		if e.Kind == "Enemy" and e.Model:GetAttribute("AsuraEncounter") and e.Fighter.State ~= "KO" and e.Fighter.ActiveHP < e.Fighter.MaxHP * 0.8 then e.Fighter.ActiveHP = e.Fighter.MaxHP end
	end
end
