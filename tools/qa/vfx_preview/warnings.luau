-- Preview job: boss warnings from the player's camera, one after the other, with the cue the server sends (BossAttackService).
-- --set NEW=false is today's look (BossEffects). --set 'MOVES={"HesitantMoon"}' picks them. --set PHASE=2 is his second form. --set MIST=true lays the glade's low mist and the light the
-- player carries over it (OverworldAmbience: GroundMist, Aura): marks that read well without them drowned in film 280.
-- --set HUNT=true is Drust's pounce: its mark goes with a player who runs until 1.3 s, then lies still until 2.1. Worth a still: 0.5 0.9 1.25 1.45 1.7 2.05.
local MOVES = MOVES or { "HesitantMoon", "AbbotSweep", "LightningSpear", "ColossalHammer", "RidgeMaw", "MeteorPounce", "MagmaWake" }
return function(w)
	local V3, C = w.V3, w.Controllers
	w.Workspace:SetAttribute("AsuraNewWarnings", NEW ~= false)
	if GROUND then w.Ground.Material = GROUND end
	if WATER then w.Workspace:SetAttribute("PreviewWater", WATER) end -- --env lake: 0 the dark lake of his first form, 1 the red one
	w.Entities[1] = w.Figure("Player", V3.new(0, 3, 0), V3.new(0, 0, -1), w.C3.fromRGB(74, 70, 78))
	w.Entities[2] = w.Figure("Boss", V3.new(3, 4.5, -13), V3.new(-3, 0, 13).Unit, w.C3.fromRGB(110, 84, 74), 1.5)
	local boss = w.Entities[2]
	if MIST then
		local low, mist, aura = w.Shim.Instance.new("Part"), w.Shim.Instance.new("ParticleEmitter"), w.Shim.Instance.new("PointLight")
		low.Anchored, low.Transparency, low.Size, low.CFrame = true, 1, V3.new(60, 3, 60), w.CF.new(0, 1.5, -6)
		mist.Texture, mist.Rate, mist.Lifetime, mist.Speed = "rbxasset://textures/particles/smoke_main.dds", 6, w.Shim.NumberRange.new(4), w.Shim.NumberRange.new(0.3)
		mist.Color, mist.Size, mist.LightInfluence, mist.LightEmission = w.Seq.Color(w.C3.fromRGB(200, 208, 204)), w.Seq.Number({ { 0, 9 }, { 1, 18 } }), 1, 0
		mist.Transparency = w.Seq.Number({ { 0, 1 }, { 0.15, 0.82 }, { 0.8, 0.84 }, { 1, 1 } })
		mist.Parent, low.Parent = low, w.Workspace
		aura.Range, aura.Brightness, aura.Color, aura.Parent = 26, 0.85, w.C3.fromRGB(196, 218, 255), w.Entities[1].Root
	end
	local home = {}
	for _, p in boss.Model:GetChildren() do home[p] = p.CFrame end
	if HUNT then
		boss.Model:SetAttribute("AsuraEncounter", "VenerableBaize")
		boss.Model:SetAttribute("AsuraBossPhase", PHASE or 1)
		local man, stand = w.Entities[1], {}
		for _, p in man.Model:GetChildren() do stand[p] = p.CFrame end
		local function ran(t: number): any return V3.new(-7, 0, -5) * math.clamp((t - 0.1) / 1.5, 0, 1) end
		w.Run.PreSimulation:Connect(function() for p, c in stand do p.CFrame = c + ran(w.Now()) end end)
		local function cue(kind, data)
			for k, v in { move = "Pounce", kind = "PerilousThrust", radius = 6, target = 1, ox = 3, oz = -13 } do data[k] = v end
			C.BossEffects.cue({ Kind = kind, Source = 2, Time = w.Now(), Data = data }, w.State)
		end
		w.at(0.1, function() cue("Telegraph", { x = 0, y = 0, z = 0, lock = w.Now() + 1.2, impact = w.Now() + 2 }) end)
		w.at(1.3, function() local p = ran(w.Now()); cue("ShockwaveLock", { x = p.X, y = 0, z = p.Z, impact = w.Now() + 0.8 }) end)
		return 2.6
	end
	local specs, whose = {}, {}
	for who, list in w.Shared.BossAttackCatalog do
		if type(list) == "table" then for _, a in list do if type(a) == "table" and a.Id then specs[a.Id], whose[a.Id] = a, who end end end
	end
	local t = if MIST then 1.6 else 0.1
	for _, id in MOVES do
		local a = specs[id]
		local wind = math.min(a.Windup, 1.6)
		w.at(t, function()
			for p, c in home do p.CFrame = c end
			boss.Model:SetAttribute("AsuraEncounter", if whose[id] == "Baize" then "VenerableBaize" elseif whose[id] == "Shen" or whose[id] == "Chimera" then "GrandmasterShen" else "Other")
			boss.Model:SetAttribute("AsuraBossPhase", PHASE or 1)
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
