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
check(pose:find("pcall(onPlant, self.Model", 1, true) ~= nil and pose:find("if onPlantFx and not release then", 1, true) ~= nil
	and pose:find("pcall(onPlantFx, self.Model", 1, true) ~= nil, "both hooks called, dust never on a release")
local boot = fs.readFile("src/client/Bootstrap.client.luau")
check(boot:find("GroundFx.start()", 1, true) ~= nil and boot:find("stopGroundFx()", 1, true) ~= nil, "bootstrap starts and stops GroundFx")
check(fs.readFile("default.project.json"):find('"GroundFx"', 1, true) ~= nil, "GroundFx mapped in the project")

print(string.format("ground_fx: %d passed, %d failed", passed, failed))
if failed > 0 then error("ground_fx failed") end
