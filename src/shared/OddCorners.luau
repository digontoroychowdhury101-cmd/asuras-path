--!strict
-- ModuleScript: ReplicatedStorage/AsurasPath/Shared/OddCorners
-- Expansion M3-04, "Odd corners: the kit and the first three" (DESIGN.md EX-30, templates T1 and T2). Small strange
-- rooms off the road, each with one puzzle and one line:
--   * the goat's lesson (Bellwood): three bells and a painted board; ring them in the board's order;
--   * the bowl store (Saltreach): shelves of unlabelled bowls; set the one that matches the stand's outline;
--   * the tile floor (Amberfall): three marked floor tiles and a painted strip; press them in the strip's order.
-- Solving a room saves its discovery once through WorldService.ReadFind and pays nothing (the tablet rule pays Qi only
-- for NarrativeCatalog inscriptions). Engine-free data and the pure puzzle rules: Services/OddCornerService raises the
-- rooms near players and owns each player's puzzle state; tools/test_odd_corners.luau checks every room.
--
-- Room frame: origin at the footing's top centre (the floor), turned by Yaw (CFrame.Angles(0, yaw, 0)). Local -Z is the
-- front, where the door is, and it faces the nearest road. At = { x, y, z } with y above the floor. Floor (world Y) is
-- the highest heightAt under the footing plus the written voxel lift (2) plus about 0.3, so the floor never floats and
-- the step in at the door stays a stride.
-- Never explain why the seventh vow failed (DESIGN.md section 3): the lines say what is there, nothing more.

export type Part = {
	Name: string,
	Size: { number },
	At: { number },
	Turn: { number }?, -- degrees about local X, Y, Z (CFrame.Angles order)
	Color: string, -- a key of OddCorners.Colors
	Material: string, -- an Enum.Material name
	Role: string, -- Footing, Shell (walls), Roof, Dress or Prop (carries a prompt)
	Shape: string?, -- "Cylinder" or "Ball"; a block when nil
	Solid: boolean?,
	Scale: number?, -- a board mark: the across of the bell it stands for
	Mark: string?, -- a strip mark: the tile it stands for
	On: string?, -- a chip: the bowl it is on
}
export type Site = { X: number, Z: number, Y: number, Floor: number, Yaw: number, Road: string, Foot: { number }, Why: string }
export type Notice = { X: number, Y: number, Z: number, Yaw: number, Line: string }
export type Prop = {
	Name: string, -- the row that carries the prompt
	Action: string,
	Object: string,
	Stand: { number }, -- local x, z where a player stands to use it
	Pitch: number?, -- a bell's playback speed
	Carry: string?, -- a takeable bowl: the note shown to its taker
}
export type Puzzle = {
	Kind: string, -- "Order": press the props in Order; "Match": take one of Take, then use Into; Match solves
	Order: { string }?,
	Take: { string }?,
	Into: string?,
	Match: string?,
	Wrong: string?, -- the note on setting down the wrong bowl
}
export type Room = {
	Id: string, -- also the discovery id saved on the first solve
	Region: string,
	Name: string, -- the note's title
	Line: string, -- shown on solving
	Puzzle: Puzzle,
	Props: { Prop },
	Site: Site,
	Parts: { Part },
	Sound: { Key: string, On: string }?,
	Notice: Notice?,
}
export type State = { Count: number, Held: string? }

local Kit = {}

Kit.Tag = "AsuraOddCorner" -- CollectionService tag on each raised room model
Kit.SiteAttribute = "AsuraCornerSite" -- on the model and each prompt: the room's id
Kit.PropAttribute = "AsuraCornerProp" -- on each prompt: its prop's name
Kit.RoleAttribute = "AsuraCornerRole" -- on each part: its Role
Kit.FloorLift = 2 -- the written voxel surface stands this far above heightAt
Kit.FloorPad = 0.3 -- the floor stands this far above the highest written ground under it
-- Card budget (mobile): at most 150 parts a room, at most one sound a room (only the bell hut has one).
Kit.MaxParts = 150
Kit.MaxSounds = 1
-- The shell: one-stud walls 9 studs high, a door gap 6 wide and 8 tall in the front wall, and a step in at the door
-- of at most MaxStep studs, which a character takes without jumping.
Kit.Wall = 1
Kit.WallHeight = 9
Kit.Door = table.freeze({ Width = 6, Height = 8 })
Kit.MaxStep = 1.0
-- Streaming: a room is raised while a player is within Activate studs of it (XZ) and its region's terrain is written,
-- and taken down UnloadAfter seconds after the last player leaves that range.
Kit.Activate = 400
Kit.UnloadAfter = 60
Kit.TouchDistance = 8 -- the prompts' reach; the server allows 2 studs of slack
Kit.LeaveReset = 40 -- a half-done puzzle resets once its player walks this far (XZ) from the room's centre
-- The bells' chime: the project's Bell sample at each bell's own pitch. Each ring starts silent and eases up to Peak
-- over Ramp seconds in Step-second steps (smoothstep), so it never starts loud.
Kit.Chime = table.freeze({ Key = "Bell", Peak = 0.25, Ramp = 0.6, Step = 1 / 30, Reach = 50 })

Kit.Colors = table.freeze({
	Granite = { 122, 120, 110 },
	GraniteDark = { 92, 90, 84 },
	Sandstone = { 178, 152, 114 },
	SandstoneDark = { 146, 122, 90 },
	Mud = { 176, 150, 112 },
	MudDark = { 132, 108, 80 },
	Amber = { 168, 128, 86 },
	OldWood = { 92, 80, 66 },
	Wood = { 98, 74, 52 },
	Plank = { 122, 94, 64 },
	Shingle = { 84, 62, 44 },
	RoofClay = { 140, 72, 50 },
	Straw = { 186, 160, 96 },
	Clay = { 150, 90, 60 },
	ClayDark = { 118, 70, 48 },
	ClayPale = { 188, 150, 112 },
	Bronze = { 128, 96, 52 },
	Iron = { 70, 68, 66 },
	Rope = { 120, 98, 66 },
	Sack = { 150, 130, 98 },
	Whitewash = { 214, 206, 186 },
	Ochre = { 150, 70, 44 }, -- painted marks
	Soot = { 44, 40, 38 },
	Water = { 70, 84, 90 }, -- standing water in a jar, SmoothPlastic: no glow, no light
} :: { [string]: { number } })

local UPRIGHT = { 0, 0, 90 } -- a Cylinder's axis is its local X; this stands it up
local FACING_Z = { 0, 90, 0 } -- this points a Cylinder's axis (and a ring's face) along local Z

local function part(name: string, size: { number }, at: { number }, color: string, material: string, extra: { [string]: any }?): Part
	local row: any = { Name = name, Size = size, At = at, Color = color, Material = material, Role = "Dress" }
	for key, value in extra or {} do
		row[key] = value
	end
	return row :: Part
end
local function upright(name: string, height: number, across: number, at: { number }, color: string, material: string, extra: { [string]: any }?): Part
	local more: { [string]: any } = { Shape = "Cylinder", Turn = UPRIGHT }
	for key, value in extra or {} do
		more[key] = value
	end
	return part(name, { height, across, across }, at, color, material, more)
end
local function add(rows: { Part }, more: { Part })
	for _, row in more do
		table.insert(rows, row)
	end
end

export type ShellSpec = {
	W: number,
	D: number,
	Base: string,
	BaseMaterial: string,
	Wall: string,
	WallMaterial: string,
	Roof: string, -- "Pitched" or "Flat"
	RoofColor: string,
	RoofMaterial: string,
	Beam: string,
	WindowLeft: boolean,
	WindowRight: boolean,
	WindowZ: number?, -- the windows' centre along the side walls (0 when nil)
	WindowSill: number?, -- the windows' sill above the floor (3.5 when nil); a high sill keeps props out of reach through it
	Posts: boolean,
}

local PITCH = 24 -- degrees, a pitched roof's slope

-- The walk-in shell: the footing (its top is the floor), four walls with the door gap in the front and a window in a
-- side wall where asked, a roof (pitched planks with a ridge and boarded gables, or a flat slab on beams) and a sill.
function Kit.shell(spec: ShellSpec): { Part }
	local W, D, T, H = spec.W, spec.D, Kit.Wall, Kit.WallHeight
	local dw, dh = Kit.Door.Width, Kit.Door.Height
	local wall: { [string]: any } = { Role = "Shell", Solid = true }
	local rows: { Part } = {
		part("Footing", { W, 3, D }, { 0, -1.5, 0 }, spec.Base, spec.BaseMaterial, { Role = "Footing", Solid = true }),
		part("BackWall", { W, H, T }, { 0, H / 2, D / 2 - T / 2 }, spec.Wall, spec.WallMaterial, wall),
		part("FrontWall", { (W - dw) / 2, H, T }, { -(dw / 2 + (W - dw) / 4), H / 2, -D / 2 + T / 2 }, spec.Wall, spec.WallMaterial, wall),
		part("FrontWall", { (W - dw) / 2, H, T }, { dw / 2 + (W - dw) / 4, H / 2, -D / 2 + T / 2 }, spec.Wall, spec.WallMaterial, wall),
		part("Lintel", { dw, H - dh, T }, { 0, dh + (H - dh) / 2, -D / 2 + T / 2 }, spec.Beam, "Wood", wall),
		part("Sill", { dw, 0.12, 1.2 }, { 0, 0.06, -D / 2 + 0.6 }, spec.Base, spec.BaseMaterial),
	}
	local inner = D - 2 * T
	for _, side in { -1, 1 } do
		local x = side * (W / 2 - T / 2)
		if (side < 0 and spec.WindowLeft) or (side > 0 and spec.WindowRight) then
			-- A window 3 wide and 2 to 3 tall centred at WindowZ, its sill WindowSill above the floor, its head at most a
			-- stud and a half under the wall's top.
			local wz, sill = spec.WindowZ or 0, spec.WindowSill or 3.5
			local tall = math.min(3, H - 1.5 - sill)
			local front, back = (wz - 1.5) + inner / 2, inner / 2 - (wz + 1.5)
			local headY = sill + tall
			add(rows, {
				part("SideWall", { T, sill, inner }, { x, sill / 2, 0 }, spec.Wall, spec.WallMaterial, wall),
				part("SideWallHead", { T, H - headY, inner }, { x, headY + (H - headY) / 2, 0 }, spec.Wall, spec.WallMaterial, wall),
				part("SideWallJamb", { T, tall, front }, { x, sill + tall / 2, -inner / 2 + front / 2 }, spec.Wall, spec.WallMaterial, wall),
				part("SideWallJamb", { T, tall, back }, { x, sill + tall / 2, inner / 2 - back / 2 }, spec.Wall, spec.WallMaterial, wall),
			})
		else
			table.insert(rows, part("SideWall", { T, H, inner }, { x, H / 2, 0 }, spec.Wall, spec.WallMaterial, wall))
		end
	end
	if spec.Posts then
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				table.insert(rows, part("CornerPost", { 1.3, H, 1.3 }, { sx * (W / 2 - 0.65), H / 2, sz * (D / 2 - 0.65) }, spec.Beam, "Wood"))
			end
		end
	end
	if spec.Roof == "Pitched" then
		local a = math.rad(PITCH)
		local span = W / 2 + 1 -- each plank runs from the ridge to an eave one stud past the wall
		local lift = 0.3 / math.cos(a) - math.tan(a) -- seats each plank's underside on the wall's outer top edge
		local y = H + lift + span / 2 * math.tan(a)
		local roof: { [string]: any } = { Role = "Roof", Solid = true }
		add(rows, {
			part("RoofPlank", { span / math.cos(a) + 0.2, 0.6, D + 2 }, { -span / 2, y, 0 }, spec.RoofColor, spec.RoofMaterial,
				{ Role = "Roof", Solid = true, Turn = { 0, 0, PITCH } }),
			part("RoofPlank", { span / math.cos(a) + 0.2, 0.6, D + 2 }, { span / 2, y, 0 }, spec.RoofColor, spec.RoofMaterial,
				{ Role = "Roof", Solid = true, Turn = { 0, 0, -PITCH } }),
			part("Ridge", { 0.8, 0.8, D + 2.4 }, { 0, H + lift + span * math.tan(a) + 0.15, 0 }, spec.Beam, "Wood", roof),
		})
		-- Boarded gables under the planks, front and back: two stepped boards each.
		local apex = W / 2 * math.tan(a)
		local band = apex / 3
		for _, sz in { -1, 1 } do
			for k = 1, 2 do
				table.insert(rows, part("Gable", { W * (3 - k) / 3, band, T }, { 0, H + (k - 0.5) * band, sz * (D / 2 - T / 2) }, spec.Beam, "WoodPlanks", wall))
			end
		end
	else
		table.insert(rows, part("Roof", { W + 2, 0.8, D + 2 }, { 0, H + 0.4, 0 }, spec.RoofColor, spec.RoofMaterial, { Role = "Roof", Solid = true }))
		for _, x in { -W / 4, 0, W / 4 } do
			table.insert(rows, part("RoofBeam", { 0.6, 0.6, D - 0.2 }, { x, H - 0.3, 0 }, spec.Beam, "Wood"))
		end
	end
	return rows
end

-- The goat's lesson: a timber hut with three bells on a frame along the back wall, a painted board on the left wall
-- (three discs the bells' sizes, with one, two and three dots under them), and the goat's manger, tether and bell.
local BELLS = {
	MiddleBell = { X = -3.4, Height = 1.25, Across = 1.4, Pitch = 1.0 },
	LargeBell = { X = 0, Height = 1.6, Across = 1.8, Pitch = 0.8 },
	SmallBell = { X = 3.4, Height = 0.9, Across = 1.0, Pitch = 1.25 },
}
local BELL_ORDER = { "SmallBell", "LargeBell", "MiddleBell" }

local function goatHut(): { Part }
	local rows = Kit.shell({ W = 16, D = 14, Base = "GraniteDark", BaseMaterial = "Slate", Wall = "OldWood", WallMaterial = "WoodPlanks",
		Roof = "Pitched", RoofColor = "Shingle", RoofMaterial = "WoodPlanks", Beam = "Wood", WindowLeft = false, WindowRight = true, WindowZ = -3.5, Posts = true })
	local solid = { Solid = true }
	add(rows, {
		part("FramePost", { 0.6, 7.6, 0.6 }, { -5.2, 3.8, 4.6 }, "Wood", "Wood", solid),
		part("FramePost", { 0.6, 7.6, 0.6 }, { 5.2, 3.8, 4.6 }, "Wood", "Wood", solid),
		part("FrameBeam", { 11, 0.6, 0.7 }, { 0, 7.3, 4.6 }, "Wood", "Wood", solid),
	})
	for _, name in { "MiddleBell", "LargeBell", "SmallBell" } do
		local b = BELLS[name]
		local x, h, a = b.X, b.Height, b.Across
		add(rows, {
			part("Hanger", { 0.2, 0.5, 0.2 }, { x, 6.75, 4.6 }, "Iron", "Metal"),
			part("Crown", { 0.55, 0.55, 0.55 }, { x, 6.45, 4.6 }, "Bronze", "Metal", { Shape = "Ball" }),
			upright(name, h, a, { x, 6.3 - h / 2, 4.6 }, "Bronze", "Metal", { Role = "Prop" }),
			upright("Lip", 0.15, a * 1.12, { x, 6.3 - h + 0.075, 4.6 }, "Bronze", "Metal"),
			part("Pull", { 0.08, 3.3 - h, 0.08 }, { x, 3 + (3.3 - h) / 2, 4.6 }, "Rope", "Fabric"),
		})
	end
	-- The board: read from the room, left to right is +Z to -Z on this wall.
	table.insert(rows, part("Board", { 0.2, 2.8, 5 }, { -6.9, 4.6, 0.5 }, "Whitewash", "Wood"))
	for k, name in BELL_ORDER do
		local z = 2 - 1.5 * (k - 1)
		local across = BELLS[name].Across
		table.insert(rows, part("BoardMark", { 0.06, across * 0.8, across * 0.8 }, { -6.77, 5.2, z }, "Ochre", "SmoothPlastic",
			{ Shape = "Cylinder", Scale = across }))
		for d = 1, k do
			table.insert(rows, part("BoardDot", { 0.06, 0.2, 0.2 }, { -6.77, 4, z + (d - (k + 1) / 2) * 0.32 }, "Soot", "SmoothPlastic",
				{ Shape = "Cylinder" }))
		end
	end
	-- The goat's corner and the teacher's stool.
	add(rows, {
		part("Manger", { 2, 1.4, 3.4 }, { 5.2, 0.7, -3.6 }, "Plank", "Wood", solid),
		part("Hay", { 1.7, 0.3, 3.1 }, { 5.2, 1.45, -3.6 }, "Straw", "Grass"),
		part("TetherPost", { 0.5, 3.4, 0.5 }, { 5.6, 1.7, 0.8 }, "Wood", "Wood", solid),
		part("Tether", { 0.1, 1.8, 0.1 }, { 5.25, 2.2, 0.8 }, "Rope", "Fabric"),
		part("TetherEnd", { 0.25, 0.25, 0.25 }, { 5.25, 1.25, 0.8 }, "Rope", "Fabric", { Shape = "Ball" }),
		upright("Stool", 0.3, 1.4, { -4.6, 1.45, -2.8 }, "Plank", "Wood", solid),
		part("StoolLeg", { 0.2, 1.3, 0.2 }, { -4.6, 0.65, -2.3 }, "Wood", "Wood"),
		part("StoolLeg", { 0.2, 1.3, 0.2 }, { -5.05, 0.65, -3.05 }, "Wood", "Wood"),
		part("StoolLeg", { 0.2, 1.3, 0.2 }, { -4.15, 0.65, -3.05 }, "Wood", "Wood"),
		part("Stick", { 0.12, 3.2, 0.12 }, { -6.3, 1.6, -4.6 }, "Wood", "Wood", { Turn = { 0, 0, 12 } }),
		part("Sack", { 1.2, 1, 1 }, { -5.8, 0.5, -5.2 }, "Sack", "Fabric"),
		part("Peg", { 0.12, 0.12, 0.4 }, { 4.5, 4.7, -5.8 }, "Wood", "Wood"),
		upright("GoatBell", 0.4, 0.45, { 4.5, 4.35, -5.8 }, "Bronze", "Metal"),
	})
	for k = 1, 6 do -- small hoof prints from the door toward the bells
		local side = if k % 2 == 0 then 0.35 else -0.35
		table.insert(rows, upright("Hoof", 0.04, 0.32, { 1.6 + side, 0.02, -4.5 + 1.4 * k }, "Soot", "SmoothPlastic"))
	end
	for k, at in { { -1.8, -1.2, 20 }, { 2.6, -5.1, -35 }, { 4.1, 2.4, 70 } } do
		table.insert(rows, part("Straw", { 1.2, 0.08, 0.5 }, { at[1], 0.04, at[2] }, "Straw", "Grass", { Turn = { 0, at[3] + k, 0 } }))
	end
	return rows
end

-- The bowl store: a mud-brick store with shelves of unlabelled bowls along the back wall, three loose bowls on a table
-- and a stand whose painted outline shows the bowl that belongs on it (its width and the chip in its rim).
local function bowlStore(): { Part }
	local rows = Kit.shell({ W = 16, D = 14, Base = "SandstoneDark", BaseMaterial = "Sandstone", Wall = "Mud", WallMaterial = "Sandstone",
		Roof = "Flat", RoofColor = "MudDark", RoofMaterial = "Sandstone", Beam = "OldWood", WindowLeft = false, WindowRight = true, WindowSill = 5,
		Posts = false })
	local solid = { Solid = true }
	add(rows, {
		part("Shelf", { 13.4, 0.3, 1.4 }, { 0, 2.2, 5.3 }, "Plank", "Wood", solid),
		part("Shelf", { 13.4, 0.3, 1.4 }, { 0, 4.4, 5.3 }, "Plank", "Wood", solid),
		part("ShelfPost", { 0.4, 5.6, 1.4 }, { -6.6, 2.8, 5.3 }, "OldWood", "Wood", solid),
		part("ShelfPost", { 0.4, 5.6, 1.4 }, { 0, 2.8, 5.3 }, "OldWood", "Wood", solid),
		part("ShelfPost", { 0.4, 5.6, 1.4 }, { 6.6, 2.8, 5.3 }, "OldWood", "Wood", solid),
	})
	local looks: { { H: number, A: number, C: string } } = {
		{ H = 0.5, A = 1.1, C = "Clay" },
		{ H = 0.7, A = 0.9, C = "ClayDark" },
		{ H = 0.4, A = 1.3, C = "ClayPale" },
		{ H = 0.6, A = 1.0, C = "Clay" },
		{ H = 0.45, A = 1.2, C = "ClayPale" },
		{ H = 0.8, A = 0.85, C = "ClayDark" },
	}
	for shelf, top in { 2.35, 4.55 } do
		for k, x in { -5.6, -3.6, -1.6, 1.6, 3.6, 5.6 } do
			local look = looks[(k + shelf * 2) % #looks + 1]
			table.insert(rows, upright("ShelfBowl", look.H, look.A, { x, top + look.H / 2, 5.3 }, look.C, "Sandstone"))
		end
	end
	add(rows, {
		part("TableTop", { 3.2, 0.3, 5.4 }, { -5.2, 2.55, -1.2 }, "Plank", "Wood", solid),
		part("TableLeg", { 0.3, 2.4, 0.3 }, { -6.5, 1.2, -3.7 }, "OldWood", "Wood", solid),
		part("TableLeg", { 0.3, 2.4, 0.3 }, { -3.9, 1.2, -3.7 }, "OldWood", "Wood", solid),
		part("TableLeg", { 0.3, 2.4, 0.3 }, { -6.5, 1.2, 1.3 }, "OldWood", "Wood", solid),
		part("TableLeg", { 0.3, 2.4, 0.3 }, { -3.9, 1.2, 1.3 }, "OldWood", "Wood", solid),
		-- The three loose bowls: wide and whole, wide and chipped (the match), deep and chipped.
		upright("WideBowl", 0.45, 1.5, { -5.2, 2.925, -3 }, "Clay", "Sandstone", { Role = "Prop" }),
		upright("ChippedBowl", 0.45, 1.5, { -5.2, 2.925, -1.2 }, "Clay", "Sandstone", { Role = "Prop" }),
		upright("DeepBowl", 0.9, 0.95, { -5.2, 3.15, 0.6 }, "Clay", "Sandstone", { Role = "Prop" }),
		part("Chip", { 0.3, 0.2, 0.32 }, { -4.52, 3.05, -1.2 }, "Soot", "SmoothPlastic", { On = "ChippedBowl" }),
		part("Chip", { 0.3, 0.2, 0.3 }, { -4.78, 3.42, 0.6 }, "Soot", "SmoothPlastic", { On = "DeepBowl" }),
		-- The stand: a painted ring the wide bowls' width, with a dark notch where the chip sits.
		part("Stand", { 2.2, 2.4, 2.2 }, { 4.6, 1.2, -0.6 }, "SandstoneDark", "Sandstone", { Role = "Prop", Solid = true }),
		upright("Outline", 0.04, 1.5, { 4.6, 2.42, -0.6 }, "Soot", "SmoothPlastic"),
		upright("OutlineInner", 0.05, 1.22, { 4.6, 2.425, -0.6 }, "SandstoneDark", "Sandstone"),
		part("Notch", { 0.32, 0.06, 0.34 }, { 5.28, 2.43, -0.6 }, "Soot", "SmoothPlastic"),
		upright("Jar", 2.4, 1.8, { 5.6, 1.2, -4.6 }, "Clay", "Sandstone", solid),
		upright("JarNeck", 0.4, 1.1, { 5.6, 2.6, -4.6 }, "ClayDark", "Sandstone"),
		upright("JarWater", 0.05, 0.95, { 5.6, 2.75, -4.6 }, "Water", "SmoothPlastic"),
		part("Broom", { 0.12, 3.6, 0.12 }, { -6.3, 1.8, -5.6 }, "Wood", "Wood", { Turn = { 0, 0, -10 } }),
		part("BroomHead", { 0.8, 0.5, 0.3 }, { -6, 0.25, -5.6 }, "Straw", "Grass"),
		part("Mat", { 3, 0.06, 2 }, { 0, 0.03, -3.5 }, "Sack", "Fabric"),
	})
	return rows
end

-- The tile floor: a stone hut with three floor tiles, each carved with a sign (a bowl, a cord, a bell), and a painted
-- strip on the back wall showing the signs in order with one, two and three dots.
local TILES = { CordTile = -3.2, BellTile = 0, BowlTile = 3.2 }
local TILE_ORDER = { "BowlTile", "CordTile", "BellTile" }

local function tileFloor(): { Part }
	local rows = Kit.shell({ W = 14, D = 14, Base = "GraniteDark", BaseMaterial = "Slate", Wall = "Amber", WallMaterial = "Sandstone",
		Roof = "Pitched", RoofColor = "RoofClay", RoofMaterial = "Slate", Beam = "Wood", WindowLeft = true, WindowRight = true, WindowSill = 5,
		Posts = false })
	local solid = { Solid = true }
	for _, name in { "CordTile", "BellTile", "BowlTile" } do
		local x = TILES[name]
		table.insert(rows, part(name, { 2.6, 0.3, 2.6 }, { x, 0.05, 0.5 }, "Granite", "Slate", { Role = "Prop", Solid = true }))
		if name == "BowlTile" then
			add(rows, {
				upright("Sign", 0.06, 1.5, { x, 0.23, 0.5 }, "Soot", "SmoothPlastic"),
				upright("SignInner", 0.07, 1.1, { x, 0.235, 0.5 }, "Granite", "Slate"),
			})
		elseif name == "CordTile" then
			add(rows, {
				part("Sign", { 0.2, 0.06, 1.9 }, { x, 0.23, 0.5 }, "Rope", "Fabric"),
				part("SignKnot", { 0.45, 0.45, 0.45 }, { x, 0.22, 0.3 }, "Rope", "Fabric", { Shape = "Ball" }),
			})
		else
			add(rows, {
				part("Sign", { 0.9, 0.9, 0.9 }, { x, 0.2, 0.6 }, "Bronze", "Metal", { Shape = "Ball" }),
				part("SignLip", { 1.4, 0.08, 0.3 }, { x, 0.24, -0.05 }, "Bronze", "Metal"),
			})
		end
	end
	-- The strip: read from the room, left to right is +X to -X on this wall.
	table.insert(rows, part("Strip", { 7.4, 2.4, 0.2 }, { 0, 5.4, 5.85 }, "Whitewash", "Wood"))
	for k, name in TILE_ORDER do
		local x = 2.4 - 2.4 * (k - 1)
		if name == "BowlTile" then
			add(rows, {
				part("StripMark", { 0.06, 1.3, 1.3 }, { x, 5.8, 5.72 }, "Ochre", "SmoothPlastic", { Shape = "Cylinder", Turn = FACING_Z, Mark = name }),
				part("StripDetail", { 0.07, 0.9, 0.9 }, { x, 5.8, 5.71 }, "Whitewash", "SmoothPlastic", { Shape = "Cylinder", Turn = FACING_Z }),
			})
		elseif name == "CordTile" then
			add(rows, {
				part("StripMark", { 0.2, 1.5, 0.06 }, { x, 5.8, 5.72 }, "Ochre", "SmoothPlastic", { Mark = name }),
				part("StripDetail", { 0.4, 0.4, 0.4 }, { x, 5.6, 5.72 }, "Ochre", "SmoothPlastic", { Shape = "Ball" }),
			})
		else
			add(rows, {
				part("StripMark", { 0.9, 0.9, 0.9 }, { x, 5.95, 5.85 }, "Ochre", "SmoothPlastic", { Shape = "Ball", Mark = name }),
				part("StripDetail", { 1.4, 0.15, 0.1 }, { x, 5.4, 5.72 }, "Ochre", "SmoothPlastic"),
			})
		end
		for d = 1, k do
			table.insert(rows, part("StripDot", { 0.06, 0.22, 0.22 }, { x + (d - (k + 1) / 2) * 0.35, 4.6, 5.73 }, "Soot", "SmoothPlastic",
				{ Shape = "Cylinder", Turn = FACING_Z }))
		end
	end
	add(rows, {
		part("BenchTop", { 1.4, 0.3, 5 }, { -5.6, 1.5, -1.8 }, "Plank", "Wood", solid),
		part("BenchLeg", { 1.2, 1.35, 0.4 }, { -5.6, 0.675, -3.8 }, "Wood", "Wood", solid),
		part("BenchLeg", { 1.2, 1.35, 0.4 }, { -5.6, 0.675, 0.2 }, "Wood", "Wood", solid),
		part("Spoon", { 0.15, 0.08, 1 }, { -5.6, 1.69, -2.6 }, "Wood", "Wood"),
		part("Bowl", { 0.4, 0.9, 0.9 }, { -5.6, 1.85, -1 }, "Clay", "Sandstone", { Shape = "Cylinder", Turn = UPRIGHT }),
		upright("Jar", 2.2, 1.4, { -5.2, 1.1, 4.4 }, "Clay", "Sandstone", solid),
		part("MatRoll", { 3, 0.8, 0.8 }, { 5.3, 0.4, 3.8 }, "Sack", "Fabric", { Shape = "Cylinder", Turn = FACING_Z }),
		part("MatRoll", { 3, 0.8, 0.8 }, { 4.4, 0.4, 3.8 }, "Sack", "Fabric", { Shape = "Cylinder", Turn = FACING_Z }),
		part("Sandals", { 0.9, 0.1, 1.1 }, { 4.6, 0.05, -5.4 }, "Wood", "Wood"),
	})
	return rows
end

local FLOATS = {
	{ Name = "OneNotchFloat", X = -2.8, Notches = 1, Color = "Plank" },
	{ Name = "TwoNotchFloat", X = 0, Notches = 2, Color = "ClayPale" },
	{ Name = "ThreeNotchFloat", X = 2.8, Notches = 3, Color = "Amber" },
}
local FLOAT_ORDER = { "ThreeNotchFloat", "OneNotchFloat", "TwoNotchFloat" }

local function fisherFloats(): { Part }
	local rows = Kit.shell({ W = 16, D = 14, Base = "GraniteDark", BaseMaterial = "Slate", Wall = "Granite", WallMaterial = "Granite",
		Roof = "Pitched", RoofColor = "Shingle", RoofMaterial = "Slate", Beam = "Wood", WindowLeft = false, WindowRight = false, Posts = true })
	add(rows, {
		part("Ceiling", { 15, 0.3, 13 }, { 0, 9.15, 0 }, "OldWood", "WoodPlanks", { Role = "Roof", Solid = true }),
		part("Windbreak", { 8.8, 9, 0.55 }, { 0, 4.5, 0.9 }, "OldWood", "WoodPlanks", { Solid = true }),
		part("FloatRail", { 7.6, 0.24, 0.85 }, { 0, 5.8, 1.5 }, "Plank", "Wood"),
		part("PaintedLintel", { 7.6, 1.2, 0.22 }, { 0, 6.8, 1.28 }, "Whitewash", "Wood"),
		part("CoiledLine", { 2.3, 0.25, 2 }, { -5.5, 0.125, -4.8 }, "Rope", "Fabric"),
		part("NetDryingPeg", { 0.25, 0.25, 0.8 }, { 4.6, 5.9, 6.2 }, "Wood", "Wood"),
		part("FoldedNet", { 2.5, 3.8, 0.14 }, { 4.6, 3.85, 6.18 }, "Rope", "Fabric", { Turn = { 0, 0, -8 } }),
	})
	for i, float in FLOATS do
		local x = float.X
		add(rows, {
			part("FloatCord", { 0.12, 1.05, 0.12 }, { x, 5.31, 1.82 }, "Rope", "Fabric"),
			part(float.Name, { 1.24, 1.78, 0.74 }, { x, 3.95, 1.82 }, float.Color, "Wood", { Role = "Prop", Shape = "Ball" }),
			upright("FloatCollar", 0.16, 0.60, { x, 4.63, 1.82 }, "Rope", "Fabric"),
		})
		for notch = 1, float.Notches do
			table.insert(rows, part("FloatNotch", { 0.43, 0.10, 0.10 }, { x, 4.17 - (notch - 1)*0.22, 2.18 },
				"Soot", "Wood", { On = float.Name, Turn = { 0, 0, -11 } }))
		end
		local target = FLOAT_ORDER[i]
		local shown = FLOATS[if i == 1 then 3 else i - 1]
		local paintX = (i - 2)*2.25
		table.insert(rows, part("FloatOrder", { 1.52, 0.86, 0.08 }, { paintX, 6.8, 1.42 },
			"Amber", "Wood", { Mark = target, Shape = "Ball" }))
		for notch = 1, shown.Notches do
			table.insert(rows, part("PaintedNotch", { 0.11, 0.48, 0.06 }, { paintX + (notch - (shown.Notches + 1)/2)*0.24, 6.8, 1.47 },
				"Soot", "SmoothPlastic", { On = target, Turn = { 0, 0, -12 } }))
		end
	end
	return rows
end

local SACKS = { "WestSack", "MiddleSack", "EastSack" }
local KNOTS = { 2, 3, 1 }

local function porterTally(): { Part }
	local rows = Kit.shell({ W = 16, D = 14, Base = "GraniteDark", BaseMaterial = "Slate", Wall = "Granite", WallMaterial = "Rock",
		Roof = "Flat", RoofColor = "GraniteDark", RoofMaterial = "Slate", Beam = "Wood", WindowLeft = false, WindowRight = false, Posts = false })
	add(rows, {
		part("StonePier", { 8.8, 9, 0.65 }, { 0, 4.5, 0.96 }, "GraniteDark", "Slate", { Solid = true }),
		part("WeighBeam", { 4.8, 0.55, 1.5 }, { -2.2, 6.4, 1.82 }, "Wood", "Wood"),
		part("HookChain", { 0.17, 1.85, 0.17 }, { -3.4, 5.27, 2.44 }, "Iron", "Metal"),
		part("WeighHook", { 0.24, 0.72, 0.22 }, { -3.4, 4.05, 2.44 }, "Iron", "Metal", { Role = "Prop" }),
		part("HookBend", { 0.59, 0.19, 0.22 }, { -3.17, 3.77, 2.44 }, "Iron", "Metal"),
		part("HookTip", { 0.18, 0.32, 0.22 }, { -2.9, 3.9, 2.44 }, "Iron", "Metal", { Turn = { 0, 0, -14 } }),
		part("SackSkid", { 9.3, 0.18, 0.75 }, { 0, 0.09, 5.8 }, "Plank", "Wood"),
		part("SackSkid", { 9.3, 0.18, 0.75 }, { 0, 0.09, 4.7 }, "Plank", "Wood"),
	})
	for i, name in SACKS do
		local x = (i - 2)*3.15
		add(rows, {
			part(name, { 2.12, 1.9, 1.74 }, { x, 1.02, 5.3 }, "Sack", "Fabric", { Role = "Prop", Shape = "Ball" }),
			upright("SackNeck", 0.4, 0.65, { x, 1.99, 5.3 }, "Sack", "Fabric"),
			upright("SackTie", 0.13, 0.76, { x, 1.94, 5.3 }, "Wood", "Fabric"),
			part("RopeEnd", { 0.13, 1.13, 0.13 }, { x + 0.42, 1.38, 4.44 }, "Wood", "Fabric", { Turn = { -14, 0, 5 } }),
		})
		for knot = 1, KNOTS[i] do
			table.insert(rows, part("RopeKnot", { 0.32, 0.25, 0.30 }, { x + 0.43, 1.71 - (knot - 1)*0.34, 4.39 },
				"Wood", "Fabric", { Shape = "Ball", On = name }))
		end
	end
	for i = 1, KNOTS[1] do
		table.insert(rows, part("ChalkMark", { 0.17, 0.88, 0.065 }, { -3.85 + i*0.31, 6, 1.32 },
			"Whitewash", "SmoothPlastic", { Turn = { 0, 0, -9 - i*3 } }))
	end
	return rows
end

local SANDALS = { "LeftSandal", "MiddleSandal", "RightSandal" }
local SOLES = { { 0.84, 1.65 }, { 1.08, 2.3 }, { 1.12, 2.92 } }
local FIT = 3

local function sandalRack(): { Part }
	local rows = Kit.shell({ W = 16, D = 14, Base = "SandstoneDark", BaseMaterial = "Sandstone", Wall = "OldWood", WallMaterial = "WoodPlanks",
		Roof = "Pitched", RoofColor = "RoofClay", RoofMaterial = "Slate", Beam = "Wood", WindowLeft = false, WindowRight = false, Posts = false })
	add(rows, {
		part("Ceiling", { 15, 0.3, 13 }, { 0, 9.15, 0 }, "OldWood", "WoodPlanks", { Role = "Roof", Solid = true }),
		part("DustScreen", { 8.8, 9, 0.5 }, { 0, 4.5, 0.94 }, "Plank", "WoodPlanks", { Solid = true }),
		part("SandalShelf", { 9.35, 0.25, 3.2 }, { 0, 0.91, 5.15 }, "Plank", "Wood", { Solid = true }),
		part("RackLeg", { 0.46, 0.9, 2.8 }, { -4.15, 0.45, 5.2 }, "Wood", "Wood", { Solid = true }),
		part("RackLeg", { 0.46, 0.9, 2.8 }, { 4.15, 0.45, 5.2 }, "Wood", "Wood", { Solid = true }),
		part("Dust", { 2.1, 0.055, 3.0 }, { -3.2, 0.025, 2.52 }, "MudDark", "Sandstone", { Shape = "Ball" }),
		part("DustPrint", { 0.07, SOLES[FIT][1], SOLES[FIT][2] }, { -3.2, 0.056, 2.52 }, "SandstoneDark", "Sandstone",
			{ Role = "Prop", Shape = "Cylinder", Turn = UPRIGHT }),
		part("HeelScuff", { 0.73, 0.038, 0.49 }, { -3.2, 0.1, 3.11 }, "Soot", "SmoothPlastic", { Shape = "Ball" }),
		part("ToeScuff", { 0.83, 0.038, 0.55 }, { -3.2, 0.1, 1.94 }, "Soot", "SmoothPlastic", { Shape = "Ball" }),
		part("BrushHandle", { 0.13, 3.7, 0.13 }, { 5.3, 1.85, 5.7 }, "Wood", "Wood", { Turn = { 0, 0, 13 } }),
		part("BrushHead", { 0.73, 0.36, 0.46 }, { 5.7, 0.18, 5.7 }, "Straw", "Fabric"),
	})
	for i, name in SANDALS do
		local x, width, length = (i - 2)*3.12, SOLES[i][1], SOLES[i][2]
		add(rows, {
			part(name, { 0.18, width, length }, { x, 1.13, 5.14 }, "Wood", "Wood", { Role = "Prop", Shape = "Cylinder", Turn = UPRIGHT }),
			part("ToeStrap", { width * 0.78, 0.12, 0.22 }, { x, 1.5, 5.14 - length * 0.17 }, "Rope", "Fabric", { Turn = { 0, 8, 0 } }),
			part("StrapEnd", { 0.12, 0.32, 0.22 }, { x - width * 0.35, 1.37, 5.14 - length * 0.17 }, "Rope", "Fabric"),
			part("StrapEnd", { 0.12, 0.32, 0.22 }, { x + width * 0.35, 1.37, 5.14 - length * 0.17 }, "Rope", "Fabric"),
			part("HeelWear", { width * 0.58, 0.046, length * 0.28 }, { x, 1.23, 5.14 + length * 0.25 }, "Plank", "Wood", { Shape = "Ball" }),
		})
	end
	return rows
end

-- Rows. Spots were picked by a scan beside each road (tools/test_odd_corners.luau re-checks them): level ground 40 to 80
-- studs off the road, a gentle walk to the door, the floor flush with the ground at the threshold, clear of every
-- altar, landmark, POI, fight, arena, river, dressing placement, hidden wall, egg, notice, crow post and guard post.
-- Yaw turns the door toward the nearest road point.
Kit.Rooms = table.freeze({
	{
		Id = "GoatBellHut",
		Region = "Forest",
		Name = "The goat's lesson",
		Line = "Scratched by the door: the goat learned it in nine days. The novices took a year.",
		Puzzle = { Kind = "Order", Order = BELL_ORDER },
		Props = {
			{ Name = "MiddleBell", Action = "Ring", Object = "Middle bell", Stand = { -3.4, 1.5 }, Pitch = BELLS.MiddleBell.Pitch },
			{ Name = "LargeBell", Action = "Ring", Object = "Large bell", Stand = { 0, 1.5 }, Pitch = BELLS.LargeBell.Pitch },
			{ Name = "SmallBell", Action = "Ring", Object = "Small bell", Stand = { 3.4, 1.5 }, Pitch = BELLS.SmallBell.Pitch },
		},
		Site = { X = -3266.4, Z = -2683.7, Y = 157.689, Floor = 160.26, Yaw = 156.54, Road = "Altar_BellTerrace>F2_HermitHut", Foot = { 16, 14 },
			Why = "Level leaf-litter 55 studs off the Hermit's road, 134 studs short of the Hermit's hut" },
		Parts = goatHut(),
		Sound = { Key = "Bell", On = "LargeBell" },
	},
	{
		Id = "BowlStore",
		Region = "AridBasin",
		Name = "The bowl store",
		Line = "Under the stand, in a novice's hand: the chipped one is mine. Wash it last.",
		Puzzle = { Kind = "Match", Take = { "WideBowl", "ChippedBowl", "DeepBowl" }, Into = "Stand", Match = "ChippedBowl",
			Wrong = "It does not sit right." },
		Props = {
			-- Named by where they stand for a player facing the table, so the label never gives the answer away.
			{ Name = "WideBowl", Action = "Take", Object = "Right bowl", Stand = { -2.4, -3 }, Carry = "You carry the right bowl." },
			{ Name = "ChippedBowl", Action = "Take", Object = "Middle bowl", Stand = { -2.4, -1.2 }, Carry = "You carry the middle bowl." },
			{ Name = "DeepBowl", Action = "Take", Object = "Left bowl", Stand = { -2.4, 0.6 }, Carry = "You carry the left bowl." },
			{ Name = "Stand", Action = "Set down", Object = "Stand", Stand = { 2, -0.6 } },
		},
		Site = { X = -8565.2, Z = -1744.6, Y = 149.618, Floor = 152.01, Yaw = 65.45, Road = "Altar_BasinCistern>B6_DuneRuin", Foot = { 16, 14 },
			Why = "Level sand 62 studs off the Basin Cistern to Dune Ruin road, 724 studs out from the cistern altar" },
		Parts = bowlStore(),
	},
	{
		Id = "TileFloor",
		Region = "GoldenRavine",
		Name = "The tile floor",
		Line = "Scratched beneath the bell tile: then breakfast.",
		Puzzle = { Kind = "Order", Order = TILE_ORDER },
		Props = {
			{ Name = "CordTile", Action = "Press", Object = "Cord tile", Stand = { TILES.CordTile, -2.2 } },
			{ Name = "BellTile", Action = "Press", Object = "Bell tile", Stand = { TILES.BellTile, -2.2 } },
			{ Name = "BowlTile", Action = "Press", Object = "Bowl tile", Stand = { TILES.BowlTile, -2.2 } },
		},
		Site = { X = -6946.8, Z = -2944.4, Y = 270.799, Floor = 273.5, Yaw = 17.1, Road = "G4_FarSide>B1_CaravanDescent", Foot = { 14, 14 },
			Why = "Level rim ground 48 studs off the Far Side to Caravan Descent road, 463 studs from the Far Side aqueduct" },
		Parts = tileFloor(),
	},
	{
		Id = "FisherFloats",
		Region = "Snowfields",
		Name = "The fishers' floats",
		Line = "Painted over the ice hut's door: lift the floats the way the lintel counts.",
		Puzzle = { Kind = "Order", Order = FLOAT_ORDER },
		Props = {
			{ Name = "OneNotchFloat", Action = "Lift", Object = "One-notch float", Stand = { -2.8, 3.6 } },
			{ Name = "TwoNotchFloat", Action = "Lift", Object = "Two-notch float", Stand = { 0, 3.6 } },
			{ Name = "ThreeNotchFloat", Action = "Lift", Object = "Three-notch float", Stand = { 2.8, 3.6 } },
		},
		Site = { X = -4332.4, Z = -6364.9, Y = 620.296, Floor = 622.72, Yaw = 9.73, Road = "Altar_SnowRefuge>S5_WhitePass", Foot = { 16, 14 },
			Why = "Level snow 74 studs off the Snow Refuge to White Pass road" },
		Parts = fisherFloats(),
		Notice = { X = -3548.4, Y = 608.394, Z = -6429.7, Yaw = -38.59, Line = "Chalked on a post: the ice hut counts its floats by notch." },
	},
	{
		Id = "PorterTally",
		Region = "MountainAscent",
		Name = "The porter's tally",
		Line = "Chalked by the hook: one sack for every mark.",
		Puzzle = { Kind = "Match", Take = { "WestSack", "MiddleSack", "EastSack" }, Into = "WeighHook", Match = "WestSack" },
		Props = {
			{ Name = "WestSack", Action = "Take", Object = "Sack by the hook", Stand = { -3.15, 3.4 } },
			{ Name = "MiddleSack", Action = "Take", Object = "Middle sack", Stand = { 0, 3.4 } },
			{ Name = "EastSack", Action = "Take", Object = "Sack at the far end", Stand = { 3.15, 3.4 } },
			{ Name = "WeighHook", Action = "Hang on", Object = "Weighing hook", Stand = { -3.4, 3.8 } },
		},
		Site = { X = -8195.1, Z = -4434, Y = 309.94, Floor = 312.67, Yaw = 87.11, Road = "B3_KilnWorks>M1_PassFoot", Foot = { 16, 14 },
			Why = "Level scree 66 studs off the Kiln Works to Pass Foot road, clear of the Ashen Stair guard posts" },
		Parts = porterTally(),
		Notice = { X = -8435.4, Y = 288.13, Z = -4200.3, Yaw = -123.67, Line = "Tied to a post: a porter counts a load by its knots." },
	},
	{
		Id = "SandalRack",
		Region = "Forest",
		Name = "The sandal rack",
		Line = "A print in the dust by the door, and three sandals waiting on the rack.",
		Puzzle = { Kind = "Match", Take = { "LeftSandal", "MiddleSandal", "RightSandal" }, Into = "DustPrint", Match = "RightSandal" },
		Props = {
			{ Name = "LeftSandal", Action = "Take", Object = "Left sandal", Stand = { -1.7, 2.6 } },
			{ Name = "MiddleSandal", Action = "Take", Object = "Middle sandal", Stand = { 0, 2.6 } },
			{ Name = "RightSandal", Action = "Take", Object = "Right sandal", Stand = { 3.12, 2.6 } },
			{ Name = "DustPrint", Action = "Set down", Object = "Print in the dust", Stand = { -3.2, 2.9 } },
		},
		Site = { X = -2432.2, Z = -1824.5, Y = 94.347, Floor = 96.99, Yaw = -17.75, Road = "Altar_MonasteryGate>F3_RiverRavine", Foot = { 16, 14 },
			Why = "Level forest floor 60 studs off the Monastery Gate to River Ravine road" },
		Parts = sandalRack(),
		Notice = { X = -2669.4, Y = 131.354, Z = -2173.3, Yaw = -110.95, Line = "Scratched on a board: match the print before you pick one." },
	},
} :: { Room })

-- The room with this id, or nil.
function Kit.byId(id: string): Room?
	for _, room in Kit.Rooms do
		if room.Id == id then
			return room
		end
	end
	return nil
end

-- A room's prop by its row's name, or nil.
function Kit.prop(room: Room, name: string): Prop?
	for _, prop in room.Props do
		if prop.Name == name then
			return prop
		end
	end
	return nil
end

-- A player's fresh puzzle state.
function Kit.fresh(): State
	return { Count = 0, Held = nil }
end

-- One press on a prop: the new state and what happened. "Step" (a right step, or a bowl taken), "Reset" (a wrong step:
-- the state starts over, at one if the wrong press was the first right step), "Solved" (the state starts over),
-- "Empty" (the stand with empty hands) or "NoProp". Never changes the state it is given.
function Kit.step(room: Room, state: State, name: string): (State, string)
	if not Kit.prop(room, name) then
		return { Count = state.Count, Held = state.Held }, "NoProp"
	end
	local puzzle = room.Puzzle
	if puzzle.Kind == "Order" then
		local order = puzzle.Order :: { string }
		if order[state.Count + 1] == name then
			if state.Count + 1 == #order then
				return Kit.fresh(), "Solved"
			end
			return { Count = state.Count + 1, Held = nil }, "Step"
		end
		return { Count = if order[1] == name then 1 else 0, Held = nil }, "Reset"
	end
	if name == puzzle.Into then
		if state.Held == nil then
			return Kit.fresh(), "Empty"
		end
		return Kit.fresh(), if state.Held == puzzle.Match then "Solved" else "Reset"
	end
	return { Count = 0, Held = name }, "Step"
end

-- World x, z of a point in a room's frame (CFrame.Angles(0, yaw, 0) convention).
function Kit.toWorld(site: Site, lx: number, lz: number): (number, number)
	local r = math.rad(site.Yaw)
	return site.X + lx * math.cos(r) + lz * math.sin(r), site.Z - lx * math.sin(r) + lz * math.cos(r)
end

-- The note card (OddCornerService), in pixels: a title and one line.
Kit.Page = table.freeze({ Width = 400, Height = 130, Pad = 12, TitleHeight = 24, TitleSize = 20, Gap = 6, Body = 17, MinBody = 14 })

return table.freeze(Kit)
