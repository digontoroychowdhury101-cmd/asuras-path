-- Preview job: the lights under Anselm's lake, the game's own HuntLight told what the server tells (AnselmLights: ten places a second, then the states).
-- --set WATER=1 (0 dark, 1 red), END="hit" (parried, dodged), SECOND=true: two more, one waiting its turn. The first wakes at 0.1 s, gathers at 1.35 and leaps at 2.0.
return function(w)
	local V3, C = w.V3, w.Controllers
	local Hunt = C.HuntLight
	w.Workspace:SetAttribute("PreviewWater", WATER or 0)
	w.Entities[1] = w.Figure("Player", V3.new(0, 3, 0), V3.new(0, 0, -1), w.C3.fromRGB(74, 70, 78))
	w.Entities[2] = w.Figure("Boss", V3.new(-5, 4.5, -31), V3.new(5, 0, 31).Unit, w.C3.fromRGB(110, 84, 74), 1.5)
	local LEAPT, GATHERS, DEEP, prey = 60, 0.65, -1, V3.new(0, 3, 0)
	local STARTS = { { 0.1, V3.new(4, DEEP, -36), true }, { 0.8, V3.new(-23, DEEP, -25), false }, { 1.5, V3.new(25, DEEP, -27), false } }
	if not SECOND then STARTS = { STARTS[1] } end
	for n, s in STARTS do
		local at, state, leaps, since, told = s[2], "", s[3], 0, -1
		local function tell(now: number, what: string, impact: number?)
			local way = (prey - at) * V3.new(1, 0, 1)
			way = if way.Magnitude > 0.1 then way.Unit else V3.new(0, 0, 1)
			Hunt.cue({ Source = 2, Data = { move = "HuntingLight", index = n, target = 1, state = what, x = at.X, y = at.Y, z = at.Z, wx = way.X, wz = way.Z, impact = impact } }, w.Entities[2], function(id) return w.Entities[id] end)
			told = now
			if what ~= "fly" then state, since = what, now end
		end
		local impact, last = 0, nil
		w.Run.PreSimulation:Connect(function()
			local now = w.Now()
			if now < s[1] or state == "over" then return end
			local dt = now - (last or now)
			last = now
			if state == "" then tell(now, "wake") return end
			local flat = (prey - at) * V3.new(1, 0, 1)
			if state == "wake" then
				local near = if leaps then 5 else 7
				if flat.Magnitude > near then at += flat.Unit * math.min((if flat.Magnitude > 30 then 45 else 26) * dt, flat.Magnitude - near)
				elseif leaps then impact = now + GATHERS + flat.Magnitude / LEAPT; tell(now, "gather", impact) return
				else at += V3.new(-flat.Z, 0, flat.X).Unit * 8 * dt end
			elseif state == "gather" and now >= since + GATHERS then tell(now, "leap", impact)
			elseif state == "leap" then
				local way = prey - at
				at += way.Unit * math.min(LEAPT * dt, way.Magnitude)
				if way.Magnitude < 1 then
					local how = END or "dodged"
					tell(now, how)
					if how == "parried" then tell(now, "break"); state = "over" end
					return
				end
			elseif state == "dodged" or state == "hit" then
				at += V3.new(0, -14, 12) * dt
				if at.Y < DEEP then tell(now, "dive") end
			end
			if now - told >= 0.1 then tell(now, "fly") end
		end)
	end
	return 2.7
end
