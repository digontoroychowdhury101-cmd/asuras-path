-- Preview job: one cast of SPELL (a SpellSchema id) at a foe, with the cues SpellEffects sends. Set with --set 'SPELL="DragonsMaw"'; --set OLD=true draws the old look.
local SPELL = SPELL or "ThunderclapPalm"
local OLD = OLD or false
return function(w)
	local V3 = w.V3
	w.Workspace:SetAttribute("AsuraNewSpellLooks", not OLD)
	local s = w.Simulation.SpellSchema.get(SPELL)
	local fwd = V3.new(0, 0, -1)
	local origin = V3.new(0, 3, 0)
	local reach = if s.Shape == "Pillars" or s.Shape == "Impact" then 16 elseif s.Shape == "Line" then 18 elseif s.Shape == "Self" then 12 else math.min(s.Range * 0.7, 11)
	w.Entities[1] = w.Figure("Caster", origin, fwd, w.C3.fromRGB(74, 70, 78))
	local foes = { V3.new(0, 3, -reach), V3.new(4.5, 3, -reach - 1.5) }
	for i, at in foes do w.Entities[i + 1] = w.Figure("Foe" .. i, at, -fwd, w.C3.fromRGB(110, 84, 74)) end
	local Showcase, Vfx = w.Controllers.SkillShowcase, w.Controllers.SpellVfx
	local show = Showcase.new(w.State, { })
	local function cue(kind, data) local c = { Kind = kind, Source = 1, Time = w.Now(), Data = data }; if not Showcase.cue(show, c) then Vfx.cue(c, w.State) end end
	local T0 = 0.2
	local startup = w.Simulation.SpellSchema.timing(s).Startup
	local release = T0 + startup
	local dest = origin + fwd * s.Range
	if s.Shape == "Pillars" then dest = foes[1] end
	local met = (foes[1] - origin).Magnitude / math.max(1, s.Speed) -- an Impact lands on the first foe in its way, and takes its caster there
	w.at(T0, function() cue("SpellStartup", { spell = SPELL, position = origin, release = release, sigil = nil }) end)
	local pulses, points = {}, {}
	for n = 1, s.Pulses do
		local at = release + (if s.Shape == "Pillars" then n else n - 1) * s.Delay + (if s.Shape == "Impact" then met else 1 / 60)
		local p = if s.Shape == "Pillars" then foes[(n - 1) % 2 + 1] elseif s.Shape == "Impact" then foes[1] else origin
		table.insert(points, { x = p.X, y = p.Y, z = p.Z, at = at }); table.insert(pulses, { at, p })
	end
	w.at(release, function()
		local travel = if s.Speed > 0 then (dest - origin).Magnitude / s.Speed else 0
		if s.Status.Ward then w.Entities[1].Model:SetAttribute("JadeAegisUntil", w.Now() + 30) end
		if s.Status.Teleport and s.Shape == "Self" then
			for _, p in w.Entities[1].Model:GetChildren() do p.CFrame = p.CFrame + fwd * s.Range end
		end
		cue("SpellRelease", { spell = SPELL, position = origin, destination = dest, direction = fwd, travel = travel, points = if s.Shape == "Pillars" then points else nil })
		if s.Shape == "Line" then for _, f in foes do
			w.at(release + (if s.Speed > 0 then (f - origin).Magnitude / s.Speed else 0.02), function() cue("SpellHit", { spell = SPELL, position = f, root = s.Status.Root }) end)
		end end
	end)
	if s.Shape ~= "Self" and s.Shape ~= "Line" then for _, p in pulses do
		w.at(p[1], function()
			if s.Shape == "Impact" then for _, b in w.Entities[1].Model:GetChildren() do b.CFrame = b.CFrame + p[2] - origin + V3.new(-2.4, 0, 1.6) end end
			for i, f in foes do if s.Shape ~= "Pillars" or (f - p[2]).Magnitude <= s.Radius then cue("SpellHit", { spell = SPELL, position = f, root = s.Status.Root }) end end
			cue("SpellPulse", { spell = SPELL, position = p[2], direction = fwd, range = if s.Shape == "Pillars" or s.Shape == "Impact" then s.Radius else s.Range })
		end)
	end end
	if s.Status.Heal > 0 then for _, p in pulses do -- the caster and one other are mended at each pulse
		w.at(p[1], function() cue("SpellPulse", { spell = SPELL, position = w.Entities[1].Root.Position, healed = { 1, 2 } }) end)
	end end
	return pulses[#pulses][1] + (LENGTH or 1.8)
end
