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
check("his line and his sting are uploaded", (Assets.Audio.Voice_Anselm_Phase or "") ~= "" and (Assets.Audio.Stinger_Phase_Shen or "") ~= "" and Voices.Cues.GrandmasterShen.Phase[1] == "Voice_Anselm_Phase")
check("the ordinary change still has its sting, the long one waits", Stings.boss("BossPhase", "GrandmasterShen", {}) == "Stinger_Phase_Shen" and Stings.boss("BossPhase", "GrandmasterShen", { scene = Change.Id }) == nil)

-- 2. The scene, through the real controller and camera step
local clock, server = 0, 5000
local played, ducks, sent, toasts, shown, score = {}, {}, {}, {}, 0, nil
local Audio = { play = function(key) table.insert(played, { Key = key, At = clock }); return {} end, group = function() end, preload = function() end }
local motion = 1
local modules = { AnselmScenes = Scenes, StingerCues = Stings, SpatialAudio = Audio, EffectsPreference = { motion = function(v) return v * motion end },
	BossMusic = { duck = function(_, db) table.insert(ducks, db) end }, SkarnScene = { warm = function() end }, TwinsPresentation = "none",
	PresentationAssets = Assets, Overworld = { shenLake = function() return { BossSpawn = { X = -2, Y = 3.9, Z = 442, Yaw = 0 } } end } }
local clips, synced = {}, 0
local settled, held = 0, 0
modules.BossAnimations = { warm = function() end, hold = function() held += 1 end, settle = function() settled += 1; table.insert(clips, "Idle") end, play = function(_, action) table.insert(clips, action) end, sync = function() synced += 1 end,
	present = function(_, action) if (action == "Awaken" or action == "ComeStraight") and not modules[action] then return nil end; table.insert(clips, action); modules.Track = { Length = if action == "Awaken" then 12.33 elseif action == "ComeStraight" then 6.53 else 2.2, TimePosition = 0 }; return modules.Track end }
local ground = {} -- what the lake's light was told, in order
modules.LakeLight = { behind = function(at, solid) table.insert(ground, if at then (if solid then "solid" else "clear") else "gone"); ground.At = at or ground.At end }
modules.UiKit = { button = function() return Instance.new("TextButton") end, shade = function(layer) local f = Instance.new("Frame"); f.Name = "OathShade"; f.Parent = layer; return f end }
local lens = { CFrame = CFrame.new(), Focus = CFrame.new(), FieldOfView = 70 }
local world = { CurrentCamera = lens, GetServerTimeNow = function() return clock + server end }
local mine = { AsuraEncounter = "GrandmasterShen" }
local Players = { LocalPlayer = { GetAttribute = function(_, k) return mine[k] end, SetAttribute = function(_, k, v) mine[k] = v end } }
local told = {}
modules.BossVoiceCues = { said = function(boss, beat) table.insert(told, boss .. " " .. beat) end }
local spots, waiting = {}, {} -- what stands in the world, and tasks between frames
local function make(class)
	if class ~= "Part" and class ~= "ParticleEmitter" and class ~= "PointLight" and class ~= "Attachment" then return Instance.new(class) end
	local thing = { Class = class }
	function thing.Destroy() spots[thing] = nil end
	if class == "Part" then spots[thing] = true end
	return thing
end
local env = { Instance = { new = make }, NumberSequence = roblox.NumberSequence, NumberSequenceKeypoint = roblox.NumberSequenceKeypoint, NumberRange = roblox.NumberRange,
	ColorSequence = roblox.ColorSequence, task = { spawn = function(f) local co = coroutine.create(f); table.insert(waiting, co); assert(coroutine.resume(co)) end, wait = function() coroutine.yield() end }, os = { clock = function() return clock end }, workspace = world, script = { Parent = { WaitForChild = function(_, n) return n end, FindFirstChild = function(_, n) return n end } },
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
	local proxy = { Parent = true, GetExtentsSize = function() return Vector3.new(6, 9, 5) end, GetAttribute = function() return nil end, SetAttribute = function(self, k, v) self[k] = v end, Neck = { IsA = function() return true end, Attachment0 = { CFrame = CFrame.new(0, 1, 0) }, Attachment1 = {} }, Skin = { GetAttribute = function(self) return self.Template end, Template = "first" },
		FindFirstChild = function(self, n) return if n == "AsuraBossSkin" then self.Skin else self.Limbs[n] end,
		FindFirstChildOfClass = function() return { HipHeight = 3 } end, GetDescendants = function() return { part } end }
	-- LocalTransparencyModifier is no property Lune knows, so the part is a table that says it is one
	local limb = { LocalTransparencyModifier = 0, IsA = function(_, k) return k == "BasePart" end }
	proxy.GetDescendants = function() return { limb } end
	proxy.Limbs = { Head = { FindFirstChild = function() return proxy.Neck end } }
	return { Model = proxy, Root = root, Limb = limb, Snapshot = { State = "Idle" } }
end
local entities = { [-1] = body(floor + Vector3.new(0, 4, 0), Vector3.new(0, 0, -1)), [7] = body(floor + Vector3.new(3, 3, -12), Vector3.new(0, 0, 1)), [8] = body(floor + Vector3.new(-9, 3, -9), Vector3.new(0, 0, 1)) }
local listener
local state = { LocalId = 7, Entities = entities, Get = function(_, id) return entities[id] end, Own = function() return entities[7] end, OnCue = function(_, f) listener = f; return function() end end }
local camera = { Shoulder = 1 }
function camera:Face(look) self.Faced = look end
function camera:BossShot(id, d) self.BossShotState = Cinematics.begin(lens, state, id, d, false) end
function camera:EndBossShot() self.BossShotState = nil end
local input = { SetMenu = function(self, open) self.Open = open end, Label = function() return "E" end }
local ui = { Gui = Instance.new("ScreenGui"), Banner = Instance.new("TextLabel"), BannerSub = Instance.new("TextLabel") }
ui.Gui.DisplayOrder = 10
function ui:ShowToast(text) table.insert(toasts, text) end
function ui:ReleaseScore() self.ScoreHeld = nil; score = score or clock end
function ui:ShowForm(data) self.FormOwed = nil; shown += 1; score = score or clock end
local handoff = Controller.new(state, camera, input, ui, function(a, why) table.insert(sent, a); if why then table.insert(sent, why) end end)
local function enter(others, late)
	played, ducks, sent, toasts, shown, score, clock = {}, {}, {}, {}, 0, nil, 100
	entities[7].Snapshot.State = "Recovery"
	if entities[-1] then entities[-1].Model.Skin.Template = "first" end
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
		if entities[-1] then entities[-1].Model.Skin.Template = if t >= Change.Body + 0.1 then "second" else "first" end
		if not (t > 6.07 and t < 6.13 or t > 11.57 and t < 11.63) then jump = math.max(jump, (lens.CFrame.Position - before).Magnitude) end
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
check("from above, aslant: he fills a quarter to two fifths of the picture, and nobody stands in it", (function()
	local top, foot = lens.CFrame:PointToObjectSpace(floor + Vector3.new(0, 5.3, -1.9)), lens.CFrame:PointToObjectSpace(floor + Vector3.new(0, 0, -1.9))
	local tall = (top.Y / -top.Z - foot.Y / -foot.Z) / math.tan(math.rad(lens.FieldOfView / 2)) / 2
	return tall > 0.25 and tall < 0.4 and lens.CFrame.Position.Y - floor.Y > 6 and entities[7].Limb.LocalTransparencyModifier == 1
end)())
run(1)
check("the cut: low before him, looking up", lens.CFrame.Position.Y - floor.Y < 2 and sees(head) and lens.CFrame.LookVector.Y > 0)
check("not a sound of ours until he speaks", #played == 0 and score == nil)
run(2.6)
check("his line is heard once and stands in the picture", #played == 1 and played[1].Key == "Voice_Anselm_Phase" and handoff.Layer:FindFirstChild("AnselmLine") ~= nil and handoff.Layer.AnselmLine.Text == Change.Line)
check("on a shade of its own, at the foot of the picture", handoff.Layer:FindFirstChild("OathShade") ~= nil and handoff.Layer.AnselmLine.AnchorPoint.Y == 1 and handoff.Layer.AnselmLine.Position.Y.Scale > 0.9)
run(2.6)
check("the sting's peak and the second music come as the picture is behind the player", #played == 2 and played[2].Key == "Stinger_Phase_Shen"
	and math.abs(played[2].At - 100 + (Stings.Lead.Stinger_Phase_Shen or 0) - Change.Fight) < 0.03 and score ~= nil and handoff.Layer:FindFirstChild("AnselmLine") == nil and handoff.Layer:FindFirstChild("OathShade") == nil)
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
do -- the picture is black while his body is changed, 
	check("black from before the change of body until after the cut, and gone in seven tenths more, when every piece of him is drawn (film 1231: at 6.5)", Scenes.dark(Change.Body) == 1 and Scenes.dark(Change.Shots[2][1].At + 0.15) == 1 and Scenes.dark(5.8) == 0 and Scenes.dark(6.6) == 1 and Scenes.dark(6.85) == 0)
	enter(); run(5.7); check("no black yet", handoff.Layer:FindFirstChild("AnselmDark") == nil)
	run(0.4); check("the picture is black", handoff.Layer:FindFirstChild("AnselmDark") ~= nil and handoff.Layer.AnselmDark.BackgroundTransparency == 0)
	run(1.5); check("and clear again", handoff.Layer.AnselmDark.BackgroundTransparency == 1)
	run(6); check("nothing of it is left in the fight", handoff.Layer:FindFirstChild("AnselmDark") == nil)
	enter(); run(7); input.OnCommand("Interact"); check("nor when it is skipped", handoff.Layer:FindFirstChild("AnselmDark") == nil)
end
do -- his eyes and his mouth in the change
	local him = entities[-1].Model
	local pivot = him.Neck.Attachment0
	enter(); run(5); check("his eyes are shut while he kneels, his mouth too", him.AsuraLids == 1 and him.AsuraJaw == 0 and pivot.CFrame == CFrame.new(0, 1, 0))
	run(2); check("his second head hangs until he speaks", pivot.CFrame.LookVector.Y < -0.3, pivot.CFrame.LookVector.Y)
	run(1.6); check("they are open with his first word", him.AsuraLids == 0)
	local wide, low = 0, 0
	for _ = 1, 150 do
		run(1 / 60)
		wide = math.max(wide, him.AsuraJaw)
		if math.abs(-math.asin(pivot.CFrame.LookVector.Y) - math.rad(9) * him.AsuraJaw) > 1e-4 then low += 1 end
	end
	check("his mouth opens on his line, and his head goes down with it", wide > 0.15 and wide <= 0.5 and low == 0, wide)
	run(3); check("afterwards his face is the sculptor's again, his head where it was", him.AsuraLids == nil and him.AsuraJaw == nil and pivot.CFrame == CFrame.new(0, 1, 0))
	enter(); run(8.6); input.OnCommand("Interact"); check("skipped in his line as well", him.AsuraLids == nil and him.AsuraJaw == nil and pivot.CFrame == CFrame.new(0, 1, 0))
	for name, one in { change = { Change, Change.Words, 3.25 }, waking = { Scenes.Wake, Scenes.Wake.Word, 1.5 } } do
		local out, last = 0, 0
		for t = 0, one[1].Length, 1 / 60 do
			local lids, jaw = Scenes.face(one[1], t)
			if lids < 0 or lids > 1 or jaw < 0 or jaw > 0.5 or jaw > 0 and (t < one[2] or t > one[2] + one[3]) then out += 1 end
			last = math.max(last, jaw)
		end
		check(name .. ": his mouth moves while he speaks and at no other time", out == 0 and last > 0.15, out)
	end
end
do -- he breaks far from the middle, his back to it
	local root = entities[-1].Root
	local was, from = root.CFrame, root.Position
	local far = floor + Vector3.new(90, 4, 40)
	root.CFrame, root.Position = CFrame.lookAt(far, far + Vector3.new(1, 0, 0)), far
	enter(); run(0.1); jump = 0; run(5.4) -- the lens began behind him, so the first picture is a cut
	check("broken near the edge, he is still in the picture", sees(far + Vector3.new(0, -1, 0)))
	check("and the lens still does not jump", jump < 6, jump)
	input.OnCommand("Interact")
	root.CFrame, root.Position = was, from
end
enter({ 7, 8 }); run(1); input.OnCommand("Interact"); check("with friends still watching, the player is told why he waits", #toasts == 1 and string.find(toasts[1], "waits") ~= nil)
enter(nil, 1); run(8.05); check("a late cue: his line falls at the server's time", #played == 1 and math.abs(played[1].At - 100 - (Change.Words - 1)) < 0.03, played[1] and played[1].At)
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
		check("player at " .. side .. " degrees: the lens keeps clear of him", near > 5, near)
		check("player at " .. side .. " degrees: it ends behind the player", (lens.CFrame.Position - at).Magnitude < 13 and sees(head))
		input.OnCommand("Interact")
	end
	root.CFrame, root.Position = was, was.Position
end
entities[8].Limb.LocalTransparencyModifier = 1 -- a stranger this player has walked on from
do -- when the fight goes on, all of him stands beside the player's hat, on either shoulder and at any distance
	local own, him = entities[7].Root, entities[-1].Root
	local wasFrame, wasAt = own.CFrame, own.Position
	for _, side in { 1, -1 } do
		for _, far in { 11, 16, 28 } do
			camera.Shoulder, camera.Faced = side, nil
			enter(); run(11.7)
			local at = him.Position + Vector3.new(0.6, 0, 0.8) * far
			own.CFrame, own.Position = CFrame.new(at), at
			run(0.1)
			local hat, foe = lens.CFrame:PointToObjectSpace(at), lens.CFrame:PointToObjectSpace(him.Position)
			local apart = math.deg(math.atan2(foe.X, -foe.Z) - math.atan2(hat.X, -hat.Z)) * side
			check("he stands clear of the hat", apart > 17 and apart < 22 and math.abs(math.deg(math.atan2(foe.X, -foe.Z))) < 12, `{side} {far} {apart}`)
			local look = lens.CFrame.LookVector
			run(0.6)
			check("and the player's own lens takes over the same way", camera.Faced ~= nil and camera.Faced.Unit:Dot(Vector3.new(look.X, 0, look.Z).Unit) > 0.999, `{side} {far}`)
			own.CFrame, own.Position = wasFrame, wasAt
		end
	end
	camera.Shoulder = 1
end
enter(); run(11.8); check("whoever was hidden before stays hidden", entities[8].Limb.LocalTransparencyModifier == 1 and entities[7].Limb.LocalTransparencyModifier == 0)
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

do -- the timetable: his line (Voice_Anselm_Phase, its last word 3.25 s in) is over before the cut back; the player is free at 12.4 and safe 1.2 s more
	local Blend = 0.35 -- BossHandoff.Blend
	check("the second form's moments come in order", Change.Near < Change.Body and Change.Body < Change.Words and Change.Words + 3.25 <= Change.Fight and Change.Fight <= Change.Walk and Change.Walk < Change.Length and Change.Length + Blend < Change.Strike)
	check("the player is free at 12.4 seconds, and the first blow lands 1.2 later", math.abs(Change.Length + Blend - 12.4) < 1e-9 and math.abs(Change.Strike - Change.Length - Blend - 1.2) < 1e-9)
	local good, last = true, -1
	for _, shot in Change.Shots do
		for _, mark in shot do good = good and mark.At >= last; last = mark.At end
	end
	check("the marks run forward, to the end of the hold", good and last == Change.Length)
	check("the first bead falls in the time a stone would, and lands before him, clear of his robe", Scenes.Drop.Slips < Scenes.Drop.Lands and Scenes.Drop.At[3] == 0 and Scenes.Drop.At[1] > 2)
end

-- A slow stretch before a fast one: the lens stays between its marks (it once lunged at him before the flight away).
do
	local marks = { { At = 0, Fov = 40, D = 17 }, { At = 2, Fov = 40, D = 19 }, { At = 2.8, Fov = 40, D = 20 }, { At = 4.8, Fov = 40, D = 230 }, { At = 6.6, Fov = 40, D = 440 } }
	local last, back = 0, 0
	for t = 0, 6.6, 0.02 do
		local eye = Scenes.view({ marks } :: any, t, function(m) return { m.D, 0, 0 }, { 0, 0, 0 } end)
		back = math.max(back, last - eye[1]); last = eye[1]
	end
	check("the lens never swings back before a fast stretch", back < 1e-6 and last > 439, back)
end

-- The awakening: he comes up out of the lake, on this player's screen alone.
do
	motion = 1
	local W = Scenes.Wake
	check("the awakening's moments come in order, inside 26 seconds", W.Glow[2] <= W.Rise[1] and W.Rise[2] < W.Lift[1] and W.Lift[2] < W.Stand[1] and W.Stand[2] < W.Walk and W.Walk < W.Length and W.Length < W.Stop and W.Length + 0.35 <= 26)
	check("he is under water until the rise, on it once he stands, and stands still in his place at the end", Scenes.woken(W.Rise[1]).Deep == W.Deep and math.abs(Scenes.woken(W.Stand[2]).Deep) < 1e-9
		and Scenes.woken(W.Walk).Walked == 0 and Scenes.woken(W.Stop).Walked == Scenes.woken(W.Stop + 5).Walked)
	local fast, before = 0, 0
	for t = W.Walk, W.Stop, 1 / 60 do local now = Scenes.woken(t).Walked; fast = math.max(fast, (now - before) * 60); before = now end
	check("he never walks faster than his stride", fast <= W.Pace + 0.01 and before > 20, fast)
	-- his own clip bows him low: his hair is through the water at 4.95 studs (film 1231); the whole kneeling body is up 0.15 above where he stays
	local hair, whole, narrow = nil, nil, 180
	for t = W.Rise[1], W.Rise[2], 1 / 60 do
		local deep = Scenes.woken(t).Deep
		if not hair and deep < 4.95 then hair = t end
		if not whole and deep < W.Kneel + 0.15 then whole = t end
	end
	check("he takes three to four seconds from his hair to the whole body, and lies deep before", Scenes.woken(W.Rise[1] - 0.7).Deep > 10 and whole - hair > 3 and whole - hair < 4, whole - hair)
	check("the light has grown and the water tears half a second before his hair", Scenes.woken(W.Breaks).Glow == 1 and Scenes.woken(4.4).Glow > 0.5 and math.abs(hair - W.Breaks - 0.5) < 0.1 and Scenes.woken(hair).Torn > 0.9 and Scenes.woken(W.Stand[1]).Torn == 0, hair)
	check("the light goes out as he takes shape, and until just before his hair nothing of him is near the surface", Scenes.woken(W.Rise[1] + 2).Glow == 0 and Scenes.woken(hair).Glow > 0.9 and Scenes.woken(W.Rise[1] - 0.3).Deep > 10.9)
	for t = W.Clip - 0.5, W.Rise[2], 0.1 do
		local eye = Scenes.view(W.Shots, t, function(m) return { (m.From or { 0 })[1], (m.From or { 0, 0 })[2], 0 }, { 0, 0, 0 } end)
		narrow = math.min(narrow, math.deg(math.atan2(eye[2], eye[1])))
	end
	check("the lens stands so far to the side that his palm never passes his face", narrow > 27, narrow)
	check("both scenes are saved without being told as finds", Scenes.Saved[W.Id] and Scenes.Saved[Change.Id])

	local home = CFrame.lookAt(Vector3.new(-2, 4.9, 442), Vector3.new(-2, 4.9, 441))
	local attr = { AsuraBossAwaiting = true }
	local neck = { Attachment1 = {}, Attachment0 = { CFrame = CFrame.new(0, 1, 0) }, IsA = function() return true end }
	local root = { CFrame = home, IsDescendantOf = function() return true end }
	local limb = { LocalTransparencyModifier = 0, IsA = function(_, k) return k == "BasePart" end }
	local model = { Parent = true, GetAttribute = function(_, k) return attr[k] end, SetAttribute = function(_, k, v) attr[k] = v end, FindFirstChild = function(_, n) return if n == "Head" then { FindFirstChild = function() return neck end } else nil end, GetDescendants = function() return { limb } end }
	local own = entities[7].Root
	local wasFrame, wasAt = own.CFrame, own.Position
	local top = Vector3.new(4, 116, -28) -- the temple's hall, his back to the lake
	local function wake(late)
		table.clear(ground); settled = 0; played, sent, clips, synced, spots, waiting, clock = {}, {}, {}, 0, {}, {}, 100
		attr.AsuraBossAwaiting, root.CFrame, neck.Attachment0.CFrame = true, home, CFrame.new(0, 1, 0)
		entities[-5] = { Model = model, Root = root }
		entities[7].Snapshot.State = "Recovery"
		own.CFrame, own.Position = CFrame.lookAt(top, top - Vector3.zAxis), top
		camera.Faced = nil
		listener({ Kind = "BossWakes", Source = -5, Time = clock + server - (late or 0), Data = { boss = "GrandmasterShen", scene = W.Id, shot = W.Length, participants = { 7 } } })
	end
	local moved, high = 0, nil
	local function on(seconds)
		for _ = 1, math.floor(seconds * 60 + 0.5) do
			clock += 1 / 60
			local before = lens.CFrame.Position
			if camera.BossShotState and not Cinematics.step(camera.BossShotState, state, lens) then camera.BossShotState = nil end
			if handoff.Active then moved = math.max(moved, (lens.CFrame.Position - before).Magnitude) end
			handoff:Update()
			for _, co in waiting do if coroutine.status(co) == "suspended" then assert(coroutine.resume(co)) end end
		end
	end
	local function share(tall) -- of the picture's height, from the water to `tall` over his feet
		local feet = root.CFrame.Position - Vector3.yAxis * 4
		local a, b = lens.CFrame:PointToObjectSpace(feet + Vector3.yAxis * tall), lens.CFrame:PointToObjectSpace(Vector3.new(feet.X, 0.9, feet.Z))
		return (a.Y / -a.Z - b.Y / -b.Z) / math.tan(math.rad(lens.FieldOfView / 2)) / 2
	end
	local function face() return root.CFrame.Position + root.CFrame.LookVector * 1.1 + Vector3.yAxis * 1 end
	wake(); on(0.05)
	check("it begins behind the player, turned to the lake", (lens.CFrame.Position - top).Magnitude < 13 and lens.CFrame.LookVector.Z > 0.9)
	moved = 0; on(3.55)
	check("over the empty lake he is nowhere to be seen, and one dull light lies where he does; the water hides him", table.concat(ground, " ") == "solid" and math.abs(ground.At.Position.Z - root.CFrame.Position.Z) < 0.1 and root.CFrame.Y < home.Y - 5 and next(spots) ~= nil and next(spots).CFrame.Position.Z > 442 + 20)
	on(2.0); high = lens.CFrame.Position
	on(0.4)
	check("the lens is there before him and rests", (lens.CFrame.Position - high).Magnitude < 1e-3 and lens.CFrame.Position.Y < 4 and (lens.CFrame.Position - face()).Magnitude < 17)
	on(3.9)
	check("risen, he kneels a third of the picture high at least, bowed upright, still a little in the water", share(5.2) > 0.33 and math.abs(home.Y - root.CFrame.Y - W.Kneel) < 0.05 and sees(face()), share(5.2))
	check("he rises with his eyes shut", attr.AsuraLids == 1 and attr.AsuraJaw == 0)
	on(1.8)
	check("the lens has come to his lifted face; six beads and one word", sees(face()) and (lens.CFrame.Position - face()).Magnitude < 8 and neck.Attachment0.CFrame.LookVector.Y > 0.35
		and #played == 8 and played[8].Key == "Voice_Anselm_Intro", #played)
	check("his word is handed on once, so that the fight does not say it again; the lake keeps still for this player", #told == 1 and told[1] == "GrandmasterShen Intro" and mine[Scenes.Woke] == true)
	check("his eyes are nearly open as he has lifted his face", attr.AsuraLids < 0.2, attr.AsuraLids) -- 11.7 s in; quite open at 11.8
	on(3)
	check("he stands, whole in the picture", math.abs(root.CFrame.Y - home.Y) < 1e-3 and table.find(clips, "Idle") ~= nil and sees(face() + Vector3.yAxis * 2) and share(9) > 0.4, share(9))
	on(4.8)
	check("he walks slowly towards his place", root.CFrame.Z < 442 + 24 and root.CFrame.Z > 442 + 15 and synced > 100)
	on(5)
	check("control comes back by itself, turned to the lake, while he still walks", not handoff.Active and #sent == 0 and camera.Faced ~= nil and camera.Faced.Z > 100 and root.CFrame.Z > 442 + 5 and next(spots) == nil)
	check("the lens never jumps on the way", moved < 8, moved)
	on(6)
	check("he comes to rest exactly where the server has him, and says nothing more", (root.CFrame.Position - home.Position).Magnitude < 1e-3 and #played == 9 and neck.Attachment0.CFrame.Position.Y == 1, #played)

	for _, at in { 0.5, 9, 15, 22 } do
		local words = #told
		wake(); on(at); input.OnCommand("Interact"); on(0.1)
		check("skipped at " .. at .. ": the fight says his word only if he has not", #told - words == (if at > W.Word then 1 else 0) and sent[2] == nil and mine[Scenes.Woke] == true)
		check("skipped at " .. at .. ": he stands in his place, nothing is left in the water", ground[#ground] == "gone" and #ground == (if at > W.Rise[2] then 3 else 2) and sent[1] == "Skip" and not handoff.Active and root.CFrame == home and neck.Attachment0.CFrame.LookVector.Y == 0 and next(spots) == nil and clips[#clips] == "Idle" and settled == 1)
	end
	modules.Awaken = true -- with his own clip
	wake(); on(0.3); check("he stands under the water first, so that his robe is laid on a standing man", clips[1] == nil and root.CFrame.Y < home.Y - 5, clips[1])
	on(0.3); check("and kneels before anybody sees him", clips[1] == "Awaken"); input.OnCommand("Interact"); on(0.1)
	wake(6.0); on(0.05); check("whoever comes in late finds him kneeling, not standing", clips[1] == "Awaken", clips[1]); input.OnCommand("Interact"); on(0.1)
	wake(); on(W.Clears - 0.1); check("the thick air is still there", ground[#ground] ~= "gone")
	on(0.2); check("it is let go two seconds before control comes back", ground[#ground] == "gone" and handoff.Active and W.Length - W.Clears >= 2); input.OnCommand("Interact"); on(0.1)
	wake(); on(5); check("his own clip waits at its first picture until he rises", clips[1] == "Awaken" and modules.Track.TimePosition == 0)
	on(3.5); check("then it runs on the scene's clock, and the clip alone moves his head", math.abs(modules.Track.TimePosition - 2.5) < 0.05 and neck.Attachment0.CFrame == CFrame.new(0, 1, 0), modules.Track.TimePosition)
	on(9); check("it carries him until his first step", math.abs(modules.Track.TimePosition - 11.5) < 0.05 and table.find(clips, "Idle") == nil and neck.Attachment0.CFrame == CFrame.new(0, 1, 0), modules.Track.TimePosition)
	on(1.2); check("then he walks", table.find(clips, "Idle") ~= nil); input.OnCommand("Interact")
	modules.ComeStraight = true -- and with his own walk
	wake(); on(W.Walk + 3); local gone = Scenes.woken(handoff.Scene:time()).Walked
	check("his own walk goes by the way he has gone, not by the clock", clips[#clips] == "ComeStraight" and gone > 6 and math.abs(modules.Track.TimePosition - gone / W.Pace) < 0.02, modules.Track.TimePosition)
	on(5); gone = Scenes.woken(W.Walk + 8).Walked
	check("it goes round while the player is free already, and he does not fall back to his everyday walk", not handoff.Active and clips[#clips] == "ComeStraight" and math.abs(modules.Track.TimePosition - (gone / W.Pace - 6.53)) < 0.06, modules.Track.TimePosition)
	on(4); check("in his place he stands as every day", clips[#clips] == "Idle")
	modules.ComeStraight = nil
	modules.Awaken = nil
	wake(); on(9); listener({ Kind = "BossReset", Source = -9, Data = { boss = "AzureWyrm" } })
	check("another foe's end does not end it", handoff.Active)
	attr.AsuraBossAwaiting = nil; on(0.1)
	check("somebody begins the fight: the scene is over and he stands where the server has him, no clip of ours held", not handoff.Active and root.CFrame == home and settled == 1)
	check("and his eyes and mouth are his own again", attr.AsuraLids == nil and attr.AsuraJaw == nil)
	check("his kneeling clip is held, so that no long frame lets it run out", held > 0)
	wake(); entities[-5] = nil; on(2); check("his body is still on its way: the lake is empty anyway", handoff.Active)
	entities[-5] = { Model = model, Root = root }; on(9); check("and then he rises", root.CFrame.Y > home.Y - 2 and handoff.Active); input.OnCommand("Interact")
	wake(); entities[-5] = nil; on(8); check("no body at all: over at the rise, not eighteen seconds of water", not handoff.Active and sent[1] == "Skip")
	check("the server hears that it was missed, and the storm is theirs after all", sent[2] == "Missed" and mine[Scenes.Woke] == nil)
	wake(); on(W.Length - 0.1); check("the player is held to the scene's last picture", handoff.Active); on(0.2); check("and free a tenth after it", not handoff.Active)
	wake(3); on(0.02); check("a late cue joins at the server's time", math.abs(handoff.Scene:time() - 3) < 0.05); on(W.Length - 2.9); check("and ends with it", not handoff.Active)
	entities[-5], own.CFrame, own.Position = nil, wasFrame, wasAt
end

print(string.format("anselm_scene: %d passed, %d failed", passed, failed))
if failed > 0 then error("anselm_scene failed") end
