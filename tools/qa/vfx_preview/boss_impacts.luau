-- Preview job: one boss blow landing, with the cue the server sends. --set 'MOVE="IronCharge"'.
local MOVE = MOVE or "LightningSpear"
return function(w)
	local V3 = w.V3
	w.Workspace:SetAttribute("AsuraNewSpellLooks", true)
	w.Workspace:SetAttribute("AsuraHammerImpact", true)
	local far = if MOVE == "ColossalHammer" or MOVE == "MeteorPounce" then V3.new(0, 3, -20) else V3.new(0, 3, -26)
	local near = if far.Z == -20 then far elseif MOVE == "FeralClaws" or MOVE == "RidgeMaw" then V3.new(2, 3, -13) else V3.new(3, 3, -6)
	w.Entities[1] = w.Figure("Player", V3.new(0, 3, 0), V3.new(0, 0, -1), w.C3.fromRGB(74, 70, 78))
	w.Entities[2] = w.Figure("Boss", near + V3.new(0, 1.5, 0), V3.new(0, 0, 1), w.C3.fromRGB(110, 84, 74), 1.5)
	local hazard = far.Z == -20
	local radius = if MOVE == "ColossalHammer" then 65 elseif MOVE == "MeteorPounce" then 32 elseif MOVE == "FeralClaws" then 18 elseif MOVE == "RidgeMaw" then 13 else 26
	w.at(0.2, function()
		w.Controllers.BossImpacts.cue({ Kind = if hazard then "BossHazard" else "BossStrike", Source = 2, Time = w.Now(),
			Data = { move = MOVE, x = near.X, y = 0, z = near.Z, ox = if hazard then nil else far.X, oz = if hazard then nil else far.Z, radius = radius } }, w.State)
	end)
	return 2.4
end
