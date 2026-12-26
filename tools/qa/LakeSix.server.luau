--!nonstrict
-- Studio QA, Play only (tools/qa/lake_six_take.py): holds Anselm and the player on one spot, so every light is judged on the same picture.
-- Workspace attribute LakeStage: "hold" keeps both there and starts none of his blows; "turn" wounds him until he takes his second form;
-- "wall" stands the player five studs from the wall on his left hand; "" leaves them alone. Nobody dies: the player and he are healed. LakeStaged says what stands.
if not game:GetService("RunService"):IsStudio() then return end
local Players, Shared = game:GetService("Players"), game:GetService("ReplicatedStorage").AsurasPath.Shared
local Services = game:GetService("ServerScriptService").AsurasPath.Services
local Characters, AI, Attacks = require(Services.CharacterService), require(Services.AIService), require(Services.BossAttackService)
local lake = require(Shared.Overworld).shenLake()
local mid = Vector3.new(lake.Arena.Center.X, lake.StillTop, lake.Arena.Center.Z)
local stage = Vector3.new(lake.Gate.Inside.X, lake.StillTop, lake.Gate.Inside.Z)
local ahead = (mid - stage).Unit
-- A blow's distance (9 studs) from the player, and to the right of them: straight ahead he stood behind the player's own hat (film 766).
local SPOT = stage + ahead * 7.8 + Vector3.new(-ahead.Z, 0, ahead.X) * 4.5
local function put(e, at, to)
	local y = e.Root.Position.Y
	local want = Vector3.new(at.X, y, at.Z)
	if ((e.Root.Position - want) * Vector3.new(1, 0, 1)).Magnitude > 0.4 or e.Root.CFrame.LookVector:Dot((to - at).Unit) < 0.995 then
		Characters.Teleport(e.Id, CFrame.lookAt(want, Vector3.new(to.X, y, to.Z)))
	end
end
while true do
	task.wait()
	local mode, me, foe = workspace:GetAttribute("LakeStage") or "", nil, nil
	local player = Players:GetPlayers()[1]
	for _, e in Characters.Entities() do
		if player and e.Model == player.Character then me = e
		elseif e.Kind == "Enemy" and e.Model:GetAttribute("AsuraLookKey") == "GrandmasterShen" and e.Fighter.State ~= "KO" then foe = e end
	end
	if me and me.Fighter.State ~= "KO" then me.Fighter.ActiveHP, me.Fighter.KOProtected = me.Fighter.MaxHP, true end
	if not (me and foe) then continue end
	local form = foe.Model:GetAttribute("AsuraBossPhase") or 1
	if mode == "turn" and form < 2 then foe.Fighter.ActiveHP = math.min(foe.Fighter.ActiveHP, foe.Fighter.MaxHP * 0.45)
	else foe.Fighter.ActiveHP = math.max(foe.Fighter.ActiveHP, foe.Fighter.MaxHP * (if form >= 2 then 0.45 else 0.95)) end
	if mode == "hold" or mode == "wall" then
		AI.Hold("GrandmasterShen", Characters.Now() + 0.5)
		Attacks.cancel(foe.Id)
		local spot = SPOT
		put(foe, spot, stage)
		local side = Vector3.new(mid.X, stage.Y, lake.Arena.Center.Z - lake.Arena.Size.Z / 2 + 5)
		if mode == "wall" then put(me, side, side - Vector3.zAxis * 5) else put(me, stage, spot) end
	end
	workspace:SetAttribute("LakeStaged", string.format("%s form %d gap %.1f", mode, form, (me.Root.Position - foe.Root.Position).Magnitude))
end
