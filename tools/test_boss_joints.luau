--!strict
-- The joints a boss's body has beyond the fifteen limbs (BossJoints): nothing slides or stretches, switched off the body is drawn as before, his fists lie on the shaft. Offline maths only, no Studio.
local Roblox = require("@lune/roblox")
local Scene = require("./rig_scene")
local Joints = Scene.load("src/client/Controllers/BossJoints.luau", {})
local Data = Scene.load("src/shared/BossJointData.luau", {})
local Rigs = Scene.load("src/shared/BossRigs.luau", {})
local V3, CF = Roblox.Vector3, Roblox.CFrame

local passed, failed = 0, 0
local function check(name: string, condition: boolean)
	if condition then passed += 1 else failed += 1; print("FAIL " .. name) end
end
local function apart(a: any, b: any): number
	local _, turn = (a.Rotation:Inverse() * b.Rotation):ToAxisAngle()
	return (a.Position - b.Position).Magnitude + math.abs(turn)
end
local SCALE = 1.3
local PARENT = { UpperTorso = "LowerTorso", Head = "UpperTorso", RightUpperArm = "UpperTorso", RightLowerArm = "RightUpperArm", RightHand = "RightLowerArm", LeftUpperArm = "UpperTorso", LeftLowerArm = "LeftUpperArm",
	LeftHand = "LeftLowerArm", RightUpperLeg = "LowerTorso", RightLowerLeg = "RightUpperLeg", RightFoot = "RightLowerLeg", LeftUpperLeg = "LowerTorso", LeftLowerLeg = "LeftUpperLeg", LeftFoot = "LeftLowerLeg" }
local ORDER = { "UpperTorso", "Head", "RightUpperArm", "RightLowerArm", "RightHand", "LeftUpperArm", "LeftLowerArm", "LeftHand", "RightUpperLeg", "RightLowerLeg", "RightFoot", "LeftUpperLeg", "LeftLowerLeg", "LeftFoot" }

for template, data in Data do
	local grip = Rigs.ByTemplate[template].Grip
	local random = 7
	local function some(most: number): number -- the same poses every run
		random = (random * 16807) % 2147483647
		return (random / 2147483647 * 2 - 1) * most
	end
	local function pose(most: number): any
		local moves: any = { LowerTorso = CF.new(some(20), some(2), some(20)) * CF.Angles(some(most), some(3), some(most)) }
		for _, name in ORDER do
			local at = data.Limbs[name] * SCALE
			moves[name] = moves[PARENT[name]] * CF.new(at) * CF.Angles(some(most), some(most), some(most)) * CF.new(-at)
		end
		moves.Glaive = moves.RightHand
		return moves
	end
	local function solve(moves: any, on: boolean, state: any): any
		local out = table.clone(moves)
		Joints.solve(data, out, SCALE, -4, grip, state, 1, on)
		return out
	end

	local slide, late, wrist, off, turned = 0, 0, 0, 0, 0
	for _ = 1, 200 do
		local was = pose(0.6)
		local plain, new = solve(was, false, { Right = 1, Left = 1 }), solve(was, true, { Right = 1, Left = 1 })
		for name, move in was do
			off = math.max(off, apart(plain[name], move))
			if not table.find(Joints.Redrawn, name) then late = math.max(late, apart(new[name], move)) end
		end
		off = math.max(off, apart(plain.Chest, was.UpperTorso), apart(plain.Skull, was.Head), apart(plain.RightIndex3, was.RightHand), apart(plain.LeftToes, was.LeftFoot))
		late = math.max(late, apart(new.Chest, was.UpperTorso), apart(new.Skull, was.Head))
		for _, j in data.Joints do slide = math.max(slide, (new[j.Name] * (j.At * SCALE) - new[j.Parent] * (j.At * SCALE)).Magnitude) end
		for _, limb in { "UpperTorso", "Head", "RightHand", "LeftHand" } do
			local at = data.Limbs[limb] * SCALE
			wrist = math.max(wrist, (new[limb] * at - was[limb] * at).Magnitude)
		end
		for _, side in { "Right", "Left" } do -- the twist joint takes half the hand's turn about the forearm
			local line = ((data.Limbs[side .. "Hand"] - data.Limbs[side .. "LowerArm"])).Unit
			local _, turn = (new[side .. "LowerArm"].Rotation:Inverse() * new[side .. "ForearmTwist"].Rotation):ToAxisAngle()
			turned = math.max(turned, math.abs(turn)); assert(line.Magnitude > 0)
		end
	end
	check(`switched off nothing is drawn elsewhere ({off})`, off < 1e-3)
	check(`switched on, the limbs keep their places ({late})`, late < 1e-3)
	check(`no joint slides or stretches ({slide})`, slide < 1e-3)
	check(`waist, neck and wrists stay in their sockets ({wrist})`, wrist < 1e-3)
	check("the forearm twists, never past half a turn", turned > 0.05 and turned < math.pi / 2 + 0.01)

	local rest: any = { LowerTorso = CF.new(), Glaive = CF.new() }
	for _, name in ORDER do rest[name] = CF.new() end
	local held = solve(rest, true, { Right = 0, Left = 0 })
	local seat, line = data.Seats.Right, grip.Line
	local palm, way = held.RightHand * (seat.At * SCALE), (held.RightHand.Rotation * seat.Way).Unit
	local near, along = math.huge, 0
	for i = 1, #line - 1 do
		for k = 0, 1000 do
			local d = (palm - line[i]:Lerp(line[i + 1], k / 1000) * SCALE).Magnitude / SCALE
			if d < near then near, along = d, math.abs(way:Dot((line[i + 1] - line[i]).Unit)) end
		end
	end
	local _, by = held.RightHand:ToAxisAngle()
	print(`the shaft misses the fist's middle by {near}, lies {math.deg(math.acos(math.min(along, 1)))} degrees off the knuckles; the drawn hand turned {math.deg(by)} degrees`)
	-- an old clip was drawn for the bent shaft (0.040 off); his wrist only turns, so the straight one lies 0.071 off. New clips are held to the grip gate instead.
	check("an old clip's shaft lies in the right fist", near < 0.075 and along > math.cos(math.rad(12)))
	local straight = { seat.At - seat.Way * 2, seat.At + seat.Way * 2 }
	check("a hand already closed round the shaft does not turn", apart(Joints.seat(CF.new(), data.Limbs.RightHand, seat, straight), CF.new()) < 1e-3)
	if data.Joints[#data.Joints].Face then -- a mouth and eyelids
		local where: any = {}
		for _, j in data.Joints do where[j.Name] = j.At * SCALE end
		local chin, rim = where.Jaw + V3.new(0, -0.3, -0.3), where.RightUpperLid + V3.new(0, 0.02, -0.05)
		local quiet, speaks = solve(rest, true, { Right = 1, Left = 1 }), solve(rest, true, { Right = 1, Left = 1, Jaw = 1, Lids = 1 })
		check("mouth and lids stay as sculpted until a scene moves them", apart(quiet.Jaw, quiet.Skull) + apart(quiet.RightUpperLid, quiet.Skull) < 1e-4)
		check("the chin goes down and back, the upper lid comes down, the hinge stays", (speaks.Jaw * chin).Y < chin.Y - 0.05 and (speaks.Jaw * chin).Z > chin.Z
			and (speaks.RightUpperLid * rim).Y < rim.Y - 0.01 and (speaks.Jaw * where.Jaw - where.Jaw).Magnitude < 1e-4)
		check("switched off, no scene moves them", apart(solve(rest, false, { Right = 1, Left = 1, Jaw = 1, Lids = 1 }).Jaw, CF.new()) < 1e-4)
	end
	local state = { Right = 1, Left = 1 }
	local away = table.clone(rest)
	away.LeftHand = CF.new(0, 0, 6)
	solve(away, true, state)
	check("a hand away from the shaft opens, the other stays shut", state.Left < 0.05 and state.Right > 0.95)
end
do -- what a clip draws on the new joints (joint_table.py) is played beside it, and wins over what is worked out here
	local name, data = "AsuraBoss_GrandmasterShen_P1_V1", Data.AsuraBoss_GrandmasterShen_P1_V1
	local clip = Joints.decode(Scene.load("src/shared/BossClipTurns/GrandmasterShen_P1_Awaken.luau", {}))
	local known = { UpperTorso = true, Head = true }
	for _, j in data.Joints do known[j.Name] = true end
	local all, most = true, 0
	for joint, keys in clip do
		all = all and known[joint] == true and #keys >= 1
		for _, k in keys do most = math.max(most, math.abs(k.XVector.Magnitude - 1), k.Position.Magnitude) end
	end
	check("a clip's table names only joints he has, and holds turns only", all and most < 1e-4)
	local grip, up = Rigs.ByTemplate[name].Grip, CF.Angles(0.5, 0, 0)
	local drawn = { RightIndex1 = { CF.new(), up }, LeftShoulderBlade = { up }, UpperTorso = { CF.new() }, RightHand = nil }
	local function run(voices: any, on: boolean?): any
		local moves: any = { LowerTorso = CF.new(), Glaive = CF.new() }
		for _, limb in ORDER do moves[limb] = CF.new() end
		moves.UpperTorso = CF.Angles(0.4, 0, 0)
		Joints.solve(data, moves, SCALE, -4, grip, { Right = 1, Left = 1 }, 1, on ~= false, voices)
		return moves
	end
	local plain, full = run(nil), run({ { Clip = drawn, At = 0.5, Share = 1 } })
	check("a key between two pictures is read half way", apart(full.RightIndex1.Rotation, CF.Angles(0.25, 0, 0)) < 1e-3)
	check("one key holds for the whole clip", apart((full.Chest:Inverse() * full.LeftShoulderBlade).Rotation, up) < 1e-3)
	check("the drawn hand stays as the clip has it", apart(full.RightHand, CF.new()) < 1e-4 and apart(plain.RightHand, CF.new()) > 0.01)
	check("the drawn lower back wins", apart(full.UpperTorso, CF.new()) < 1e-4 and apart(plain.UpperTorso, CF.new()) > 0.05)
	check("joints the table leaves out follow the rule", apart(full.LeftIndex1, run(nil).LeftIndex1) < 1e-3)
	check("a clip without a table changes nothing", apart(run({ { At = 0.5, Share = 1 } }).RightIndex1, plain.RightIndex1) < 1e-4 and apart(run({}).RightHand, plain.RightHand) < 1e-4)
	local function folder(children: any): any return { FindFirstChild = function(_, n) return children[n] end } end
	local none, empty = Joints.turns(folder({})), Joints.turns(folder({ BossClipTurns = folder({}) }))
	local shown = Joints.voices({ { Name = "GrandmasterShen_P1_StalkLeftShoulder", Priority = { Value = 0 }, WeightCurrent = 1, TimePosition = 1, Length = 2 } }, none)
	check("without its table, or without the folder, the clip plays on by the rule", none("Awaken") == nil and empty("Awaken") == nil and #shown == 1 and shown[1].Clip == nil
		and apart(run(shown).RightHand, plain.RightHand) < 1e-4)
	local half = run({ { Clip = drawn, At = 1, Share = 0.5 }, { At = 0, Share = 0.5 } }).RightHand
	check("half faded in, the hand is half way", apart(half, CF.new()) > 0.005 and apart(half, CF.new()) < apart(plain.RightHand, CF.new()))
	check("switched off, a table does nothing", apart(run({ { Clip = drawn, At = 1, Share = 1 } }, false).RightIndex1, CF.new()) < 1e-4)
	local function track(clipName: string, rank: number, weight: number): any return { Name = clipName, Priority = { Value = rank }, WeightCurrent = weight, TimePosition = 1, Length = 2 } end
	local asked = {}
	local shares = Joints.voices({ track("Idle", 0, 1), track("Blow", 2, 0.25), track("Core", 1000, 1), track("Out", 2, 0) }, function(n) asked[n] = true; return nil end)
	check("the higher clip takes its weight, the next one what is left", #shares == 2 and math.abs(shares[1].Share - 0.25) < 1e-6 and math.abs(shares[2].Share - 0.75) < 1e-6 and shares[1].At == 0.5 and not asked.Core)
end
print(`{passed} passed, {failed} failed`)
if failed > 0 then error("boss joints") end
