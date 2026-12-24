--!strict
-- How a player's bloodstain looks (WorldService.placeStain owns what it is and does): old blood soaked into the ground they fell on, torn
-- and uneven, never a disc, with an ember left in it that glows up and dies away by itself. Built once on the server and left alone: no
-- script runs for it, and fewer than twenty small sprites are alive at a time. With Workspace.AsuraNoBlood set (off when absent) it is a burnt
-- place instead, soot with embers in it: the same size, the same light, the same wisp to find it by.
local Textures = require(script.Parent.PresentationAssets).Textures
local Look = {}

local rgb = Color3.fromRGB
-- Each soaked patch: its picture, where it lies and how large it is (studs), its turn (degrees), its colour, how clear it is. The picture
-- of a splash is the same on its left and right, so no two lie the same way and one is pulled out long.
local PATCHES: { { any } } = {
	{ "Smoke", 0.2, -0.1, 6.8, 5, 20, rgb(26, 5, 7), 0 }, { "Smoke", -0.5, 0.5, 5.2, 6.4, 118, rgb(30, 5, 8), 0.1 },
	{ "GithubFlame", 0.1, 0.2, 4.3, 5.1, 74, rgb(40, 5, 9), 0.06 }, { "GithubFlame", 1.3, -0.9, 2.7, 3.3, 211, rgb(58, 7, 12), 0.14 },
	{ "GithubFlame", -1.9, 1.2, 1.5, 4.6, 306, rgb(34, 5, 8), 0.18 }, { "BloodStain", 1.7, 1.9, 3.6, 2.4, 160, rgb(42, 6, 10), 0.22 },
}

-- The same patches burnt: { its colour, how clear it is, a picture of its own if the first is a splash }.
local BURNT: { { any } } = { { rgb(15, 13, 14), 0 }, { rgb(19, 16, 17), 0.1 }, { rgb(30, 23, 22), 0.06 }, { rgb(48, 30, 22), 0.14 }, { rgb(24, 19, 19), 0.18 }, { rgb(28, 23, 23), 0.22, "Smoke" } }

local function flat(name: string, size: Vector3, cf: CFrame, parent: Instance): Part
	local p = Instance.new("Part")
	p.Name, p.Size, p.CFrame, p.Transparency = name, size, cf, 1
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.Parent = parent
	return p
end
local function curve(points: { { number } }): NumberSequence
	local keys = {}
	for n, k in points do keys[n] = NumberSequenceKeypoint.new(k[1], k[2]) end
	return NumberSequence.new(keys)
end

-- Where the blood lies under a body that fell at `at`: on the ground, tilted with it. Whoever is standing there is not the ground.
function Look.ground(at: Vector3): CFrame
	local params = RaycastParams.new()
	local skip: { Instance } = {}
	params.FilterType, params.RespectCanCollide, params.IgnoreWater = Enum.RaycastFilterType.Exclude, true, true
	for _ = 1, 6 do
		params.FilterDescendantsInstances = skip
		local hit = workspace:Raycast(at + Vector3.yAxis * 1.5, -Vector3.yAxis * 14, params)
		if not hit then break end
		local body = hit.Instance:FindFirstAncestorOfClass("Model")
		while body and not body:FindFirstChildOfClass("Humanoid") do body = body:FindFirstAncestorOfClass("Model") end
		if body then table.insert(skip, body); continue end
		local up = if hit.Normal.Y > 0.3 then hit.Normal else Vector3.yAxis
		local right = up:Cross(Vector3.zAxis).Unit
		return CFrame.fromMatrix(hit.Position + up * 0.04, right, up)
	end
	return CFrame.new(at - Vector3.yAxis * 2.8)
end

-- Lays the look under `part`, which stands on the ground. `seed` turns the whole and stretches it a little, so two stains differ.
function Look.lay(part: BasePart, seed: number)
	local random, burnt = Random.new(seed), workspace:GetAttribute("AsuraNoBlood") == true
	local base = part.CFrame * CFrame.Angles(0, random:NextNumber(0, 2 * math.pi), 0)
	for n, p in PATCHES do
		local other = if burnt then BURNT[n] else nil
		local id = (Textures :: any)[if other then other[3] or p[1] else p[1]]
		if not id or id == "" then continue end
		local size = Vector3.new(p[4] * random:NextNumber(0.85, 1.15), 0.02, p[5] * random:NextNumber(0.85, 1.15))
		local patch = flat("Soaked", size, base * CFrame.new(p[2], n * 0.004, p[3]) * CFrame.Angles(0, math.rad(p[6] + random:NextNumber(-14, 14)), 0), part)
		local decal = Instance.new("Decal")
		decal.Texture, decal.Face, decal.Color3, decal.Transparency, decal.Parent = id, Enum.NormalId.Top, if other then other[1] else p[7], if other then other[2] else p[8], patch
	end
	if Textures.Smoke == "" then return end
	-- What is still in it: two or three slow glows inside the blood, each somewhere else, that swell and go out over about five seconds
	local heart = flat("Ember", Vector3.new(2.1, 0.02, 1.5), base * CFrame.new(0.3, 0.05, -0.2), part)
	local breath = Instance.new("ParticleEmitter")
	breath.Name, breath.Texture, breath.Rate, breath.Lifetime = "Breath", Textures.Smoke, 0.55, NumberRange.new(4, 6)
	breath.Orientation, breath.EmissionDirection, breath.Speed, breath.SpreadAngle = Enum.ParticleOrientation.VelocityPerpendicular, Enum.NormalId.Top, NumberRange.new(0.012), Vector2.new(0, 0)
	breath.Rotation, breath.RotSpeed, breath.LightEmission, breath.LightInfluence = NumberRange.new(0, 360), NumberRange.new(-3, 3), 0.85, 0
	breath.Color = if burnt then ColorSequence.new(rgb(246, 116, 44), rgb(150, 52, 18)) else ColorSequence.new(rgb(236, 72, 34), rgb(150, 18, 14))
	-- soot throws back less light than red: at night the burnt place stood out 15 to 22 percent less, so its embers are larger and fuller
	local more, clear = if burnt then 1.3 else 1, if burnt then 0.14 else 0
	breath.Size = curve({ { 0, 1.8 * more }, { 0.5, 3.1 * more }, { 1, 2.4 * more } })
	breath.Transparency = curve({ { 0, 1 }, { 0.42, 0.3 - clear }, { 0.58, 0.34 - clear }, { 1, 1 } })
	breath.Parent = heart
	-- a thin red wisp that leans as it climbs, so the place is found from across a field, and now and then a spark in it
	local wisp = Instance.new("ParticleEmitter")
	wisp.Name, wisp.Texture, wisp.Rate, wisp.Lifetime = "CrimsonWraith", Textures.Smoke, 2.6, NumberRange.new(2.2, 3.8)
	wisp.EmissionDirection, wisp.Speed, wisp.SpreadAngle, wisp.Acceleration, wisp.Drag = Enum.NormalId.Top, NumberRange.new(0.7, 1.6), Vector2.new(12, 12), Vector3.new(0.16, 0.12, 0.05), 0.2
	wisp.Rotation, wisp.RotSpeed, wisp.LightEmission, wisp.LightInfluence = NumberRange.new(0, 360), NumberRange.new(-16, 16), 0.5, 0.2
	wisp.Color = if burnt then ColorSequence.new(rgb(226, 112, 52), rgb(64, 50, 48)) else ColorSequence.new(rgb(206, 40, 32), rgb(66, 9, 14))
	wisp.Size, wisp.Transparency = curve({ { 0, 0.7 }, { 0.45, 1.9 }, { 1, 0.9 } }), curve({ { 0, 1 }, { 0.2, 0.5 - clear }, { 0.6, 0.68 - clear }, { 1, 1 } })
	wisp.Parent = heart
	if Textures.Ember ~= "" then
		local spark = Instance.new("ParticleEmitter")
		spark.Name, spark.Texture, spark.Rate, spark.Lifetime = "Spark", Textures.Ember, 0.9, NumberRange.new(1.6, 3)
		spark.EmissionDirection, spark.Speed, spark.SpreadAngle, spark.Acceleration = Enum.NormalId.Top, NumberRange.new(0.8, 2), Vector2.new(20, 20), Vector3.new(0.2, 0.2, 0)
		spark.LightEmission, spark.LightInfluence, spark.Color = 1, 0, if burnt then ColorSequence.new(rgb(255, 184, 104), rgb(214, 88, 30)) else ColorSequence.new(rgb(255, 150, 84), rgb(190, 34, 20))
		spark.Size, spark.Transparency = curve({ { 0, 0.34 }, { 1, 0.1 } }), curve({ { 0, 0.2 }, { 0.7, 0.45 }, { 1, 1 } })
		spark.Parent = heart
	end
	local glow = Instance.new("PointLight")
	glow.Color, glow.Range, glow.Brightness, glow.Shadows, glow.Parent = if burnt then rgb(236, 112, 48) else rgb(224, 62, 34), 9, if burnt then 0.95 else 0.7, false, heart
end

return table.freeze(Look)
