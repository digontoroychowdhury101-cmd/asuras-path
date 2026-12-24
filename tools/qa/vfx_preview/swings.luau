-- Preview job: weapon swings, the player's then a foe's, from the player's camera. --set NEW=false is today's look
-- (WeaponTrails' pieces and the Sanguine line). --set 'MOVES={"Jian_L1","Dao_Heavy"}' picks them, --set ANSELM=true films
-- his own blade path instead (ShenPresentation), and --set FPS=30 drops the frame rate.
local MOVES = MOVES or { "Jian_L1", "Jian_L2", "Dao_L1", "Jian_Heavy", "Guandao_Heavy", "TwinDaggers_L2" }
local GAP = 0.7
return function(w)
	local V3, CF, C = w.V3, w.CF, w.Controllers
	w.Workspace:SetAttribute("AsuraNewSwingLooks", NEW ~= false)
	local boss = ANSELM == true
	w.Entities[1] = w.Figure("Player", V3.new(0, 3, 0), V3.new(0, 0, -1), w.C3.fromRGB(74, 70, 78))
	w.Entities[2] = w.Figure("Foe", V3.new(0, if boss then 4.5 else 3, -13), V3.new(0, 0, 1), w.C3.fromRGB(96, 84, 74), if boss then 1.5 else 1)
	local paths, geometry = w.Shared.StrikeTrajectories, w.Simulation.StrikeGeometry
	local blade = w.Shim.new("Part"); blade.Name, blade.Anchored, blade.Color, blade.Parent = "Blade", true, w.C3.fromRGB(150, 154, 160), w.Workspace
	local function hold(hilt, tip) blade.Size, blade.CFrame = V3.new(0.12, 0.28, (tip - hilt).Magnitude), CF.lookAt((hilt + tip) / 2, tip) end
	local step = 1 / (FPS or 60)
	local due = step
	if boss then
		local model = w.Entities[2].Model
		model:SetAttribute("AsuraLookKey", "GrandmasterShen")
		if PHASE then model:SetAttribute("AsuraBossPhase", PHASE) end
		local tip, base = w.Shim.new("Attachment"), w.Shim.new("Attachment")
		tip.Name, base.Name, tip.Parent, base.Parent = "BladeTip", "BladeBase", blade, blade
		blade.Name, blade.Parent = "AsuraBossSkin", model
		local cuts = { { "HesitantMoon", 0.35, -1, 0.4 }, { "AbbotSweep", 0.45, 1, 0 }, { "WheelOfHeaven", 0.4, -1, 1.3 } }
		local n, from, link = 0, 0, nil
		for i, cut in cuts do
			w.at((i - 1) * 1.1 + 0.1, function()
				n, from = i, w.Now() + 0.5
				C.ShenPresentation.cue({ Kind = "Telegraph", Source = 2, Time = w.Now(), Data = { move = cut[1], impact = from, x = 0, y = 0, z = 1, radius = 16 } }, w.Entities[2])
			end)
		end
		link = w.Run.PreSimulation:Connect(function(dt)
			due += dt
			if due < step - 1e-4 then return end
			due = 0
			local cut = cuts[math.max(n, 1)]
			local k = math.clamp((w.Now() - from + 0.14) / cut[2], 0, 1)
			local a = cut[3] * (-1.9 + 3.8 * (k * k * (3 - 2 * k)))
			local hand = w.Entities[2].Root.CFrame * CF.new(0.6 * math.sin(a), 0.4, -1.4)
			local out = w.Entities[2].Root.CFrame:VectorToWorldSpace((CF.Angles(0, 0, cut[4]) * V3.new(math.sin(a), 0.15, -math.cos(a))).Unit)
			hold(hand.Position, hand.Position + out * 7)
			tip.Position, base.Position = V3.new(0, 0, -3.5), V3.new(0, 0, 3.5)
		end)
		return #cuts * 1.1 + 0.3
	end
	local now = { nil, 0, "", nil }
	local trails = C.WeaponTrails.new(w.State)
	trails.Animations = { Swing = function(_, model) if model == w.Entities[1].Model and now[1] then return now[1], w.Now() - now[2], now[3], now[4] end return nil, 0, "", nil end }
	local lines = if NEW == false then C.SanguineRuntime.new(w.Workspace) else nil -- today's red, blue and gold line
	local schema = w.Simulation.WeaponSchema
	local function line(who, weapon, move)
		if lines then C.SanguineCombat.slash(lines, w.Entities[who].Root, schema.findMove(schema.Weapons[weapon], move)) end
	end
	for i, move in MOVES do
		local data = paths.forMove(move)
		w.at((i - 1) * GAP + 0.1, function() now = { data, w.Now(), move .. "#" .. i, move } end)
		w.at((i - 1) * GAP + 0.1 + data.ClipContact, function() line(1, string.split(move, "_")[1], move) end)
	end
	local swept = { Arc = 110, Reach = 8, Lunge = 1, Yaw = math.pi, Active = 0.12, Weapon = "Odachi", Move = "Odachi_L1" }
	for i, arc in { 110, 20, 360 } do -- a wide cut, a thrust, and a full circle such as the glaive's art
		w.at(#MOVES * GAP + (i - 1) * 0.6, function()
			swept.Arc, swept.Start = arc, w.Now()
			w.Entities[2].Model:SetAttribute("AsuraStrike", geometry.encode(swept))
			line(2, "Odachi", "Odachi_L1")
		end)
	end
	w.Run.RenderStepped:Connect(function(dt)
		due += dt
		if due < step - 1e-4 then return end
		if now[1] then
			local span = math.max(now[1].ClipActiveEnd - now[1].ClipContact, 1e-3)
			local k = math.clamp((w.Now() - now[2] - now[1].ClipContact) / span, 0, 1)
			local hx, hy, hz, tx, ty, tz = paths.segment(now[1], k, 0, 1)
			local root = w.Entities[1].Root.CFrame
			hold(root:PointToWorldSpace(V3.new(hx, hy, hz)), root:PointToWorldSpace(V3.new(tx, ty, tz)))
		end
		trails:Update(due)
		if lines then lines:Update(due) end
		due = 0
	end)
	return #MOVES * GAP + 1.8
end
