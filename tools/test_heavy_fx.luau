--!strict
-- HeavyFx: the Chain Scythe's chain from throw to reel, and the dust under a launched foe. Offline: nothing is drawn.
local Roblox = require("@lune/roblox")
local Scene = require("./rig_scene")
local Assets = require("../src/shared/PresentationAssets")
local V3, CF = Roblox.Vector3, Roblox.CFrame

local passed, failed = 0, 0
local function check(label: string, ok: boolean, got: any?)
	if ok then passed += 1 else failed += 1; print("FAIL " .. label, got) end
end
local function waits(t: any): any
	function t.WaitForChild(_, name) return t[name] end
	return t
end

local now, frame, listener = 100, nil :: any, nil :: any
local kicks, sounds, later, moved = {}, {}, {}, nil :: any
local wall: any = nil
local workspaceStub: any = {
	GetServerTimeNow = function() return now end,
	Spherecast = function() return wall end,
	BulkMoveTo = function(_, _parts, frames) moved = frames end,
}
local made: { any } = {}
local shared = waits({ PresentationAssets = Assets, EffectsPreference = { reduced = function() return false end } })
local services: any = {
	Workspace = workspaceStub,
	RunService = { PreRender = { Connect = function(_, fn) frame = fn; return { Disconnect = function() frame = nil end } end } },
	ReplicatedStorage = waits({ AsurasPath = waits({ Shared = shared }) }),
}
local Heavy = Scene.load("src/client/Controllers/HeavyFx.luau", {
	game = { GetService = function(_, name) return services[name] end },
	script = { Parent = waits({
		SpatialAudio = { at = function(key) table.insert(sounds, key) end },
		GroundFx = { kick = function(_, at, strength) table.insert(kicks, { At = at, Strength = strength }) end },
	}) },
	require = function(module) return module end,
	RaycastParams = { new = function() return {} end },
	Instance = { new = function(class)
		local o: any = { ClassName = class }
		function o.Destroy(self) self.Gone = true end
		table.insert(made, o)
		return o
	end },
	task = { delay = function(seconds, run, ...) table.insert(later, { At = seconds, Run = run, With = ... }) end },
})

local function actor(at: any): any
	local torso, hand = { Position = at }, { Position = at + V3.new(1, 0, 0) }
	return { Snapshot = { State = "Startup" }, Root = { Position = at, CFrame = CF.new(at), Parent = true },
		Model = { Parent = true, FindFirstChild = function(_, name) return if name == "UpperTorso" then torso elseif name == "RightHand" then hand else nil end },
		Move = function(to) torso.Position = to end }
end
local hero, foe = actor(V3.new(0, 3, 0)), actor(V3.new(0, 3, -12))
local state: any = { Get = function(_, id) return if id == 1 then hero elseif id == 2 then foe else nil end,
	OnCue = function(_, fn) listener = fn; return function() listener = nil end end }
local stop = Heavy.start(state)
local function folders(): (number, any)
	local live, last = 0, nil
	for _, o in made do if o.ClassName == "Folder" and not o.Gone then live += 1; last = o end end
	return live, last
end
local function at(t: number) now = t; moved = nil; frame() end
local function wander(): number -- how far the links stray from the straight line, weight to hand
	local worst, a, b = 0, moved[1].Position, V3.new(1, 3, 0)
	for _, f in moved do
		if f.Position.Y > -100 then
			local along = (b - a).Unit
			local off = f.Position - a
			worst = math.max(worst, (off - along * off:Dot(along)).Magnitude)
		end
	end
	return worst
end

listener({ Kind = "SpellStartup", Source = 1, Data = { spell = "Pull", release = 100.5 } })
at(100.2)
check("winding up: the chain is not seen yet", moved == nil and folders() == 1)
at(100.42)
local half = moved[1].Position
check("it flies out ahead", half.Z < -3 and half.Z > -15, half)
check("and snakes on the way", wander() > 0.25, wander())
at(100.5)
check("at its full reach as the blow goes live", math.abs(moved[1].Position.Z + 15) < 0.1, moved[1].Position)
listener({ Kind = "WeaponEffect", Source = 1, Data = { effect = "Pull", target = 2 } })
at(100.55)
check("caught: the weight is in the foe's chest, the line taut", (moved[1].Position - V3.new(0, 3, -12)).Magnitude < 0.01 and wander() < 0.01, wander())
check("and it is heard", sounds[1] == "VesperChain")
foe.Move(V3.new(0, 3, -4))
at(100.65)
check("it follows the foe it drags", (moved[1].Position - V3.new(0, 3, -4)).Magnitude < 0.01)
hero.Snapshot.State = "Recovery"
at(100.9)
check("then it is reeled in, slack", (moved[1].Position - V3.new(1, 3, 0)).Magnitude < 4 and wander() > 0.02, wander())
at(101.2)
check("and gone", folders() == 0)

hero.Snapshot.State = "Startup"
listener({ Kind = "SpellStartup", Source = 1, Data = { spell = "Pull", release = 110 } })
hero.Snapshot.State = "Hitstun"
at(109.9)
check("struck out of the wind-up: nothing is thrown", folders() == 0 and moved == nil)
hero.Snapshot.State = "Startup"
listener({ Kind = "SpellStartup", Source = 1, Data = { spell = "Pull", release = 120 } })
at(119.9); at(120.1); at(120.55)
check("a miss comes home by itself", folders() == 0)
wall = { Distance = 5 }
listener({ Kind = "SpellStartup", Source = 1, Data = { spell = "Pull", release = 125 } })
at(124.9); at(125)
check("it stops at a wall or a guarding foe, not behind him", math.abs(moved[1].Position.Z + 6) < 0.1, moved[1].Position)
at(126); wall = nil
listener({ Kind = "SpellStartup", Source = 1, Data = { spell = "FissureSlam", release = 121 } })
listener({ Kind = "WeaponEffect", Source = 9, Data = { effect = "Pull", target = 2 } })
check("another move, or a thrower out of sight, draws nothing", folders() == 0)

listener({ Kind = "WeaponEffect", Source = 1, Data = { effect = "Launch", target = 2 } })
local emitter
for _, o in made do if o.ClassName == "ParticleEmitter" then emitter = o end end
check("a launch bursts the ground and drags dust up after the body", #kicks == 1 and emitter ~= nil and emitter.Parent.Parent == foe.Root)
for _, l in later do l.Run(l.With) end
check("the dust stops, is cleared away, and the foe lands in dust", emitter.Enabled == false and emitter.Parent.Gone == true and #kicks == 2)

listener({ Kind = "SpellStartup", Source = 1, Data = { spell = "Pull", release = 130 } })
stop()
check("stopping clears the chain and the listeners", folders() == 0 and frame == nil and listener == nil)

print(string.format("heavy fx: %d passed, %d failed (offline; nothing drawn)", passed, failed))
if failed > 0 then error("heavy fx failed") end
