--!strict
-- ModuleScript: StarterPlayerScripts/Controllers/LakeBrothers
-- Anselm's six murdered brothers, seen only in the stilled lake (the creator's yes, 25 Dec 2026): under each lantern the water mirrors a
-- robed man on his knees who is not there, no face to be known by (docs/canon/BOSS_SHEETS.md), faint: one finds them, they do not call. When
-- Anselm takes his second form the WATER tears, never the man: its ripples pull the picture into slivers and embers glow between them. No
-- cut, no wound: children play this. LakeLight makes and steps them.
-- Water mirrors only what is there, so each is a picture (LakeFigures) painted here, nothing uploaded, on a small mesh laid flat on the
-- water and stretched toward the lens as a mirror image lies: a point `h` over the water shows where the line from the lens to its mirrored
-- twin meets the surface.
local AssetService = game:GetService("AssetService")
local Figures = require(script.Parent.LakeFigures) :: any

local Brothers = {}
Brothers.Far = 230 -- studs an image may lie long on the water; a longer one is not drawn
local ROWS, COLS = 24, 7
local EDGE = 2 -- empty dots round each picture, or its border would smear outward
local TALL = 0 -- the tallest of them, in studs
for _, f in Figures.List do TALL = math.max(TALL, (f.Y + f.H + EDGE) / Figures.Dots) end

-- One picture of brother `i` as bytes (red, green, blue, how solid), and its size in dots.
function Brothers.paint(i: number, state: "Whole" | "Torn"): (buffer, number, number)
	local f, hex, colors = Figures.List[i], Figures[state], {}
	for k = 0, 63 do
		local byte = function(n: number): number return tonumber(string.sub(hex, k * 8 + n * 2 + 1, k * 8 + n * 2 + 2), 16) :: number end
		colors[k] = byte(0) + byte(1) * 256 + byte(2) * 65536 + byte(3) * 16777216
	end
	local text, w, h = f[state], f.W + 2 * EDGE, f.H + 2 * EDGE
	local out, dot, at = buffer.create(w * h * 4), 0, 1
	local function letter(): number -- 0 to 63; the backslash is left out of the alphabet
		local c = string.byte(text, at)
		at += 1
		return if c > 92 then c - 36 else c - 35
	end
	while at <= #text do
		if string.byte(text, at) == 33 then
			at += 1
			dot += letter() + 1
		else
			buffer.writeu32(out, ((dot // f.W + EDGE) * w + dot % f.W + EDGE) * 4, colors[letter()])
			dot += 1
		end
	end
	assert(dot == f.W * f.H, "LakeFigures: a picture is not whole")
	return out, w, h
end

-- Where a point of brother `i` is: aside (the lens's left) and up, in studs. `u` 0 to 1 from his knees to his crown, `v` 0 to 1 across the
-- picture, `tear` 0 whole to 1 torn: in the moment it tears the water shakes him.
function Brothers.point(i: number, u: number, v: number, tear: number, now: number): (number, number)
	local f = Figures.List[i]
	local sway = (math.sin(u * 19 - now * 1.1 + i) + 0.5 * math.sin(u * 43 + now * 0.7 + i * 2)) * 0.09 * (0.5 + u)
	local shake = 4 * tear * (1 - tear) * (math.sin(u * 27 + i * 1.9) + 0.6 * math.sin(u * 61 + i * 4)) * 0.6
	return -(f.X - EDGE + v * (f.W + 2 * EDGE)) / Figures.Dots + sway + shake, (f.Y - EDGE + u * (f.H + 2 * EDGE)) / Figures.Dots
end

-- Where that point lies on the water, from his foot: `e` the lens over the water, `flat` the way from the foot to under the lens.
function Brothers.lay(side: number, up: number, flat: Vector3, e: number): Vector3
	local along = flat * (up / (e + up))
	return along + Vector3.new(-flat.Z, 0, flat.X).Unit * side * (e / (e + up))
end

type One = { Foot: Vector3, Mesh: any, Images: { any }, Whole: MeshPart, Torn: MeshPart, Points: { any }, At: { Vector3 } } -- At: aside and up of every point, empty until they are known
export type Six = { List: { One }, Next: number, Gone: boolean }

local function one(i: number, foot: Vector3, parent: Instance): One
	local mesh: any = (AssetService :: any):CreateEditableMesh()
	assert(mesh, "no memory left for such meshes")
	local F, up = Brothers.Far, mesh:AddNormal(Vector3.yAxis)
	local points, spots = {}, {}
	for r = 1, ROWS do
		for c = 1, COLS do
			table.insert(points, mesh:AddVertex(Vector3.zero))
			table.insert(spots, mesh:AddUV(Vector2.new((c - 1) / (COLS - 1), (r - 1) / (ROWS - 1))))
		end
	end
	local function face(a: any, b: any, c: any, at: { any })
		local id = mesh:AddTriangle(a, b, c)
		mesh:SetFaceUVs(id, at)
		mesh:SetFaceNormals(id, { up, up, up })
	end
	for r = 0, ROWS - 2 do
		for c = 1, COLS - 1 do
			local a, b, d, e = r * COLS + c, r * COLS + c + 1, (r + 1) * COLS + c + 1, (r + 1) * COLS + c
			face(points[a], points[b], points[d], { spots[a], spots[b], spots[d] })
			face(points[a], points[d], points[e], { spots[a], spots[d], spots[e] })
		end
	end
	-- Unseen corners: the part takes its size and middle from the mesh as it is now, and whatever leaves that box may stop being drawn.
	for _, s in { 1, -1 } do
		face(mesh:AddVertex(Vector3.new(F * s, 1, F * s)), mesh:AddVertex(Vector3.new(F * s, -1, F * s)), mesh:AddVertex(Vector3.new(-F * s, 0, F * s)), { spots[1], spots[1], spots[1] })
	end
	local images = {}
	local function part(state: "Whole" | "Torn", height: number): MeshPart
		local dots, w, h = Brothers.paint(i, state)
		local image: any = AssetService:CreateEditableImage({ Size = Vector2.new(w, h) })
		assert(image, "no memory left for such pictures")
		image:WritePixelsBuffer(Vector2.zero, Vector2.new(w, h), dots)
		table.insert(images, image)
		local p: any = (AssetService :: any):CreateMeshPartAsync((Content :: any).fromObject(mesh), { CollisionFidelity = Enum.CollisionFidelity.Box, RenderFidelity = Enum.RenderFidelity.Precise })
		p.Name, p.Position, p.Color, p.Material = "Brother" .. state, foot + Vector3.yAxis * height, Color3.new(1, 1, 1), Enum.Material.Neon -- his light is painted, no lamp falls on him
		p.TextureContent = (Content :: any).fromObject(image)
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow, p.DoubleSided = true, false, false, false, false, true
		p.Transparency, p.LocalTransparencyModifier = 1, 1
		p.Parent = parent
		return p
	end
	return { Foot = foot, Mesh = mesh, Images = images, Whole = part("Whole", 0), Torn = part("Torn", 0.02), Points = points, At = {} }
end

local function away(b: One)
	b.Whole:Destroy(); b.Torn:Destroy(); b.Mesh:Destroy()
	for _, image in b.Images do image:Destroy() end
end

-- `feet`: LakeLook.brothers(). Comes one by one, for making a mesh waits.
function Brothers.new(parent: Instance, feet: { Vector3 }): Six
	local six: Six = { List = {}, Next = 1, Gone = false }
	task.spawn(function()
		for i, foot in feet do
			local ok, made: any = pcall(one, i, foot + Vector3.yAxis * 0.12, parent)
			if not ok then warn("LakeBrothers: no brother here,", made); return end
			if six.Gone then away(made); return end
			table.insert(six.List, made)
		end
	end)
	return six
end

-- Every frame each lies anew for the lens, or he would stick to the water and jump. His own slow waver is worked out for one a frame, and for
-- whoever is just tearing. `tears`, `seen`: a share for each, in the order of LakeLook.lanterns; a gap in `seen` is 1. `strength`: LakeLight's Six.
function Brothers.step(six: Six, eye: Vector3, tears: { number }, seen: { [number]: number }, strength: number, now: number)
	local n = #six.List
	if n == 0 then return end
	six.Next = six.Next % n + 1
	local toward = workspace.CurrentCamera.CFrame.LookVector
	for i, b in six.List do
		local tear = tears[i]
		if i == six.Next or #b.At == 0 or (tear > 0 and tear < 1) then
			for r = 0, ROWS - 1 do
				for c = 1, COLS do
					local side, up = Brothers.point(i, r / (ROWS - 1), (c - 1) / (COLS - 1), tear, now)
					b.At[r * COLS + c] = Vector3.new(side, up, 0)
				end
			end
		end
		local flat, e = Vector3.new(eye.X - b.Foot.X, 0, eye.Z - b.Foot.Z), eye.Y - b.Foot.Y
		local there = strength * (seen[i] or 1)
		local shown = there > 0 and e > 1 and flat.Magnitude > 4 and flat.Magnitude * TALL / (e + TALL) < Brothers.Far - 6 and toward:Dot(-flat.Unit) > 0
		b.Whole.LocalTransparencyModifier, b.Torn.LocalTransparencyModifier = if shown then 0 else 1, if shown then 0 else 1
		if shown then
			-- never quite solid: a solid part ignores how clear its picture is and draws a black plate
			b.Whole.Transparency, b.Torn.Transparency = 1 - 0.98 * there * (1 - tear), 1 - 0.98 * there * tear
			local lies = table.create(#b.At)
			for k, at in b.At do lies[k] = Brothers.lay(at.X, at.Y, flat, e) end
			b.Mesh:BatchSetValues(b.Points, lies)
		end
	end
end

-- Where on the water this player sees the heart of brother `i` mirrored: the place for light or embers out of him. Nil while he is not there.
function Brothers.heart(six: Six, i: number, eye: Vector3): Vector3?
	local b = six.List[i]
	if not b then return nil end
	local flat, e = Vector3.new(eye.X - b.Foot.X, 0, eye.Z - b.Foot.Z), eye.Y - b.Foot.Y
	local f = Figures.List[i]
	return if e > 1 and flat.Magnitude > 4 then b.Foot + Brothers.lay(-(f.X + f.W / 2) / Figures.Dots, (f.Y + f.H / 2) / Figures.Dots, flat, e) else nil
end

function Brothers.clear(six: Six)
	six.Gone = true
	for _, b in six.List do away(b) end
	table.clear(six.List)
end

Brothers.Rows, Brothers.Cols = ROWS, COLS
return Brothers
