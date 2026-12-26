--!strict
-- Sparks of steel on steel, and the hot point where it touched: one look for every parry (HitLooks.parry, ParryClash).
-- A spark is a point nobody sees that draws a line of light after it: bent by its own fall, pointed at both ends, no two of a length or
-- a thickness: its head is hot and its tail a hair (widest in the middle it was a leaf). A heavy one bursts into three small ones on its way,
-- as burning steel does. Two of three leave the way the blades slide. They skip off stone and go out on water. Player feel's sparks (ParryClash 64cf7f41).
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local Comfort = require(game:GetService("ReplicatedStorage").AsurasPath.Shared.EffectsPreference) :: any
local Fx = require(script.Parent.SpellFx)
local Sparks = {}

type Spark = { Part: Part, Line: Trail, At: Vector3, Speed: Vector3, Bend: Vector3, Age: number, Life: number, Wide: number, Heat: number, Floor: number, Water: boolean, Bursts: number? }
local MOST = 110 -- at once, everybody's together
local FALL = Vector3.new(0, -72, 0)
local WHITE, GOLD = Color3.fromRGB(255, 238, 204), Color3.fromRGB(255, 168, 66)
-- By age, not along the line: white-gold as they leave, then orange, then a dull red as they fall.
local HEAT = { ColorSequence.new(WHITE, GOLD), ColorSequence.new(Color3.fromRGB(255, 206, 128), Color3.fromRGB(232, 98, 30)), ColorSequence.new(Color3.fromRGB(226, 98, 36), Color3.fromRGB(128, 34, 12)) }
-- A few long and heavy, some between, the rest thin as a hair: half their width in studs, and how long the line behind them is in seconds.
local WIDE, LONG = { 0.036, 0.024, 0.015 }, { 0.15, 0.1, 0.05 }
local PEAK = 2.5
local NEAR = 8.5 -- studs from the lens: beyond this a spark grows with the distance and stays as thick on the picture. The game's camera stands 18 away, and there hairs were gone (drawn over film 821)
local sparks: { Spark } = {}
local spare: { { Part: Part, Line: Trail } } = {}
local folder: Folder? = nil
local beat: RBXScriptConnection? = nil

local function group(): Folder
	local f = folder
	if not f or not f.Parent then
		f = Instance.new("Folder")
		f.Name, f.Parent, folder = "SteelSparks", Workspace, f
		table.clear(spare)
		table.clear(sparks)
	end
	return f :: Folder
end

local function thick(line: Trail, wide: number)
	(line.Attachment0 :: Attachment).Position, (line.Attachment1 :: Attachment).Position = Vector3.new(0, wide, 0), Vector3.new(0, -wide, 0)
end

local function burn(dt: number)
	local camera = Workspace.CurrentCamera
	local lens = if camera then camera.CFrame.Position else Vector3.zero
	for n = #sparks, 1, -1 do
		local s = sparks[n]
		s.Age += dt
		s.Speed = s.Speed * (1 - 3.4 * dt) + (FALL + s.Bend) * dt -- the air holds them: out in a blink, then they hang and fall
		s.At += s.Speed * dt
		if s.At.Y < s.Floor and s.Speed.Y < 0 then
			if s.Water then s.Age = s.Life end
			s.At = Vector3.new(s.At.X, s.Floor, s.At.Z)
			s.Speed = Vector3.new(s.Speed.X * 0.55, -s.Speed.Y * 0.42, s.Speed.Z * 0.55)
		end
		local k = s.Age / s.Life
		if k >= 1 or not s.Part.Parent then
			s.Line.Enabled = false
			s.Part.Parent = nil
			table.insert(spare, { Part = s.Part, Line = s.Line })
			sparks[n] = sparks[#sparks]
			sparks[#sparks] = nil
			continue
		end
		if s.Bursts and k > s.Bursts then
			s.Bursts = nil
			Sparks.throw(s.At, s.Speed.Unit, 3, 16, 1.5, s.Floor, s.Water)
		end
		s.Part.Position = s.At
		s.Line.Brightness = PEAK * (1 - k) ^ 1.5
		local heat = if s.Age < 0.035 then 1 elseif k < 0.55 then 2 else 3
		if heat ~= s.Heat then s.Heat, s.Line.Color = heat, HEAT[heat] end
		local away = (s.At - lens).Magnitude
		thick(s.Line, s.Wide * math.clamp((away - 3) / 3, 0, 1) * math.clamp(away / NEAR, 1, 4)) -- thinner from 6 studs, gone at 3: close to the lens a spark is a board across the picture
	end
	if #sparks == 0 and beat then beat:Disconnect(); beat = nil end
end

-- `way`: how the blades slide. `spread` 0 a jet, 2 all over the place. `floor`: the height they skip or go out at.
function Sparks.throw(at: Vector3, way: Vector3, count: number, speed: number, spread: number, floor: number?, water: boolean?)
	local parent = group()
	for n = 1, if Comfort.reduced() then math.ceil(count / 2) else count do
		if #sparks >= MOST then break end
		local one = table.remove(spare)
		if not one then
			local p, l = Instance.new("Part"), Instance.new("Trail")
			p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow, p.Transparency, p.Size, p.Name = true, false, false, false, false, 1, Vector3.one * 0.05, "Spark"
			local top, low = Instance.new("Attachment"), Instance.new("Attachment")
			top.Parent, low.Parent = p, p
			l.Attachment0, l.Attachment1, l.FaceCamera, l.LightEmission, l.LightInfluence, l.MinLength = top, low, true, 1, 0, 0.02
			l.WidthScale, l.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(0.07, 1), NumberSequenceKeypoint.new(0.35, 0.45), NumberSequenceKeypoint.new(1, 0) }), NumberSequence.new(0, 0.7)
			l.Parent = p
			one = { Part = p, Line = l }
		end
		local spark = one :: { Part: Part, Line: Trail }
		local size = if count < 20 then 3 elseif n <= 12 then 1 elseif n <= 30 then 2 else 3
		local wide = WIDE[size] * (0.7 + 0.6 * math.random())
		thick(spark.Line, wide)
		spark.Line.Color, spark.Line.Brightness, spark.Line.Lifetime, spark.Line.Enabled = HEAT[1], PEAK, LONG[size] * (0.8 + 0.5 * math.random()), false
		spark.Part.Position, spark.Part.Parent = at, parent
		spark.Line:Clear()
		spark.Line.Enabled = true
		local dir = way + Vector3.new(math.random() - 0.5, math.random() - 0.4, math.random() - 0.5) * spread * (if n % 9 == 0 then 2.6 elseif n % 3 == 0 then 1.5 else 0.75) -- the third strays, the ninth goes anywhere: with every third all round it was a firework
		if dir:Dot(way) < 0 and n % 9 ~= 0 then dir -= 2 * dir:Dot(way) * way end -- hardly any goes back against it
		local quick = if size == 1 then 0.45 + 0.4 * math.random() else 0.2 + 0.8 * math.random() ^ 1.6
		local life = if size == 1 then 0.42 + 0.4 * math.random() else 0.14 + 0.36 * math.random() ^ 1.4
		table.insert(sparks, { Part = spark.Part, Line = spark.Line, At = at, Speed = dir.Unit * speed * quick, Bend = dir:Cross(Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5)).Unit * speed * (1 + 2.6 * math.random()), Age = 0, Life = life, Wide = wide, Heat = 1, Floor = floor or -math.huge, Water = water == true, Bursts = if size == 1 then 0.25 + 0.4 * math.random() else nil })
	end
	if #sparks > 0 and not beat then beat = RunService.Heartbeat:Connect(burn) end
end

-- A blow that was foretold a parry and was none: what flies dies out in `seconds`.
function Sparks.quench(seconds: number)
	for _, s in sparks do s.Life = math.min(s.Life, s.Age + seconds) end
end

-- White heat where the steel touched, no bigger than a fist and for two pictures: bigger or longer it wipes out the face and the blades it should
-- show (film 821). Torn strokes of no two lengths, most of them the way the blades slide; never a ring, never a level line.
function Sparks.core(host: Instance, at: Vector3, way: Vector3)
	if not Comfort.mayFlash() or not Fx.arrived(Fx.TEX.Streak) then return end
	local strokes = {}
	local camera = Workspace.CurrentCamera
	local size = if camera then math.clamp((at - camera.CFrame.Position).Magnitude / 12, 1, 1.4) else 1
	for n = 1, 8 do
		local dir = (way * (if n % 3 == 0 then -0.6 else 1) + Vector3.new(math.random() - 0.5, math.random() - 0.35, math.random() - 0.5) * 1.8).Unit
		if math.abs(dir.Y) < 0.25 then dir = (dir + Vector3.new(0, 0.5, 0)).Unit end
		local s = Fx.strip(host, "Torn", Fx.TEX.Streak, ColorSequence.new(WHITE, GOLD), { ZOffset = 0.6 })
		Fx.span(s, at - dir * 0.16 * size, at + dir * size * (if n == 1 then 1.1 else 0.35 + 0.5 * math.random()), size * 0.4 * (0.6 + 0.8 * math.random()), 0.02)
		Fx.show(s, 0.95, nil, 1)
		table.insert(strokes, s)
	end
	task.delay(0.034, function()
		for _, s in strokes do s.Beam:Destroy(); s.A:Destroy(); s.B:Destroy() end
	end)
end

return Sparks
