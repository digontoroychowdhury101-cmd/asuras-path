-- Preview job: Skarn's landing dive, tail and wing sweep: the warning, then the blow, by the server's staged cues.
-- --set 'MOVES={{"HeavenlyBreathRun",180,100,0.3}}' is his breath, {"Arrival",14,360,0.3} his return from the storm.
-- --set NEW=false is today's look. His model is a stand-in; only the ground is his.
local MOVES = MOVES or { { "Orbit", 24, 360, 1.3 }, { "AzureTail", 34, 360, 1.15 }, { "WingSweep", 45, 120, 1.15 } }
return function(w)
	local V3 = w.V3
	w.Workspace:SetAttribute("AsuraNewWarnings", NEW ~= false)
	w.Entities[1] = w.Figure("Player", V3.new(0, 3, 0), V3.new(0, 0, -1), w.C3.fromRGB(74, 70, 78))
	w.Entities[2] = w.Figure("Boss", V3.new(4, 7.5, -26), V3.new(0, 0, 1), w.C3.fromRGB(84, 88, 96), 2.5)
	local t = 0.1
	for _, m in MOVES do
		local id, radius, arc, wind = m[1], m[2], m[3], m[4]
		local x, z = if id == "Orbit" then 0 else 4, if id == "Orbit" then -10 else -26
		local function cue(stage, kind)
			w.Controllers.WyrmEffects.cue({ Kind = kind, Source = 2, Time = w.Now(), Data = { move = id, stage = stage, radius = radius, arc = arc, impact = w.Now() + wind,
				fx = 0, fz = 1, x = x, y = 0, z = z } }, V3.new(x, 0, z), w.Entities[2], nil, function(p) end, {})
		end
		w.at(t, function() cue("mark", "BossHazard") end)
		w.at(t + wind, function()
			if id == "HeavenlyBreathRun" then
				w.Controllers.WyrmEffects.cue({ Kind = "BossHazard", Source = 2, Time = w.Now(), Data = { move = id, stage = "sweep", radius = radius, arc = arc, start = w.Now(), duration = 3,
					width = 7, oy = 30, fx = 0, fz = 1, x = x, y = 0, z = z } }, V3.new(x, 0, z), w.Entities[2], nil, function(p) end, {})
			elseif id == "Arrival" then
				w.Controllers.WyrmEffects.cue({ Kind = "BossTeleport", Source = 2, Time = w.Now(), Data = { stage = "arrive", x = x, y = 0, z = z } }, V3.new(x, 0, z), w.Entities[2], nil, function(p) end, {})
			else cue("strike", "BossHazard") end
		end)
		t += wind + 1.7
	end
	return t
end
