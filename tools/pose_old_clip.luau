--!strict
-- A clip drawn for the fifteen limbs, on Anselm's new skeleton, exactly as BossJoints draws it in the game with the switch on. Started by tools/blender/boss_rigs/anselm/clips/old_clip.py,
-- which writes the clip into JOB. 30 pictures a second; for each joint its move from rest (12 numbers, model units), one line a picture.
local Roblox = require("@lune/roblox")
local Scene = require("./rig_scene")
local Job = Scene.load("tools/pose_old_clip_job.luau", {})
local Joints = Scene.load("src/client/Controllers/BossJoints.luau", {})
local Data = Scene.load("src/shared/BossJointData.luau", {}).AsuraBoss_GrandmasterShen_P1_V1
local Rig = Scene.load("src/shared/BossRigs.luau", {}).ByTemplate.AsuraBoss_GrandmasterShen_P1_V1
local CF = Roblox.CFrame
local FPS, SCALE = 30, 1.3
local at: any, tracks: any, paths: any, last = { HumanoidRootPart = Roblox.Vector3.zero }, {}, {}, 0
for _, j in Rig.Joints do at[j.Bone] = j.At end
for _, h in Rig.Helpers do at[h.Bone] = h.At end
paths = Job.Paths
for name, keys in Job.Keys do
	tracks[name] = {}
	for _, k in keys do table.insert(tracks[name], { k[1], CF.new(table.unpack(k, 2, 13)) }) end
end
last = Job.Last
local function value(track: any, t: number): any
	if #track == 0 then return CF.new() end
	for i = #track, 1, -1 do
		if track[i][1] <= t + 1e-6 then
			local a, b = track[i], track[i + 1]
			return if b then a[2]:Lerp(b[2], (t - a[1]) / (b[1] - a[1])) else a[2]
		end
	end
	return track[1][2]
end
local drawn = if Job.Table then Joints.decode(Job.Table) else nil
local state: any, pictures = { Right = 1, Left = 1 }, {}
for picture = -30, math.floor(last * FPS + 0.5) do -- a second on the first pose first, so that the hands have closed or opened
	local t, moves = math.max(picture / FPS, 0), {} :: any
	local function move(name: string): any
		if moves[name] then return moves[name] end
		local p = (at[name] or at.LowerTorso) * SCALE
		local pose = value(tracks[name] or {}, t)
		pose = CF.new(pose.Position * SCALE) * pose.Rotation
		moves[name] = (if paths[name] then move(paths[name]) else CF.new()) * CF.new(p) * pose * CF.new(-p)
		return moves[name]
	end
	for name in at do move(name) end
	moves.HumanoidRootPart = nil
	Joints.solve(Data, moves, SCALE, -3.19 * SCALE, Rig.Grip, state, 1 / FPS, true, { { Clip = drawn, At = math.min(t / last, 1), Share = 1 } })
	if picture >= 0 then
		local row = {}
		for name, m in moves do
			local c = { m:GetComponents() }
			table.insert(row, string.format("%s %.6f %.6f %.6f %.6f %.6f %.6f %.6f %.6f %.6f %.6f %.6f %.6f", name, c[4], c[5], c[6], c[1] / SCALE, c[7], c[8], c[9], c[2] / SCALE, c[10], c[11], c[12], c[3] / SCALE))
		end
		print(`POSE closed {state.Right} {state.Left}|{table.concat(row, "|")}`)
	end
end
