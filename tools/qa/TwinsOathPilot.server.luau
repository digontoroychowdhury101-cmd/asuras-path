--!nonstrict
-- Studio-only stage for tools/qa/twins_oath_take.py: opens the Twins' fight round the player and fells the one asked for, so the
-- oath can be filmed. Injected during Play, never saved; no reward falls, because one Twin always stands. Workspace attribute OathGo:
-- "start" opens the fight, "GeneralZhao" or "IronBull" fells that one 8 seconds later, "end" clears the court. OathState says what happened.
if not game:GetService("RunService"):IsStudio() then return end
local Players = game:GetService("Players")
local Services = game:GetService("ServerScriptService").AsurasPath.Services
local Characters, AI = require(Services.CharacterService), require(Services.AIService)
local COURT = require(game:GetService("ReplicatedStorage").AsurasPath.Shared.Overworld).Courts.TwinSentinels
local BOSS = "TwinSentinels"

-- The stage opens the fight without the gate, so no fight is registered and WorldService puts a player it finds in the court back
-- outside the door (24 Dec 2026: Pipeline's listening Play stood 144 studs from Voss for that reason). That one move is refused here.
do
	local teleport = Characters.Teleport
	Characters.Teleport = function(id, at)
		for _, court in { COURT } do
			local out = court.Gate and court.Gate.Outside
			if id > 0 and out and (at.Position - Vector3.new(out.X, out.Y, out.Z)).Magnitude < 1 then return end
		end
		return teleport(id, at)
	end
end

local function me() local p = Players:GetPlayers()[1]; return p, p and Characters.GetEntity(p.UserId) end
local function twin(look)
	for _, e in Characters.Entities() do
		if e.Kind == "Enemy" and e.Model:GetAttribute("AsuraLookKey") == look and e.Fighter.State ~= "KO" then return e end
	end
	return nil
end
local function say(text) workspace:SetAttribute("OathState", text) end

local go = {}
function go.start()
	local player, own = me()
	Characters.Teleport(own.Id, CFrame.new(COURT.Arena.Center.X, COURT.Floor + 3, COURT.Arena.Center.Z + 45))
	task.wait(1)
	player:SetAttribute("AsuraEncounter", BOSS)
	say("open " .. tostring(AI.SpawnBoss(BOSS, { own.Id })))
end
go["end"] = function()
	AI.DespawnBoss(BOSS)
	me():SetAttribute("AsuraEncounter", nil)
	say("cleared")
end
local function fell(look)
	say("falling " .. look)
	task.wait(8)
	local stop = os.clock() + 6 -- both in the same picture, or the shot rightly frames only one
	while os.clock() < stop do
		local a, b = twin("GeneralZhao"), twin("IronBull")
		if a and b and (a.Root.Position - b.Root.Position).Magnitude < 35 then break end
		task.wait()
	end
	local _, own = me()
	local e = twin(look)
	if not (own and e) then say("nobody to fell"); return end
	e.Fighter.KOProtected = false
	local over = os.clock() + 3 -- a blow into a dash's safe moment passes him by, so it is tried until he falls
	while e.Fighter.State ~= "KO" and os.clock() < over do
		Characters.ApplyArea(own.Id, e.Id, e.Fighter.ActiveHP + 1, 0, true)
		task.wait(0.1)
	end
	say("fell " .. look .. " " .. e.Fighter.State)
	if workspace:GetAttribute("OathBody") then
		e.Model:SetAttribute("AsuraLies", true)
		while e.Model.Parent and (twin("GeneralZhao") or twin("IronBull")) do
			if e.DespawnAt ~= math.huge then e.DespawnAt = Characters.Now() + 4 end
			task.wait()
		end
	end
end
workspace:GetAttributeChangedSignal("OathGo"):Connect(function()
	local want = workspace:GetAttribute("OathGo")
	if go[want] then go[want]() elseif want == "GeneralZhao" or want == "IronBull" then fell(want) end
end)

while true do
	task.wait()
	local _, own = me()
	if own and own.Fighter.State ~= "KO" then own.Fighter.KOProtected, own.Fighter.ActiveHP = true, own.Fighter.MaxHP end
end
