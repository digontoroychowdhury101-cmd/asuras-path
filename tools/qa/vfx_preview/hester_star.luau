-- Preview job: Hester's Starless Singularity as the server sends it: warned at 0.1 s, it opens at 1.9 s and drags for 4 seconds. The player stands in it,
-- 12 studs from the middle. --set NEW=false is today's look.
-- Worth a still: 0.30 the edge stands, 1.00 it creeps, 1.80 the last swell, 1.95 the blow, 2.60 3.60 4.80 the pull, 6.05 the rim shuts, 6.60 the dark thins.
local AREAS = {}
return function(w)
	local V3 = w.V3
	w.Workspace:SetAttribute("AsuraNewWarnings", NEW ~= false)
	w.Entities[1] = w.Figure("Player", V3.new(7, 3, 10), V3.new(0, 0, -1), w.C3.fromRGB(74, 70, 78))
	local hester = w.Figure("Hester", V3.new(-6, 3.6, -26), V3.new(0, 0, 1), w.C3.fromRGB(54, 40, 60), 1.2)
	w.Entities[2] = hester
	w.Workspace.CurrentCamera.CFrame = w.CF.lookAt(V3.new(8, 10, 24), V3.new(3, 2, -4))
	local start = w.Now() + 1.9
	local function cue(kind, data)
		w.Controllers.WuEffects.cue({ Kind = kind, Source = 2, Time = w.Now(), Data = data }, V3.new(data.x, data.y, data.z), hester, nil, function(p, owner) AREAS[p] = owner end, AREAS)
	end
	w.at(0.1, function() cue("Telegraph", { move = "StarlessSingularity", kind = "Gravity", impact = start, x = 0, y = 0, z = 0, ox = -6, oz = -26, radius = 32 }) end)
	w.at(1.9, function() cue("BossHazard", { move = "StarlessSingularity", kind = "Gravity", start = start, x = 0, y = 0.3, z = 0, ax = 0, az = 0, radius = 32, duration = 4 }) end)
	return 7.5
end
