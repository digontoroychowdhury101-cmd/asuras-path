-- Preview job: Skarn's breath run, as BossAttackService sends it: he hovers 30 studs up and sweeps it over the court, 180 studs far, for 3 seconds.
-- The figure is a stand-in with a part called Jaw where his mouth is. The breath leaves at 0.3 s.
return function(w)
	local V3, CF = w.V3, w.CF
	w.Entities[1] = w.Figure("Player", V3.new(16, 3, -74), V3.new(-0.2, 0, 1), w.C3.fromRGB(74, 70, 78))
	local skarn = w.Figure("Skarn", V3.new(0, 26, 0), V3.new(0, 0, -1), w.C3.fromRGB(58, 60, 70), 5.8)
	local jaw = w.Shim.new("Part")
	jaw.Name, jaw.Size, jaw.CFrame, jaw.Color = "Jaw", V3.new(3, 2, 5), CF.new(0, 27, -24), w.C3.fromRGB(58, 60, 70)
	jaw.Anchored, jaw.Parent = true, skarn.Model
	w.Entities[2] = skarn
	local start = w.Now() + 0.3
	w.at(0.05, function()
		w.Controllers.WyrmEffects.cue({ Kind = "BossHazard", Source = 2, Time = w.Now(), Data = { stage = "sweep", move = "HeavenlyBreathRun", start = start, duration = 3, arc = 100,
			radius = 180, width = 7, oy = 30, fx = 0, fz = -1 } }, V3.new(0, 0, 0), skarn, nil, function() end, {})
	end)
	return 4.6
end
