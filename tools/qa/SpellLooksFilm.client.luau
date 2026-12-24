-- Films the old and the new look of each spell and boss blow in turn, from the player's camera, in the real scene, and
-- reads frame time. tools/qa/spell_looks_take.py runs it (execute_luau on the client, TAKE set in front). It draws with
-- the shipped modules and the server's cue shapes: no cast, damage or save. A copy of the player stands in as the caster,
-- so the live game's own effects never see the test ward. It shows the effects only: cast poses are the live game's.
-- video_capture keeps about 30 seconds, hence the takes. Take 7 is the load: six foes, three casters' worth of spells at once.
-- Take 8 is whole boss attacks: the warning, the blow and the wave. Take 9 is how blows land: cuts, a block, a parry, a foe's
-- ground blow, a boss's rage. Take 10 is Skarn's dive, wing sweep and return; take 11 is Wu's singularity and ritual.
-- Takes 12 to 15 are the two great spells, each too long to share a take: old, then new, with their own camera.
-- Take 16 is weapon swings along their real blade paths (only the blade moves; the body is a stand-in). Take 17 is the small new
-- looks one after another: a bullet jump, a dead foe's essence, a finisher, a change of form, torn cloth, a snatch, a body on fire.
-- Take 18 is what a body shows of its own state: a foe noticing, out of breath, a broken stance, a fall, health taken back, a dodge.
-- Take 19 is the weapon arts that are no spell, each with its wind-up. Takes 20 and 21 are the boss wave. Take 22 is the healing spell.
local TAKE = TAKE or 1
local TAKES = {
	{ "ThunderclapPalm", "DragonsMaw", "EmberCataclysm" },
	{ "BlackflameSurge", "GraveTendrils", "FissureSlam" },
	{ "WindSlash", "GaleStep", "JadeAegis" },
	{ "AbbotDirge", "HeavenlyLightningSpear", "Thunderfall" },
	{ "LightningSpear", "ThunderQuickstep", "IronCharge", "MeteorPounce" },
	{ "ColossalHammer", "FeralClaws", "RidgeMaw" },
	{ "Load" },
	{ "warn HesitantMoon", "warn LightningSpear", "warn RidgeMaw", "warn ColossalHammer" },
	{ "hit light", "hit heavy", "hit block", "hit guard broken", "hit parry", "hit ground", "hit rage", "hit deathblow" },
	{ "own Orbit", "own WingSweep", "own Arrival" },
	{ "own StarlessSingularity", "own BloodflameRitual" },
	{ "CelestialSupernova", Only = false }, { "CelestialSupernova", Only = true },
	{ "BlazingSunAwakening", Only = false }, { "BlazingSunAwakening", Only = true },
	{ "swing Jian_L1", "swing Dao_L1", "swing Jian_Heavy", "swing Guandao_Heavy", "swing TwinDaggers_L2" },
	{ "hit launch", "hit dodge", "hit essence", "hit finisher", "hit turning", "hit tatters", "hit snatch", "hit rift", "hit bleed", "hit burning", Only = true },
	{ "hit notice", "hit winded", "hit opened", "hit fallen", "hit rally", "hit slip", "hit LevelUp", "hit MaterialFound", Only = true },
	{ "art Jian", "art Dao", "art Guandao", "art TwinDaggers", "art ChainScythe", "art Odachi", "art Unarmed", "art Catalyst", "art IronBullMaul", Only = true },
	{ "wave ColossalHammer", "wave BloodWave", "wave WorldTremor" }, -- every boss's shock wave: on stone,
	{ "wave ColossalHammer", "wave BloodWave", "wave WorldTremor" }, -- and again on grass (the runner walks there first)
	{ "SutraOfMending" },
} :: { any }
local SWITCHES = { "AsuraNewSpellLooks", "AsuraHammerImpact", "AsuraNewWarnings", "AsuraNewHitLooks", "AsuraNewSkyLooks", "AsuraNewSwingLooks" }
local LOAD = { "BlackflameSurge", "DragonsMaw", "GraveTendrils", "AbbotDirge", "FissureSlam", "JadeAegis" }
local SECONDS = { ThunderclapPalm = 2, DragonsMaw = 2.6, EmberCataclysm = 4, BlackflameSurge = 2.4, GraveTendrils = 3.4, FissureSlam = 3.4, WindSlash = 2, GaleStep = 3,
	AbbotDirge = 5.4, JadeAegis = 4, SutraOfMending = 5.2, Load = 8, HeavenlyLightningSpear = 3, Thunderfall = 3.6, CelestialSupernova = 13, BlazingSunAwakening = 15.5, ["hit burning"] = 4, ["hit winded"] = 2.4, ["hit opened"] = 3.2, ["hit fallen"] = 2, ["hit deathblow"] = 2, ["hit LevelUp"] = 2.2, ["warn ColossalHammer"] = 4.6 } -- a boss blow gets 2.4, a warning 2.8, a hit 1.3

local Stats = game:GetService("Stats")
local Players, Run, Storage = game:GetService("Players"), game:GetService("RunService"), game:GetService("ReplicatedStorage")
local player = Players.LocalPlayer
local controllers = player.PlayerScripts:FindFirstChild("FilmControllers", true) or player.PlayerScripts:FindFirstChild("Controllers", true)
local Showcase, Vfx = require(controllers.SkillShowcase), require(controllers.SpellVfx)
local Impacts = require(controllers.BossImpacts)
local Schema = require(Storage.AsurasPath.Simulation.SpellSchema)
local char = player.Character
local root = char.HumanoidRootPart
local origin = root.Position
-- face the clearest way: 36 studs with nothing standing in it, and room for the camera behind
local forward, clear = (root.CFrame.LookVector * Vector3.new(1, 0, 1)).Unit, -1
local look = RaycastParams.new()
look.FilterDescendantsInstances = { char }
for n = 0, 15 do
	local way = CFrame.Angles(0, n * math.pi / 8, 0).LookVector
	local far = math.huge
	for _, up in { 0, 2.5 } do
		local hit = workspace:Raycast(origin + Vector3.new(0, up, 0), way * 36, look)
		far = math.min(far, if hit then hit.Distance else 36)
	end
	local behind = workspace:Raycast(origin + Vector3.new(0, 2.5, 0), way * -16, look)
	if behind then far *= 0.5 end
	if far > clear then forward, clear = way, far end
end
-- The game's own camera, distance, height and lens untouched, swung round the player to look that way.
local camera, swing = workspace.CurrentCamera, nil :: number?
Run:BindToRenderStep("SpellLooksFilm", Enum.RenderPriority.Camera.Value + 3, function()
	local c = camera.CFrame
	swing = swing or math.atan2(-forward.X, -forward.Z) - math.atan2(-c.LookVector.X, -c.LookVector.Z)
	camera.CFrame = CFrame.new(origin) * CFrame.Angles(0, swing :: number, 0) * CFrame.new(-origin) * c
end)

char.Archivable = true
local function body(at: Vector3, facing: Vector3): Model
	local m = char:Clone()
	for _, x in m:GetDescendants() do
		if x:IsA("LuaSourceContainer") then x:Destroy() elseif x:IsA("BasePart") then x.Anchored, x.CanCollide = true, false end
	end
	m.Name = "FilmBody"
	m:PivotTo(CFrame.lookAt(at, at + facing))
	m.Parent = workspace
	return m
end
local side = forward:Cross(Vector3.yAxis)
local hero = body(origin, forward)
local foes = { body(origin + forward * 12, -forward), body(origin + forward * 14 + side * 5, -forward) }
if TAKE == 7 then
	for n = 1, 4 do table.insert(foes, body(origin + forward * (9 + n * 3) + side * (if n % 2 == 0 then 1 else -1) * (3 + n), -forward)) end
end
local shown: { [Instance]: number } = {} -- the real player steps out of sight for the take
for _, x in char:GetDescendants() do
	if x:IsA("BasePart") or x:IsA("Decal") then shown[x] = (x :: any).Transparency; (x :: any).Transparency = 1 end
end
local entities = { [1] = { Id = 1, Model = hero, Root = hero.HumanoidRootPart, Humanoid = hero:FindFirstChildOfClass("Humanoid"), Snapshot = {}, Fighter = {} } }
for i, m in foes do entities[i + 1] = { Id = i + 1, Model = m, Root = m.HumanoidRootPart, Humanoid = m:FindFirstChildOfClass("Humanoid"), Snapshot = {}, Fighter = {} } end
local state = { LocalId = 1, Entities = entities, Get = function(_, id) return entities[id] end, Own = function() return entities[1] end, OnCue = function() return function() end end }
local show = Showcase.new(state, nil)

local gui = Instance.new("ScreenGui")
gui.Name, gui.DisplayOrder, gui.Parent = "SpellLooksFilm", 100, player.PlayerGui
local label = Instance.new("TextLabel")
label.Size, label.Position, label.BackgroundTransparency = UDim2.new(1, 0, 0, 40), UDim2.new(0, 0, 0.08, 0), 1
label.TextSize, label.TextColor3, label.TextStrokeTransparency, label.Font, label.Parent = 30, Color3.new(1, 1, 1), 0.4, Enum.Font.GothamMedium, gui

local now = function() return workspace:GetServerTimeNow() end
local function cue(kind: string, data: any)
	local c = { Kind = kind, Source = 1, Time = now(), Data = data }
	if not Showcase.cue(show, c) then Vfx.cue(c, state) end
end
local function cast(id: string)
	local s = Schema.get(id)
	local startup = Schema.timing(s).Startup
	cue("SpellStartup", { spell = id, position = origin, release = now() + startup })
	task.wait(startup)
	local to = if s.Shape == "Pillars" then foes[1]:GetPivot().Position elseif s.Shape == "Column" then origin - Vector3.new(0, 3, 0) else origin + forward * s.Range
	local points = {}
	if s.Shape == "Pillars" then for n = 1, s.Pulses do
		local p = foes[(n - 1) % 2 + 1]:GetPivot().Position
		table.insert(points, { x = p.X, y = p.Y, z = p.Z, at = now() + n * s.Delay })
	end end
	if s.Status.Ward then hero:SetAttribute("JadeAegisUntil", now() + 30) end
	if s.Status.Teleport and s.Shape == "Self" then
		hero:PivotTo(hero:GetPivot() + (to - origin))
		task.delay(2.4, function() if hero.Parent then hero:PivotTo(CFrame.lookAt(origin, origin + forward)) end end)
	end
	cue("SpellRelease", { spell = id, position = origin, destination = to, direction = forward, travel = if s.Speed > 0 then (to - origin).Magnitude / s.Speed else 0,
		points = if s.Shape == "Pillars" then points else nil })
	if s.Shape == "Self" then
		if s.Status.Heal > 0 then for n = 1, s.Pulses do -- the caster and the nearest other are mended at each
			task.delay((n - 1) * s.Delay, cue, "SpellPulse", { spell = id, position = origin, range = s.Radius, healed = { 1, 2 } })
		end end
		return
	end
	if s.Shape == "Line" then
		for _, m in foes do
			local at = m:GetPivot().Position
			task.delay(if s.Speed > 0 then (at - origin).Magnitude / s.Speed else 0, cue, "SpellHit", { spell = id, position = at, root = s.Status.Root })
		end
		return
	end
	if s.Shape == "Impact" then -- it takes the first foe it meets, and the caster arrives with it
		local spot = foes[1]:GetPivot().Position
		task.delay((spot - origin).Magnitude / s.Speed, function()
			hero:PivotTo(CFrame.lookAt(spot - forward * 3, spot))
			for _, m in foes do cue("SpellHit", { spell = id, position = m:GetPivot().Position, root = 0 }) end
			cue("SpellPulse", { spell = id, position = spot, direction = forward, range = s.Radius })
			task.wait(2)
			if hero.Parent then hero:PivotTo(CFrame.lookAt(origin, origin + forward)) end
		end)
		return
	end
	for n = 1, s.Pulses do
		task.delay((if s.Shape == "Pillars" then n else n - 1) * s.Delay, function()
			local at = if s.Shape == "Pillars" then foes[(n - 1) % 2 + 1]:GetPivot().Position else origin
			for _, m in foes do
				local p = m:GetPivot().Position
				if s.Shape ~= "Pillars" or (p - at).Magnitude <= s.Radius then cue("SpellHit", { spell = id, position = p, root = s.Status.Root }) end
			end
			cue("SpellPulse", { spell = id, position = at, direction = forward, range = if s.Shape == "Pillars" or s.Shape == "Column" then s.Radius else s.Range })
		end)
	end
end
local function blow(id: string)
	local far = origin + forward * 34
	local near = foes[1]:GetPivot().Position -- his claws and jaws are cued from where he stands
	local at = if id == "FeralClaws" or id == "RidgeMaw" then near else origin + forward * (if id == "MeteorPounce" or id == "ColossalHammer" then 24 else 12)
	local hazard = id == "MeteorPounce" or id == "ColossalHammer"
	Impacts.cue({ Kind = if hazard then "BossHazard" else "BossStrike", Source = 2, Time = now(),
		Data = { move = id, x = at.X, y = origin.Y - 3, z = at.Z, ox = if hazard then nil else far.X, oz = if hazard then nil else far.Z, radius = ({ MeteorPounce = 32, FeralClaws = 18, RidgeMaw = 13 } :: any)[id] or 26 } }, state)
end

-- One whole boss attack, as the server cues it: the warning, then the blow, and for the hammer the wave it sends out.
local function attack(id: string)
	local Boss, spec = require(controllers.BossEffects), nil :: any
	for _, list in require(Storage.AsurasPath.Shared.BossAttackCatalog) :: any do
		if type(list) == "table" then for _, a in list do if type(a) == "table" and a.Id == id then spec = a end end end
	end
	local wind, stands = 1.5, foes[1]:GetPivot().Position
	local at = if spec.Kind == "PerilousThrust" then origin else stands
	local data = { move = id, kind = spec.Kind, element = spec.Element, motion = spec.Motion, radius = spec.Radius, impact = now() + wind, x = at.X, y = origin.Y - 3, z = at.Z, ox = stands.X, oz = stands.Z } :: any
	if spec.Kind == "PerilousCut" or spec.Kind == "PerilousSweep" or spec.Kind == "PerilousGrab" then -- measured from his feet, as the server sends it
		data.cx, data.cz, data.yaw, data.arc = stands.X, stands.Z, math.atan2(-forward.X, -forward.Z), spec.Arc or (if spec.Kind == "PerilousCut" then 150 else nil)
	end
	Boss.cue({ Kind = "Telegraph", Source = 2, Time = now(), Data = data }, state)
	task.wait(wind)
	blow(id)
	if spec.Kind == "Shockwave" then
		Boss.cue({ Kind = "BossHazard", Source = 2, Time = now(), Data = { move = id, kind = spec.Kind, element = spec.Element, start = now(), radius = spec.Radius, speed = spec.Speed or 36, x = stands.X, y = origin.Y - 3, z = stands.Z } }, state)
	end
end
-- Skarn and Wu draw their own moves: { module, radius, arc, the warning's seconds, the hazard's }, by the server's cues.
local OWN: { [string]: { any } } = {
	Orbit = { "WyrmEffects", 24, 360, 1.3, 0 }, WingSweep = { "WyrmEffects", 45, 120, 1.15, 0 }, Arrival = { "WyrmEffects", 14, 360, 1, 0 },
	StarlessSingularity = { "WuEffects", 32, 360, 1.8, 1.8 }, BloodflameRitual = { "WuEffects", 130, 360, 2.5, 1.6 },
}
local areas: { [any]: number } = {}
local function own(id: string)
	local module, radius, arc, wind, lasts = table.unpack(OWN[id])
	local stands, entity = foes[1]:GetPivot().Position, { Model = foes[1], Root = foes[1].PrimaryPart }
	local at = Vector3.new(stands.X, origin.Y - 3, stands.Z)
	local function cue(kind: string, stage: string?, lasting: number)
		require(controllers[module]).cue({ Kind = kind, Source = 2, Time = now(), Data = { move = id, stage = stage, radius = radius, arc = arc, impact = now() + lasting, start = now(),
			duration = lasting, fx = -forward.X, fz = -forward.Z, x = at.X, y = at.Y, z = at.Z, ax = at.X, az = at.Z, ox = at.X, oy = at.Y, oz = at.Z } },
			at, entity, nil, function(part: any, owner: number) if part then areas[part] = owner end end, areas)
	end
	if module == "WuEffects" then
		cue("Telegraph", nil, wind); task.wait(wind); cue("BossHazard", nil, lasts)
	elseif id == "Arrival" then
		cue("BossTeleport", "warn", wind); task.wait(wind); cue("BossTeleport", "arrive", 0)
	else
		cue("BossHazard", "mark", wind); task.wait(wind); cue("BossHazard", "strike", 0)
	end
end
-- How a blow lands, by the calls SanguineDispatch and GameFeelController make.
local folder = Instance.new("Folder")
folder.Name, folder.Parent = "FilmHits", workspace
local ctx: any, feel: any = nil, nil
local function land(what: string, fresh: boolean)
	local Combat, Magic, Hits, Surfaces = require(controllers.SanguineCombat), require(controllers.SanguineMagic), require(controllers.HitLooks), require(controllers.CombatSurfaces)
	ctx = ctx or require(controllers.SanguineRuntime).new(folder)
	feel = feel or require(controllers.CombatVfx).new(folder)
	local foe = foes[1]:GetPivot().Position
	local theirs, mine = foe - forward * 1.2 + Vector3.new(0, 1, 0), origin + forward * 2 + Vector3.new(0, 1, 0) + side * 0.6
	local orange = Color3.fromRGB(237, 93, 44)
	if what == "light" then Combat.hit(ctx, theirs, false, false, forward)
	elseif what == "heavy" then Combat.hit(ctx, theirs, true, false, forward)
	elseif what == "block" then Combat.hit(ctx, mine, false, true, -forward)
	elseif what == "guard broken" then Combat.hit(ctx, mine, true, true, -forward)
	elseif what == "parry" then
		Combat.parry(ctx, mine, -forward)
		if not fresh then feel:ring(mine, -forward, Color3.fromRGB(255, 200, 105), 4) end
	elseif what == "deathblow" then Combat.deathblow(ctx, theirs, forward)
	elseif what == "rage" then Magic.phase(ctx, foe - Vector3.new(0, 3, 0), 9)
	elseif what == "launch" then Hits.launch(folder, origin - Vector3.new(0, 2.8, 0), forward)
	elseif what == "dodge" then Hits.launch(folder, origin - Vector3.new(0, 2.8, 0), side, true)
	elseif what == "bleed" then Hits.bleed(folder, foe + Vector3.new(0, 1, 0), side)
	elseif what == "rift" then -- as at Hester's blink: it splits for half a second where she will stand, then she steps out
		Hits.rift(folder, foe, 12, Color3.fromRGB(139, 61, 255), 0.5, true)
		task.delay(0.5, function() Hits.rift(folder, foe, 12, Color3.fromRGB(139, 61, 255), 0.42, false) end)
	elseif what == "essence" then Hits.essence(folder, foe - Vector3.new(0, 1, 0), Color3.fromRGB(255, 200, 110))
	elseif what == "finisher" then Hits.finisher(folder, foe, 17)
	elseif what == "turning" then Hits.turning(folder, foe - Vector3.new(0, 2.8, 0), 12, Color3.fromRGB(150, 60, 200))
	elseif what == "tatters" then Hits.tatters(folder, foe + Vector3.new(0, 1, 0), { Color3.fromRGB(60, 22, 26), Color3.fromRGB(120, 100, 84), Color3.fromRGB(30, 28, 34) }, Color3.fromRGB(214, 40, 44))
	elseif what == "snatch" then Hits.snatch(folder, theirs, Color3.fromRGB(235, 40, 36))
	elseif what == "notice" then Hits.notice(folder, foes[1], foes[1].HumanoidRootPart)
	elseif what == "winded" then Hits.winded(folder, hero, hero.HumanoidRootPart)
	elseif what == "opened" then Hits.opened(folder, foes[1], foes[1].HumanoidRootPart, 2.5, function() return true end)
	elseif what == "fallen" then Hits.fallen(folder, foes[1].HumanoidRootPart)
	elseif what == "rally" then Hits.rally(folder, theirs, hero.HumanoidRootPart)
	elseif Hits.gains(what) then Hits.gained(folder, what, hero.HumanoidRootPart, function() end)
	elseif what == "slip" then
		Hits.launch(folder, origin - Vector3.new(0, 2.8, 0), side, true)
		Hits.slip(folder, hero, hero.HumanoidRootPart, 0.2)
	elseif what == "burning" then
		foes[1]:SetAttribute("BurnUntil", now() + 3)
		foes[1]:SetAttribute("BurnStacks", 3)
		Hits.burns(state, entities[1], 200)
	elseif fresh then Hits.ground(folder, foe - Vector3.new(0, 3, 0), -forward, 12)
	else
		feel:ring(foe - Vector3.new(0, 2.8, 0), Vector3.yAxis, orange, 12)
		Surfaces.rupture(folder, foe - Vector3.new(0, 3, 0), -forward, orange)
		Magic.impact(ctx, foe - Vector3.new(0, 2.8, 0), 12)
	end
end

-- One swing, drawn by the game's own trail code from the blade's baked path. A plain bar stands in for the weapon.
local Paths = require(Storage.AsurasPath.Shared.StrikeTrajectories)
local trails: any, swinging: any = nil, nil
local blade = Instance.new("Part")
blade.Name, blade.Anchored, blade.CanCollide, blade.CanQuery, blade.Transparency = "FilmBlade", true, false, false, 1
blade.Color, blade.Material, blade.Parent = Color3.fromRGB(150, 154, 160), Enum.Material.Metal, folder
local function swing(move: string)
	local Combat, weapons = require(controllers.SanguineCombat), require(Storage.AsurasPath.Simulation.WeaponSchema)
	ctx = ctx or require(controllers.SanguineRuntime).new(folder)
	if not trails then
		trails = require(controllers.WeaponTrails).new(state)
		trails.Animations = { Swing = function(_, model: Model)
			if model == hero and swinging then return swinging.Data, os.clock() - swinging.At, swinging.Key, swinging.Move end
			return nil, 0, "", nil
		end }
	end
	local data = Paths.forMove(move)
	swinging = { Data = data, At = os.clock(), Key = move .. "#" .. os.clock(), Move = move }
	task.delay(data.ClipContact, function() Combat.slash(ctx, hero.HumanoidRootPart, weapons.findMove(weapons.Weapons[string.split(move, "_")[1]], move)) end)
end
local function follow(dt: number)
	if not swinging or not trails then return end
	local d = swinging.Data
	local k = math.clamp((os.clock() - swinging.At - d.ClipContact) / math.max(d.ClipActiveEnd - d.ClipContact, 1e-3), 0, 1)
	local hx, hy, hz, tx, ty, tz = Paths.segment(d, k, 0, 1)
	local at = hero.HumanoidRootPart.CFrame
	local hilt, tip = at:PointToWorldSpace(Vector3.new(hx, hy, hz)), at:PointToWorldSpace(Vector3.new(tx, ty, tz))
	blade.Transparency, blade.Size, blade.CFrame = 0, Vector3.new(0.12, 0.28, (tip - hilt).Magnitude), CFrame.lookAt((hilt + tip) / 2, tip)
	trails:Update(dt)
end

-- One weapon art with its wind-up, at the schema's own times.
local function art(weapon: string)
	local move = require(Storage.AsurasPath.Simulation.WeaponSchema).Weapons[weapon].WeaponArt
	require(controllers.ArtLooks).strike(folder, weapon, hero, hero.HumanoidRootPart, forward, move.Reach, move.Startup / 60, move.Active / 60, function() return true end, function() end, function() end)
end

local was = {}
for _, switch in SWITCHES do was[switch] = workspace:GetAttribute(switch) end
local frames, worst, cpu, gpu = 0, 0, 0, 0
local function clear_() frames, worst, cpu, gpu = 0, 0, 0, 0 end
local meter = Run.Heartbeat:Connect(function(dt)
	if ctx then ctx:Update(dt) end
	follow(dt)
	local lift = hero.HumanoidRootPart:FindFirstChildOfClass("AlignPosition") -- the stand-in is anchored: carry it where the spell lifts its caster
	if lift then hero:PivotTo(CFrame.lookAt(lift.Position, lift.Position + forward)) end
	frames += 1; worst = math.max(worst, dt); cpu += Stats.RenderCPUFrameTime * 1000; gpu += Stats.RenderGPUFrameTime * 1000
end)
-- Every strip and spark a look adds: a third of the way in, how many of them the camera can really see.
local pieces: { Instance } = {}
local newborn = workspace.DescendantAdded:Connect(function(x) if x:IsA("Beam") or x:IsA("ParticleEmitter") or x:IsA("Trail") then table.insert(pieces, x) end end)
local sight = RaycastParams.new()
sight.FilterDescendantsInstances = { char, hero, folder, table.unpack(foes) }
local function seen(): (string, number)
	local eye, size, drawn, inside = camera.CFrame.Position, camera.ViewportSize, 0, 0
	for n = 1, #pieces, math.max(1, #pieces // 60) do
		local x = pieces[n] :: any
		local at = if x:IsA("ParticleEmitter") then x.Parent else x.Attachment0
		if at and at:IsDescendantOf(workspace) then
			drawn += 1
			local spot = if at:IsA("Attachment") then at.WorldPosition elseif at:IsA("BasePart") then at.Position else origin
			local p, on = camera:WorldToViewportPoint(spot)
			local wall = workspace:Raycast(eye, (spot - eye) * 0.95, sight)
			if on and p.Y > 0 and p.Y < size.Y and not (wall and wall.Instance.Transparency < 0.5) then inside += 1 end
		end
	end
	return string.format("%d of %d pieces in view", inside, drawn), inside
end
local lines = {}
local function read(name: string, start: number)
	local n = math.max(1, frames)
	table.insert(lines, string.format("%s: fps %.0f, worst frame %.0f ms, render cpu %.2f ms, gpu %.2f ms", name, frames / (os.clock() - start), worst * 1000, cpu / n, gpu / n))
end
local ok, err = pcall(function()
	label.Text = "NO EFFECT"
	if PROVE then -- the runner takes its picture without an effect first, then says go
		workspace:SetAttribute("FilmGo", nil)
		workspace:SetAttribute("FilmReady", true)
		local till = os.clock() + 40
		repeat task.wait(0.05) until workspace:GetAttribute("FilmGo") or os.clock() > till
		workspace:SetAttribute("FilmReady", nil)
	end
	task.wait(0.5)
	clear_()
	local still = os.clock()
	task.wait(1.5)
	read("no effect", still)
	local list = TAKES[TAKE]
	if PROVE then -- one look, the take's longest, so there is time for a picture of it
		table.sort(list, function(a, b) return (SECONDS[a] or 1.3) > (SECONDS[b] or 1.3) end)
		list = { list[1], Only = if list.Only == nil then true else list.Only }
	end
	for _, id in ipairs(list) do -- a take also carries Only, which plain iteration would hand out as a move
		for _, fresh in if list.Only == nil then { false, true } else { list.Only } do
			for _, switch in SWITCHES do workspace:SetAttribute(switch, fresh) end
			workspace:SetAttribute("AsuraHammerImpact", true)
			label.Text = id .. (if fresh then "   NEW" else "   OLD")
			if TAKE == 7 then task.wait(0.6) end -- the first look at the switch fetches its pictures
			clear_()
			table.clear(pieces)
			local start = os.clock()
			local length = SECONDS[id] or (if string.sub(id, 1, 4) == "hit " or string.sub(id, 1, 6) == "swing " then 1.3 elseif string.sub(id, 1, 5) == "warn " then 2.8 elseif string.sub(id, 1, 5) == "wave " then 4.2 elseif string.sub(id, 1, 4) == "own " then 3.9 else 2.4)
			local view, best = "NOTHING IN VIEW", 0
			for _, part in { 0.15, 0.3, 0.45, 0.6, 0.75 } do
				task.delay(length * part, function()
					local text, inside = seen()
					if inside > best then view, best = text, inside end
				end)
			end
			if id == "Load" then
				for n, spell in LOAD do task.delay((n - 1) * 0.35, cast, spell) end
				for n, move in { "IronCharge", "MeteorPounce" } do task.delay(1 + n, blow, move) end
			elseif string.sub(id, 1, 5) == "warn " or string.sub(id, 1, 5) == "wave " then attack(string.sub(id, 6))
			elseif string.sub(id, 1, 4) == "hit " then land(string.sub(id, 5), fresh)
			elseif string.sub(id, 1, 4) == "own " then own(string.sub(id, 5))
			elseif string.sub(id, 1, 6) == "swing " then swing(string.sub(id, 7))
			elseif string.sub(id, 1, 4) == "art " then art(string.sub(id, 5))
			elseif not SECONDS[id] then blow(id) else cast(id) end
			task.wait(math.max(0.5, length - (os.clock() - start)))
			read(id .. (if fresh then " new" else " old") .. " (" .. view .. ")", start)
			hero:SetAttribute("JadeAegisUntil", nil)
		end
	end
end)
-- leave the session as it was found
meter:Disconnect(); newborn:Disconnect()
Run:UnbindFromRenderStep("SpellLooksFilm")
for _, switch in SWITCHES do workspace:SetAttribute(switch, was[switch]) end
Showcase.destroy(show); gui:Destroy()
if ctx then ctx:Destroy() end
if trails and trails.Folder then trails.Folder:Destroy() end
folder:Destroy()
hero:Destroy()
for _, m in foes do m:Destroy() end
for x, t in shown do (x :: any).Transparency = t end
return "take " .. TAKE .. (if ok then " done" else " FAILED: " .. tostring(err)) .. string.format(", clear way %.0f studs\n", clear) .. table.concat(lines, "\n")
