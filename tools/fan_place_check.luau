--!nonstrict
-- See tools/qa/fan_place_check.py.
local fs, luau, rb = require("@lune/fs"), require("@lune/luau"), require("@lune/roblox")
local V, CF = rb.Vector3, rb.CFrame
local data = require("./_fan_rows")
local source = string.gsub(fs.readFile(data.look), "\r\n", "\n")
local from = assert(string.find(source, "local MEET = {", 1, true))
local text = string.sub(source, from, assert(string.find(source, "\nend\n", from, true)) + 4) .. "return meet"
local view, wide, shot = { CFrame = CF.new() }, 1, nil
local nothing = function() end
local env = { Vector3 = V, Color3 = rb.Color3, NumberSequence = rb.NumberSequence, ColorSequence = rb.ColorSequence, Enum = rb.Enum, UP = V.yAxis, ALONG = "along", Lighting = {},
	Workspace = { CurrentCamera = view }, Instance = { new = function() return {} end }, range = function(a) return a end, between = function(a, b) return if wide > 0 then b else a end, seq = nothing,
	Comfort = { mayFlash = function() return true end, reducedFlashes = function() return true end, flash = function(x) return x end }, Kit = { add = nothing, after = nothing, tween = nothing },
	Fx = { arrived = function() return true end, holder = function(_, _, where) return where end, burst = function(where, n, props) if string.find(props.Texture, "FAN") then shot = { At = where, P = props } end end,
		flatUnit = function(v) return v end, strip = function() return { Beam = {} } end, bend = nothing, drive = nothing } }
local meet = luau.load(text, { environment = env })()
-- How much of the look's lamps falls on his head: the look's own function, with the lamps written down instead of lit. Only where the row says where his head is.
local lamps = {}
local starts = assert(string.find(source, "\nfunction Hits.parry", 1, true))
local constant = string.match(source, "\nlocal MEETS = [^\n]*") or ""
local parry = "local Hits = {}" .. constant .. string.sub(source, starts, (assert(string.find(source, "\nend\n", starts, true))) + 4) .. "return Hits.parry"
local light = luau.load(parry, { environment = { Vector3 = V, math = math, Enum = rb.Enum, UP = V.yAxis, WARM = 0, either = function() return 1 end, flat = function(v) return V.new(v.X, 0, v.Z).Unit end,
	casting = function() return {} end, Surfaces = { ground = function() return nil end }, meet = function() return true, V.yAxis end, coals = nothing, Sparks = {},
	Fx = { holder = function(_, _, where) return where end, glow = function(_, where, _, range, peak) table.insert(lamps, { where, range, peak }) end } } })()
local stand = { Group = function() return {} end }
local brightest = -1
for _, r in data.rows do
	if r[10] then
		table.clear(lamps)
		light(stand, V.new(r[1], r[2], r[3]), V.new(0, 0, -r[13]), V.yAxis, V.new(r[10], r[11], r[12])) -- the player stands at 0, he in front
		local sum = 0
		for _, l in lamps do sum += l[3] * math.max(0, 1 - (l[1] - V.new(r[10], r[11], r[12])).Magnitude / l[2]) ^ 2 end
		brightest = math.max(brightest, sum)
		if data.told then print(string.format("LIGHT %.2f at head %.1f %.1f %.1f, point %.1f %.1f %.1f, %d lamps", sum, r[10], r[11], r[12], r[1], r[2], r[3], #lamps)) end
	end
end
local worst, jumped, bad, cases, sides, last, turns = 0, 0, 0, 0, { L = 0, R = 0 }, "", { 0, 0 }
for _, r in data.rows do
	local point, eye, ahead = V.new(r[1], r[2], r[3]), V.new(r[4], r[5], r[6]), V.new(r[7], r[8], r[9])
	for _, floor in { false, -3.19 } do
		for turn = 0, 345, 15 do
			for tilt = -75, 75, 25 do
				for _, w in { 0, 1 } do
					wide, shot = w, nil
					view.CFrame = CF.lookAt(eye, eye + ahead)
					local way = CF.Angles(0, math.rad(turn), 0) * CF.Angles(math.rad(tilt), 0, 0) * V.new(0, 0, -1)
					if not meet({ Trove = {} }, point, way, floor or nil, floor ~= false) or not shot then error("no fan drawn") end
					local p = shot.P
					assert(p.Orientation == nil or p.Orientation == rb.Enum.ParticleOrientation.FacingCamera, "not laid to the lens: this check cannot judge it")
					local side = if string.find(p.Texture, "FAN_L") then "L" else "R"
					local size = p.Size.Keypoints[1] -- a single number comes back as one from the stand-in datatypes
					size = (if type(size) == "number" then size else size.Value) * 2 -- drawn twice as wide as its Size
					assert(size > 10 and size < 20, "the fan is " .. size .. " studs wide")
					-- where the fire is seen with the camera as given
					local function off(c)
						local a = math.rad(p.Rotation)
						local x, y = data[side][1] * size, data[side][2] * size
						return (shot.At + c.RightVector * (x * math.cos(a) - y * math.sin(a)) + c.UpVector * (x * math.sin(a) + y * math.cos(a)) - point).Magnitude
					end
					local d = off(view.CFrame)
					cases += 1; sides[side] += 1
					turns[1], turns[2] = math.min(turns[1], p.Rotation), math.max(turns[2], p.Rotation)
					if d > worst then worst = d; last = string.format("point %s, slide %s, turned %.0f", tostring(point), tostring(way), p.Rotation) end
					if d > 0.5 then bad += 1 end
					for _, by in { { 6, 0 }, { -6, 0 }, { 0, 4 }, { 0, -4 } } do -- the kick at the contact or a hitch: the lens has turned before the picture is drawn
						jumped = math.max(jumped, off(view.CFrame * CF.Angles(math.rad(by[2]), math.rad(by[1]), 0)))
					end
				end
			end
		end
	end
end
print(string.format("%d recorded parries, %d cases (%d left, %d right), turned %.0f to %.0f degrees ¦ fire in the picture: R %.3f right %.3f up, L %.3f right %.3f up ¦ fire beside the meeting at worst %.2f studs (%s), %d over 0.5 ¦ with the lens turned 6 degrees after it: %.2f",
	#data.rows, cases, sides.L, sides.R, turns[1], turns[2], data.R[1], data.R[2], data.L[1], data.L[2], worst, last, bad, jumped) .. string.format(" ¦ lamps on his head at most %.2f", brightest))
if bad > 0 or jumped > 0.5 then error("fan_place_check failed") end
