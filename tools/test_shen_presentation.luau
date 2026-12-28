--!nonstrict
-- Lune regression: the real ShenPresentation on engine fakes. Effects and sounds run on the server's impact times, a cancel ends what has not left his hand, released beads and the
-- wave finish on bounded lives, a reset or departure leaves nothing. Emulated clock and instances: not a Studio view, and it says nothing about how any of this looks or sounds.
local Scene = require("./rig_scene")
local roblox = require("@lune/roblox")
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local V3, CF, Instance = Scene.V3, Scene.CF, Scene.Instance

local passed, failed = 0, 0
local function check(name: string, condition: any)
	if condition then passed += 1 else failed += 1; print("FAIL " .. name) end
end

local clock = 100
local beats: { any } = {}
local Heartbeat = { Connect = function(_, fn)
	local link = { Fn = fn }
	table.insert(beats, link)
	return { Disconnect = function() table.remove(beats, table.find(beats, link)) end }
end }
local function run(to: number)
	while clock < to do
		clock = math.min(clock + 1 / 30, to)
		for _, link in table.clone(beats) do link.Fn(1 / 30) end
	end
end

local camera = Instance.new("Folder")
local moved, binned, tweened = 0, {} :: { any }, {} :: { any }
local switches: { [string]: any } = {}
local fakeWorkspace = { CurrentCamera = camera, GetAttribute = function(_, name) return switches[name] end, GetServerTimeNow = function() return clock end,
	BulkMoveTo = function(_, parts, frames) moved += 1; for i, p in parts do p.CFrame = frames[i] end end }
local played: { any } = {}
local Audio = { id = function() return "" end, play = function(key, parent, volume, _looped, pitch)
	local s = { Key = key, Parent = parent, Volume = volume, Pitch = pitch, Stopped = false, Stop = function(self) self.Stopped = true end, Destroy = function(self) self.Parent = nil end, RollOffMaxDistance = 0 }
	table.insert(played, s)
	return s
end }
local Comfort = { reduced = function() return false end, flash = function(x) return x end }
local Data = luau.load(fs.readFile("src/shared/ShenPresentationData.luau"), { debugName = "data", environment = { Color3 = roblox.Color3, table = table, math = math } })()
-- his new swings, off until a test names him; and the lake, which notes what is asked of it
local Swings = { Named = false }
function Swings.on(whose) return Swings.Named and whose ~= nil end
function Swings.new(carrier) return { Carrier = carrier, add = function() end, step = function() return true end } end
local Lake = { Thrown = {}, IsA = function(_, class) return class == "ModuleScript" end }
function Lake.ready() Lake.Fetched = true; return true end
function Lake.on() return false end
function Lake.named(switch) return switch == "AsuraNewSwingLooks" and Swings.Text == true end
function Lake.thrown(_, facing, arc, radius, begins, turn) table.insert(Lake.Thrown, { Facing = facing, Arc = arc, Radius = radius, Begins = begins, Turn = turn }) end
local services = {
	RunService = { Heartbeat = Heartbeat },
	ContentProvider = { PreloadAsync = function() end },
	Debris = { AddItem = function(_, item, seconds) table.insert(binned, { Item = item, Seconds = seconds }) end },
	TweenService = { Create = function(_, item, _, goal) return { Play = function() table.insert(tweened, { Item = item, Goal = goal }) end } end },
	ReplicatedStorage = { WaitForChild = function(_, name)
		if name == "AsurasPath" then return { Shared = { ShenPresentationData = Data, EffectsPreference = Comfort } } end
		return nil
	end },
}
local Presentation = Scene.load("src/client/Controllers/ShenPresentation.luau", {
	game = { GetService = function(_, name) return services[name] end }, workspace = fakeWorkspace, script = { Parent = { SpatialAudio = Audio, BladeSmear = Swings, GroundWarning = Lake, HitLooks = { ready = function(foe) Lake.Asked = foe end }, FindFirstChild = function(self, name) return self[name] end, HuntLight = { on = function() return false end, clear = function() end, blow = function() end } } },
	UserSettings = function() error("no settings in the fake") end, Random = { new = function() return { NextUnitVector = function() return V3.new(0, 1, 0) end, NextNumber = function(_, a) return a end } end },
	NumberSequence = { new = function(...) return { ... } end }, NumberSequenceKeypoint = { new = function(...) return { ... } end }, ColorSequence = { new = function(...) return { ... } end },
	TweenInfo = { new = function(...) return { ... } end }, task = { spawn = function() end }, Part = nil,
})

local function actor()
	local model = Instance.new("Model")
	model.Name = "Shen"
	model:SetAttribute("AsuraLookKey", "GrandmasterShen")
	model:SetAttribute("AsuraBossPhase", 1)
	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.CFrame = CF.new(0, 4, 0)
	root.Parent = model
	local skin = Instance.new("Model")
	skin.Name = "AsuraBossSkin"
	skin.Parent = model
	local blade = Instance.new("MeshPart")
	blade.Name = "Shen1_Weapon_1"
	blade.Parent = skin
	for _, name in { "BladeTip", "BladeBase" } do
		local a = Instance.new("Attachment")
		a.Name = name
		a.Parent = blade
	end
	local hand = Instance.new("MeshPart")
	hand.Name = "Shen1_LeftHand"
	hand.Parent = skin
	local bead = Instance.new("Attachment")
	bead.Name = "BeadHand"
	bead.Parent = hand
	local chest = Instance.new("MeshPart")
	chest.Name = "Shen1_UpperTorso"
	chest.Parent = skin
	local core = Instance.new("Attachment")
	core.Name = "ChestCore"
	core.Parent = chest
	model.Parent = Instance.new("Folder")
	return model, blade
end
local function fxCount()
	local folder = camera:FindFirstChild("ShenFx")
	return if folder then #folder:GetChildren() else 0
end
local function trails(blade) return blade:FindFirstChild("ShenEdge") end
local function cue(kind, data) return { Kind = kind, Data = data, Time = clock, Source = -1 } end
local model, blade = actor()
local source = { Model = model }

-- not his look
local other = Instance.new("Model")
check("another boss's cues are left alone", Presentation.cue(cue("Telegraph", { move = "FlowingJian", impact = clock + 1 }), { Model = other }) == false and #beats == 0)

-- 1. four thrusts: sound before each impact, escalating; the edge draws only around it; the generic ring stays
local impact = clock + 0.8
check("a telegraph keeps the generic warning", Presentation.cue(cue("Telegraph", { move = "FlowingJian", kind = "PerilousThrust", impact = impact }), source) == false)
for i = 1, 3 do Presentation.cue(cue("Telegraph", { move = "FlowingJian", impact = impact + i * 0.65 }), source) end
run(impact - 0.25)
check("nothing sounds ahead of its onset", #played == 0 and not trails(blade))
run(impact)
check("the first whoosh leads the impact", #played >= 1 and played[1].Key == "GithubWhooshLight")
check("the edge trail draws around the impact", trails(blade) ~= nil)
run(impact + 0.3)
check("and closes after it", not trails(blade))
run(impact + 2.3)
local whooshes = {}
for _, s in played do if s.Key == "GithubWhooshLight" then table.insert(whooshes, s.Pitch) end end
check("four whooshes escalate", #whooshes == 4 and whooshes[4] > whooshes[3] and whooshes[3] > whooshes[2] and whooshes[2] > whooshes[1])
-- 24 Dec: each of the four cuts draws its light as far as it hurts, as his other cuts do. Debris is a stand-in here, so the parts are cleared by hand.
check("the four cuts draw their light", fxCount() >= 4, fxCount())
do
	local folder = camera:FindFirstChild("ShenFx")
	for _, p in if folder then folder:GetChildren() else {} do p:Destroy() end
end

-- 2. a posture break during the bead windup ends everything still in his hand
table.clear(played)
impact = clock + 1.1
Presentation.cue(cue("Telegraph", { move = "PrayerBeads", kind = "Barrage", impact = impact, radius = 90 }), source)
run(impact - 0.5)
check("seven beads gather", fxCount() == 7)
local charge
for _, s in played do if s.Key == "NovaCharge" then charge = s end end
check("the tension rise is sounding", charge ~= nil and charge.Parent ~= nil)
Presentation.sync(model, "StanceBroken")
check("a posture break clears the windup beads", fxCount() == 0)
check("and its charge sound", charge.Stopped and charge.Parent == nil)
table.clear(played)
run(impact + 0.2)
check("no launch fires after the cancel", #played == 0)

-- 3. released beads follow the server, finish on hit, and expire if no hit comes
impact = clock + 1.1
Presentation.cue(cue("Telegraph", { move = "PrayerBeads", impact = impact }), source)
run(impact)
for i = 1, 7 do
	check("a projectile cue replaces the generic spark", Presentation.cue(cue("BossProjectile", { index = i, x = i, y = 5, z = 0, attack = 1, move = "PrayerBeads", target = 1, state = "fly" }), source) == true)
end
Presentation.sync(model, "Hitstun")
check("a state alone leaves released beads flying: the server decides", fxCount() == 7)
Presentation.cue(cue("BossProjectile", { index = 3, x = 3, y = 5, z = 0, attack = 1, move = "PrayerBeads", target = 1, state = "hit" }), source)
check("a hit ends that bead (one puff beside the rest)", fxCount() == 7)
run(clock + Data.Limits.BeadTtlPad + 0.2)
local beads = 0
for _, p in camera:FindFirstChild("ShenFx"):GetChildren() do if p.Material == Scene.Enum.Material.Wood then beads += 1 end end
check("the rest expire with no cue", beads == 0)
camera:FindFirstChild("ShenFx"):ClearAllChildren()

-- 4. the blood wave replaces the generic ring, is bounded, and its edge is the server's own
moved = 0
local start = clock
check("the wave replaces the generic ring", Presentation.cue(cue("BossHazard", { move = "BloodWave", start = start, speed = 38, radius = 90, x = 0, y = 0.3, z = 0 }), source) == true)
do -- every switch is off: his second form keeps today's wave, colour for colour (creator, 26 Dec: his first form goes in first)
	local pale, dark = 0, 0
	for _, p in camera:FindFirstChild("ShenFx"):GetChildren() do
		if p.Color == roblox.Color3.fromRGB(255, 186, 170) then pale += 1 elseif p.Color == roblox.Color3.fromRGB(96, 8, 16) then dark += 1 end
	end
	check("today's wave keeps today's colours", pale == Data.Tiers.Mid.WaveSegments and pale + dark == fxCount(), pale .. " " .. dark .. " of " .. fxCount())
end
check("its segments are bounded by the tier", fxCount() == Data.Tiers.Mid.WaveSegments * Data.Tiers.Mid.WaveLayers)
run(start + 1)
check("it moves every frame in bulk", moved > 20)
local far = 0
for _, p in camera:FindFirstChild("ShenFx"):GetChildren() do far = math.max(far, V3.new(p.CFrame.Position.X, 0, p.CFrame.Position.Z).Magnitude) end
check("the leading edge is at speed x age", math.abs(far - 38) < 1.5)
run(start + 90 / 38 + 0.1)
check("and it is gone at the server's radius", fxCount() == 0)

-- When the server breaks his attack off, what he has released stops hurting (tried on the server, 24 Dec): it must not look as if it did.
local function collapsing(what: string, count: number)
	table.clear(binned); table.clear(tweened); moved = 0
	check(what .. ": the generic marks are still cleared by their own module", Presentation.cue(cue("BossHazardCancel", { move = what, boss = "GrandmasterShen" }), source) == false)
	local gone = #binned == count and #tweened == count
	for _, b in binned do gone = gone and b.Seconds <= 0.3 end
	for _, t in tweened do gone = gone and t.Goal.Transparency == 1 end
	check(what .. " collapses within a fifth of a second", gone)
	run(clock + 0.5)
	check(what .. " goes no further", moved == 0)
	camera:FindFirstChild("ShenFx"):ClearAllChildren()
end
Presentation.cue(cue("BossHazard", { move = "BloodWave", start = clock, speed = 38, radius = 90, x = 0, y = 0.3, z = 0 }), source)
run(clock + 0.3)
collapsing("BloodWave", Data.Tiers.Mid.WaveSegments * Data.Tiers.Mid.WaveLayers)
for i = 1, 7 do Presentation.cue(cue("BossProjectile", { index = i, x = i, y = 5, z = 0, attack = 2, move = "PrayerBeads", target = 1, state = "fly" }), source) end
collapsing("PrayerBeads", 7)

-- 5. the transition: burst at the reveal, never early, and a reset leaves nothing
table.clear(played)
local t0 = clock
check("the transition replaces the generic bloom", Presentation.cue({ Kind = "BossPhase", Data = { phase = 2, reveal = 0.9, duration = 2.4 }, Time = t0, Source = -1 }, source) == true)
run(t0 + 0.8)
check("no burst before the reveal", fxCount() == 0)
run(t0 + 0.95)
check("the burst is bounded", fxCount() > 0 and fxCount() <= 1 + Data.Limits.Shreds + 7)
Presentation.cue(cue("Telegraph", { move = "PrayerBeads", impact = clock + 1.1 }), source)
Presentation.cue(cue("BossHazard", { move = "BloodWave", start = clock, speed = 38, radius = 90, x = 0, y = 0.3, z = 0 }), source)
run(clock + 0.3)
Presentation.clear()
check("a reset removes every effect", fxCount() == 0)
check("and stops the frame callback", #beats == 0)
table.clear(played)
run(clock + 3)
check("nothing scheduled fires after a reset", #played == 0)

-- 6. the actor leaves the world mid-move
Presentation.cue(cue("Telegraph", { move = "GuandaoSkyfall", impact = clock + 1.5 }), source)
run(clock + 0.1)
model.Parent = nil
run(clock + 0.1)
check("a departed actor's session ends", #beats == 0 and fxCount() == 0)

-- The lake crack shakes the camera and plays its sounds; it never grades the whole screen (it used to snap +0.38 brightness).
local lake = fs.readFile("src/client/Controllers/ShenLakeController.luau")
check("the lake crack never grades the whole screen", not string.find(lake, "ColorCorrectionEffect", 1, true) and not string.find(lake, "Lighting", 1, true))
-- The storm's wind layers play on the Ambience bus (speech and a boss score duck them) and under unity gain (at 2.4 and 1.6 they clipped).
check("the lake storm's howl and gust play on the Ambience bus under unity gain", string.find(lake, 'Audio.group(howl, "Ambience")', 1, true) ~= nil
	and string.find(lake, 'Audio.group(gust, "Ambience")', 1, true) ~= nil and string.find(lake, "self:Fade(howl, 0.65, rise)", 1, true) ~= nil
	and string.find(lake, "self:Fade(gust, 0.5, rise)", 1, true) ~= nil)

do -- his robe eases off on a machine that stays slow, never for a hitch
	local Scene = require("./rig_scene")
	local Cloth = Scene.load("src/client/Controllers/BossCloth.luau", { game = { GetService = function() return { WaitForChild = function() return { Shared = {} } end } end },
		script = { Parent = { BossJoints = Scene.load("src/client/Controllers/BossJoints.luau", {}) } } })
	local function after(fps, seconds, from) local s = from or 0; for _ = 1, fps * seconds do s = Cloth.strain(s, 1 / fps) end; return s end
	check("a minute at 60 frames a second is no strain", after(60, 60) == 0)
	check("one hitch of a second is not enough", Cloth.strain(0, 1) < 4 and after(60, 1, Cloth.strain(0, 1)) == 0)
	check("five seconds at 30 are", after(30, 5) > 4)
	check("half of the time slow is still a slow machine only if it stays so", after(60, 3, after(30, 3)) < 1)
end
do -- the blade's own pictures are still on their way when the fight opens: the water's are asked for all the same
	Swings.Text, Lake.Fetched, (Lake :: any).Asked = true, nil, nil
	Presentation.cue(cue("Telegraph", { move = "UnbrokenGlaive", kind = "PerilousCut", impact = clock + 0.5, pulse = 1, arc = 160, radius = 11 }), { Model = (actor()) })
	check("the switch by name fetches the water ahead", (Lake :: any).Fetched == true)
	check("and the light of a parry and of a blow on a body, for him", (Lake :: any).Asked ~= nil)
	Swings.Text, Lake.Fetched = nil, nil
	run(clock + 0.8)
end
do -- every sound of his has a stand-in that is a sound: HuntLeap stood in for by a PICTURE was silent (26 Dec 2026)
	local audio = fs.readFile("src/shared/PresentationAssets.luau")
	audio = string.sub(audio, 1, (assert(string.find(audio, "Assets.Textures", 1, true))))
	local mute = {}
	for _, layers in Data.Sfx do for _, layer in layers do if not string.find(audio, `%f[%w_]{layer.StandIn} = "rbxassetid://%d`) then table.insert(mute, layer.StandIn) end end end
	if #mute > 0 then print("no such sound:", table.concat(mute, " ")) end
	check("every stand-in is a sound the game has", #mute == 0)
end
-- Combat's new attacks: each cut is heard and leaves its trail; with his new swings the lake is torn up behind the blade, and nothing of today's fan is drawn
for _, named in { false, true } do
	Swings.Named = named
	local him, edge = actor()
	local from = { Model = him }
	local folder = camera:FindFirstChild("ShenFx")
	if folder then folder:ClearAllChildren() end
	table.clear(played); table.clear(Lake.Thrown)
	local function heard(key) local n = 0; for _, s in played do if s.Key == key then n += 1 end end; return n end
	local first = clock + 0.8
	for n, at in { 0, 0.55, 1.37 } do
		Presentation.cue(cue("Telegraph", { move = "UnbrokenGlaive", kind = "PerilousCut", impact = first + at, pulse = n, arc = if n == 1 then 160 elseif n == 2 then 120 else 60, radius = 11, ends = if n == 3 then "Down" else nil }), from)
	end
	run(first - 0.05)
	edge:FindFirstChild("BladeTip").CFrame = CF.new(3, 0, 0) -- it runs to his right
	run(first + 0.02)
	check("the first cut leaves a trail", named or trails(edge) ~= nil)
	run(first + 1.6)
	check("three cuts, three swings", heard("GithubWhooshHeavy") == 3, heard("GithubWhooshHeavy"))
	check("the lake is torn up by each only with his new swings", #Lake.Thrown == (if named then 3 else 0), #Lake.Thrown)
	if named then
		check("as wide and as far as the cut strikes, the way the blade ran", Lake.Thrown[1].Arc == 160 and Lake.Thrown[1].Radius == 11 and Lake.Thrown[1].Turn == 1 and math.abs(Lake.Thrown[1].Begins - first) < 1e-6)
		Presentation.cue(cue("Telegraph", { move = "HesitantMoon", impact = clock + 0.3, radius = 14, arc = 140 }), from)
		run(clock + 0.5)
		local bars = 0
		for _, p in camera:FindFirstChild("ShenFx"):GetChildren() do if p.Material == Scene.Enum.Material.Neon and p.Name ~= "ShenSmear" then bars += 1 end end
		check("no bar of light is left of today's fan", #Lake.Thrown == 4 and bars == 0, bars)
	end
	table.clear(played); table.clear(Lake.Thrown)
	local lands = clock + 1.3
	Presentation.cue(cue("Telegraph", { move = "SplitLake", kind = "PerilousCut", impact = lands, arc = 40, radius = 12, pulse = 1, moves = true }), from)
	run(lands)
	local lanes = {}
	for n = 1, 9 do table.insert(lanes, { lane = true, t = lands + (if n <= 3 then 0.45 else 0.8) }) end
	Presentation.cue(cue("Telegraph", { move = "SplitLake", kind = "Pattern", stray = true, pulse = 2, impact = lands + 0.45, parts = lanes }), from)
	run(lands + 0.4)
	Presentation.sync(him, "Hitstun") -- struck in his recovery: the furrows run on, and so must their sound
	check("the split lake falls once, and the furrows are not heard before they burst", heard("Blunt") == 1 and #Lake.Thrown == (if named then 1 else 0))
	run(lands + 1)
	check("then twice, though he staggers: the middle, and the two outer ones together", heard("Blunt") == 3 and #Lake.Thrown == (if named then 1 else 0), heard("Blunt"))
	Presentation.cue(cue("Telegraph", { move = "SplitLake", kind = "Pattern", stray = true, pulse = 2, impact = clock + 0.45, parts = { { lane = true, t = clock + 0.45 } } }), from)
	Presentation.cue(cue("BossHazardCancel", { move = "SplitLake" }), from)
	run(clock + 0.6)
	check("not once more when the server takes them back", heard("Blunt") == 3, heard("Blunt"))
	table.clear(played); table.clear(Lake.Thrown)
	Presentation.cue(cue("Telegraph", { move = "UnbrokenGlaive", kind = "PerilousCut", impact = clock + 0.45, back = true, arc = 90, radius = 8, ends = "Butt", pulse = 3 }), from)
	run(clock + 0.5)
	check("the butt end draws no edge and no water", not trails(edge) and #Lake.Thrown == 0 and heard("GithubWhooshHeavy") == 1)
	table.clear(played)
	Presentation.cue(cue("Telegraph", { move = "Pursuit", kind = "Leap", impact = clock + 0.7, radius = 18 }), from)
	run(clock + 0.8)
	check("his leap is heard and seen only with his new swings", heard("Blunt") == (if named then 1 else 0) and #Lake.Thrown == (if named then 1 else 0))
	if named then check("water stands up all round where he comes down", Lake.Thrown[1].Arc == 360 and Lake.Thrown[1].Radius == 18) end
	for name, cuts in { RisingLake = { { 0.8, 60 }, { 1.53, 60 }, { 2.1, 40 } }, TurningStaff = { { 0.77, 90, true }, { 1.82, 300 } }, TurningTide = { { 0.76, 160 }, { 1.36, 160 }, { 2.1, 300 } } } do -- told cut by cut (`moves`), by no name of ours
		run(clock + 0.6)
		table.clear(played); table.clear(Lake.Thrown)
		local begins, edges, open = clock, 0, nil
		for n, cut in cuts do
			Presentation.cue(cue("Telegraph", { move = name, kind = "PerilousCut", impact = begins + cut[1], pulse = n, arc = cut[2], radius = 9, back = cut[3], moves = true }), from)
			if not cut[3] then edges += 1 end
			open = begins + cut[1] + 0.25 -- a wide sweep runs on past the player, and its trail with it
		end
		run(open)
		check(`{name}: heard at each of its cuts`, heard("GithubWhooshHeavy") == #cuts, heard("GithubWhooshHeavy"))
		check(`{name}: the lake is torn up by each edge, never by the butt end`, #Lake.Thrown == (if named then edges else 0), #Lake.Thrown)
		if not named then check(`{name}: the last trail is as long as the sweep`, (trails(edge) ~= nil) == (cuts[#cuts][2] > 180)) end
	end
	him.Parent = nil
	run(clock + 0.1)
end
Swings.Named = false
print(string.format("shen presentation: %d passed, %d failed (engine fakes; Studio look and sound separate)", passed, failed))
if failed > 0 then error("shen presentation regression failed") end
