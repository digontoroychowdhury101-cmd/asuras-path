-- Films the old and the new look of each spell and boss blow in turn, from the player's camera, in the real scene, and
-- reads frame time. tools/qa/spell_looks_take.py runs it (execute_luau on the client, TAKE set in front). It draws with
-- the shipped modules and the server's cue shapes: no cast, damage or save. A copy of the player stands in as the caster,
-- so the live game's own effects never see the test ward. It shows the effects only: cast poses are the live game's.
-- video_capture keeps about 30 seconds, hence the takes. Take 7 is the load: six foes, three casters' worth of spells at once.
local TAKE = TAKE or 1
local TAKES = {
	{ "ThunderclapPalm", "DragonsMaw", "EmberCataclysm" },
	{ "BlackflameSurge", "GraveTendrils", "FissureSlam" },
	{ "WindSlash", "GaleStep", "JadeAegis" },
	{ "AbbotDirge" },
	{ "LightningSpear", "ThunderQuickstep", "IronCharge", "MeteorPounce" },
	{ "ColossalHammer", "FeralClaws", "RidgeMaw" },
	{ "Load" },
}
local LOAD = { "BlackflameSurge", "DragonsMaw", "GraveTendrils", "AbbotDirge", "FissureSlam", "JadeAegis" }
local SECONDS = { ThunderclapPalm = 2, DragonsMaw = 2.6, EmberCataclysm = 4, BlackflameSurge = 2.4, GraveTendrils = 3.4, FissureSlam = 3.4, WindSlash = 2, GaleStep = 3,
	AbbotDirge = 5.4, JadeAegis = 4, Load = 8 } -- a boss blow gets 2.4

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
	local to = if s.Shape == "Pillars" then foes[1]:GetPivot().Position else origin + forward * s.Range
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
	if s.Shape == "Self" then return end
	if s.Shape == "Line" then
		for _, m in foes do
			local at = m:GetPivot().Position
			task.delay(if s.Speed > 0 then (at - origin).Magnitude / s.Speed else 0, cue, "SpellHit", { spell = id, position = at, root = s.Status.Root })
		end
		return
	end
	for n = 1, s.Pulses do
		task.delay((if s.Shape == "Pillars" then n else n - 1) * s.Delay, function()
			local at = if s.Shape == "Pillars" then foes[(n - 1) % 2 + 1]:GetPivot().Position else origin
			for _, m in foes do
				local p = m:GetPivot().Position
				if s.Shape ~= "Pillars" or (p - at).Magnitude <= s.Radius then cue("SpellHit", { spell = id, position = p, root = s.Status.Root }) end
			end
			cue("SpellPulse", { spell = id, position = at, direction = forward, range = if s.Shape == "Pillars" then s.Radius else s.Range })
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

local hammer, new = workspace:GetAttribute("AsuraHammerImpact"), workspace:GetAttribute("AsuraNewSpellLooks")
local frames, worst, cpu, gpu = 0, 0, 0, 0
local function clear_() frames, worst, cpu, gpu = 0, 0, 0, 0 end
local meter = Run.Heartbeat:Connect(function(dt)
	frames += 1; worst = math.max(worst, dt); cpu += Stats.RenderCPUFrameTime * 1000; gpu += Stats.RenderGPUFrameTime * 1000
end)
local lines = {}
local function read(name: string, start: number)
	local n = math.max(1, frames)
	table.insert(lines, string.format("%s: fps %.0f, worst frame %.0f ms, render cpu %.2f ms, gpu %.2f ms", name, frames / (os.clock() - start), worst * 1000, cpu / n, gpu / n))
end
local ok, err = pcall(function()
	workspace:SetAttribute("AsuraHammerImpact", true)
	label.Text = "NO EFFECT"
	task.wait(0.5)
	clear_()
	local still = os.clock()
	task.wait(1.5)
	read("no effect", still)
	for _, id in TAKES[TAKE] do
		for _, fresh in { false, true } do
			workspace:SetAttribute("AsuraNewSpellLooks", fresh)
			label.Text = id .. (if fresh then "   NEW" else "   OLD")
			if TAKE == 7 then task.wait(0.6) end -- the first look at the switch fetches its pictures
			clear_()
			local start = os.clock()
			if id == "Load" then
				for n, spell in LOAD do task.delay((n - 1) * 0.35, cast, spell) end
				for n, move in { "IronCharge", "MeteorPounce" } do task.delay(1 + n, blow, move) end
			elseif not SECONDS[id] then blow(id) else cast(id) end
			task.wait(math.max(0.5, (SECONDS[id] or 2.4) - (os.clock() - start)))
			read(id .. (if fresh then " new" else " old"), start)
			hero:SetAttribute("JadeAegisUntil", nil)
		end
	end
end)
-- leave the session as it was found
meter:Disconnect()
Run:UnbindFromRenderStep("SpellLooksFilm")
workspace:SetAttribute("AsuraHammerImpact", hammer); workspace:SetAttribute("AsuraNewSpellLooks", new)
Showcase.destroy(show); gui:Destroy()
hero:Destroy()
for _, m in foes do m:Destroy() end
for x, t in shown do (x :: any).Transparency = t end
return "take " .. TAKE .. (if ok then " done" else " FAILED: " .. tostring(err)) .. string.format(", clear way %.0f studs\n", clear) .. table.concat(lines, "\n")
