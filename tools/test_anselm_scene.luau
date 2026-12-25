--!nonstrict
-- The player's side of Anselm's long change (AnselmScenes' marks, AnselmScene and its hooks), offline: the real EncounterHandoffController,
-- BossCinematics and AnselmScene on stubbed engine services. Where the lens stands, that it never jumps inside a shot, what is heard when,
-- and what a skip, a fall or a missing body leaves behind. How it looks is judged on film, not here.
-- Run: python3 tools/lune_compat.py tools/test_anselm_scene.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local Vector3, CFrame, Instance = roblox.Vector3, roblox.CFrame, roblox.Instance
local passed, failed = 0, 0
local function check(name, ok, detail) if ok then passed += 1 else failed += 1; print("FAIL " .. name .. (if detail ~= nil then "  (" .. tostring(detail) .. ")" else "")) end end
local function load(path, env)
	local base = { Vector3 = Vector3, CFrame = CFrame, Instance = Instance, Enum = roblox.Enum, Color3 = roblox.Color3, Vector2 = roblox.Vector2, UDim2 = roblox.UDim2,
		math = math, table = table, string = string, type = type, typeof = typeof, tostring = tostring, tonumber = tonumber, pairs = pairs, ipairs = ipairs,
		next = next, pcall = pcall, error = error, assert = assert, select = select, setmetatable = setmetatable, getmetatable = getmetatable, print = print, warn = function() end }
	for k, v in env do base[k] = v end
	return luau.load(fs.readFile(path), { debugName = path, environment = base })()
end
local Scenes = load("src/shared/AnselmScenes.luau", {})
local Change = Scenes.Change
local Stings = require("../src/shared/StingerCues")
local Voices = require("../src/shared/BossVoiceCues")
local Assets = require("../src/shared/PresentationAssets")
local InputMap = require("../src/shared/InputMap")

-- 1. The timetable and what plays when
check("the body changes while the lens is high, before the cut to him", Change.Body > 5 and Change.Body < Change.Shots[2][1].At)
check("he speaks standing, and is done before the fight goes on", Change.Words > Change.Shots[2][2].At and Change.Words + 2.5 < Change.Fight and Change.Fight < Change.Length)
check("the last mark is the end of the hold", Change.Shots[2][#Change.Shots[2]].At == Change.Length)
check("his line and his sting are uploaded", (Assets.Audio.Voice_Anselm_Phase or "") ~= "" and (Assets.Audio.Stinger_Phase_Shen or "") ~= "" and Voices.Cues.GrandmasterShen.Phase[1] == "Voice_Anselm_Phase")
check("the ordinary change still has its sting, the long one waits", Stings.boss("BossPhase", "GrandmasterShen", {}) == "Stinger_Phase_Shen" and Stings.boss("BossPhase", "GrandmasterShen", { scene = Change.Id }) == nil)

-- 2. The scene, through the real controller and camera step
local clock, server = 0, 5000
local played, ducks, sent, toasts, shown, score = {}, {}, {}, {}, 0, nil
local Audio = { play = function(key) table.insert(played, { Key = key, At = clock }); return {} end, group = function() end, preload = function() end }
local motion = 1
local modules = { Overworld = { shenLake = function() return { Arena = { Center = { X = -2, Y = 20, Z = 442 } } } end }, AnselmScenes = Scenes, StingerCues = Stings, SpatialAudio = Audio, EffectsPreference = { motion = function(v) return v * motion end },
	BossMusic = { duck = function(_, db) table.insert(ducks, db) end }, SkarnScene = { warm = function() end }, TwinsPresentation = "none" }
modules.UiKit = { button = function() return Instance.new("TextButton") end }
local lens = { CFrame = CFrame.new(), Focus = CFrame.new(), FieldOfView = 70 }
local world = { CurrentCamera = lens, GetServerTimeNow = function() return clock + server end }
local Players = { LocalPlayer = { GetAttribute = function() return "GrandmasterShen" end } }
local env = { os = { clock = function() return clock end }, workspace = world, script = { Parent = { WaitForChild = function(_, n) return n end } },
	game = { GetService = function(_, n) if n == "Players" then return Players end
		return { WaitForChild = function() return { Shared = { WaitForChild = function(_, m) return m end, InputMap = InputMap } } end } end },
	require = function(m) return modules[m] or m end }
modules.AnselmScene = load("src/client/Controllers/AnselmScene.luau", env)
local Controller = load("src/client/Controllers/EncounterHandoffController.luau", env)
local Cinematics = load("src/client/Controllers/BossCinematics.luau", { game = { GetService = function() return {} end }, os = env.os, require = function(m) return m end,
	script = { Parent = { WorldStateController = { DeathblowLands = 0.28 }, PlaybackScale = { clear = function() end, request = function() end } } } })

local floor = Vector3.new(-2, 0.9, 442)
local function body(at, look)
	local model = Instance.new("Model")
	local part = Instance.new("Part"); part.Name = "Arm"; part.Parent = model
	local root = { CFrame = CFrame.lookAt(at, at + look), Position = at, Size = Vector3.new(2, 2, 1), Parent = model, IsDescendantOf = function() return true end }
	local proxy = { Parent = true, GetExtentsSize = function() return Vector3.new(6, 9, 5) end, GetAttribute = function() return nil end,
		FindFirstChildOfClass = function() return { HipHeight = 3 } end, GetDescendants = function() return { part } end }
	-- LocalTransparencyModifier is no property Lune knows, so the part is a table that says it is one
	local limb = { LocalTransparencyModifier = 0, IsA = function(_, k) return k == "BasePart" end }
	proxy.GetDescendants = function() return { limb } end
	return { Model = proxy, Root = root, Limb = limb, Snapshot = { State = "Idle" } }
end
local entities = { [-1] = body(floor + Vector3.new(0, 4, 0), Vector3.new(0, 0, -1)), [7] = body(floor + Vector3.new(3, 3, -12), Vector3.new(0, 0, 1)), [8] = body(floor + Vector3.new(-9, 3, -9), Vector3.new(0, 0, 1)) }
local listener
local state = { LocalId = 7, Entities = entities, Get = function(_, id) return entities[id] end, Own = function() return entities[7] end, OnCue = function(_, f) listener = f; return function() end end }
local camera = {}
function camera:BossShot(id, d) self.BossShotState = Cinematics.begin(lens, state, id, d, false) end
function camera:EndBossShot() self.BossShotState = nil end
local input = { SetMenu = function(self, open) self.Open = open end, Label = function() return "E" end }
local ui = { Gui = Instance.new("ScreenGui"), Banner = Instance.new("TextLabel"), BannerSub = Instance.new("TextLabel") }
ui.Gui.DisplayOrder = 10
function ui:ShowToast(text) table.insert(toasts, text) end
function ui:ReleaseScore() self.ScoreHeld = nil; score = score or clock end
function ui:ShowForm(data) self.FormOwed = nil; shown += 1; score = score or clock end
local handoff = Controller.new(state, camera, input, ui, function(a) table.insert(sent, a) end)
local function enter(others, late)
	played, ducks, sent, toasts, shown, score, clock = {}, {}, {}, {}, 0, nil, 100
	entities[7].Snapshot.State = "Recovery"
	lens.CFrame, lens.FieldOfView = CFrame.lookAt(floor + Vector3.new(5, 9, -22), floor + Vector3.new(0, 5, 0)), 70
	local data = { boss = "GrandmasterShen", phase = 2, name = "x", participants = others or { 7 }, scene = Change.Id, shot = Change.Length, reveal = Change.Body }
	ui.FormOwed = data -- InterfaceController, on the same cue
	listener({ Kind = "BossPhase", Source = -1, Time = clock + server - (late or 0), Data = data })
end
local jump, seen = 0, {}
local function run(seconds)
	for _ = 1, math.floor(seconds * 60 + 0.5) do
		clock += 1 / 60
		local before = lens.CFrame.Position
		if camera.BossShotState and not Cinematics.step(camera.BossShotState, state, lens) then camera.BossShotState = nil end
		local t = clock - 100
		if not (t > 6.07 and t < 6.13) then jump = math.max(jump, (lens.CFrame.Position - before).Magnitude) end
		handoff:Update()
	end
end
local function sees(point)
	local p = lens.CFrame:PointToObjectSpace(point)
	local v = math.tan(math.rad(lens.FieldOfView / 2))
	return p.Z < 0 and math.abs(p.Y / -p.Z) < v and math.abs(p.X / -p.Z) < v * 4 / 3
end
local head = floor + Vector3.new(0, 7, 0)
enter()
local start = lens.CFrame.Position
run(1 / 60)
check("it starts from the player's own camera", (lens.CFrame.Position - start).Magnitude < 0.5 and math.abs(lens.FieldOfView - 70) < 1, (lens.CFrame.Position - start).Magnitude)
check("the first music falls silent, the bars are away, input is closed", ducks[1] >= 30 and not ui.Gui.Enabled and input.Open)
run(1.2)
check("close to him, and nobody stands before the lens", (lens.CFrame.Position - head).Magnitude < 14 and sees(head) and entities[7].Limb.LocalTransparencyModifier == 1 and entities[8].Limb.LocalTransparencyModifier == 1 and entities[-1].Limb.LocalTransparencyModifier == 0)
input.OnCommand("Light"); input.OnCommand("Dodge")
check("the blows of a running combo do not end it", handoff.Active and #sent == 0)
run(4.3)
check("high over the lake: all six reflections, 80 studs out, lie in the picture", (function()
	for i = 0, 5 do local a = math.rad(30 + 60 * i); if not sees(floor + Vector3.new(math.sin(a) * 80, 0, math.cos(a) * 80)) then return false end end
	return lens.CFrame.Position.Y > 130
end)())
check("from up there everybody is drawn again", entities[7].Limb.LocalTransparencyModifier == 0)
run(1)
check("the cut: low before him, looking up", lens.CFrame.Position.Y - floor.Y < 2 and sees(head) and lens.CFrame.LookVector.Y > 0)
check("not a sound of ours until he speaks", #played == 0 and score == nil)
run(2.6)
check("his line is heard once and stands in the picture", #played == 1 and played[1].Key == "Voice_Anselm_Phase" and handoff.Layer:FindFirstChild("AnselmLine") ~= nil and handoff.Layer.AnselmLine.Text == Change.Line)
run(3.4)
check("the sting's peak and the second music come as the picture is behind the player", #played == 2 and played[2].Key == "Stinger_Phase_Shen"
	and math.abs(played[2].At - 100 + (Stings.Lead.Stinger_Phase_Shen or 0) - Change.Fight) < 0.03 and score ~= nil and handoff.Layer:FindFirstChild("AnselmLine") == nil)
check("behind the player, who is drawn, with Anselm before him", (lens.CFrame.Position - entities[7].Root.Position).Magnitude < 13 and sees(head) and entities[7].Limb.LocalTransparencyModifier == 0)
check("the new form's name has waited", shown == 0)
run(2.8)
check("it ends by itself: input, bars, name, and nothing twice", not handoff.Active and not input.Open and ui.Gui.Enabled and shown == 1 and #sent == 0 and #played == 2 and ui.FormOwed == nil)
check("inside a shot the lens never jumps", jump < 4, jump)

enter(); run(1.5); input.OnCommand("Interact")
check("skipped: the lens is free, everybody is drawn, his line and the sting are heard at once", sent[1] == "Skip" and not handoff.Active and camera.BossShotState == nil
	and entities[8].Limb.LocalTransparencyModifier == 0 and #played == 2 and ducks[#ducks] == 0 and #toasts == 0)
run(12); check("and never again; the name comes once", #played == 2 and shown == 1)
enter(); run(10); input.OnCommand("Interact"); check("skipped after his line: only the sting", #played == 2 and played[2].Key == "Stinger_Phase_Shen" and handoff.Layer:FindFirstChild("AnselmLine") == nil)
do -- he breaks far from the middle, his back to it
	local root = entities[-1].Root
	local was, from = root.CFrame, root.Position
	local far = floor + Vector3.new(90, 4, 40)
	root.CFrame, root.Position = CFrame.lookAt(far, far + Vector3.new(1, 0, 0)), far
	enter(); run(0.1); jump = 0; run(5.4) -- the lens began behind him, so the first picture is a cut
	check("broken near the edge, all six still lie in the picture", (function()
		for i = 0, 5 do local a = math.rad(30 + 60 * i); if not sees(floor + Vector3.new(math.sin(a) * 80, 0, math.cos(a) * 80)) then return false end end
		return true
	end)())
	check("and the lens still does not jump", jump < 6, jump)
	input.OnCommand("Interact")
	root.CFrame, root.Position = was, from
end
enter({ 7, 8 }); run(1); input.OnCommand("Interact"); check("with friends still watching, the player is told why he waits", #toasts == 1 and string.find(toasts[1], "waits") ~= nil)
enter(nil, 1); run(8.05); check("a late cue: his line falls at the server's time", #played == 1 and math.abs(played[1].At - 100 - 8) < 0.03, played[1] and played[1].At)
run(6.7); check("and the late cue ends with the server's hold", not handoff.Active and not input.Open)
do -- the player stands at his back: the lens may cut, but never fly through him
	local root, was = entities[7].Root, entities[7].Root.CFrame
	for _, side in { 100, 150, 170, 180 } do
		local a = math.rad(side)
		local at = floor + Vector3.new(math.sin(a) * 8, 3, -math.cos(a) * 8)
		root.CFrame, root.Position = CFrame.lookAt(at, Vector3.new(floor.X, at.Y, floor.Z)), at
		enter()
		lens.CFrame = CFrame.lookAt(floor + Vector3.new(math.sin(a) * 20, 9, -math.cos(a) * 20), floor + Vector3.new(0, 5, 0))
		listener({ Kind = "BossReset", Source = -1, Data = { boss = "GrandmasterShen", participants = { 7 } } })
		listener({ Kind = "BossPhase", Source = -1, Time = clock + server, Data = { boss = "GrandmasterShen", phase = 2, participants = { 7 }, scene = Change.Id, shot = Change.Length } })
		local near = math.huge
		for _ = 1, 14 * 60 do
			run(1 / 60)
			local p = lens.CFrame.Position
			near = math.min(near, Vector3.new(p.X - floor.X, 0, p.Z - floor.Z).Magnitude)
		end
		check("player at " .. side .. " degrees: the lens keeps clear of him", near > 6, near)
		check("player at " .. side .. " degrees: it ends behind the player", (lens.CFrame.Position - at).Magnitude < 13 and sees(head))
		input.OnCommand("Interact")
	end
	root.CFrame, root.Position = was, was.Position
end
entities[8].Limb.LocalTransparencyModifier = 1 -- a stranger this player has walked on from
enter(); run(5.5); check("whoever was hidden before stays hidden", entities[8].Limb.LocalTransparencyModifier == 1 and entities[7].Limb.LocalTransparencyModifier == 0)
input.OnCommand("Interact"); entities[8].Limb.LocalTransparencyModifier = 0
enter(); run(1); entities[7].Snapshot.State = "KO"; run(0.1)
check("a fall ends it without a word", not handoff.Active and #played == 0 and entities[8].Limb.LocalTransparencyModifier == 0)
enter(); run(1); listener({ Kind = "BossReset", Source = -1, Data = { boss = "GrandmasterShen", participants = { 7 } } })
check("a reset ends it", not handoff.Active and camera.BossShotState == nil)
motion = 0.25
enter(); run(5.3); local a = lens.CFrame.Position; run(0.6)
check("reduced motion: the lens stands still between its cuts", (lens.CFrame.Position - a).Magnitude < 1e-3)
input.OnCommand("Interact")
local him = entities[-1]; entities[-1] = nil
enter(); run(0.1); check("no body of him on this client: skipped at once, the sting is heard, the name shown", sent[1] == "Skip" and not handoff.Active and #played == 1 and shown == 1)
entities[-1] = him
listener({ Kind = "BossPhase", Source = -1, Time = clock + server, Data = { boss = "GrandmasterShen", phase = 2, participants = { 7 }, shot = 1.2 } })
check("the ordinary change has no scene", handoff.Active and handoff.Scene == nil)
input.OnCommand("Light"); check("and any key ends it, as today", not handoff.Active)

print(string.format("anselm_scene: %d passed, %d failed", passed, failed))
if failed > 0 then error("anselm_scene failed") end
