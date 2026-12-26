-- Preview job for same.py: every cue of Anselm's fight in a row, on water, as the game sends them: warnings, cuts, beads, the wave, the leap, a
-- stagger, a blow taken back, the change, steps of both fighters, a parry and a blow. No picture is judged here: old and new code are compared.
return function(w)
	local V3, CF, C = w.V3, w.CF, w.Controllers
	w.Entities[1] = w.Figure("Player", V3.new(0, 3, 0), V3.new(0, 0, -1), w.C3.fromRGB(74, 70, 78))
	w.Entities[2] = w.Figure("Boss", V3.new(3, 4.5, -13), V3.new(-3, 0, 13).Unit, w.C3.fromRGB(110, 84, 74), 1.5)
	w.Workspace.Terrain:SetAttribute("AsuraStepSurface", "Water")
	local him, me = w.Entities[2], w.Entities[1]
	local model = him.Model
	local function be(name, v) model:SetAttribute(name, v) end
	be("AsuraLookKey", "GrandmasterShen"); be("AsuraEncounter", "GrandmasterShen"); be("AsuraBossPhase", PHASE or 1)
	local blade = w.Shim.new("Part"); blade.Name, blade.Anchored, blade.Size, blade.Parent = "AsuraBossSkin", true, V3.new(0.12, 0.28, 7), model
	for i, name in { "BladeTip", "BladeBase", "BeadHand", "ChestCore" } do local a = w.Shim.new("Attachment"); a.Name, a.Position, a.Parent = name, V3.new(0, 0, if i == 1 then -3.5 else 3.5), blade end
	w.Run.PreSimulation:Connect(function()
		local a = w.Now() * 7
		blade.CFrame = CF.lookAt(him.Root.Position + V3.new(math.sin(a) * 3, 1, math.cos(a) * 3), him.Root.Position + V3.new(math.sin(a) * 9, 1.5, math.cos(a) * 9))
	end)
	local ctx = C.SanguineRuntime.new(w.Workspace)
	w.Run.Heartbeat:Connect(function(dt) ctx:Update(dt) end)
	local function cue(kind, d)
		local c = { Kind = kind, Source = 2, Time = w.Now(), Data = d }
		if not C.ShenPresentation.cue(c, him, w.State) then C.BossEffects.cue(c, w.State); C.BossImpacts.cue(c, w.State) end -- as InterfaceController does
	end
	local function tell(move, kind, wind, more)
		local d = { move = move, kind = kind, impact = w.Now() + wind, x = 0, y = 0, z = 0, ox = 3, oz = -13, cx = 3, cz = -13, yaw = math.atan2(-3, 13), radius = 14, arc = 140, element = "Blood" }
		for k, v in more or {} do d[k] = v end
		cue("Telegraph", d)
	end
	local t = 0.1
	local function then_(after, fn) w.at(t, fn); t += after end
	then_(1.2, function() tell("FlowingJian", "PerilousCut", 0.5, { radius = 17, arc = 130 }) end)
	then_(1.2, function() tell("HesitantMoon", "PerilousCut", 0.6) end)
	then_(1.4, function() tell("WheelOfHeaven", "PerilousCut", 0.5, { arc = 170 }); tell("WheelOfHeaven", "PerilousCut", 0.88, { arc = 170, pulse = 2 }) end)
	then_(1.2, function() tell("AbbotSweep", "PerilousSweep", 0.6, { radius = 10, arc = 180 }) end)
	then_(1.2, function() tell("Pursuit", "Leap", 0.7, { radius = 18, arc = 360 }) end)
	then_(1.4, function() tell("PrayerBeads", "Projectile", 0.5); w.at(w.Now() + 0.5, function() cue("BossProjectile", { move = "PrayerBeads", index = 1, x = 3, y = 3, z = -12, vx = -6, vy = 0, vz = 26, slot = 1, life = 1 }) end) end)
	then_(2.4, function() tell("GuandaoSkyfall", "Leap", 1.2, { radius = 20, arc = 360 }) end)
	then_(0.4, function() tell("HesitantMoon", "PerilousCut", 0.6) end)
	then_(1.0, function() C.ShenPresentation.sync(model, "Staggered") end) -- he is stopped in the middle of it
	then_(1.2, function() C.ShenPresentation.sync(model, "Idle"); tell("CrimsonEmbrace", "PerilousGrab", 0.9, { radius = 8 }) end)
	then_(0.6, function() tell("BloodWave", "Shockwave", 1, { radius = 60 }) end)
	then_(1.2, function() cue("BossHazard", { move = "BloodWave", kind = "Shockwave", start = w.Now() + 0.4, speed = 38, radius = 60, x = 3, y = 0, z = -13, element = "Blood" }) end)
	then_(1.0, function() cue("BossHazardCancel", { move = "BloodWave" }) end)
	then_(0.8, function() C.SanguineCombat.parry(ctx, V3.new(0.6, 3.8, -2.4), V3.new(0.2, 0, -7), model); C.SanguineCombat.hit(ctx, V3.new(0.2, 3.8, -0.9), false, false, V3.new(0, 0, 1), nil, model) end)
	then_(0.8, function() C.SanguineCombat.hit(ctx, V3.new(0.2, 3.8, -0.9), true, true, V3.new(0, 0, 1), nil, model) end)
	then_(3, function() cue("BossPhase", { phase = 2, start = w.Now(), reveal = 0.9 }) end)
	for i = 1, 24 do w.at(0.3 + i * 0.6, function() local f = if i % 2 == 0 then me else him; C.Footsteps.plant(f.Model, f.Root, if i % 4 < 2 then "Left" else "Right", V3.new(f.Root.Position.X, 0.1, f.Root.Position.Z + i * 0.1)) end) end
	w.at(t, function() C.ShenPresentation.drop(model) end)
	return t + 0.6
end
