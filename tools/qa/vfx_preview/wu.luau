-- Preview job: Wu's singularity and her ritual, the warning then the burning ground, by the server's cues.
-- --set NEW=false is today's look. --set 'MOVES={"StarlessSingularity"}' picks one,
-- {"SoulSpears"} her five spears: gathered, then flown at the player. --set SECOND=true is her second form (the spears change colour).
-- Worth a still, each move picked alone: the ritual 0.50 1.60 2.50 as the floor heats, 2.70 3.20 it burns, 4.80 the smoke; the spears 0.60 1.20 held,
-- 1.60 1.90 in the air.
local MOVES = MOVES or { "StarlessSingularity", "BloodflameRitual" }
local AREAS = {}
return function(w)
	local V3 = w.V3
	w.Workspace:SetAttribute("AsuraNewWarnings", NEW ~= false)
	w.Shared.WorldDefinitions.Bosses.SovereignWu.Arena.Center = V3.new(4, 0, -18) -- her ritual is warned round the middle of her court: here that is on stage
	w.Entities[1] = w.Figure("Player", V3.new(0, 3, 0), V3.new(0, 0, -1), w.C3.fromRGB(74, 70, 78))
	w.Entities[2] = w.Figure("Boss", V3.new(6, 4, -34), V3.new(0, 0, 1), w.C3.fromRGB(96, 40, 48), 1.3)
	if SECOND then w.Entities[2].Model:SetAttribute("AsuraBossPhase", 2) end
	local t = 0.1
	for _, id in MOVES do
		local wind, radius, lasts = if id == "BloodflameRitual" then 2.5 elseif id == "SoulSpears" then 1.25 else 1.8, if id == "BloodflameRitual" then 130 else 32, 2
		local function cue(kind, duration)
			local at = V3.new(4, 0, -18)
			w.Controllers.WuEffects.cue({ Kind = kind, Source = 2, Time = w.Now(), Data = { move = id, radius = radius, duration = duration, impact = w.Now() + duration, start = w.Now(),
				fx = 0, fz = 1, x = at.X, y = 0, z = at.Z, ax = at.X, az = at.Z, ox = 6, oz = -34 } }, at, w.Entities[2], nil, function(p, owner) AREAS[p] = owner end, AREAS)
		end
		w.at(t, function() cue("Telegraph", wind) end)
		w.at(t + wind, function() cue("BossHazard", lasts) end)
		if id == "SoulSpears" then
			for i = 1, 5 do
				local from, to = V3.new(6 + (i - 3) * 2.2, 7 + i % 2, -33), V3.new((i - 3) * 0.6, 3, 0)
				local time = (to - from).Magnitude / 26
				for n = 0, math.floor(time / 0.1) do
					w.at(t + wind + 0.02 + i * 0.12 + n * 0.1, function()
						local p = from:Lerp(to, n * 0.1 / time)
						w.Controllers.WuEffects.cue({ Kind = "BossProjectile", Source = 2, Time = w.Now(), Data = { attack = 1, index = i, state = "fly", x = p.X, y = p.Y, z = p.Z } },
							p, w.Entities[2], w.Entities[1].Root, function() end, AREAS)
					end)
				end
			end
		end
		t += wind + lasts + 0.6
	end
	return t
end
