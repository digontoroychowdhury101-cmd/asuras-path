-- Preview job: boss warnings from the player's camera, one after the other, with the cue the server sends (BossAttackService).
-- --set NEW=false is today's look (BossEffects). --set 'MOVES={"HesitantMoon"}' picks them.
local MOVES = MOVES or { "HesitantMoon", "AbbotSweep", "LightningSpear", "ColossalHammer", "RidgeMaw", "MeteorPounce", "MagmaWake" }
return function(w)
	local V3, C = w.V3, w.Controllers
	w.Workspace:SetAttribute("AsuraNewWarnings", NEW ~= false)
	if GROUND then w.Ground.Material = GROUND end
	w.Entities[1] = w.Figure("Player", V3.new(0, 3, 0), V3.new(0, 0, -1), w.C3.fromRGB(74, 70, 78))
	w.Entities[2] = w.Figure("Boss", V3.new(3, 4.5, -13), V3.new(-3, 0, 13).Unit, w.C3.fromRGB(110, 84, 74), 1.5)
	local boss = w.Entities[2]
	local home = {}
	for _, p in boss.Model:GetChildren() do home[p] = p.CFrame end
	local specs, whose = {}, {}
	for who, list in w.Shared.BossAttackCatalog do
		if type(list) == "table" then for _, a in list do if type(a) == "table" and a.Id then specs[a.Id], whose[a.Id] = a, who end end end
	end
	local t = 0.1
	for _, id in MOVES do
		local a = specs[id]
		local wind = math.min(a.Windup, 1.6)
		w.at(t, function()
			for p, c in home do p.CFrame = c end
			boss.Model:SetAttribute("AsuraEncounter", if whose[id] == "Baize" then "VenerableBaize" else "Other")
			local around = a.Kind == "PerilousCut" or a.Kind == "PerilousSweep" or a.Kind == "PerilousGrab" -- measured from where he will stand
			local feet = V3.new(3, 0, -13) + V3.new(-3, 0, 13).Unit * (if a.Motion == "Lunge" then 9.3 else 0)
			local cue = { Kind = "Telegraph", Source = 2, Time = w.Now(), Data = { move = id, kind = a.Kind, element = a.Element, motion = a.Motion, radius = a.Radius,
				impact = w.Now() + wind, ox = 3, oz = -13, x = 0, y = 0, z = 0,
				cx = if around then feet.X else nil, cz = if around then feet.Z else nil, yaw = math.atan2(-3, 13), arc = a.Arc or (if a.Kind == "PerilousCut" then 150 else nil) } }
			C.BossEffects.cue(cue, w.State)
			if a.Motion == "Lunge" then -- he crosses most of the way in the last third
				local from = w.Now() + wind * 0.65
				local link; link = w.Run.PreSimulation:Connect(function()
					local k = math.clamp((w.Now() - from) / (wind * 0.35), 0, 1)
					for p, c in home do p.CFrame = c + V3.new(-3, 0, 13).Unit * 9.3 * k end
					if k >= 1 then link:Disconnect() end
				end)
			end
		end)
		if a.Kind == "Shockwave" then -- the front itself
			w.at(t + wind, function()
				C.BossEffects.cue({ Kind = "BossHazard", Source = 2, Time = w.Now(), Data = { move = id, kind = a.Kind, element = a.Element, start = w.Now(), radius = a.Radius, speed = a.Speed or 36, x = 3, y = 0, z = -13 } }, w.State)
			end)
			t += 1.6
		end
		if a.Duration then -- what it leaves burning
			w.at(t + wind, function()
				C.BossEffects.cue({ Kind = "BossHazard", Source = 2, Time = w.Now(), Data = { move = id, kind = a.Kind, element = a.Element, start = w.Now(), radius = a.Radius,
					speed = a.Speed or 36, duration = a.Duration, x = 0, y = 0, z = 0, ax = 0, az = 0 } }, w.State)
			end)
			t += a.Duration
		end
		t += wind + 0.6
	end
	return t
end
