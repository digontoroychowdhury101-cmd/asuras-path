--!nonstrict
-- Skarn's arrival (SkarnArrival, SkarnScene and their hooks), offline: the switch and who sees it whole, the clip's times
-- against the camera's, every camera against his body, and the scene through the real EncounterHandoffController,
-- BossCinematics and EncounterHandoff with stubbed engine services. How it looks and sounds is judged on film, not here.
-- Run from the project root: lune run tools/test_skarn_arrival.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local Vector3, CFrame, Instance = roblox.Vector3, roblox.CFrame, roblox.Instance
local passed, failed = 0, 0
local function check(name: string, condition: any, detail: any?)
	if condition then passed += 1 else failed += 1; print("FAIL " .. name .. (if detail ~= nil then "  (" .. tostring(detail) .. ")" else "")) end
end
local function src(path: string): string return fs.readFile(path) end
local function load(path: string, env: { [string]: any }): any
	local base = { Vector3 = Vector3, CFrame = CFrame, Instance = Instance, Enum = roblox.Enum, Color3 = roblox.Color3, Vector2 = roblox.Vector2, UDim2 = roblox.UDim2,
		math = math, table = table, string = string, type = type, typeof = typeof, tostring = tostring, tonumber = tonumber, pairs = pairs,
		ipairs = ipairs, next = next, pcall = pcall, error = error, assert = assert, select = select, setmetatable = setmetatable,
		getmetatable = getmetatable, print = print, warn = function() end, require = function(m) return m end }
	for k, v in env do base[k] = v end
	return luau.load(src(path), { debugName = path, environment = base })()
end

local studio, tested = false, nil
local Arrival = load("src/shared/SkarnArrival.luau", {
	game = { GetService = function() return { IsStudio = function() return studio end } end },
	workspace = { GetAttribute = function() return tested end } })
local HandoffRules = require("../src/shared/BossHandoff")
local Stings = require("../src/shared/StingerCues")
local Sounds = require("../src/shared/WyrmSounds")
local Assets = require("../src/shared/PresentationAssets")
local InputMap = require("../src/shared/InputMap")
local T = Arrival.Times

-- 1. The switch, and who sees it whole
check("it ships switched off", Arrival.Enabled == false and not Arrival.on())
tested = true
check("the test attribute does nothing in the live game", not Arrival.on())
check("off, his entrance is the ordinary shot", Arrival.from("AzureWyrm", true, { 1 }, {}) == nil)
studio = true
check("in Studio the test attribute switches it on", Arrival.on())
check("a first visit sees it whole", Arrival.from("AzureWyrm", true, { 1 }, {}) == 0)
check("one newcomer and everybody sees it whole", Arrival.from("AzureWyrm", true, { 1, 2 }, { [1] = true }) == 0)
check("a return visit starts at the landing", Arrival.from("AzureWyrm", true, { 1 }, { [1] = true }) == Arrival.Again and Arrival.Again < T.Land)
check("without his clip, with nobody, or for another boss: the ordinary shot", Arrival.from("AzureWyrm", false, { 1 }, {}) == nil
	and Arrival.from("AzureWyrm", true, {}, {}) == nil and Arrival.from("GrandmasterShen", true, { 1 }, {}) == nil)

-- 2. The clip's times are the camera's
local py = src("tools/animation/wyrm/wyrm_arrival.py")
for name, value in T do
	check("the clip's " .. name .. " is the camera's", tonumber(string.match(string.match(py, "TIMES = (%b{})") or "", '"' .. name .. '": ([%d.]+)')) == value, value)
end
check("the shot ends inside the clip, the roar inside the shot", T.Shut < Arrival.Shot and Arrival.Shot < T.Length)
check("the boss is held past the end of his clip", HandoffRules.Blend + HandoffRules.Lead * 0.5 > T.Length - Arrival.Shot)

-- 3. The cameras. His body over the scene, from the bake (right, up, front in studs): head, tail tip and, spread, both wrists
local body = {
	{ 4.5, { 23.5, 4.2, 4 }, { -15.6, 2.6, 10.3 }, { -7.7, 8, -0.3 }, { -5.7, 9.4, -10.6 } },
	{ 6.0, { 20.1, 13, 4.4 }, { -23.2, 2.6, -1.8 }, { 5.7, 22.3, 8.8 }, { 5.9, 21.7, -15.2 } },
	{ 6.9, { 12.1, 29.4, 11.1 }, { -22, 9.2, -12.8 }, { -0.6, 8.1, 10.1 }, { 11.8, 9, -9.9 } },
	{ 7.1, { 7.8, 27.8, 16.7 }, { -15.5, 9.5, -20.7 }, { -15.2, 27.7, 6.5 }, { 14.4, 27.6, -11.9 } },
	{ 7.55, { -0.6, 11.4, 20.4 }, { -3, 2.7, -27.7 }, { -18, 6.1, -2.5 }, { 17.5, 6.5, -2 } },
}
local function place(m) return Vector3.new(m[1], m[2], -m[3]) end
local function sees(t, point, aspect)
	local cut, at, look = Arrival.view(t)
	local p = CFrame.lookAt(place(at), place(look)):PointToObjectSpace(place(point))
	local v = math.tan(math.rad(cut.Fov / 2))
	return p.Z < 0 and math.abs(p.Y / -p.Z) < v and math.abs(p.X / -p.Z) < v * aspect
end
for _, row in body do
	for i = 2, #row do check(string.format("4:3, %.2f s: point %d of him is in the picture", row[1], i - 1), sees(row[1], row[i], 4 / 3)) end
end
check("the eye keeps the middle of its close-up, 12 studs away or less by its end", (function()
	for _, e in { { 2.5, 3.7 }, { 3, 3.7 }, { 3.4, 3.6 }, { 3.75, 3.8 }, { 4, 3.8 }, { 4.2, 3.9 }, { 4.39, 4.3 } } do -- his left eye's height in the bake
		local cut, at, look = Arrival.view(e[1])
		local p = CFrame.lookAt(place(at), place(look)):PointToObjectSpace(place({ 24.35, e[2], 7 }))
		local half = math.tan(math.rad(cut.Fov / 2)) * -p.Z
		if math.abs(p.X) > 0.3 * half or math.abs(p.Y) > 0.35 * half or (e[1] > 4.3 and -p.Z > 12) then return false end
	end
	return true
end)())
check("your own shoulder does not hide him", math.abs(Arrival.Cuts[#Arrival.Cuts].From[1]) >= 2.5)
check("roaring, his head is in the picture and never nearer than 25 studs", (function()
	for t = 8.7, 10.5, 0.1 do
		local _, at = Arrival.view(t)
		if not sees(t, { 0, 9.5, 21.7 }, 4 / 3) or (place(at) - place({ 0, 9.5, 21.7 })).Magnitude < 25 then return false end
	end
	return true
end)())
for i, cut in Arrival.Cuts do
	check("cut " .. i .. " stands on the players' side of him", cut.From[3] > 0 and cut.To[3] > 0)
	check("cut " .. i .. " comes after the one before", i == 1 or cut.At > Arrival.Cuts[i - 1].At)
end
check("inside a cut nothing jumps", (function()
	for t = 0, Arrival.Shot - 0.05, 0.05 do
		local a, p, l = Arrival.view(t); local b, q, m = Arrival.view(t + 0.05)
		if a == b and ((place(p) - place(q)).Magnitude > 1.2 or (place(l) - place(m)).Magnitude > 2.5) then return false end
	end
	return true
end)())
check("reduced motion: each camera stays where it starts", (function()
	for t = 0, Arrival.Shot, 0.1 do
		local cut, at = Arrival.view(t, true)
		if (place(at) - place(cut.From)).Magnitude > 1e-6 then return false end
	end
	return true
end)())

-- 4. His sounds: real ids, in order, inside the clip, the roar on the jaw
local last = 0
for _, cue in Sounds.Cues.Arrival do
	check(cue.Key .. " has an id and its place", (Assets.Audio[cue.Key] or "") ~= "" and cue.At >= last and cue.At < T.Length, cue.At)
	last = cue.At
end
check("the roar sounds as the jaw opens", Sounds.Cues.Arrival[#Sounds.Cues.Arrival].Key == "Skarn_Roar" and last == T.Roar)
check("the entrance sting waits for the scene, and only his", Stings.boss("BossIntro", "AzureWyrm", { arrival = 0 }) == nil
	and Stings.boss("BossIntro", "AzureWyrm", {}) == "Stinger_Intro_Wyrm")

-- 5. The server's window takes the scene's length
local window = HandoffRules.window("Intro", 10, Arrival.Shot)
check("the hold is the scene's, the blend as ever", window.Lock == 10 + Arrival.Shot and window.Ends == window.Lock + HandoffRules.Blend)
check("no length: the ordinary shot", HandoffRules.window("Intro", 10).Lock == 10 + HandoffRules.Shots.Intro)
local ai = src("src/server/Services/AIService.luau")
check("the server sends where the clip starts and holds for what is left of it", string.find(ai, "arrival = arrival, shot = shot", 1, true) and string.find(ai, "Arrival.Shot - arrival", 1, true))

-- 6. The scene, through the real controller and camera step
local clock = 0
local played, scores, sent, idled = {}, 0, {}, 0
local track
local Anim = { present = function(model, action, from) if model.NoClip then return nil end; track = { IsPlaying = true, Length = T.Length, TimePosition = from, Action = action }; return track end,
	play = function(_, action) if action == "Idle" then idled += 1; track.IsPlaying = false end end }
local Audio = { play = function(key) table.insert(played, { Key = key, At = clock }); return {} end, group = function() end, preload = function() end }
local motion, toasts = 1, 0
local modules = { SkarnArrival = Arrival, StingerCues = Stings, BossAnimations = Anim, SpatialAudio = Audio, EffectsPreference = { motion = function(v) return v * motion end } }
local Players = { LocalPlayer = { GetAttribute = function() return "AzureWyrm" end } }
local fetched, serve = {}, true
local Content = { PreloadAsync = function(_, list, done) for _, a in list do table.insert(fetched, a.AnimationId); done(a.AnimationId, if serve then roblox.Enum.AssetFetchStatus.Success else roblox.Enum.AssetFetchStatus.Failure) end end }
local function services(shared) return { GetService = function(_, n) if n == "Players" then return Players end; if n == "ContentProvider" then return Content end; return { WaitForChild = function() return { Shared = shared } end } end } end
local env = { game = services({ WaitForChild = function(_, m) return m end, InputMap = InputMap }), script = { Parent = { WaitForChild = function(_, n) return n end } }, os = { clock = function() return clock end }, workspace = { GetServerTimeNow = function() return clock + 5000 end }, task = { spawn = function(f) f() end } }
env.require = function(m) return modules[m] or m end
modules.SkarnScene = load("src/client/Controllers/SkarnScene.luau", env)
modules.TwinsPresentation = "none"
modules.AnselmScene = {} -- his change has its own suite
local pillPressed
modules.UiKit = { button = function(_, _, _, press) pillPressed = press; return Instance.new("TextButton") end }
local Controller = load("src/client/Controllers/EncounterHandoffController.luau", env)
local Cinematics = load("src/client/Controllers/BossCinematics.luau", { game = { GetService = function() return {} end }, os = env.os,
	script = { Parent = { WorldStateController = { DeathblowLands = 0.28 }, PlaybackScale = { clear = function() end, request = function() end } } } })

local at = CFrame.new(-6400, 1626, -8250) * CFrame.Angles(0, math.pi, 0) -- facing the gate, south (+Z)
local function skarn()
	local model = { Parent = true, GetExtentsSize = function() return Vector3.new(50, 20, 55) end, GetAttribute = function() return nil end,
		FindFirstChildOfClass = function() return { HipHeight = 2 } end }
	local root = { CFrame = at, Position = at.Position, Size = Vector3.new(2, 2, 1), Parent = model, IsDescendantOf = function() return true end }
	return { Model = model, Root = root, Snapshot = { State = "Idle" } }
end
local entities = { [-5] = skarn() }
local own = { Root = { Position = Vector3.new(-6400, 1626, -8049) }, Snapshot = { State = "Recovery" } }
local listener
local state = { LocalId = 7, Entities = entities, Get = function(_, id) return entities[id] end, Own = function() return own end, OnCue = function(_, f) listener = f; return function() end end }
local lens = { CFrame = CFrame.new(), Focus = CFrame.new(), FieldOfView = 70 }
local camera = {}
function camera:BossShot(id, d) self.BossShotState = Cinematics.begin(lens, state, id, d, false) end
function camera:EndBossShot() self.BossShotState = nil end
local input = { SetMenu = function(self, open) self.Open = open end, Label = function() return "E" end }
local ui = { Gui = { IgnoreGuiInset = true, DisplayOrder = 10, Enabled = true, Parent = nil } }
function ui:ShowToast() toasts += 1 end
function ui:ReleaseScore() self.ScoreHeld = nil; scores += 1 end
local handoff = Controller.new(state, camera, input, ui, function(a) table.insert(sent, a) end)
local function enter(from, late, others)
	played, scores, sent, idled, clock = {}, 0, {}, 0, 100
	own.Snapshot.State = "Recovery"
	ui.ScoreHeld = true -- InterfaceController, on the same cue
	listener({ Kind = "BossIntro", Source = -5, Data = { boss = "AzureWyrm", participants = others or { 7 }, members = { -5 }, arrival = from, shot = Arrival.Shot - from,
		roar = if late then clock + 5000 - late + T.Roar - from else nil } })
end
local function run(seconds)
	for _ = 1, math.floor(seconds * 60 + 0.5) do
		clock += 1 / 60
		if track and track.IsPlaying and track.Length > 0 then track.TimePosition += 1 / 60; if track.TimePosition >= track.Length then track.IsPlaying = false end end
		if camera.BossShotState and not Cinematics.step(camera.BossShotState, state, lens) then camera.BossShotState = nil end
		handoff:Update()
	end
end
enter(0)
check("his clip plays from its start and the picture is dark", track.Action == "Arrival" and track.TimePosition == 0 and handoff.Layer:FindFirstChild("Dark") ~= nil and input.Open and not ui.Gui.Enabled)
run(1)
check("the dark lifts; the first picture is over the player's shoulder", handoff.Layer:FindFirstChild("Dark") == nil and (lens.CFrame.Position - own.Root.Position).Magnitude < 14
	and lens.CFrame.Position.Z > own.Root.Position.Z and lens.CFrame.LookVector.Z < -0.9)
input.OnCommand("Light"); input.OnCommand("Dodge")
check("keys held from the run do not end it", handoff.Active and #sent == 0)
run(2.8)
check("the close-up stands west of him, on the players' side", lens.CFrame.Position.X < -6415 and lens.CFrame.Position.Z > -8250 and lens.FieldOfView == 15)
run(4)
check("no music and no sting before the roar", scores == 0 and #played == 0 and ui.ScoreHeld)
track.TimePosition -= 1
run(0.1)
check("a clip that fell behind is put right", math.abs(track.TimePosition - 7.9) < 0.1, track.TimePosition)
run(0.6)
local sting = played[1]
check("the sting's drum lands on the roar and his music starts with it", #played == 1 and sting.Key == "Stinger_Intro_Wyrm" and scores == 1
	and math.abs(sting.At - 100 + Stings.Lead.Stinger_Intro_Wyrm - T.Roar) < 0.03, sting and sting.At)
run(2.5)
check("it ends in the player's own hands, his clip left to finish", not handoff.Active and not input.Open and ui.Gui.Enabled and #sent == 0 and idled == 0 and scores == 1)
enter(0); run(2); input.OnCommand("Interact")
check("the shown key skips: he is awake and idle at once", sent[1] == "Skip" and not handoff.Active and idled == 1 and camera.BossShotState == nil)
run(0.1); check("skipped, his sting and music come at once and never again", scores == 1 and #played == 1 and (function() run(10); return #played == 1 end)())
enter(0); run(1); pillPressed(); check("the Skip pill works", sent[1] == "Skip" and not handoff.Active)
enter(Arrival.Again)
check("a return visit starts his clip at the landing", track.TimePosition == Arrival.Again)
run(Arrival.Shot - Arrival.Again + 0.1); check("and has its roar", #played == 1 and scores == 1 and not handoff.Active)
for _, from in { 0, Arrival.Again } do for _, late in { 0.3, 1.1 } do
	enter(from, late)
	run(T.Roar - from - late + 0.05) -- the server's roar, on a screen whose cue came late
	check("a late cue: the roar still falls at the server's time, from " .. from, math.abs(track.TimePosition - T.Roar) < 0.12 and #played == 1
		and math.abs(played[1].At - 100 - math.max(T.Roar - from - late - Stings.Lead.Stinger_Intro_Wyrm, 0)) < 0.03, track.TimePosition)
	run(4)
end end
enter(0); run(1); own.Snapshot.State = "KO"; run(0.1)
check("a fall ends it", not handoff.Active and camera.BossShotState == nil)
check("fallen, no sting", #played == 0)
enter(0); track.Length = 0; run(1)
check("a clip on its way keeps the picture dark", handoff.Layer:FindFirstChild("Dark") ~= nil and (handoff.Layer.Dark.BackgroundTransparency or 0) == 0 and handoff.Active)
track.Length = T.Length; run(0.6)
check("it lifts once he lies there, and he is where the camera expects him", handoff.Layer:FindFirstChild("Dark") == nil and math.abs(track.TimePosition - 1.6) < 0.1, track.TimePosition)
input.OnCommand("Interact")
enter(0); track.Length = 0; run(1.8)
check("a clip that never comes ends the scene", sent[1] == "Skip" and not handoff.Active)
check("alone, no word about companions", toasts == 0)
entities[-5].Model.NoClip = true
enter(0); run(0.1)
check("no clip on this client: skipped at once, nobody waits", sent[1] == "Skip" and not handoff.Active and camera.BossShotState == nil and scores == 1)
check("he is heard all the same, and alone nobody is waited for", #played == 1 and played[1].Key == "Stinger_Intro_Wyrm" and toasts == 0)
enter(0, nil, { 7, 8 })
check("with friends still watching, the player is told why he stands still", toasts == 1 and #played == 1)
entities[-5] = nil
enter(0); run(0.1); check("no body on this client: the same", sent[1] == "Skip" and not handoff.Active)
entities[-5], motion = skarn(), 0.25
enter(0); run(1); local a = lens.CFrame.Position; run(1)
check("reduced motion: the lens stands still", (lens.CFrame.Position - a).Magnitude < 1e-3)

-- his clip is fetched while he sleeps, once
do
	local Scene, sleeper = modules.SkarnScene, skarn()
	local marks = { AsuraBossAwaiting = true, ["AsuraBossAnimation_" .. Arrival.Key] = "rbxassetid://5" }
	sleeper.Model.GetAttribute = function(_, n) return marks[n] end
	local near = { Entities = { sleeper } }
	studio, tested = true, true
	fetched, serve, marks.AsuraBossAwaiting = {}, false, nil
	clock += 1000; Scene.warm(near); check("awake or not yet there: nothing to fetch", #fetched == 0)
	marks.AsuraBossAwaiting = true
	clock += 0.5; Scene.warm(near); check("it looks once a second", #fetched == 0)
	clock += 1; Scene.warm(near); check("asleep, his clip is fetched", #fetched == 1 and fetched[1] == "rbxassetid://5")
	serve = true; clock += 2; Scene.warm(near); check("a fetch that failed is tried again", #fetched == 2)
	clock += 2; Scene.warm(near); check("and once it is here, never again", #fetched == 2)
	tested, fetched = nil, {}; local fresh = load("src/client/Controllers/SkarnScene.luau", env)
	clock += 2; fresh.warm(near); check("switched off, nothing is fetched", #fetched == 0)
end
-- his sounds, through the real player: a clip set forward does not empty its past into one frame
do
	local heard, sleeper = {}, skarn().Model
	local clip = { TimePosition = 0, Length = T.Length, Looped = false, WeightTarget = 1, Animation = { AnimationId = "rbxassetid://5" }, Stopped = { Once = function() end } }
	local animator = { GetPlayingAnimationTracks = function() return { clip } end }
	local body = { GetAttributes = function() return { AsuraBossAnimation_AzureWyrm_P1_Arrival = "rbxassetid://5" } end, Destroying = { Once = function() end }, FindFirstChild = function() return sleeper end,
		FindFirstChildOfClass = function() return { FindFirstChildOfClass = function() return animator end } end }
	local Sounds = load("src/shared/WyrmSounds.luau", {})
	local Step = load("src/client/Controllers/WyrmSoundPlayer.luau", { Random = { new = function() return { NextNumber = function() return 0 end } end }, script = { Parent = { SpatialAudio = { id = function() return "x" end, stop = function() end,
		play = function(key) table.insert(heard, key); return {} end } } }, game = { GetService = function() return { AsurasPath = { Shared = { WyrmSounds = Sounds } } } end } })
	Step.step(body); clip.TimePosition = 7.7; Step.step(body)
	check("leaping to the landing plays none of the seven seconds before it", #heard == 0, table.concat(heard, " "))
	for t = 7.72, 9, 1 / 60 do clip.TimePosition = t; Step.step(body) end
	check("from there he draws breath and roars", table.concat(heard, " ") == "Skarn_BreathInhale Skarn_Roar", table.concat(heard, " "))
end
check("the menu cannot open unseen during an entrance", string.find(src("src/client/Controllers/PauseMenu.luau"), "if self.Input.MenuOwners.Handoff then return true end", 1, true) ~= nil)

-- 7. Two players: one skips, the other goes
do
	local now, ends, locks = 50, nil, {}
	local who = { Fighter = { State = "Recovery" } }
	local Characters = { Now = function() return now end, GetEntity = function() return who end, Cinematic = function(id, seconds) locks[id] = seconds end }
	local Service = load("src/server/Services/EncounterHandoff.luau", { game = { GetService = function() return { WaitForChild = function() return { Shared = { BossHandoff = HandoffRules } } end } end },
		script = { Parent = { CharacterService = Characters } } })
	Service.SetHolder(function(_, t) ends = t end)
	Service.begin("AzureWyrm", "Intro", { 1, 2 }, { -5 }, Arrival.Shot)
	check("both are held for the scene, and he with them", locks[1] == Arrival.Shot + HandoffRules.Blend and locks[-5] == locks[1] and ends == 50 + locks[1])
	now = 52; Service.skip(1)
	check("one skips: he waits for the other", ends > 60)
	now = 53; Service.release(2)
	check("the other falls or leaves: he waits no longer", ends == 53 + HandoffRules.Blend and locks[-5] == HandoffRules.Blend, ends)
	Service.begin("AzureWyrm", "Intro", { 1 }, { -5 }, Arrival.Shot)
	local held = ends
	now = 54; Service.release(1)
	check("the only one leaves: nothing is shortened for nobody", ends == held)
end

print(string.format("skarn arrival: %d passed, %d failed", passed, failed))
if failed > 0 then error("skarn arrival regression failed") end
