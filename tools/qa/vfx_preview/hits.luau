-- Preview job: how blows land, one after another: a light cut, a heavy cut, a block, a broken guard, a perfect parry, an
-- ordinary foe's ground blow and a boss's rage. --set NEW=false is today's look. --set 'ONLY="parry"' films one of them.
-- "burning" is a body on fire. --set 'LIST={"launch","essence","finisher","turning","tatters","snatch"}' films the small ones (new looks only).
local ORDER = { "light", "heavy", "block", "guardbreak", "parry", "ground", "rage" }
local GAP = 1.2
return function(w)
	local V3, C = w.V3, w.Controllers
	w.Workspace:SetAttribute("AsuraNewHitLooks", NEW ~= false)
	w.Entities[1] = w.Figure("Player", V3.new(0, 3, 0), V3.new(0, 0, -1), w.C3.fromRGB(74, 70, 78))
	w.Entities[2] = w.Figure("Foe", V3.new(1.5, 3, -7), V3.new(0, 0, 1), w.C3.fromRGB(96, 84, 74), 1)
	local ctx = C.SanguineRuntime.new(w.Workspace)
	w.Run.Heartbeat:Connect(function(dt) ctx:Update(dt) end)
	local on, toward = V3.new(0.9, 3.8, -5.4), V3.new(0, 0, -1)
	local mine = V3.new(0.7, 3.8, -2.2)
	local draw = {
		light = function() C.SanguineCombat.hit(ctx, on, false, false, toward) end,
		heavy = function() C.SanguineCombat.hit(ctx, on, true, false, toward) end,
		thrust = function() C.SanguineCombat.hit(ctx, on, false, false, toward, { DamageType = "Pierce", Kind = "Light" }) end,
		heavythrust = function() C.SanguineCombat.hit(ctx, on, false, false, toward, { DamageType = "Pierce", Kind = "Heavy" }) end,
		blunt = function() C.SanguineCombat.hit(ctx, on, false, false, toward, { DamageType = "Blunt", Kind = "Light" }) end,
		heavyblunt = function() C.SanguineCombat.hit(ctx, on, false, false, toward, { DamageType = "Blunt", Kind = "Heavy" }) end,
		deathblow = function() C.SanguineCombat.deathblow(ctx, on, toward) end,
		block = function() C.SanguineCombat.hit(ctx, mine, false, true, -toward) end,
		guardbreak = function() C.SanguineCombat.hit(ctx, mine, true, true, -toward) end,
		parry = function() C.SanguineCombat.parry(ctx, mine, -toward) end,
		ground = function()
			if NEW ~= false then C.HitLooks.ground(w.Workspace, V3.new(1.5, 0.2, -8), V3.new(0, 0, 1), 12); return end
			C.CombatVfx.new(w.Workspace):ring(V3.new(1.5, 0.2, -8), V3.new(0, 1, 0), w.C3.fromRGB(237, 93, 44), 12)
			C.CombatSurfaces.rupture(w.Workspace, V3.new(1.5, 0.2, -8), V3.new(0, 0, 1), w.C3.fromRGB(237, 93, 44))
			C.SanguineMagic.impact(ctx, V3.new(1.5, 0.2, -8), 12)
		end,
		rage = function() C.SanguineMagic.phase(ctx, V3.new(1.5, 0.2, -8), 9) end,
	}
	local H, dark = C.HitLooks, w.C3.fromRGB
	draw.launch = function() H.launch(w.Workspace, V3.new(0, 0.2, 0), V3.new(0, 0, -1)) end
	draw.dodge = function() H.launch(w.Workspace, V3.new(0, 0.2, 0), V3.new(1, 0, -0.2), true) end
	draw.slip = function() -- a roll across the picture: 14 studs in 0.42 s, safe from 0.04 to 0.24 s
		local model, root, from = w.Entities[1].Model, w.Entities[1].Root, w.Now()
		local feet, gone = root.Position - V3.new(0, 2.8, 0), 0
		H.launch(w.Workspace, feet, V3.new(1, 0, -0.2), true)
		w.at(from + 0.04, function() H.slip(w.Workspace, model, root, 0.2) end)
		local link
		link = w.Run.Heartbeat:Connect(function()
			local k = math.min(1, (w.Now() - from) / 0.42)
			local step = 14 * (1 - (1 - k) ^ 2) - gone
			gone += step
			for _, p in model:GetChildren() do if p:IsA("BasePart") then p.CFrame = p.CFrame + V3.new(step, 0, -0.2 * step) end end
			if k >= 1 then link:Disconnect() end
		end)
	end
	draw.rift = function()
		H.rift(w.Workspace, V3.new(1.5, 5, -10), 12, dark(139, 61, 255), 0.5, true)
	end
	draw.bleed = function() H.bleed(w.Workspace, V3.new(1.3, 4, -6.4), V3.new(0.3, 0, -1)) end
	draw.burning = function()
		local m = w.Entities[2].Model
		m:SetAttribute("BurnUntil", w.Workspace:GetServerTimeNow() + 1.6); m:SetAttribute("BurnStacks", 3)
		H.burns(w.State, w.State:Own(), 200)
	end
	draw.essence = function() H.essence(w.Workspace, V3.new(1.5, 2, -7), dark(255, 200, 110)) end
	draw.finisher = function() H.finisher(w.Workspace, V3.new(1.5, 3, -7), 17) end
	draw.turning = function() H.turning(w.Workspace, V3.new(1.5, 0.2, -8), 12, dark(150, 60, 200)) end
	draw.tatters = function() H.tatters(w.Workspace, V3.new(1.5, 4, -7), { dark(60, 22, 26), dark(120, 100, 84), dark(30, 28, 34) }, dark(214, 40, 44)) end
	draw.snatch = function() H.snatch(w.Workspace, V3.new(1.2, 4, -5.6), dark(235, 40, 36)) end
	draw.notice = function() H.notice(w.Workspace, w.Entities[2].Model, w.Entities[2].Root) end
	draw.winded = function() H.winded(w.Workspace, w.Entities[1].Model, w.Entities[1].Root) end
	draw.opened = function() H.opened(w.Workspace, w.Entities[2].Model, w.Entities[2].Root, 0.9, function() return true end) end
	draw.fallen = function() H.fallen(w.Workspace, w.Entities[2].Root) end
	draw.rally = function() H.rally(w.Workspace, V3.new(1.4, 3.8, -6.2), w.Entities[1].Root) end
	draw.bead = function() H.beadHit(w.Workspace, V3.new(1.4, 3.8, -5.8), V3.new(3, 5, -20), dark(120, 214, 176), dark(96, 58, 34)) end
	for _, kind in { "LevelUp", "EssenceRecovered", "MaterialFound", "HealComplete" } do
		draw[kind] = function() H.gained(w.Workspace, kind, w.Entities[1].Root, function() end) end
	end
	for _, kind in { "Parry", "Heavy", "Great" } do -- the impact frames: worth a still every 0.033 s from 0.2
		draw["frame" .. kind] = function()
			w.Workspace:SetAttribute("AsuraImpactFrames", true)
			H.frames(kind, if kind == "Parry" then mine else on, if FORCE then V3.new(FORCE[1], FORCE[2], FORCE[3]) else toward, w.Entities[1].Model, w.Entities[2].Model)
			if kind == "Parry" then draw.parry() elseif kind == "Great" then draw.deathblow() else draw.heavy() end
		end
	end
	local list = if ONLY then { ONLY } elseif LIST then LIST else ORDER
	for i, name in list do w.at((i - 1) * GAP + 0.2, draw[name]) end
	for i, name in list do -- she steps out half a second after it starts to split
		if name == "rift" then w.at((i - 1) * GAP + 0.7, function() H.rift(w.Workspace, V3.new(1.5, 5, -10), 12, dark(139, 61, 255), 0.42, false) end) end
	end
	return #list * GAP + 0.6
end
