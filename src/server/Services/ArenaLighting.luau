--!strict
-- Corner braziers give each arena its firelight; overhead fill lanterns (ArenaLightPlan) keep the
-- whole floor and both fighters readable in the arena's biome colour. Clients retint braziers.
local CollectionService = game:GetService("CollectionService")
local Shared = game:GetService("ReplicatedStorage").AsurasPath.Shared
local World = require(Shared.WorldDefinitions)
local Overworld = require(Shared.Overworld)
local Plan = require(Shared.ArenaLightPlan)
local Profiles = require(Shared.EnvironmentProfiles)
local Pbr = require(script.Parent.PbrAssets)
local LakeLook = require(Shared.LakeLook) :: any
local Lighting = {}
-- The legacy plan assumes a floor 20 studs below the arena centre.
local CENTER_ABOVE_FLOOR = 20
function Lighting.lift(arena: { Center: { Y: number } }): Vector3
	return Vector3.yAxis * (arena.Center.Y - CENTER_ABOVE_FLOOR)
end
local function anchor(folder: Instance, name: string, at: Vector3): Part
	local part=Instance.new("Part")
	part.Name,part.Size,part.Position,part.Transparency=name,Vector3.one*0.1,at,1
	part.Anchored,part.CanCollide,part.CanQuery,part.CanTouch,part.CastShadow=true,false,false,false,false
	part.Parent=folder
	return part
end
-- The six lanterns in Anselm's lake (LakeLook): they stand there only while the new look is on, outside the ring, and stop nobody.
function Lighting.lanterns(folder: Instance)
	local old = folder:FindFirstChild("AnselmLanterns")
	if old then old:Destroy() end
	if not LakeLook.on() then return end
	local kit, set = require(script.Parent.VesperholdKit) :: any, Instance.new("Model")
	set.Name = "AnselmLanterns"
	for _, foot in LakeLook.lanterns() do
		local piece = kit.place(LakeLook.Lantern.Piece, foot, Vector3.one * LakeLook.Lantern.Scale, {})
		-- the glass glows of itself: its painted surface hides that, and the lamp inside cannot light it from without (film 1240: dark windows, no streak on the water)
		for _, part in if piece then piece:GetDescendants() else {} do
			if part:IsA("SurfaceAppearance") and part.Parent and string.match(part.Parent.Name, "Glow$") then
				local glass = part.Parent :: MeshPart
				glass.Material, glass.Color = Enum.Material.Neon, Color3.fromRGB(255, 150, 64)
				part:Destroy()
			end
		end
		if piece then piece.Parent = set else warn("[ArenaLighting] no lantern for Anselm's lake") end
	end
	set.Parent = folder
end
function Lighting.Build(): Folder
	local old = workspace:FindFirstChild("AsuraArenaLighting")
	if old then old:Destroy() end
	local folder = Instance.new("Folder"); folder.Name,folder.Parent="AsuraArenaLighting",workspace
	for _, boss in World.Bosses do
		if boss.Inactive then continue end
		local gate = World.FogGates[boss.FogGate]
		local lake = gate and gate.Summons
		local lift = if lake then Vector3.yAxis * (Overworld.shenLake().StillTop - Plan.FloorY) else Lighting.lift(boss.Arena)
		-- A court's firelight stands on its gate piers and far stair (BossArenas dressing), out of the fight lanes.
		local court = gate and gate.Court
		if not lake and not court then
			for i, base in Plan.braziers(boss.Arena) do
				local at = base + lift
				Pbr.place(folder,"AsuraFirePit",CFrame.new(at),5,"Longest")
				local light=Instance.new("PointLight")
				light.Color,light.Range,light.Brightness,light.Shadows=Profiles.arena(boss.Region).Brazier,Plan.Brazier.Range,Plan.Brazier.Brightness*(if boss.Region=="BambooPass" then 0.65 else 1),i<=2
				light.Parent=anchor(folder,"ArenaBrazierLight",at+Vector3.yAxis*Plan.Brazier.Height);CollectionService:AddTag(light,"AsuraArenaLight")
			end
		end
		for _, base in Plan.fills(boss.Arena) do
			local at = base + lift
			local light=Instance.new("PointLight")
			light.Color,light.Range,light.Brightness,light.Shadows=Profiles.arena(boss.Region).Fill,Plan.Fill.Range,Plan.Fill.Brightness,false
			light.Parent=anchor(folder,"ArenaFillLight",at);CollectionService:AddTag(light,"AsuraArenaFill")
		end
	end
	workspace:GetAttributeChangedSignal(LakeLook.Attribute):Connect(function() Lighting.lanterns(folder) end)
	if LakeLook.on() then task.spawn(Lighting.lanterns, folder) end
	return folder
end
return Lighting
