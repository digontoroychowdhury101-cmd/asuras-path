--!strict
local Debris = game:GetService("Debris")
local Tween = game:GetService("TweenService")
local Assets = require(game:GetService("ReplicatedStorage").AsurasPath.Shared.PresentationAssets)
local Surfaces = {}
local stains: {BasePart} = {}
function Surfaces.ground(folder: Instance, point: Vector3, excludes: {Instance}?): RaycastResult?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local list: {Instance} = { folder }
	local ignored: {Instance} = excludes or {}
	for _, item in ignored do table.insert(list, item) end
	params.RespectCanCollide = true
	for _ = 1, 5 do -- anyone standing there is not the ground
		params.FilterDescendantsInstances = list
		local hit = workspace:Raycast(point + Vector3.yAxis * 2, -Vector3.yAxis * 16, params)
		local body = if hit and hit.Instance then hit.Instance:FindFirstAncestorOfClass("Model") else nil
		while body and not body:FindFirstChildOfClass("Humanoid") do body = body:FindFirstAncestorOfClass("Model") end
		if not body then return hit end
		table.insert(list, body)
	end
	return nil
end
-- The one switch for blood, off until Workspace.AsuraNoBlood is true. On, everything a player sees goes over to dark dust, soot and embers
-- together: a hit and a bleed (ContactFx, CombatVfx), the floor under them (here), the finishing blow and the hit spark (SanguineCombat), Anselm's
-- red wave (ShenPresentation) and the place where a player died (BloodstainLook). Anything new that shows blood asks here.
function Surfaces.bloodless(): boolean return workspace:GetAttribute("AsuraNoBlood") == true end
function Surfaces.stain(folder: Instance, point: Vector3, direction: Vector3, excludes: {Instance}?)
	local hit = Surfaces.ground(folder, point + direction * 1.4, excludes)
	if not hit then return end
	while #stains > 0 and stains[1].Parent == nil do table.remove(stains, 1) end
	if #stains >= Assets.Limits.Stains then local oldest=table.remove(stains,1); if oldest then oldest:Destroy() end end
	local p = Instance.new("Part")
	p.Name, p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = "BloodRallyStain", true, false, false, false, false
	local normal = hit.Normal
	local right = normal:Cross(if math.abs(normal.Y) > 0.95 then Vector3.zAxis else Vector3.yAxis).Unit
	p.CFrame = CFrame.fromMatrix(hit.Position + normal * 0.014, right, normal) * CFrame.Angles(0, math.random() * math.pi * 2, 0)
	p.Size = Vector3.new(1.4 + math.random(), 0.016, 1 + math.random())
	p.Color, p.Material = Color3.fromRGB(65, 5, 9), Enum.Material.SmoothPlastic
	if Surfaces.bloodless() then
		if Assets.Textures.Smoke == "" then return end
		p.Transparency, p.Size = 1, Vector3.new(2.4 + math.random() * 1.4, 0.016, 1.8 + math.random())
		local decal = Instance.new("Decal")
		decal.Texture, decal.Face, decal.Color3, decal.Transparency, decal.Parent = Assets.Textures.Smoke, Enum.NormalId.Top, Color3.fromRGB(24, 20, 22), 0.25, p
		Tween:Create(decal, TweenInfo.new(5), { Transparency = 1 }):Play()
	elseif Assets.Textures.BloodStain ~= "" then
		p.Transparency = 1
		local decal = Instance.new("Decal")
		decal.Texture, decal.Face, decal.Parent = Assets.Textures.BloodStain, Enum.NormalId.Top, p
		decal.Color3 = Color3.fromRGB(118, 8, 17) -- the picture is only a white shape; untinted, blood lay on the floor as white dots
		Tween:Create(decal, TweenInfo.new(7), { Transparency = 1 }):Play()
	else
		p.Shape = Enum.PartType.Ball; p.Transparency = 0.3
		Tween:Create(p, TweenInfo.new(7), { Transparency = 1 }):Play()
	end
	p.Parent = folder; table.insert(stains, p); Debris:AddItem(p, 7.2)
end
function Surfaces.rupture(folder: Instance, point: Vector3, direction: Vector3, color: Color3, excludes: {Instance}?)
	local forward = Vector3.new(direction.X, 0, direction.Z)
	forward = if forward.Magnitude < 0.1 then Vector3.zAxis else forward.Unit
	local side = forward:Cross(Vector3.yAxis)
	local previous: Vector3? = nil
	for i = 0, 10 do
		local hit = Surfaces.ground(folder, point + forward * (i * 1.7) + side * math.sin(i * 2.8) * 0.8, excludes)
		if not hit then previous = nil; continue end
		local at = hit.Position + hit.Normal * 0.035
		if previous then
			local p = Instance.new("Part")
			p.Name, p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = "QiGroundFissure", true, false, false, false, false
			p.Material, p.Color = Enum.Material.Neon, color
			p.Size, p.CFrame = Vector3.new(0.12 + i * 0.012, 0.045, (at - previous).Magnitude), CFrame.lookAt((at + previous)/2, at)
			p.Parent = folder
			Tween:Create(p, TweenInfo.new(1.3), { Transparency = 1 }):Play(); Debris:AddItem(p, 1.4)
		end
		previous = at
	end
end
function Surfaces.clear()
	for _, p in stains do p:Destroy() end
	table.clear(stains)
end
return Surfaces
