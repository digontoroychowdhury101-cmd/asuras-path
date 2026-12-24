--!strict
-- HeavyFx: the Chain Scythe's chain at rest, through each cut and through the snare, and the dust under a launched foe.
-- Offline: nothing is drawn.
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
local wall: any, block: any, carried = nil, nil, 0
local workspaceStub: any = {
	GetServerTimeNow = function() return now end,
	Spherecast = function() return wall end,
	Raycast = function() return block end,
	CurrentCamera = { CFrame = CF.new(0, 40, 10) },
	BulkMoveTo = function(_, parts, frames)
		assert(#parts == #frames, "as many frames as parts")
		carried = #parts
		for n, part in parts do part.At = frames[n] end
	end,
}
local made: { any } = {}
local shared = waits({ PresentationAssets = Assets, EffectsPreference = { reduced = function() return false end } })
local Schema, Geometry = require("../src/simulation/WeaponSchema"), require("../src/simulation/StrikeGeometry")
local Paths: any = waits({ Shared = shared })
Paths.Simulation = waits({ WeaponSchema = waits(table.clone(Schema)), StrikeGeometry = waits(table.clone(Geometry)) })
shared.Parent = Paths
local clock, pace = 0, 1 -- os.clock, and the speed his clips play at (0 in a hit freeze)
local services: any = {
	Workspace = workspaceStub,
	RunService = { PreRender = { Connect = function(_, fn) frame = fn; return { Disconnect = function() frame = nil end } end } },
	ReplicatedStorage = waits({ AsurasPath = Paths }),
}
local Heavy = Scene.load("src/client/Controllers/HeavyFx.luau", {
	game = { GetService = function(_, name) return services[name] end },
	script = { Parent = waits({
		SpatialAudio = { at = function(key) table.insert(sounds, key) end },
		PlaybackScale = { of = function() return pace end },
		GroundFx = { kick = function(_, at, strength) table.insert(kicks, { At = at, Strength = strength }) end },
	}) },
	require = function(module) return module end,
	os = { clock = function() return clock end },
	RaycastParams = { new = function() return {} end },
	Instance = { new = function(class)
		local o: any = { ClassName = class }
		function o.Destroy(self) self.Gone = true end
		table.insert(made, o)
		return o
	end },
	task = { delay = function(seconds, run, ...) table.insert(later, { At = seconds, Run = run, With = ... }) end },
})

local stick = { Name = "WeightedChain", LocalTransparencyModifier = 0 }
local arsenal = { GetChildren = function() return { stick } end }
local function actor(id: number, at: any, weapon: string): any
	local torso, right, left = { Position = at, LocalTransparencyModifier = 0 }, { Position = at + V3.new(1, 0, 0) }, { Position = at + V3.new(-1.6, 0, 0) }
	right.CFrame, torso.CFrame = CF.new(right.Position), CF.new(at)
	return { Id = id, UpdatedAt = 0, Age = 0, Snapshot = { State = "Idle", Weapon = weapon, StateElapsed = 0, ActionSeq = 0 },
		Root = { Position = at, CFrame = CF.new(at), Parent = true },
		Model = { Parent = true, GetAttribute = function() return nil end, FindFirstChild = function(_, name)
			return if name == "UpperTorso" then torso elseif name == "RightHand" then right elseif name == "LeftHand" then left
				elseif name == "ArsenalWeapon" then arsenal else nil
		end },
		Move = function(to) torso.Position = to end }
end
local hero, foe = actor(1, V3.new(0, 3, 0), "ChainScythe"), actor(2, V3.new(0, 3, -12), "Unarmed")
local LEFT = V3.new(-1.6, 3, 0)
local state: any = { Entities = { hero, foe }, LocalId = 9, Presented = function() return nil end,
	Get = function(self, id) return self.Entities[id] end,
	OnCue = function(_, fn) listener = fn; return function() listener = nil end end }
local stop = Heavy.start(state)
local function folders(): number
	local live = 0
	for _, o in made do if o.ClassName == "Folder" and not o.Gone then live += 1 end end
	return live
end
local function at(t: number) -- on to `t`, 60 frames a second
	repeat
		local dt = math.min(1 / 60, t - now)
		now += dt
		clock = now
		frame(math.max(dt, 1e-4))
		moved = {} -- where the newest chain's links are: the weight, the links behind it, the ones between his fists
		for _, o in made do
			if o.ClassName == "Folder" then moved = {} elseif o.ClassName == "Part" then table.insert(moved, o.At or o.CFrame) end
		end
	until now >= t - 1e-6
end
local function act(name: string, move: string?, seq: number)
	hero.Snapshot = { State = name, Weapon = "ChainScythe", Move = move, StateElapsed = 0, ActionSeq = seq }
	hero.UpdatedAt = clock
end
local function wander(): number -- how far the links stray from the straight line, weight to hand
	local worst, a, b = 0, moved[1].Position, LEFT
	for n = 1, Heavy.Max do
		local f = moved[n]
		if f.Position.Y < 1000 then
			local along = (b - a).Unit
			local off = f.Position - a
			worst = math.max(worst, (off - along * off:Dot(along)).Magnitude)
		end
	end
	return worst
end

-- At rest.
at(101)
local hung = moved[1].Position
check("at rest the weight hangs under the left hand", (hung - (LEFT - V3.new(0, 1.5, 0))).Magnitude < 0.25, hung)
check("one chain for the one who carries it, and the stiff stick is put away", folders() == 1 and stick.LocalTransparencyModifier == 1)
check("the last links run between his fists", (moved[Heavy.Max + 1].Position - V3.new(1, 3, 0)).Magnitude < 1 and (moved[Heavy.Max + Heavy.Hands].Position - LEFT).Magnitude < 1)

-- Every cut: the weight is on the server's sweep for the whole of the active frames, and no frame before it is a jump.
local seq = 0
for _, id in { "ChainScythe_L1", "ChainScythe_L2", "ChainScythe_L3", "ChainScythe_Running", "ChainScythe_Art" } do
	local move
	local all = Schema.Weapons.ChainScythe
	for _, m in { all.Light[1], all.Light[2], all.Light[3], all.Heavy, all.RunningAttack, all.WeaponArt } do if m.Id == id then move = m end end
	local s, a = move.Timing.StartupSeconds, move.Timing.ActiveSeconds
	local shape = { Arc = move.Arc, Reach = move.Reach, Lunge = move.Lunge }
	seq += 1
	act("Startup", id, seq)
	at(now + 1e-4)
	local began, last, jump, low = now - 1e-4, moved[1].Position, 0, 99
	while now < began + s - 1 / 60 do
		at(now + 1 / 60)
		jump = math.max(jump, (moved[1].Position - last).Magnitude)
		last = moved[1].Position
		low = math.min(low, last.Y)
	end
	check(id .. ": no jump on the way to the blow", jump < 9, jump)
	check(id .. ": never under the floor", low > 0, low)
	local off = 0
	for k = 0, 4 do
		at(began + s + a * k / 4.01)
		local _, _, _, x, y, z = Geometry.segment(shape, k / 4.01, 0)
		off = math.max(off, (moved[1].Position - V3.new(x, y + 3, z)).Magnitude)
	end
	check(id .. ": on the server's sweep while it can hit", off < 0.9, off)
	act("Recovery", id, seq)
	last, jump = moved[1].Position, 0
	for k = 1, 40 do
		if k == 15 then act("Idle", nil, seq) end
		at(now + 1 / 60); jump = math.max(jump, (moved[1].Position - last).Magnitude); last = moved[1].Position
	end
	check(id .. ": let go without a jump, and home again", jump < 7 and (last - LEFT).Magnitude < 1.8, { jump, (last - LEFT).Magnitude })
end
-- Another player's cut is first seen part-way in, with the weight still out from the one before.
for _, seen in { 0.05, 0.1 } do
	seq += 1
	act("Startup", "ChainScythe_L1", seq); at(now + 0.2)
	seq += 1
	act("Startup", "ChainScythe_L2", seq)
	hero.Snapshot.StateElapsed = seen
	local last, jump = moved[1].Position, 0
	while hero.Snapshot.StateElapsed + clock - hero.UpdatedAt < 0.15 do at(now + 1 / 120); jump = math.max(jump, (moved[1].Position - last).Magnitude); last = moved[1].Position end
	check("first seen " .. seen .. " s in: from where the weight is, not from the middle of the path", jump < 14, jump)
	act("Idle", nil, seq); at(now + 1)
end
kicks = {}
seq += 1
act("Startup", "ChainScythe_L2", seq); at(now + 0.2); act("Recovery", "ChainScythe_L2", seq); at(now + 0.25); act("Idle", nil, seq); at(now + 0.6)
check("the crescent goes into the floor, once", #kicks == 1, #kicks)
kicks = {}
act("Startup", "ChainScythe_L1", 50); at(now + 0.17); pace = 0
local froze = moved[1].Position
at(now + 0.05)
check("a hit freeze holds the chain where it is", (moved[1].Position - froze).Magnitude < 0.5, moved[1].Position - froze)
pace = 1
block = { Distance = 6 }
act("Idle", nil, 51); at(now + 0.1); act("Startup", "ChainScythe_L1", 52); at(now + 0.17)
check("a wall stops it", (moved[1].Position - V3.new(0, 3, 0)).Magnitude < 6.2, moved[1].Position)
block = nil
act("Hitstun", nil, 53); at(now + 1)
check("struck out of a cut: it falls and comes home", (moved[1].Position - LEFT).Magnitude < 1.8)

-- The snare.
local zero = now
listener({ Kind = "SpellStartup", Source = 1, Data = { spell = "Pull", release = zero + 0.5 } })
act("Startup", "ChainScythe_Heavy", 60)
at(zero + 0.25)
check("winding up: the weight is whirled over his head", moved[1].Position.Y > 5.5, moved[1].Position)
at(zero + 0.42)
local half = moved[1].Position
check("it flies out ahead", half.Z < -3 and half.Z > -15, half)
check("and snakes on the way", wander() > 0.25, wander())
at(zero + 0.5)
check("at its full reach as the blow goes live", math.abs(moved[1].Position.Z + 15) < 0.1, moved[1].Position)
listener({ Kind = "WeaponEffect", Source = 1, Data = { effect = "Pull", target = 2 } })
at(zero + 0.55)
check("caught: the weight is in the foe's chest, the line taut", (moved[1].Position - V3.new(0, 3, -12)).Magnitude < 0.01 and wander() < 0.01, wander())
check("and it is heard", sounds[1] == "VesperChain")
foe.Move(V3.new(0, 3, -4))
at(zero + 0.65)
check("it follows the foe it drags", (moved[1].Position - V3.new(0, 3, -4)).Magnitude < 0.01)
act("Recovery", "ChainScythe_Heavy", 60)
at(zero + 0.9)
check("then it is let go and taken in", (moved[1].Position - LEFT).Magnitude < 4, moved[1].Position)
act("Idle", nil, 60)
at(zero + 1.8)
check("and hangs again", (moved[1].Position - LEFT).Magnitude < 1.8, moved[1].Position)

zero = now
act("Startup", "ChainScythe_Heavy", 61)
listener({ Kind = "SpellStartup", Source = 1, Data = { spell = "Pull", release = zero + 0.5 } })
at(zero + 0.2); act("Hitstun", nil, 62); at(zero + 0.5)
check("struck out of the wind-up: nothing is thrown", (moved[1].Position - LEFT).Magnitude < 4, moved[1].Position)
zero = now
act("Startup", "ChainScythe_Heavy", 70)
listener({ Kind = "SpellStartup", Source = 1, Data = { spell = "Pull", release = zero + 0.65 } })
at(zero + 0.1); act("Hitstun", nil, 71); at(zero + 0.4); act("Startup", "ChainScythe_L1", 72); at(zero + 0.52)
check("struck out of it and already cutting: the dead snare is not thrown", (moved[1].Position - V3.new(0, 3, 0)).Magnitude < 13, moved[1].Position)
act("Idle", nil, 73); at(now + 1)
wall = { Distance = 5 }
zero = now
act("Startup", "ChainScythe_Heavy", 63)
listener({ Kind = "SpellStartup", Source = 1, Data = { spell = "Pull", release = zero + 0.5 } })
at(zero + 0.5)
check("it stops at a wall or a guarding foe, not behind him", math.abs(moved[1].Position.Z + 6) < 0.1, moved[1].Position)
act("Idle", nil, 63); at(zero + 2); wall = nil
listener({ Kind = "SpellStartup", Source = 1, Data = { spell = "FissureSlam", release = now + 0.2 } })
listener({ Kind = "WeaponEffect", Source = 9, Data = { effect = "Pull", target = 2 } })
at(now + 0.3)
check("another move, or a thrower out of sight, throws nothing", folders() == 1 and (moved[1].Position - LEFT).Magnitude < 1.8)
workspaceStub.CurrentCamera.CFrame = CF.new(moved[1].Position + V3.new(0, 0, 2))
at(now + 0.05)
check("a weight about to pass the lens is not drawn", moved[1].Position.Y > 1000)
workspaceStub.CurrentCamera.CFrame = CF.new(0, 40, 10)
local fresh = { Name = "WeightedChain", LocalTransparencyModifier = 0 }
arsenal = { GetChildren = function() return { fresh } end }
at(now + 0.02)
check("his weapon is built again: the new stiff stick is put away too", fresh.LocalTransparencyModifier == 1)
stick = fresh
hero.Model:FindFirstChild("UpperTorso").LocalTransparencyModifier = 1
at(now + 0.05)
local seen = 0
for _, f in moved do if f.Position.Y < 1000 then seen += 1 end end
check("he is hidden: so is every link, and the stiff stick stays away", seen == 0 and stick.LocalTransparencyModifier == 1, seen)
workspaceStub.CurrentCamera.CFrame = CF.new(0, 40, 400)
at(now + 0.02)
check("out of range while hidden: the stick does not show without him", folders() == 0 and stick.LocalTransparencyModifier == 1)
workspaceStub.CurrentCamera.CFrame = CF.new(0, 40, 10)
hero.Model:FindFirstChild("UpperTorso").LocalTransparencyModifier = 0
at(now + 0.5)
check("a hanging chain moves its few links, not all of them", carried < 16, carried)
for n = 1, Heavy.Max do
	local p = moved[n].Position
	if p.Y < 1000 and p.Y > 0.5 then seen = math.max(seen, 1.2 - math.sqrt(p.X * p.X + p.Z * p.Z)) end
end
check("and hangs clear of his body", seen <= 0.1, seen)
local bones = hero.Root
hero.Root = nil
at(now + 0.02)
check("a body without its root: the chain goes, and nothing breaks", folders() == 0)
hero.Root = bones
at(now + 0.1)
hero.Snapshot.Weapon = "Jian"
at(now + 0.1)
check("another weapon in hand: the chain is gone and the stick is back", folders() == 0 and stick.LocalTransparencyModifier == 0)
hero.Snapshot.Weapon = "ChainScythe"
at(now + 0.1)

listener({ Kind = "WeaponEffect", Source = 1, Data = { effect = "Launch", target = 2 } })
local emitter
for _, o in made do if o.ClassName == "ParticleEmitter" then emitter = o end end
check("a launch bursts the ground and drags dust up after the body", #kicks == 1 and emitter ~= nil and emitter.Parent.Parent == foe.Root)
for _, l in later do l.Run(l.With) end
check("the dust stops, is cleared away, and the foe lands in dust", emitter.Enabled == false and emitter.Parent.Gone == true and #kicks == 2)

stop()
check("stopping clears the chain and the listeners", folders() == 0 and frame == nil and listener == nil)

print(string.format("heavy fx: %d passed, %d failed (offline; nothing drawn)", passed, failed))
if failed > 0 then error("heavy fx failed") end
