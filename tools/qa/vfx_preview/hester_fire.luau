-- Preview job: Hester's Bloodflame Ritual as the server sends it: warned at 0.1 s, the whole floor burns from 2.6 s for a second. Her court's middle is at
-- (-7100, -1830); the floor here is at 0. --set EDGE=true stands the player in a safe corner, where the fire must stop short of him.
local EDGE = EDGE or false
return function(w)
	local V3 = w.V3
	local C = V3.new(-7100, 0, -1830)
	local at = if EDGE then C + V3.new(100, 3, 100) else C + V3.new(20, 3, 30)
	w.Entities[1] = w.Figure("Player", at, V3.new(0, 0, -1), w.C3.fromRGB(74, 70, 78))
	local hester = w.Figure("Hester", C + V3.new(14, 3.6, 2), V3.new(0, 0, 1), w.C3.fromRGB(54, 40, 60), 1.2)
	w.Entities[2] = hester
	-- the player's own camera, twelve studs behind him: the fire is laid where it looks. Give --cam the same place.
	local eye = at + (if EDGE then V3.new(8, 6, 9) else V3.new(1, 6, 12))
	w.Workspace.CurrentCamera.CFrame = w.CF.lookAt(eye, at + V3.new(0, 1, 0))
	local start = w.Now() + 2.6
	local function cue(kind, data)
		w.Controllers.WuEffects.cue({ Kind = kind, Source = 2, Time = w.Now(), Data = data }, V3.new(data.x, data.y, data.z), hester, nil, function() end, {})
	end
	w.at(0.1, function() cue("Telegraph", { move = "BloodflameRitual", kind = "Ritual", impact = start, x = C.X, y = 0, z = C.Z, ox = C.X, oz = C.Z, radius = 130 }) end)
	w.at(2.6, function() cue("BossHazard", { move = "BloodflameRitual", kind = "Ritual", start = start, x = C.X, y = 0.3, z = C.Z, radius = 130, duration = 1 }) end)
	return 4.4
end
