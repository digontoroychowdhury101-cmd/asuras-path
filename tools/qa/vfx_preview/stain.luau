-- Preview job: the stain a player leaves where they fell. --set OLD=true draws the disc it was until 24 December; --set SEED=8 another
-- player's; --set ASH=true is the burnt place without blood (Workspace.AsuraNoBlood); --set FAR=true stands it where --cam far sees it from 40 studs.
return function(w)
	local V3, CF, rgb = w.V3, w.CF, w.C3.fromRGB
	w.Workspace:SetAttribute("AsuraNoBlood", ASH == true)
	w.Entities[1] = w.Figure("Player", V3.new(-2.5, 3, if FAR then 6 else -2), V3.new(0, 0, -1), rgb(74, 70, 78))
	local part = w.Shim.new("Part")
	part.Anchored, part.Name, part.CFrame = true, "Bloodstain", CF.new(1.5, 0.04, if FAR then -5 else -6.5)
	if OLD then
		part.Size, part.CFrame, part.Shape = V3.new(0.15, 4, 4), part.CFrame * CF.Angles(0, 0, math.pi / 2), w.Shim.Enum.PartType.Cylinder
		part.Material, part.Color, part.Transparency = w.Shim.Enum.Material.Neon, rgb(150, 12, 18), 0.25
		local light, e = w.Shim.new("PointLight"), w.Shim.new("ParticleEmitter")
		light.Color, light.Range, light.Brightness, light.Parent = rgb(200, 30, 30), 10, 1, part
		e.Texture, e.Rate, e.Lifetime, e.Speed, e.LightEmission = w.Shared.PresentationAssets.Textures.Smoke, 12, w.Shim.NumberRange.new(1.2, 2.2), w.Shim.NumberRange.new(1, 2), 0.7
		e.Color, e.EmissionDirection = w.Seq.Color(rgb(205, 24, 42)), w.Shim.Enum.NormalId.Right
		e.Size, e.Transparency, e.Parent = w.Seq.Number({ { 0, 0.4 }, { 0.5, 1.5 }, { 1, 0 } }), w.Seq.Number({ { 0, 0.4 }, { 1, 1 } }), part
	else
		part.Size, part.Transparency = V3.new(1, 0.1, 1), 1
		w.Shared.BloodstainLook.lay(part, SEED or 3)
	end
	part.Parent = w.Workspace
	return 14
end
