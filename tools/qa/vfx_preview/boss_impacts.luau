-- Preview job: one boss blow landing, with the cue the server sends. --set 'MOVE="IronCharge"'. --set TRUE=true lands Drust's claw or bite at his front (AsuraTrueBlows).
local MOVE, TRUE = MOVE or "LightningSpear", TRUE or false
return function(w)
	local V3 = w.V3
	w.Workspace:SetAttribute("AsuraNewSpellLooks", true)
	w.Workspace:SetAttribute("AsuraHammerImpact", true)
	local SLAMS = { WorldTremor = { "Shockwave", 240, "Earth" }, CairnMaul = { "Leap", 14, "Earth" }, HeaveStone = { "Hurl", 10, "Earth" } }
	local slam = SLAMS[MOVE] or {}
	local far = if MOVE == "ColossalHammer" or MOVE == "MeteorPounce" or slam[1] then V3.new(0, 3, -20) else V3.new(0, 3, -26)
	local near = if far.Z == -20 then far elseif MOVE == "FeralClaws" or MOVE == "RidgeMaw" then V3.new(2, 3, -13) else V3.new(3, 3, -6)
	w.Entities[1] = w.Figure("Player", V3.new(0, 3, 0), V3.new(0, 0, -1), w.C3.fromRGB(74, 70, 78))
	w.Entities[2] = w.Figure("Boss", near + V3.new(0, 1.5, 0), V3.new(0, 0, 1), w.C3.fromRGB(110, 84, 74), 1.5)
	local hazard = far.Z == -20 and slam[1] ~= "Hurl"
	local radius = if slam[2] then slam[2] elseif MOVE == "ColossalHammer" then 65 elseif MOVE == "MeteorPounce" then 32 elseif MOVE == "FeralClaws" then 18 elseif MOVE == "RidgeMaw" then 13 else 26
	local ahead = if TRUE then 5.8 else nil -- the front of his first form
	if ahead then -- where he stops to fight, and the ring the server warns and hits (BossAttackCatalog Front)
		near, radius = V3.new(0, 3, -8.5), if MOVE == "RidgeMaw" then 3.5 else 5.5
	end
	if MOVE == "Encase" then -- Drust between his two bodies; the timing is BossEncounterRules.PhaseCover
		w.at(0.32, function() w.Controllers.HitLooks.encase(w.Workspace, w.Entities[2].Model, 0.12, { Begin = 0.12, Closed = 0.56, Open = 0.99, Ends = 1.19 }) end)
		return 3.6
	end
	w.at(0.2, function()
		w.Controllers.BossImpacts.cue({ Kind = if hazard then "BossHazard" else "BossStrike", Source = 2, Time = w.Now(),
			Data = { move = MOVE, x = near.X, y = 0, z = near.Z + (ahead or 0), ahead = ahead, ox = if hazard then nil else far.X, oz = if hazard then nil else far.Z, radius = radius, kind = slam[1], element = slam[3] } }, w.State)
	end)
	return 2.4
end
