-- Preview job: Skarn's weather (SkarnWeather), fed by hand with the server's cues. He stands 45 studs away and 30 up; his body is a row of
-- blocks along his joints. No rain is drawn: that is the weather's own system.
--   python tools/qa/vfx_preview/preview.py tools/qa/vfx_preview/storm.luau --env night --cam 4.5,9,13:0,9,-20 --set 'MOMENT="caught"' --times ...
-- One MOMENT at a time is far quicker than all nine (29 s). Seconds worth a still, for a MOMENT run alone, and where it starts in the full run:
--   wind    0     1.5, 2.6
--   hush    3     1.0 before; 1.5 and 2.1 beads up; 2.35 the drop; 2.55 the splash
--   breath  6.4   0.8 calm place; 1.3 and 2.0 the tugs; 2.5; 3.2 and 5.0 he breathes out
--   gale    12.8  1.50, 1.65, 1.85
--   column  15.8  0.6, 1.1, 1.7
--   stray   18.2  0.35, 0.9, 1.35 the mark; 1.45, 1.55 the bolt; 2.1 (LEAD=2 marks it 2 s ahead: add 0.9 to all but the first two)
--   caught  21.2  1.36 into the blade; 1.55 held still; 1.62, 1.70 on its way; 1.78 the bite; 1.95 the trace; 2.2
--   firm    24.2  0.42, 1.0, 1.7; 1.83 tearing off
--   marks   26.6  0.35, 0.8, 1.3: left the one that can be caught, right one of the seven. Look at it in grey
local LEAD = LEAD or 1.1
return function(w)
	local V3, CF = w.V3, w.CF
	w.Workspace:SetAttribute("AsuraNewWarnings", NEW ~= false)
	w.Camera.CFrame = CF.lookAt(V3.new(4.5, 9, 13), V3.new(0, 9, -20))
	local function part(name, size, at, color, parent)
		local p = w.Shim.new("Part")
		p.Name, p.Size, p.CFrame, p.Color, p.Material, p.Anchored, p.Parent = name, size, at, color, w.Shim.Enum.Material.SmoothPlastic, true, parent
		return p
	end

	-- the player, a jian raised in the right hand
	local player = w.Figure("Player", V3.new(0, 3, 0), V3.new(0, 0, -1), w.C3.fromRGB(74, 70, 78))
	w.Entities[1] = player
	part("AsuraWeapon", V3.new(0.12, 0.28, 4.2), CF.new(1, 3.5, -2) * CF.Angles(math.rad(60), 0, 0) * CF.new(0, 0, -1.9), w.C3.fromRGB(196, 202, 210), player.Model)
	local Players = getfenv(w.Controllers.SpellFx.count).game:GetService("Players") -- the preview's own player has no body
	Players.LocalPlayer.Character = player.Model
	Players.GetPlayerByUserId = function() return Players.LocalPlayer end

	-- Skarn: his joints (tools/blender/boss_import/wyrm_landmarks.json at 29 studs a unit) and a block along each limb
	local IRON = w.C3.fromRGB(52, 54, 60)
	local body = w.Shim.new("Model")
	body.Name, body.Parent = "Skarn", w.Workspace
	local at = V3.new(0, 30, -45)
	local root = part("HumanoidRootPart", V3.new(4, 4, 4), CF.new(at), IRON, body)
	root.Transparency, body.PrimaryPart = 1, root
	local skin = w.Shim.new("Model")
	skin.Name, skin.Parent = "AsuraBossSkin", body
	local JOINTS = { Hips = { 0, -1, -3.5 }, Spine1 = { 0, -0.9, -0.6 }, Spine2 = { 0, -0.6, 2.3 }, Spine3 = { 0, -0.3, 5.2 }, Neck2 = { 0, 1, 12.2 }, Neck3 = { 0, 1.3, 15.4 }, Neck4 = { 0, 0.7, 18.6 }, Head = { 0, -0.3, 22.3 }, Jaw = { 0, -1.6, 22.5 },
		Tail2 = { 0, -1.5, -7 }, Tail5 = { 0, -3.3, -18 }, L_UpperArm = { 2.3, -0.6, 8.4 }, L_Forearm = { 3.8, -2.2, 9 }, L_ForePaw = { 4.4, -4.6, 10.2 }, R_UpperArm = { -2.3, -0.6, 9.6 }, R_Forearm = { -3.6, -2.6, 13.3 }, R_ForePaw = { -3.9, -4.8, 16 } }
	local function joint(name) local p = JOINTS[name]; return at + V3.new(p[1], p[2], p[3]) end
	for name in JOINTS do
		local bone = w.Shim.new("Bone")
		bone.Name, bone.TransformedWorldCFrame, bone.Parent = name, CF.new(joint(name)), skin
	end
	for _, limb in { { "Tail5", "Tail2", 2 }, { "Tail2", "Hips", 3 }, { "Hips", "Spine3", 4.4 }, { "Spine3", "Neck2", 4.6 }, { "Neck2", "Neck4", 3.6 }, { "Neck4", "Head", 3 }, { "Spine3", "L_UpperArm", 3.6 }, { "L_UpperArm", "L_Forearm", 2.8 },
		{ "L_Forearm", "L_ForePaw", 2 }, { "Spine3", "R_UpperArm", 3.6 }, { "R_UpperArm", "R_Forearm", 2.8 }, { "R_Forearm", "R_ForePaw", 2 } } do
		local a, b = joint(limb[1]), joint(limb[2])
		part("Limb", V3.new(limb[3], limb[3], (b - a).Magnitude + limb[3] * 0.6), CF.lookAt((a + b) / 2, b), IRON, body)
	end
	body:SetAttribute("AsuraEncounter", "AzureWyrm")
	body:SetAttribute("AsuraStorm", true)
	w.Entities[2] = { Id = 2, Model = body, Root = root, Fighter = {}, Snapshot = {} }

	local Wyrm, hear = w.Controllers.WyrmEffects, nil
	w.Shared.SkarnStorm.listen({ OnCue = function(_, fn) hear = fn; return function() end end, Get = function(_, id) return w.Entities[id] end, Entities = w.Entities }, V3.new(0, 0, 0))
	Wyrm.ready(root)
	local function tell(kind, data)
		local cue = { Kind = kind, Source = 2, Time = w.Now(), Data = data }
		hear(cue)
		if data.stage or kind == "BossBoltBack" then Wyrm.cue(cue, V3.new(data.x, data.y, data.z), w.Entities[2], nil, function() end, {}) end
	end
	-- The sketch knows no TimeScale: what is slowed in the game is stopped here, though it still ages.
	local drag = {}
	w.Run.RenderStepped:Connect(function()
		for _, e in w.Camera:GetDescendants() do
			if e.ClassName ~= "ParticleEmitter" or not e.TimeScale then continue end
			drag[e] = drag[e] or e.Drag or 0
			local slow = e.TimeScale < 0.6
			e.Drag = if slow then 14 else drag[e]
			if slow then e.Acceleration = V3.zero end
		end
	end)

	local function under(more) -- a cue of his own body
		local d = { x = 0, y = 0, z = -45, ox = 0, oy = 30, oz = -45, fx = 0, fz = 1, impact = w.Now() }
		for k, v in more do d[k] = v end
		return d
	end
	local function bolt(kind, stage, x, z, impact, stray)
		tell(kind, { move = "DescendingThunder", kind = if stray then "Barrage" else "Leap", stage = stage, stray = stray, impact = impact, radius = if stray then 9 else 10, x = x, y = 0, z = z, fx = 0, fz = -1 })
	end
	local M, order = {}, { "wind", "hush", "breath", "gale", "column", "stray", "caught", "firm", "marks" }
	function M.wind() return 3 end
	function M.hush(t)
		w.at(t + 1.2, function()
			local now, points = w.Now(), {}
			for i, p in { { 0, 0 }, { 24, -21 }, { -32, -6 }, { 14, -40 }, { -18, -36 }, { 40, -44 }, { -46, -34 } } do points[i] = { x = p[1], y = 0, z = p[2], impact = now + 2.2 + (i - 1) * 0.24 } end
			tell("BossHush", { move = "DescendingThunder", start = now, finish = now + 1, radius = 10, points = points })
		end)
		return 3.4
	end
	function M.breath(t)
		w.at(t + 0.6, function()
			local now = w.Now()
			tell("Telegraph", under({ move = "HeavenlyBreathRun", kind = "Breath", stage = "mark", impact = now + 2, duration = 3, safe = 22, tugs = { now + 0.6, now + 1.3 }, radius = 180, arc = 100, width = 7 }))
		end)
		w.at(t + 2.6, function() tell("BossHazard", under({ move = "HeavenlyBreathRun", kind = "Breath", stage = "sweep", start = w.Now(), duration = 3, safe = 22, radius = 180, arc = 100, width = 7 })) end)
		return 6.4
	end
	function M.gale(t)
		w.at(t + 0.3, function() tell("Telegraph", under({ move = "WingSweep", stage = "mark", gale = true, impact = w.Now() + 1.15, radius = 45, arc = 210 })) end)
		w.at(t + 1.45, function() tell("BossHazard", under({ move = "WingSweep", stage = "strike", gale = true, radius = 45, arc = 210 })) end)
		return 3
	end
	function M.column(t)
		w.at(t + 0.3, function() tell("BossTeleport", under({ move = "StormVanish", stage = "warn", impact = w.Now() + 1.5, height = 52, radius = 180, x = -8, z = -44 })) end)
		return 2.4
	end
	function M.stray(t)
		w.at(t + 0.3, function() bolt("BossHazard", "mark", -4, -12, w.Now() + LEAD, true) end)
		w.at(t + 0.3 + LEAD, function() bolt("BossHazard", "strike", -4, -12, w.Now(), true) end)
		return 1.9 + LEAD
	end
	function M.caught(t)
		w.at(t + 0.2, function() bolt("BossHazard", "mark", 0, 0, w.Now() + 1.1, true) end)
		w.at(t + 1.3, function() bolt("BossHazard", "strike", 0, 0, w.Now(), true) end)
		w.at(t + 1.32, function() tell("BossBoltBack", { source = 1, start = w.Now(), impact = w.Now() + 0.45, x = 0, y = 3, z = 0 }) end)
		return 3
	end
	function M.firm(t)
		w.at(t + 0.3, function() body:SetAttribute("AsuraStormFirm", true) end)
		w.at(t + 1.8, function() body:SetAttribute("AsuraStormFirm", nil) end)
		return 2.4
	end
	function M.marks(t)
		w.at(t + 0.2, function()
			bolt("BossHazard", "mark", -11, -13, w.Now() + 1.2, true)
			bolt("BossHazard", "mark", 11, -13, w.Now() + 1.2, nil)
		end)
		return 1.9
	end
	if MOMENT then return M[MOMENT](0) end
	local t = 0
	for _, name in order do
		t += M[name](t)
		w.at(t - 0.02, function() hear({ Kind = "BossHazardCancel", Source = 2, Time = w.Now(), Data = {} }) end) -- the storm goes back to its own wind
	end
	return t
end
