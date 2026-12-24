-- Preview job: one Twin has just fallen and his light crosses to the other. --set 'GIVER="IronBull"' swaps who falls; --set OLD=true draws the ball it replaces.
local GIVER, OLD = GIVER or "GeneralZhao", OLD or false
return function(w)
	local V3 = w.V3
	local bull = GIVER == "IronBull"
	w.Entities[1] = w.Figure("Player", V3.new(0, 3, 3), V3.new(0, 0, -1), w.C3.fromRGB(74, 70, 78))
	local giver = w.Figure("Giver", V3.new(-11, 2.2, -13), V3.new(0.6, 0, 1), w.C3.fromRGB(96, 84, 74), 1.5)
	local taker = w.Figure("Taker", V3.new(11, 4.8, -17), V3.new(-0.5, 0, 1), w.C3.fromRGB(110, 84, 74), 1.7)
	giver.Model:SetAttribute("AsuraLookKey", GIVER)
	taker.Model:SetAttribute("AsuraLookKey", if bull then "GeneralZhao" else "IronBull")
	for name, at in { LeftUpperLeg = { -0.5, -1.4 }, LeftLowerLeg = { -0.5, -2.3 }, RightUpperLeg = { 0.5, -1.4 }, RightLowerLeg = { 0.5, -2.3 }, LeftLowerArm = { -1.3, -0.5 }, RightLowerArm = { 1.1, 0.5 } } do
		local limb = w.Shim.new("Part") -- the figure has no such limbs; the light climbs over them
		limb.Name, limb.Size, limb.CFrame = name, V3.new(1.3, 1.6, 1.3), taker.Root.CFrame * w.CF.new(at[1] * 1.7, at[2] * 1.7, 0)
		limb.Transparency, limb.Anchored, limb.Parent = 1, true, taker.Model
	end
	local head = w.Shim.new("Part") -- the end of his weapon
	head.Name, head.Size, head.CFrame, head.Color = "Weapon", V3.new(1.6, 1.6, 3), w.CF.new(7, 7.4, -14), w.C3.fromRGB(70, 68, 70)
	head.Transparency, head.Anchored, head.Parent = 0, true, taker.Model
	w.Entities[2], w.Entities[3] = giver, taker
	w.at(0.1, function()
		local cue = { Kind = "BossEnrage", Source = 3, Time = w.Now(), Data = { boss = "TwinSentinels", members = { 2, 3 }, affinity = "Lightning+Iron", duration = 2 } }
		if OLD then w.Controllers.BossEffects.cue(cue, w.State) else w.Controllers.TwinOath.begin(cue, w.State) end
	end)
	return 4.6
end
