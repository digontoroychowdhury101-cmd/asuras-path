--!strict
-- ModuleScript: ServerScriptService/AsurasPath/Services/UnderhallLights
-- The Titan's Underhall is not in World.Bosses, so ArenaLighting never lights it, and that module's rule
-- (floor = arena centre - 20) would bury braziers at Y 142 under the hall's Y 154 floor. This module lights the
-- hall from UnderhallLayout's own numbers: a cool shaft of daylight from the oculus onto the dais, 8 warm wall
-- sconces at floor + 14 and a 3 x 3 grid of neutral fills at floor + 18 over the fight. No light is tinted green
-- (green is never the strongest channel), and none carries the AsuraArenaLight / AsuraArenaFill tags, so the client's biome retint leaves them alone.
-- OverworldService calls build() once buildUnderhall has placed the hall. The plan functions are pure (tests).
local Lights = {}

Lights.FolderName = "UnderhallLights"
Lights.Spot = table.freeze({
	Above = 50, -- floor + 50, hung under the oculus: SpotLight range stops at 60, and the hall top is 70 over the floor
	Aim = 6, -- the dais seat, floor + 6
	Range = 60, Angle = 42, Brightness = 4, Shadows = true,
	Color = { 214, 222, 236 }, -- overcast daylight down the shaft
})
Lights.Sconce = table.freeze({
	Above = 14, Inset = 8, -- the light, 8 studs in from the hall's bound: further off the rock, its pool spreads wider and softer
	Range = 44, Brightness = 4, Shadows = false, -- Studio 10 Dec: range 36 at brightness 2 drew hard-edged discs on the rock
	-- 11 Dec: brightness 1.5 left the wall at luma 6; 4 lifts it to 16 with the floor pool at 85 (5 gave 20 but a flat bright floor).
	Color = { 255, 170, 96 }, -- the arena braziers' firelight
	-- The lantern hangs LanternBack studs nearer the wall than its light: at 2.4 studs, 4 studs off the rock, it did not read.
	Lantern = "AsuraBrassLantern", LanternHeight = 5, LanternBack = 5,
	-- Studio 10 Dec: the metal lantern stayed near-black in the cave, so a warm glow sprite marks its core, GlowCore studs over its foot.
	GlowCore = 1.1, GlowStuds = 3,
})
local GLOW_SPRITE = "rbxassetid://84933589518173" -- OverworldAmbience.Glow, as on the Ossuary porch lamps (SliceDressingService)
-- The fills cover the Titan's fight box (Overworld.ReservedArenas.SlumberingTitan, 180 x 180 about the origin), not
-- the whole 268 x 256 hall: three across the hall would leave each cell's middle past the 60-stud range limit.
-- The hall's edges outside the fight stay dim, lit by the sconces.
Lights.Fill = table.freeze({
	Above = 18, Grid = 3, Box = { 180, 180 },
	Range = 60, Brightness = 0.9, Shadows = false,
	Color = { 255, 242, 228 }, -- neutral, a touch warm
})

export type Layout = { Origin: { number }, FloorTop: number, Oculus: { number }, Hall: { Center: { number }, Size: { number } } }
-- Points are plain { X, Y, Z } tables so the plan loads offline (Lune); build() makes Vector3s.
export type Point = { X: number, Y: number, Z: number }
export type Light = { Kind: string, Position: Point, Aim: Point?, Range: number, Brightness: number, Color: { number },
	Shadows: boolean, Angle: number?, Face: Point? }
local function pt(x: number, y: number, z: number): Point return { X = x, Y = y, Z = z } end
local function vec(p: Point): Vector3 return Vector3.new(p.X, p.Y, p.Z) end

function Lights.floorY(layout: Layout): number
	return layout.Origin[2] + layout.FloorTop
end

-- The hall's interior box in world space: centre and half sizes.
function Lights.hall(layout: Layout): (Point, Point)
	local o, c, s = layout.Origin, layout.Hall.Center, layout.Hall.Size
	return pt(o[1] + c[1], o[2] + c[2], o[3] + c[3]), pt(s[1] / 2, s[2] / 2, s[3] / 2)
end
local hall = Lights.hall

-- The dais stands 74 studs along +Z from the origin (OverworldService buildUnderhall), on the floor.
Lights.DaisOffset = 74
function Lights.dais(layout: Layout): Point
	local o = layout.Origin
	return pt(o[1], Lights.floorY(layout), o[3] + Lights.DaisOffset)
end

function Lights.spot(layout: Layout): Light
	local o, oc, floor = layout.Origin, layout.Oculus, Lights.floorY(layout)
	local s = Lights.Spot
	local at = pt(o[1] + oc[1], floor + s.Above, o[3] + oc[3])
	local d = Lights.dais(layout)
	return { Kind = "Spot", Position = at, Aim = pt(d.X, d.Y + s.Aim, d.Z), Range = s.Range,
		Brightness = s.Brightness, Color = s.Color, Shadows = s.Shadows, Angle = s.Angle }
end

-- Two per wall at a quarter and three quarters of its run, each facing into the hall.
function Lights.sconces(layout: Layout): { Light }
	local centre, half = hall(layout)
	local s = Lights.Sconce
	local y = Lights.floorY(layout) + s.Above
	local result: { Light } = {}
	local function add(x: number, z: number, face: Point)
		table.insert(result, { Kind = "Sconce", Position = pt(x, y, z), Range = s.Range, Brightness = s.Brightness,
			Color = s.Color, Shadows = s.Shadows, Face = face })
	end
	for _, t in { -0.5, 0.5 } do
		add(centre.X + t * half.X, centre.Z - half.Z + s.Inset, pt(0, 0, 1)) -- north wall, facing south
		add(centre.X + t * half.X, centre.Z + half.Z - s.Inset, pt(0, 0, -1)) -- south wall
		add(centre.X - half.X + s.Inset, centre.Z + t * half.Z, pt(1, 0, 0)) -- west wall
		add(centre.X + half.X - s.Inset, centre.Z + t * half.Z, pt(-1, 0, 0)) -- east wall
	end
	return result
end

-- A Grid x Grid lattice at the centres of equal cells over the fight box, centred on the origin.
function Lights.fills(layout: Layout): { Light }
	local f = Lights.Fill
	local o = layout.Origin
	local centre, half = pt(o[1], 0, o[3]), pt(f.Box[1] / 2, 0, f.Box[2] / 2)
	local y = Lights.floorY(layout) + f.Above
	local result: { Light } = {}
	for i = 1, f.Grid do
		for k = 1, f.Grid do
			local x = centre.X - half.X + (i - 0.5) * 2 * half.X / f.Grid
			local z = centre.Z - half.Z + (k - 0.5) * 2 * half.Z / f.Grid
			table.insert(result, { Kind = "Fill", Position = pt(x, y, z), Range = f.Range, Brightness = f.Brightness,
				Color = f.Color, Shadows = f.Shadows })
		end
	end
	return result
end

function Lights.plan(layout: Layout): { Light }
	local all: { Light } = { Lights.spot(layout) }
	for _, l in Lights.sconces(layout) do table.insert(all, l) end
	for _, l in Lights.fills(layout) do table.insert(all, l) end
	return all
end

-- Builds the plan under `hallFolder` (the TitanUnderhall folder). Idempotent: an existing light folder is replaced.
function Lights.build(layout: Layout, hallFolder: Instance?): Folder?
	if not hallFolder then return nil end
	local old = hallFolder:FindFirstChild(Lights.FolderName)
	if old then old:Destroy() end
	local folder = Instance.new("Folder")
	folder.Name = Lights.FolderName
	local Pbr = require(script.Parent.PbrAssets) :: any
	for index, l in Lights.plan(layout) do
		local anchor = Instance.new("Part")
		anchor.Name = l.Kind .. "Light" .. index
		anchor.Size, anchor.Transparency = Vector3.one * 0.2, 1
		anchor.Anchored, anchor.CanCollide, anchor.CanQuery, anchor.CanTouch, anchor.CastShadow = true, false, false, false, false
		local c = l.Color
		local light: any
		if l.Kind == "Spot" then
			-- A SpotLight shines out of the part's Front face: point the anchor at the dais.
			anchor.CFrame = CFrame.lookAt(vec(l.Position), vec(l.Aim :: Point))
			local spot = Instance.new("SpotLight")
			spot.Face, spot.Angle = Enum.NormalId.Front, l.Angle :: number
			light = spot
		else
			anchor.CFrame = CFrame.new(vec(l.Position))
			light = Instance.new("PointLight")
		end
		light.Color = Color3.fromRGB(c[1], c[2], c[3])
		light.Range, light.Brightness, light.Shadows = l.Range, l.Brightness, l.Shadows
		light.Parent = anchor
		anchor.Parent = folder
		if l.Kind == "Spot" then
			-- Roblox draws no cone, so the shaft is made visible with the Bellwood iris shaft's soft nested beams, from the oculus
			-- at the hall's ceiling down toward the dais (they fade out within LandmarkWorld.IrisShaft.Fade of the drop).
			local ceiling = layout.Origin[2] + layout.Hall.Center[2] + layout.Hall.Size[2] / 2
			local foot = Instance.new("Part")
			foot.Name, foot.Size, foot.Transparency, foot.CFrame = "OculusShaftFoot", Vector3.one * 0.2, 1, CFrame.new(vec(l.Aim :: Point))
			foot.Anchored, foot.CanCollide, foot.CanQuery, foot.CanTouch, foot.CastShadow = true, false, false, false, false
			foot.Parent = folder
			local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
			a0.Parent, a1.Parent = anchor, foot
			a0.WorldPosition = Vector3.new(l.Position.X, ceiling, l.Position.Z)
			local color = Color3.fromRGB(c[1], c[2], c[3])
			require(script.Parent.LandmarkWorld).softShaft("OculusShaft", a0, a1, anchor, color, color)
		elseif l.Kind == "Sconce" then
			-- The visible source: a brass lantern near the wall, its top at the light's height, its back to the wall.
			local face = vec(l.Face :: Point)
			local low = vec(l.Position) - face * Lights.Sconce.LanternBack - Vector3.yAxis * Lights.Sconce.LanternHeight
			Pbr.place(folder, Lights.Sconce.Lantern, CFrame.lookAt(low, low + face), Lights.Sconce.LanternHeight, "Y")
			-- Its lit core: the porch-lamp glow billboard, always on (no dusk gate in a cave, so untagged). It faces the camera, so no disc side-on.
			local s = Lights.Sconce
			local core = Instance.new("Attachment")
			core.Name, core.Position = "LanternCore", low + Vector3.yAxis * s.GlowCore - anchor.Position
			core.Parent = anchor
			local glow = Instance.new("BillboardGui")
			glow.Name, glow.Size, glow.LightInfluence, glow.Brightness = "LanternGlow", UDim2.fromScale(s.GlowStuds, s.GlowStuds), 0, 2
			local image = Instance.new("ImageLabel")
			image.Name, image.Size, image.BackgroundTransparency, image.Image = "Glow", UDim2.fromScale(1, 1), 1, GLOW_SPRITE
			image.ImageColor3, image.ImageTransparency = light.Color, 0.1
			image.Parent = glow
			glow.Parent = core
		end
	end
	folder:SetAttribute("Lights", #Lights.plan(layout))
	folder.Parent = hallFolder
	return folder
end

return table.freeze(Lights)
