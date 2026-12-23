--!strict
-- GroundFx (styl-vfx coverage B1): surface kinds, kick strength, culling, the per-second budget and reduced effects.
local Roblox = require("@lune/roblox")
local fs = require("@lune/fs")
local Scene = require("./rig_scene")
local Assets = require("../src/shared/PresentationAssets")
local V3 = Roblox.Vector3

local passed, failed = 0, 0
local function check(ok: boolean, label: string)
	if ok then passed += 1 else failed += 1; print("FAIL " .. label) end
end

local emitted: { [string]: number } = {}
local function fakeInstance(class: string): any
	local o: any = { ClassName = class }
	o.Emit = function(self, n) emitted[self.Name] = (emitted[self.Name] or 0) + n end
	o.Destroy = function() end
	return o
end

local reduced = false
local floor = "Sand"
local cameraAt = V3.new(0, 6, 10)
local shared: any = {
	PresentationAssets = Assets,
	EffectsPreference = { reduced = function() return reduced end },
}
function shared.WaitForChild(self, name) return self[name] end
local root: any = { Shared = shared }
function root.WaitForChild(self, name) return self[name] end
local rs: any = { AsurasPath = root }
function rs.WaitForChild(self, name) return self[name] end
local actorPose: any = {}
local parent: any = { ActorPose = actorPose }
function parent.WaitForChild(self, name) return self[name] end
local workspaceStub: any = {
	Terrain = {},
	CurrentCamera = { CFrame = Roblox.CFrame.new(cameraAt) },
	Raycast = function(_, origin)
		return { Position = V3.new(origin.X, 0, origin.Z), Normal = V3.new(0, 1, 0), Material = { Name = floor } }
	end,
}
local services: any = { ReplicatedStorage = rs, Workspace = workspaceStub, Players = { LocalPlayer = nil } }
local GroundFx = Scene.load("src/client/Controllers/GroundFx.luau", {
	game = { GetService = function(_, name) return services[name] end },
	script = { Parent = parent },
	Instance = { new = fakeInstance },
	RaycastParams = { new = function() return {} end },
	os = { clock = function() return 0 end },
})

-- Surface kinds
check(GroundFx.kind("Grass") == "Grass" and GroundFx.kind("LeafyGrass") == "Grass", "grass kinds")
check(GroundFx.kind("Sand") == "Sand" and GroundFx.kind("Snow") == "Snow" and GroundFx.kind("Mud") == "Mud", "sand/snow/mud")
check(GroundFx.kind("Rock") == "Stone" and GroundFx.kind("Cobblestone") == "Stone" and GroundFx.kind("WoodPlanks") == "Wood", "stone/wood")
check(GroundFx.kind("Water") == "Water", "water")
check(GroundFx.kind("Metal") == nil and GroundFx.kind("Neon") == nil and GroundFx.kind("Glass") == nil, "no kick off metal, neon, glass")
for name, kind in GroundFx.Kinds do
	check(kind.BitTex == nil or (Assets.Textures :: any)[kind.BitTex] ~= nil, name .. " bit texture is uploaded")
	check(kind.DustN >= 1 and kind.Lift > 0, name .. " throws dust")
end
check(Assets.Textures.Smoke ~= nil, "smoke texture uploaded")

-- Strength: a sprint kicks harder than a walk, a landing harder still, and nothing runs away
local walk, sprint = GroundFx.scale(8), GroundFx.scale(16)
check(sprint > walk and walk >= 0.5 and sprint <= 1.7, "sprint > walk, both bounded")
check(GroundFx.scale(0, 60) > sprint and GroundFx.scale(40, 400) <= 1.7 + 2.4, "landing adds, bounded")

-- Kicks
local stop = GroundFx.start()
check(type(actorPose.OnPlantFx) == "function", "hooks ActorPose.OnPlantFx")
GroundFx.kick(nil, V3.new(0, 0, 0), 1)
check((emitted.SandDust or 0) >= 1 and (emitted.SandBits or 0) >= 1, "sand kick emits dust and bits")
local before = emitted.SandDust
GroundFx.kick(nil, V3.new(0, 0, 400), 1)
check(emitted.SandDust == before, "culled past 110 studs")
floor = "Metal"
GroundFx.kick(nil, V3.new(0, 0, 0), 1)
check(emitted.MetalDust == nil, "metal throws nothing")
floor = "Snow"
for _ = 1, 200 do GroundFx.kick(nil, V3.new(0, 0, 0), 1.7) end
local total = 0
for _, n in emitted do total += n end
check(total <= 90 + 12, "per-second budget caps a crowd (" .. total .. ")")
stop()
check(actorPose.OnPlantFx == nil, "stop unhooks")

-- Reduced effects thins a kick
table.clear(emitted)
local stop2 = GroundFx.start()
floor = "Sand"
GroundFx.kick(nil, V3.new(0, 0, 0), 1.6)
local full = (emitted.SandDust or 0) + (emitted.SandBits or 0)
stop2()
table.clear(emitted)
local stop3 = GroundFx.start()
reduced = true
GroundFx.kick(nil, V3.new(0, 0, 0), 1.6)
local thin = (emitted.SandDust or 0) + (emitted.SandBits or 0)
check(thin < full and thin >= 1, "reduced effects thins the kick (" .. full .. " -> " .. thin .. ")")
stop3()

-- ActorPose calls the dust hook beside the sound hook, never instead of it; the bootstrap starts and stops it
local pose = fs.readFile("src/client/Controllers/ActorPose.luau")
check(pose:find("Pose.OnPlantFx = nil", 1, true) ~= nil, "ActorPose declares OnPlantFx")
check(pose:find("for _, hook in { Pose.OnPlant or false, Pose.OnPlantFx or false }", 1, true) ~= nil
	and pose:find("if not release then\n\t\tsounded(self, leftWas, rightWas)", 1, true) ~= nil, "both hooks called, dust never on a release")
local boot = fs.readFile("src/client/Bootstrap.client.luau")
check(boot:find("GroundFx.start(state)", 1, true) ~= nil and boot:find("stopGroundFx()", 1, true) ~= nil, "bootstrap starts and stops GroundFx")
check(fs.readFile("default.project.json"):find('"GroundFx"', 1, true) ~= nil, "GroundFx mapped in the project")

-- Clip-driven ground strikes (coverage B6): a "Dig" marker kicks dirt at the part it names
do
	table.clear(emitted)
	floor = "Ground"
	local function signal()
		local fns = {}
		return { Connect = function(_, f) table.insert(fns, f); return { Disconnect = function() table.clear(fns) end } end,
			Once = function(_, f) table.insert(fns, f) end, Fire = function(_, ...) for _, f in fns do f(...) end end }
	end
	local played = signal()
	local markers: { [string]: any } = {}
	local track = { Stopped = signal(), GetMarkerReachedSignal = function(_, name) markers[name] = markers[name] or signal(); return markers[name] end }
	local blade = { Position = V3.new(1, 0.5, 0), IsA = function(_, c) return c == "BasePart" end }
	local model = { PrimaryPart = nil, FindFirstChildWhichIsA = function() return { AnimationPlayed = played } end,
		FindFirstChild = function(_, name) return if name == "ShovelBlade" then blade else nil end }
	local added = nil
	local state = { Entities = { { Model = model } }, OnEntityAdded = function(_, f) added = f; return function() added = nil end end }
	local stopClips = GroundFx.start(state)
	played:Fire(track)
	markers.Dig:Fire("ShovelBlade")
	check("a Dig marker kicks earth at the shovel blade", (emitted.EarthDust or 0) >= 1 and (emitted.EarthBits or 0) >= 1)
	local before = emitted.EarthDust
	track.Stopped:Fire()
	markers.Dig:Fire("ShovelBlade")
	check("a stopped clip's markers are let go", emitted.EarthDust == before)
	check("new entities are watched", added ~= nil)
	stopClips()
	check("stop lets go of the entity watch", added == nil)
	check("bootstrap hands GroundFx the world state", fs.readFile("src/client/Bootstrap.client.luau"):find("GroundFx.start(state)", 1, true) ~= nil)
end

-- The healing flask (FlaskFx, coverage B5): mist while drinking, motes when the heal lands, culled far away
do
	local made: { any } = {}
	local delayed: { [number]: any } = {}
	local debris: { number } = {}
	local function fake(class: string): any
		local o: any = { ClassName = class, Enabled = true, Emitted = 0 }
		o.Emit = function(self, n) self.Emitted += n end
		table.insert(made, o)
		return o
	end
	local listener: any = nil
	local rootAt = V3.new(0, 3, 0)
	local root: any = { Position = rootAt }
	local state: any = { OnCue = function(_, f) listener = f; return function() listener = nil end end,
		Get = function(_, id) return if id == 7 then { Root = root } else nil end }
	local flaskShared: any = { PresentationAssets = Assets, EffectsPreference = { reduced = function() return false end } }
	local flaskServices: any = { ReplicatedStorage = { AsurasPath = { Shared = flaskShared } },
		Workspace = { CurrentCamera = { CFrame = Roblox.CFrame.new(cameraAt) }, GetServerTimeNow = function() return 100 end },
		Debris = { AddItem = function(_, _, t) table.insert(debris, t) end },
		TweenService = { Create = function(_, inst, _, goal) return { Play = function() for k, val in goal do inst[k] = val end end } end } }
	local Flask = Scene.load("src/client/Controllers/FlaskFx.luau", {
		game = { GetService = function(_, name) return flaskServices[name] end },
		Instance = { new = fake },
		task = { delay = function(t, f) delayed[t] = f end },
		TweenInfo = { new = function() return {} end },
	})
	local stopFlask = Flask.start(state)
	listener({ Kind = "Hit", Source = 7, Data = {} })
	check("FlaskFx ignores other cues", #made == 0)
	listener({ Kind = "HealDrink", Source = 7, Data = { at = 99.6, completeAt = 101.2, duration = 1.6 } })
	local mist = made[2]
	check("a drink starts a lit, low-emission jade mist off the chest", made[1].ClassName == "Attachment" and mist and mist.Name == "FlaskMist"
		and mist.Rate > 0 and mist.LightInfluence == 1 and mist.LightEmission <= 0.25)
	local glow = made[3]
	check("a soft jade light pool warms the drinker, unshadowed", glow and glow.Name == "FlaskGlow" and glow.Brightness > 0 and glow.Brightness <= 1 and glow.Shadows == false)
	local lands
	for k in delayed do if math.abs(k - 1.2) < 1e-6 then lands = k end end
	check("the motes wait for the heal to land", lands ~= nil)
	delayed[lands]()
	local motes = made[4]
	check("when the heal lands the mist stops and motes lift", mist.Enabled == false and motes and motes.Name == "FlaskMotes" and motes.Emitted > 0
		and motes.Acceleration.Y > 0)
	check("the flask cleans itself up", debris[1] ~= nil and debris[1] >= 1.6)
	table.clear(made)
	root.Position = V3.new(0, 3, 400)
	listener({ Kind = "HealDrink", Source = 7, Data = { at = 99.6, completeAt = 101.2, duration = 1.6 } })
	check("a far drinker is culled", #made == 0)
	listener({ Kind = "HealDrink", Source = 9, Data = { completeAt = 101, duration = 1 } })
	check("an unknown drinker is ignored", #made == 0)
	stopFlask()
	check("stop unhooks the cue", listener == nil)
	local bootText = fs.readFile("src/client/Bootstrap.client.luau")
	check("bootstrap starts and stops FlaskFx", bootText:find("FlaskFx.start(state)", 1, true) ~= nil and bootText:find("stopFlaskFx()", 1, true) ~= nil)
	check("FlaskFx mapped in the project", fs.readFile("default.project.json"):find('"FlaskFx"', 1, true) ~= nil)
end

print(string.format("ground_fx: %d passed, %d failed", passed, failed))
if failed > 0 then error("ground_fx failed") end
