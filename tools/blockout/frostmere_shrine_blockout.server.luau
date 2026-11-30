--!nocheck
-- Frostmere Frozen Waterfall Shrine: SITE BLOCKOUT (grey-box for layout approval, not final art).
-- Paste into Studio execute_luau (Server) during Play. Builds workspace.Blockout_FrostShrine from anchored Parts and
-- sets workspace attributes ShrineCam_<Name>_Eye / _Aim for the review cameras. Nothing here is saved into the place:
-- it exists only for the Play session.
--
-- Layout (proposal): the icefall cliff stands east of the Bamboo-to-Headwater climb, 650 studs from the road at z -4700, its face
-- turned west toward it. Vesperhold sits on the ridge due south (-2800, -6400), so any site south-east of the climb lines up with
-- the castle from the far road: (-2380, -5330) put the spires on the cliff's skyline and (-2150, -5100) still stood beside them.
-- Here the two are about 50 degrees apart from the far road and Vesperhold is out of the terrace view. Frame: F points from the
-- face toward the road (west), R runs along the face, heights are above Y0 (the lower terrace's ground). Override the face with
-- workspace attribute ShrineFace (Vector3 X, _, Z) to try another site without editing.
local Shared = game:GetService("ReplicatedStorage").AsurasPath.Shared
local O = require(Shared.Overworld)

local override = workspace:GetAttribute("ShrineFace")
local FACE = if override then Vector2.new(override.X, override.Z) else Vector2.new(-2000, -4720) -- cliff foot, centre of the face
local yawOverride = workspace:GetAttribute("ShrineFaceYaw") -- degrees south of west
local yaw = math.rad(if yawOverride then yawOverride else 26)
-- The face looks between the far-road glimpse (south-west) and the mid-climb (west), so both see it front-on, not edge-on.
local F = Vector3.new(-math.cos(yaw), 0, math.sin(yaw))
local R = Vector3.new(-F.Z, 0, F.X)
local function flat(lx: number, lz: number): Vector3
	return Vector3.new(FACE.X, 0, FACE.Y) + R * lx + F * lz
end
local function ground(lx: number, lz: number): number
	local p = flat(lx, lz)
	return O.heightAt(p.X, p.Z)
end
local Y0 = math.floor(ground(0, 330) + 0.5) -- lower terrace level
local PLAT = Y0 + 45 -- sanctuary platform (tower, pavilion)

local old = workspace:FindFirstChild("Blockout_FrostShrine")
if old then old:Destroy() end
local root = Instance.new("Folder")
root.Name = "Blockout_FrostShrine"
root.Parent = workspace
local groups: { [string]: Folder } = {}
local count = 0

local C = {
	rock = Color3.fromRGB(74, 76, 84), rockDark = Color3.fromRGB(52, 54, 62), snow = Color3.fromRGB(236, 240, 244),
	ice = Color3.fromRGB(196, 222, 236), iceCore = Color3.fromRGB(92, 122, 150), stone = Color3.fromRGB(118, 116, 112),
	roof = Color3.fromRGB(44, 48, 52), lacquer = Color3.fromRGB(118, 30, 26), gold = Color3.fromRGB(150, 122, 70),
	bronze = Color3.fromRGB(96, 70, 40), amber = Color3.fromRGB(255, 176, 90), avatar = Color3.fromRGB(230, 120, 40),
}

-- One part. ly is the part's BOTTOM above Y0 (so stacking reads like building); yaw/pitch/roll in degrees, local.
local function P(group: string, name: string, size: Vector3, lx: number, ly: number, lz: number, color: Color3,
	material: Enum.Material?, o: any?): BasePart
	o = o or {}
	local folder = groups[group]
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = group
		folder.Parent = root
		groups[group] = folder
	end
	local part: BasePart
	if o.Wedge then part = Instance.new("WedgePart") else part = Instance.new("Part") end
	if o.Cyl then (part :: Part).Shape = Enum.PartType.Cylinder end
	if o.Ball then (part :: Part).Shape = Enum.PartType.Ball end
	part.Name = name
	part.Size = size
	local base = flat(lx, lz) + Vector3.new(0, Y0 + ly + size.Y / 2, 0)
	part.CFrame = CFrame.lookAt(base, base + F) * CFrame.Angles(math.rad(o.Pitch or 0), math.rad(o.Yaw or 0), math.rad(o.Roll or 0))
	part.Anchored = true
	part.CanCollide = o.Walk == true
	part.CanQuery = true
	part.CastShadow = true
	part.Color = color
	part.Material = material or Enum.Material.SmoothPlastic
	part.Transparency = o.Alpha or 0
	part.TopSurface, part.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	part.Parent = folder
	count += 1
	return part
end

local rng = Random.new(20261130)
local function jit(a: number): number return rng:NextNumber(-a, a) end

---------------------------------------------------------------------------------------------------------------
-- 1. The mountain: a ~375-stud stratified face (8 beds), the notch of the upper ravine that feeds the fall, an
--    overhang above the tower, shoulders that wrap the sides and step down into the terrain, a rear mass so no back is
--    exposed, and a broken talus slope at the foot. Local -lz is into the mountain.
local FOOT = ground(0, 0) - Y0 -- cliff foot relative to Y0 (negative: the foot sits below the terrace)
local bed = 47
for i = 0, 7 do
	local y = FOOT - 30 + i * bed
	local setback = -6 * i + (if i % 2 == 0 then 0 else 7) -- alternate hard ledges and soft recessed beds
	local width = 560 - i * 22
	-- each bed is three slabs; the centre slab is missing in the top two beds (the ravine notch)
	for k, span in { { -width / 2, -40 }, { -40, 40 }, { 40, width / 2 } } do
		if k == 2 and i >= 6 then continue end
		local w = span[2] - span[1]
		local cx = (span[1] + span[2]) / 2
		local d = 150 + jit(12)
		P("Cliff", string.format("Bed%d_%d", i, k), Vector3.new(w + jit(6), bed + (if k == 2 then 0 else jit(4)), d),
			cx, y, setback - d / 2 + jit(3), if i % 2 == 0 then C.rock else C.rockDark, Enum.Material.Slate)
		if i % 2 == 0 and i > 0 then -- snow on the lip of the hard beds
			P("Cliff", string.format("Ledge%d_%d", i, k), Vector3.new(w, 1.4, 6), cx, y + bed, setback - 3, C.snow, Enum.Material.Snow)
		end
	end
end
local TOP = FOOT - 30 + 8 * bed
for k = -5, 5 do -- crown peaks along the skyline
	if k == 0 then continue end
	local h = 30 + math.abs(jit(45))
	P("Cliff", "Crown" .. k, Vector3.new(48 + jit(10), h, 70), k * 50 + jit(8), TOP - 4, -70 + jit(15), C.rock, Enum.Material.Slate,
		{ Wedge = true, Yaw = if k < 0 then 90 else -90 })
end
for s = 0, 5 do -- upper ravine behind the notch, climbing back into the range
	P("Cliff", "RavineFloor" .. s, Vector3.new(70, 10, 60), jit(6), TOP - 60 + s * 14, -170 - s * 60, C.rockDark, Enum.Material.Slate)
	P("Cliff", "RavineWallL" .. s, Vector3.new(40, 120, 64), -60, TOP - 60 + s * 14, -170 - s * 60, C.rock, Enum.Material.Slate)
	P("Cliff", "RavineWallR" .. s, Vector3.new(40, 120, 64), 60, TOP - 60 + s * 14, -170 - s * 60, C.rock, Enum.Material.Slate)
end
local platY = PLAT - Y0
P("Cliff", "Overhang", Vector3.new(150, 26, 70), 0, platY + 205, 10, C.rockDark, Enum.Material.Slate)
P("Cliff", "OverhangSnow", Vector3.new(150, 3, 66), 0, platY + 231, 8, C.snow, Enum.Material.Snow)
for side = -1, 1, 2 do -- shoulders: stepped masses wrapping both flanks toward the front, seated 60 below ground
	for s = 0, 4 do
		local h = 300 - s * 55
		local lz = 20 + s * 45
		local lx = side * (290 + s * 18)
		local g = math.min(ground(lx, lz) - Y0, FOOT)
		P("Cliff", string.format("Shoulder%s%d", if side < 0 then "L" else "R", s), Vector3.new(90, h + 60, 80),
			lx, g - 60, lz, if s % 2 == 0 then C.rock else C.rockDark, Enum.Material.Slate)
	end
end
P("Cliff", "RearMass", Vector3.new(620, TOP - FOOT + 10, 300), 0, FOOT - 40, -150 - 150, C.rock, Enum.Material.Slate)
for k = 1, 26 do -- talus at the foot, outside the sanctuary podium
	local side = if k % 2 == 0 then 1 else -1
	local lx = side * rng:NextNumber(90, 270)
	local lz = rng:NextNumber(4, 70)
	local s = rng:NextNumber(5, 16)
	P("Cliff", "Talus" .. k, Vector3.new(s * 1.6, s, s * 1.3), lx, ground(lx, lz) - Y0 - s * 0.3, lz, C.rockDark, Enum.Material.Slate,
		{ Yaw = rng:NextNumber(0, 360), Roll = jit(18) })
end

---------------------------------------------------------------------------------------------------------------
-- 2. Sanctuary podium (the platform at PLAT) with retaining walls; the belfry at the cliff foot under the overhang.
P("Sanctuary", "Podium", Vector3.new(170, platY - FOOT + 30, 140), 0, FOOT - 30, 80, C.stone, Enum.Material.Cobblestone, { Walk = true })
P("Sanctuary", "PodiumSnow", Vector3.new(170, 0.6, 140), 0, platY, 80, C.snow, Enum.Material.Snow, { Walk = true })
for side = -1, 1, 2 do
	P("Sanctuary", "Balustrade" .. side, Vector3.new(2, 3.2, 130), side * 84, platY, 85, C.stone, Enum.Material.Cobblestone, { Walk = true })
end

-- Belfry (~190 tall): deep arched base, load-bearing piers, shaft, open bell chamber with yoke, three roof tiers.
local TX, TZ = 0, 42
local by = platY
for side = -1, 1, 2 do -- arched base: two thick piers and a deep vault (opening 18 wide, 30 tall)
	P("Belfry", "BasePier" .. side, Vector3.new(16, 44, 40), TX + side * 17, by, TZ, C.stone, Enum.Material.Slate, { Walk = true })
end
P("Belfry", "BaseArchHead", Vector3.new(50, 14, 40), TX, by + 30, TZ, C.stone, Enum.Material.Slate, { Walk = true })
P("Belfry", "VaultBack", Vector3.new(18, 30, 4), TX, by, TZ - 18, C.rockDark, Enum.Material.Slate, { Walk = true })
for sx = -1, 1, 2 do -- buttress piers carried up the corners
	for sz = -1, 1, 2 do
		P("Belfry", string.format("Buttress%d%d", sx, sz), Vector3.new(8, 120, 8), TX + sx * 22, by, TZ + sz * 18, C.stone, Enum.Material.Slate)
	end
end
P("Belfry", "Shaft", Vector3.new(38, 76, 32), TX, by + 44, TZ, C.stone, Enum.Material.Slate)
P("Belfry", "ShaftCornice", Vector3.new(46, 4, 40), TX, by + 120, TZ, C.stone, Enum.Material.Slate)
for sx = -1, 1, 2 do -- open bell chamber
	for sz = -1, 1, 2 do
		P("Belfry", string.format("ChamberPier%d%d", sx, sz), Vector3.new(7, 30, 7), TX + sx * 16, by + 124, TZ + sz * 13, C.stone, Enum.Material.Slate)
	end
end
P("Belfry", "ChamberFloor", Vector3.new(38, 2, 32), TX, by + 124, TZ, C.rockDark, Enum.Material.Slate)
P("Belfry", "Yoke", Vector3.new(30, 2.4, 2.4), TX, by + 148, TZ, C.bronze, Enum.Material.Metal)
P("Belfry", "Bell", Vector3.new(12, 12, 12), TX, by + 134, TZ, C.bronze, Enum.Material.Metal, { Ball = true })
local tiers = { { 62, 56, 154, 5 }, { 48, 42, 166, 4 }, { 34, 30, 177, 4 } }
for t, d in tiers do -- stacked roof tiers with snow-weighted eaves
	P("Belfry", "Roof" .. t, Vector3.new(d[1], d[4], d[2]), TX, by + d[3], TZ, C.roof, Enum.Material.Slate)
	P("Belfry", "RoofSnow" .. t, Vector3.new(d[1] - 4, 2, d[2] - 4), TX, by + d[3] + d[4], TZ, C.snow, Enum.Material.Snow)
	if t < 3 then P("Belfry", "TierDrum" .. t, Vector3.new(d[1] * 0.55, 8, d[2] * 0.55), TX, by + d[3] + d[4], TZ, C.stone, Enum.Material.Slate) end
end
P("Belfry", "Finial", Vector3.new(2, 10, 2), TX, by + 181, TZ, C.bronze, Enum.Material.Metal)
P("Belfry", "BrokenEave", Vector3.new(14, 4, 10), TX + 34, by + 147, TZ + 14, C.roof, Enum.Material.Slate, { Roll = 28, Yaw = 15 })

---------------------------------------------------------------------------------------------------------------
-- 3. The icefall: one continuous source in the notch, a trunk down the face, then branches. Branch A crosses the
--    belfry's front shoulder and broken right eave; branch B wraps the lower arch pier and the left side wall and buries
--    the base. The bell chamber's front stays clear between the branches.
local function ice(name: string, w: number, h: number, d: number, lx: number, ly: number, lz: number, o: any?)
	o = o or {}
	P("Ice", name .. "Core", Vector3.new(w * 0.55, h, d * 0.5), lx, ly, lz - d * 0.15, C.iceCore, Enum.Material.Ice, o)
	P("Ice", name, Vector3.new(w, h, d), lx, ly, lz, C.ice, Enum.Material.Ice, { Alpha = 0.18, Yaw = o.Yaw, Roll = o.Roll, Pitch = o.Pitch })
end
ice("Source", 46, 60, 22, 0, TOP - 64, -30)
ice("Trunk", 58, TOP - 64 - (platY + 205), 20, 0, platY + 205, -2)
ice("OverhangSpill", 120, 14, 14, 0, platY + 200, 46)
ice("BranchA_Upper", 24, 70, 12, 40, platY + 128, 60, { Roll = -14 })
ice("BranchA_Eave", 20, 34, 10, 36, platY + 112, 58, { Roll = -24 })
ice("BranchA_Shoulder", 22, 120, 12, 34, platY, 60, { Roll = -6 })
ice("BranchB_Upper", 26, 64, 12, -40, platY + 132, 60, { Roll = 18 })
ice("BranchB_Wall", 26, 126, 30, -27, platY, 44, { Roll = 6 })
ice("BranchB_PierWrap", 14, 42, 44, -17, platY, 44)
ice("BaseBank", 90, 10, 30, -6, platY, 66)
for k = 1, 14 do -- broken veils
	local lx = rng:NextNumber(-120, 120)
	if math.abs(lx) < 46 then lx += if lx < 0 then -50 else 50 end
	local len = rng:NextNumber(30, 110)
	P("Ice", "Veil" .. k, Vector3.new(rng:NextNumber(8, 22), len, 3), lx, platY + 205 - len + rng:NextNumber(-60, 0), rng:NextNumber(2, 14),
		C.ice, Enum.Material.Ice, { Alpha = 0.25 })
end
for k = 1, 40 do -- icicle clusters under the overhang: short and dense, the odd long spear
	local lx = rng:NextNumber(-74, 74)
	if math.abs(lx) < 22 then lx += if lx < 0 then -24 else 24 end -- the bell is seen through a gap
	local long = k % 7 == 0
	local len = if long then rng:NextNumber(18, 34) else rng:NextNumber(3, 8)
	P("Ice", "Icicle" .. k, Vector3.new(if long then 1.6 else 0.9, len, if long then 1.6 else 0.9), lx, platY + 205 - len, 44 + rng:NextNumber(-4, 4),
		C.ice, Enum.Material.Ice, { Alpha = 0.1 })
end

---------------------------------------------------------------------------------------------------------------
-- 4. Pavilion: the red-and-gold sanctuary before the belfry, aged and asymmetric, with a walkable porch and an altar.
local PZ = 112
P("Pavilion", "Plinth", Vector3.new(48, 3, 32), 0, platY, PZ, C.stone, Enum.Material.Cobblestone, { Walk = true })
P("Pavilion", "BackWall", Vector3.new(40, 16, 2), 0, platY + 3, PZ - 10, C.lacquer, Enum.Material.Wood, { Walk = true })
for side = -1, 1, 2 do
	P("Pavilion", "SideWall" .. side, Vector3.new(2, 16, 18), side * 20, platY + 3, PZ - 2, C.lacquer, Enum.Material.Wood, { Walk = true })
end
for k = -2, 1 do -- porch columns; the right bay's column is gone
	P("Pavilion", "Column" .. k, Vector3.new(2, 16, 2), k * 11, platY + 3, PZ + 9, C.lacquer, Enum.Material.Wood)
end
P("Pavilion", "Altar", Vector3.new(8, 3.5, 4), 0, platY + 3, PZ - 6, C.gold, Enum.Material.Metal, { Walk = true })
P("Pavilion", "Roof", Vector3.new(60, 4, 40), 0, platY + 19, PZ, C.roof, Enum.Material.Slate)
P("Pavilion", "RoofSnow", Vector3.new(44, 2, 30), -4, platY + 23, PZ - 1, C.snow, Enum.Material.Snow)
P("Pavilion", "RoofSag", Vector3.new(14, 4, 16), 25, platY + 16, PZ + 10, C.roof, Enum.Material.Slate, { Roll = -22 })
for side = -1, 1, 2 do
	P("Pavilion", "Lantern" .. side, Vector3.new(1.8, 2.4, 1.8), side * 8, platY + 13, PZ + 10, C.amber, Enum.Material.Neon)
	P("Pavilion", "Banner" .. side, Vector3.new(3, 10, 0.3), side * 23, platY + 6, PZ + 11, C.lacquer, Enum.Material.Fabric)
end
P("Pavilion", "Drift", Vector3.new(16, 5, 10), -18, platY + 3, PZ + 8, C.snow, Enum.Material.Snow, { Walk = true, Roll = 10 })

---------------------------------------------------------------------------------------------------------------
-- 5. Approach: three walkable flights (risers 1.0, treads 2.4) with processional landings from the lower terrace up to
--    the podium; the lower terrace with retaining walls, two procession gates (the outer one fallen), frost-buried
--    lanterns and torn banners; a sheltered side passage behind ice branch B to a grotto.
local riser, tread = 1.0, 2.4
local steps = 15
local z = 150 -- podium front edge
local y = platY
for flight = 1, 3 do
	for s = 1, steps do
		y -= riser
		z += tread
		local g = ground(0, z) - Y0
		P("Approach", string.format("F%dStep%d", flight, s), Vector3.new(24, math.max(y - g, 0) + 8, tread),
			0, math.min(y, g) - 8 + (if y < g then 0 else 0), z, C.stone, Enum.Material.Cobblestone, { Walk = true })
	end
	if flight < 3 then
		local g = ground(0, z + 6) - Y0
		P("Approach", "Landing" .. flight, Vector3.new(34, math.max(y - g, 0) + 8, 12), 0, math.min(y, g) - 8, z + 6, C.stone, Enum.Material.Cobblestone, { Walk = true })
		for side = -1, 1, 2 do
			P("Approach", string.format("LandingLantern%d_%d", flight, side), Vector3.new(2.4, 5, 2.4), side * 15, y, z + 6, C.stone, Enum.Material.Slate)
			P("Approach", string.format("LandingGlow%d_%d", flight, side), Vector3.new(1.2, 1.2, 1.2), side * 15, y + 3.4, z + 6, C.amber, Enum.Material.Neon)
		end
		z += 12
	end
end
local STAIR_END = z
local TZ0, TZ1 = STAIR_END, STAIR_END + 150
P("Approach", "Terrace", Vector3.new(160, 6, TZ1 - TZ0), 0, -6, (TZ0 + TZ1) / 2, C.stone, Enum.Material.Cobblestone, { Walk = true })
for side = -1, 1, 2 do
	local g = ground(side * 82, (TZ0 + TZ1) / 2) - Y0
	P("Approach", "RetainSide" .. side, Vector3.new(4, 10 - math.min(g, 0), TZ1 - TZ0), side * 82, math.min(g, 0) - 6, (TZ0 + TZ1) / 2, C.stone, Enum.Material.Cobblestone, { Walk = true })
end
P("Approach", "RetainFront", Vector3.new(160, 12, 4), 0, -12, TZ1, C.stone, Enum.Material.Cobblestone, { Walk = true })
for g, gz in { TZ1 - 6, TZ0 + 8 } do
	for side = -1, 1, 2 do
		P("Approach", string.format("Gate%dPost%d", g, side), Vector3.new(4, if g == 1 and side > 0 then 9 else 22, 4), side * 13, 0, gz, C.lacquer, Enum.Material.Wood, { Walk = true })
	end
	if g == 2 then P("Approach", "Gate2Beam", Vector3.new(34, 3, 5), 0, 22, gz, C.lacquer, Enum.Material.Wood) end
	if g == 1 then P("Approach", "Gate1FallenBeam", Vector3.new(30, 3, 5), -4, 0, gz + 8, C.lacquer, Enum.Material.Wood, { Yaw = 24, Walk = true }) end
end
for k = 1, 8 do
	local side = if k % 2 == 0 then 1 else -1
	local lz = TZ0 + 14 + (k // 2) * 30
	P("Approach", "BuriedLantern" .. k, Vector3.new(2.6, 3 + (k % 3), 2.6), side * 18, 0, lz, C.stone, Enum.Material.Slate, { Roll = jit(10) })
	P("Approach", "LanternDrift" .. k, Vector3.new(7, 2, 6), side * 18, 0, lz, C.snow, Enum.Material.Snow)
end
for k = 1, 4 do
	local side = if k % 2 == 0 then 1 else -1
	P("Approach", "TornBanner" .. k, Vector3.new(0.4, 26, 0.4), side * 40, 0, TZ0 + 20 + k * 28, C.roof, Enum.Material.Wood)
	P("Approach", "BannerCloth" .. k, Vector3.new(3, 8, 0.2), side * 41.6, 16, TZ0 + 20 + k * 28, C.lacquer, Enum.Material.Fabric)
end
for k = 0, 9 do -- side passage: a ledge along the cliff foot behind ice branch B, to a grotto
	P("Passage", "Ledge" .. k, Vector3.new(14, 3, 7), -60 - k * 14, platY - 3 - k * 1.2, 8, C.stone, Enum.Material.Slate, { Walk = true })
end
P("Passage", "GrottoFloor", Vector3.new(30, 2, 26), -210, platY - 16, 4, C.rockDark, Enum.Material.Slate, { Walk = true })
P("Passage", "GrottoRoof", Vector3.new(34, 6, 30), -210, platY + 2, 2, C.rock, Enum.Material.Slate, { Walk = true })
P("Passage", "GrottoShrine", Vector3.new(4, 4, 3), -210, platY - 14, -6, C.amber, Enum.Material.Neon)

-- 6. The road reveal: a rock shoulder beside the Bamboo-to-Headwater climb that hides the fall for the middle of the
--    climb (glimpse low on the road, lose it, then the full height from the terrace gate).
local function revealShoulder(road: any)
	local d = (FACE - Vector2.new(road[1], road[2])).Unit
	local px, pz = road[1] + d.X * 110 + d.Y * 40, road[2] + d.Y * 110 - d.X * 40
	local part = Instance.new("Part")
	part.Name = "RevealShoulder"
	part.Size = Vector3.new(70, 150, 120)
	part.CFrame = CFrame.new(px, O.heightAt(px, pz) - 30 + 75, pz) * CFrame.Angles(0, math.rad(30), 0)
	part.Anchored, part.Color, part.Material = true, C.rock, Enum.Material.Slate
	part.Parent = groups.Cliff
	count += 1
end

---------------------------------------------------------------------------------------------------------------
-- 7. Avatars (5.5 studs) for scale, and the review cameras.
local function avatar(name: string, lx: number, lz: number, ly: number)
	P("Avatars", name .. "_Legs", Vector3.new(1.8, 2.7, 1), lx, ly, lz, C.avatar)
	P("Avatars", name .. "_Body", Vector3.new(2, 2, 1), lx, ly + 2.7, lz, C.avatar)
	P("Avatars", name .. "_Head", Vector3.new(0.9, 0.8, 0.9), lx, ly + 4.7, lz, C.avatar)
end
avatar("AtTerraceGate", 4, TZ1 - 14, 0)
avatar("AtStairFoot", 3, STAIR_END - 2, 0)
avatar("AtThreshold", 2, PZ + 12, platY + 3)
avatar("AtBelfryArch", 0, TZ + 22, platY)
avatar("InGrotto", -210, 6, platY - 14)

local function at(lx: number, ly: number, lz: number): Vector3
	return flat(lx, lz) + Vector3.new(0, Y0 + ly, 0)
end
local function setCam(name: string, eye: Vector3, aim: Vector3)
	workspace:SetAttribute("ShrineCam_" .. name .. "_Eye", eye)
	workspace:SetAttribute("ShrineCam_" .. name .. "_Aim", aim)
end
local aimTower = at(0, platY + 120, TZ)
local far, mid
for _, r in O.terrainData().Roads do
	if r.A == "Altar_BambooShrine" and r.B == "S1_HeadwaterGorge" then
		local bestF, bestM = math.huge, math.huge
		local dry = RaycastParams.new()
		dry.FilterType = Enum.RaycastFilterType.Include
		dry.FilterDescendantsInstances = { workspace.Terrain }
		dry.IgnoreWater = false
		for _, p in r.Points do
			local d = (Vector2.new(p[1], p[2]) - FACE).Magnitude
			-- The far glimpse must stand on dry road: the river shares this valley floor.
			local hit = if math.abs(d - 1150) < bestF then workspace:Raycast(Vector3.new(p[1], 2000, p[2]), Vector3.new(0, -2600, 0), dry) else nil
			if hit and hit.Material ~= Enum.Material.Water then bestF, far = math.abs(d - 1150), p end
			if math.abs(d - 650) < bestM then bestM, mid = math.abs(d - 650), p end
		end
	end
end
local function roadEye(p: any): Vector3 return Vector3.new(p[1], O.heightAt(p[1], p[2]) + 5.5, p[2]) end
setCam("FarRoad", roadEye(far), aimTower)
setCam("MidClimb", roadEye(mid), aimTower) -- the reveal shoulder (built below) should hide the fall here
setCam("TerraceGate", at(-6, 5.5, TZ1 - 22), at(0, platY + 130, TZ))
setCam("StairFoot", at(10, 5.5, STAIR_END + 18), at(0, platY + 60, TZ + 40))
setCam("Threshold", at(14, platY + 8.5, PZ + 30), at(0, platY + 9, PZ - 8))
setCam("Flank", at(520, platY + 80, 420), at(0, platY + 90, TZ))
setCam("Overhead", at(0, 1400, 220), at(0, 0, 160))

revealShoulder(mid)
local dFar = (Vector2.new(far[1], far[2]) - FACE).Magnitude
local dMid = (Vector2.new(mid[1], mid[2]) - FACE).Magnitude
return string.format("Blockout_FrostShrine: %d parts. Face (%d,%d); Y0 %d, platform %d, cliff foot %d, skyline %d (%d above the foot); belfry top %d (%d above the platform); stair %d..%d out, terrace %d..%d out; road cams %.0f and %.0f studs from the face",
	count, FACE.X, FACE.Y, Y0, PLAT, Y0 + FOOT, Y0 + TOP, TOP - FOOT, PLAT + 191, 191, 150, STAIR_END, TZ0, TZ1, dFar, dMid)
