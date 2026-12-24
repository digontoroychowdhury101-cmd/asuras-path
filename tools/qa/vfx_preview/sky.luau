-- Preview job: one of the two great spells, from its cast to its last ember. --set 'SPELL="BlazingSunAwakening"'; --set NEW=false draws today's look.
-- The caster really rises here (the preview has no physics), and stands far enough off that --cam far frames the star over them.
local SPELL = SPELL or "CelestialSupernova"
local NEW = NEW ~= false
return function(w)
	local V3 = w.V3
	w.Workspace:SetAttribute("AsuraNewSkyLooks", NEW)
	local make = w.Shim.Instance.new -- the shim leaves the engine's resting values out, and the grade is eased from them
	w.Shim.Instance.new = function(class, parent)
		local o = make(class, parent)
		if class == "ColorCorrectionEffect" then o.Brightness, o.Contrast, o.Saturation, o.TintColor = 0, 0, 0, w.C3.new(1, 1, 1) end
		return o
	end
	local s = w.Simulation.SpellSchema.get(SPELL)
	local nova = SPELL == "CelestialSupernova"
	local fwd = V3.new(0, 0, -1)
	local origin = V3.new(0, 3, if nova then AT or -58 else AT or -6)
	w.Entities[1] = w.Figure("Caster", origin, fwd, w.C3.fromRGB(74, 70, 78))
	local foes = { origin + fwd * 8 + V3.new(-2, 0, 0), origin + V3.new(9.5, 0, -3) }
	for i, at in foes do w.Entities[i + 1] = w.Figure("Foe" .. i, at, (origin - at).Unit, w.C3.fromRGB(110, 84, 74)) end
	local Showcase = w.Controllers.SkillShowcase
	local show = Showcase.new(w.State, {})
	local function cue(kind, data) data.spell = SPELL; Showcase.cue(show, { Kind = kind, Source = 1, Time = w.Now(), Data = data }) end
	local model = w.Entities[1].Model
	local root = model:FindFirstChild("HumanoidRootPart")
	w.Run.Heartbeat:Connect(function()
		local lift = root:FindFirstChildOfClass("AlignPosition")
		if not lift then return end
		local by = lift.Position - root.Position
		for _, p in model:GetChildren() do if p:IsA("BasePart") then p.CFrame = p.CFrame + by end end
	end)
	local T0 = 0.2
	local release = T0 + w.Simulation.SpellSchema.timing(s).Startup
	w.at(T0, function() cue("SpellStartup", { position = origin, release = release }) end)
	w.at(release, function() cue("SpellRelease", { position = root.Position, destination = origin, direction = fwd, travel = 0 }) end)
	local last = release
	for n = 1, s.Pulses do
		last = release + (n - 1) * s.Delay + 1 / 60
		w.at(last, function()
			local at = if nova then origin else root.Position
			for _, f in foes do cue("SpellHit", { position = f }) end
			cue("SpellPulse", { position = at, direction = fwd, range = s.Radius })
		end)
	end
	return if nova then last + 3 else release + 10.6
end
