--!nonstrict
-- Runs the real LandscapeBudget against fakes: the "<Id>_Far" silhouette shows only beyond FarBeyond
-- from the camera, hides nearer, hides in the lobby, follows tag add/remove and Destroy restores it; AsuraKeepFar map meshes
-- skip the 900-stud cut and the size fade outside the lobby. Then the detail bands (ornament roles, LodDetail canopy), the
-- Sanctuary cut, foliage shadows, arena lights, registration by root, stream-out removal and the frame-sliced pass.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox") :: any
local Vector3, CFrame = roblox.Vector3, roblox.CFrame

local passed, failed = 0, 0
local function check(name: string, ok: boolean)
	if ok then passed += 1 else failed += 1; print("FAIL " .. name) end
end
local function near(a, b) return math.abs(a - b) < 1e-3 end

local function signal()
	local s = { fns = {} }
	function s:Connect(fn)
		table.insert(self.fns, fn)
		return { Disconnect = function() table.remove(self.fns, table.find(self.fns, fn)) end }
	end
	function s:Fire(...) for _, fn in table.clone(self.fns) do fn(...) end end
	return s
end

local function inst(class, name, parent)
	local i = { ClassName = class, Name = name, Parent = parent, Kids = {}, Attrs = {} }
	function i:IsA(c) return c == class or (c == "BasePart" and class == "Part") end
	function i:GetAttribute(k) return self.Attrs[k] end
	function i:GetDescendants() return self.Kids end
	function i:GetPivot() return CFrame.new(self.At) end
	return i
end
local function farModel(at, beyond)
	local m = inst("Model", "Test_Far", {})
	m.At, m.Attrs.FarBeyond = at, beyond
	for k = 1, 2 do
		local p = inst("Part", "Box" .. k, m)
		p.LocalTransparencyModifier = 0
		table.insert(m.Kids, p)
	end
	return m
end

-- CollectionService: one set and one added/removed signal pair per tag.
local tagSets, tagAdded, tagRemoved = {}, {}, {}
local function tagSet(tag) tagSets[tag] = tagSets[tag] or {}; return tagSets[tag] end
local function tagSignal(map, tag) map[tag] = map[tag] or signal(); return map[tag] end
local function addTag(item, tag) table.insert(tagSet(tag), item); tagSignal(tagAdded, tag):Fire(item) end
local function removeTag(item, tag)
	local set = tagSet(tag)
	table.remove(set, table.find(set, item))
	tagSignal(tagRemoved, tag):Fire(item)
end
local tagged, added, removed = tagSet("OverworldLandmarkFar"), tagSignal(tagAdded, "OverworldLandmarkFar"), tagSignal(tagRemoved, "OverworldLandmarkFar")

local heartbeat = signal()
local camera = { CFrame = CFrame.new(0, 0, 0) }
local player = { attrs = { AsuraRegion = "Forest" } }
function player:SetAttribute(k, v) self.attrs[k] = v end
function player:GetAttribute(k) return self.attrs[k] end
-- DescendantAdded stays here so the suite can prove nothing listens workspace-wide.
local fakeWorkspace = { CurrentCamera = camera, DescendantAdded = signal(), ChildAdded = signal(), ChildRemoved = signal(), Kids = {} }
function fakeWorkspace:GetChildren() return table.clone(self.Kids) end
function fakeWorkspace:GetDescendants() return {} end
local services = {
	Players = { LocalPlayer = player },
	UserInputService = { TouchEnabled = false },
	RunService = { Heartbeat = heartbeat },
	CollectionService = {
		GetTagged = function(_, tag) return table.clone(tagSet(tag)) end,
		GetInstanceAddedSignal = function(_, tag) return tagSignal(tagAdded, tag) end,
		GetInstanceRemovedSignal = function(_, tag) return tagSignal(tagRemoved, tag) end,
	},
}
local anyTable = setmetatable({}, { __index = function(t) return t end })
services.ReplicatedStorage = { AsurasPath = { Shared = anyTable } }
local game = { GetService = function(_, n) return services[n] end }
local stub = { decor = function() return 1 end, isLobby = function(region) return region == nil or region == "" or region == "Sanctuary" end }
local function fakeRequire() return stub end
local env = setmetatable({ game = game, workspace = fakeWorkspace, require = fakeRequire,
	UserSettings = function() return { GetService = function() return { SavedQualityLevel = { Value = 10 } } end } end },
	{ __index = getfenv() })
-- WorldMap and EffectsPreference are both `anyTable` here; the fake serves isLobby/decor for either.
local path = "src/client/Controllers/LandscapeBudget.luau"
local Budget = luau.load(fs.readFile(path), { debugName = "LandscapeBudget", environment = env })()

-- A watched workspace child (Sanctuary or Map_*): descendants arrive and leave through its own signals.
local function newRoot(name)
	local r = inst("Folder", name, fakeWorkspace)
	r.DescendantAdded, r.DescendantRemoving = signal(), signal()
	table.insert(fakeWorkspace.Kids, r)
	return r
end
local function attach(root, part) table.insert(root.Kids, part); root.DescendantAdded:Fire(part) end
local function detach(root, part)
	root.DescendantRemoving:Fire(part)
	table.remove(root.Kids, table.find(root.Kids, part))
	part.Parent = nil
end
local function fresh()
	table.clear(fakeWorkspace.Kids)
	for _, set in tagSets do table.clear(set) end
	camera.CFrame = CFrame.new(0, 0, 0)
	player.attrs.AsuraRegion = "Forest"
end

check("farShown: hidden inside, shown outside", not Budget.farShown(600, 700, nil, false) and Budget.farShown(800, 700, nil, false))
check("farShown: hysteresis band", not Budget.farShown(710, 700, false, false) and Budget.farShown(710, 700, true, false))
check("farShown: lobby never shows", not Budget.farShown(5000, 700, true, true))

local m = farModel(Vector3.new(0, 0, 1000), 700)
table.insert(tagged, m)
local b = Budget.new()
local function mod(i) return m.Kids[i].LocalTransparencyModifier end
check("camera 1000 away: _Far shown", mod(1) == 0 and mod(2) == 0)
camera.CFrame = CFrame.new(0, 0, 500) -- 500 from the model, inside FarBeyond
b:Refresh()
check("camera 500 away: _Far hidden", mod(1) == 1 and mod(2) == 1)
camera.CFrame = CFrame.new(0, 0, 290) -- 710 away: inside the +15 band, still hidden
b:Refresh()
check("hysteresis keeps it hidden at 710", mod(1) == 1)
camera.CFrame = CFrame.new(0, 0, 200)
b:Refresh()
check("beyond the band: shown again", mod(1) == 0)
player.attrs.AsuraRegion = "Sanctuary"
camera.CFrame = CFrame.new(0, 0, 0)
b:Refresh()
check("lobby hides _Far even when far", mod(1) == 1)
player.attrs.AsuraRegion = "Forest"
b:Refresh()
check("leaving the lobby shows it again", mod(1) == 0)

local late = farModel(Vector3.new(0, 0, 100), 700)
added:Fire(late)
b:Refresh()
check("streamed-in _Far under 700 is hidden", late.Kids[1].LocalTransparencyModifier == 1)
removed:Fire(late)
check("tag removal restores the model", late.Kids[1].LocalTransparencyModifier == 0 and b.Far[late] == nil)
camera.CFrame = CFrame.new(0, 0, 500)
b:Refresh()
local gone = farModel(Vector3.new(0, 0, 900), 700)
added:Fire(gone); gone.Parent = nil
b:Refresh()
check("unparented _Far row is dropped", b.Far[gone] == nil)
b:Destroy()
check("Destroy restores visibility", mod(1) == 0 and mod(2) == 0 and next(b.Far) == nil)

-- AsuraKeepFar (Vesperhold spires, towers and glass windows): no 900-stud cut and no projected-size fade, except in the lobby.
local currentMap
local function mapPart(name, at, radius, keepFar, root)
	local model = inst("Model", "Spire", root or currentMap)
	model.Attrs.AsuraKeepFar = (keepFar == true) or nil
	local p = inst("MeshPart", name, model)
	p.Attrs.AsuraKeepFar = (keepFar == "part") or nil
	p.Anchored, p.Position, p.Size, p.LocalTransparencyModifier, p.Transparency = true, at, Vector3.new(radius * 2, 0, 0), 0, 0
	function p:IsA(c) return c == "MeshPart" or c == "BasePart" end
	function p:IsDescendantOf(x) return x == fakeWorkspace end
	return p
end
fresh()
currentMap = newRoot("Map_Overworld")
local kept = mapPart("Spire_Needle_Tip__Iron", Vector3.new(0, 0, 1500), 10, true)
local plain = mapPart("Spire_Needle_Tip__Iron", Vector3.new(0, 0, 1500), 10, false)
local glass = mapPart("Portal_Great__GlassR", Vector3.new(0, 0, 600), 2, true)
local stone = mapPart("Spire_Belfry_Stage__Stone", Vector3.new(0, 0, 1500), 10, "part") -- the attribute on the part itself
local k = Budget.new()
for _, p in { kept, plain, glass, stone } do attach(currentMap, p) end
k:Refresh()
check("all four meshes registered", #k.Parts == 4)
check("a part marked AsuraKeepFar itself stays drawn at 1500", stone.LocalTransparencyModifier == 0)
check("keep-far spire stays drawn at 1500 studs", kept.LocalTransparencyModifier == 0)
check("an unmarked map mesh is still cut beyond 900", plain.LocalTransparencyModifier == 1)
check("small keep-far glass is not faded by projected size", glass.LocalTransparencyModifier == 0)
player.attrs.AsuraRegion = "Sanctuary"
k:Refresh()
check("the lobby still hides keep-far meshes beyond 900", kept.LocalTransparencyModifier == 1)
player.attrs.AsuraRegion = "Forest"
k:Refresh()
check("leaving the lobby draws them again", kept.LocalTransparencyModifier == 0)
-- LocalTransparencyModifier hides a mesh but the renderer still draws it (3.62M castle tris either way);
-- a fully faded mesh must also take Transparency 1, and get its own value back when it returns.
check("a mesh cut beyond 900 is really dropped (Transparency 1)", plain.Transparency == 1)
check("kept meshes keep their Transparency", kept.Transparency == 0 and stone.Transparency == 0)
camera.CFrame = CFrame.new(0, 0, 1400)
k:Refresh()
check("back in range: the cut mesh is drawn again", plain.Transparency == 0 and plain.LocalTransparencyModifier == 0)
k:Destroy()

-- Castle ornament subs (crockets, tracery) span a whole spire, so their bounds pass the 38-stud keep, yet their detail
-- is a few studs: they fade by detail size. Silhouette stone of the same bounds stays.
fresh()
currentMap = newRoot("Map_Overworld")
local crockets = mapPart("Spire_Belfry_Stage__Crockets_2", Vector3.new(0, 0, 400), 22, false)
local tracery = mapPart("Arcade_Bay_60__Tracery", Vector3.new(0, 0, 700), 25, false)
local bigStone = mapPart("Spire_Belfry_Stage__Stone", Vector3.new(0, 0, 700), 25, false)
local nearCrockets = mapPart("Spire_Belfry_Stage__Crockets", Vector3.new(0, 0, 120), 22, false)
local o = Budget.new()
for _, p in { crockets, tracery, bigStone, nearCrockets } do attach(currentMap, p) end
o:Refresh()
check("crockets 400 studs away are dropped", crockets.Transparency == 1)
check("tracery 700 studs away is dropped", tracery.Transparency == 1)
check("stone of the same bounds stays", bigStone.Transparency == 0 and bigStone.LocalTransparencyModifier == 0)
check("crockets 120 studs away stay", nearCrockets.Transparency == 0 and nearCrockets.LocalTransparencyModifier == 0)
o:Destroy()
check("Destroy gives dropped meshes their Transparency back", crockets.Transparency == 0 and tracery.Transparency == 0)

-- Gargoyles (Dress), ledge frost and pinnacles also span whole bays. Each fades over a band that starts at 300 studs or
-- more, so nothing nearer changes; AsuraKeepFar and the silhouette stone stay.
fresh()
currentMap = newRoot("Map_Overworld")
local dressNear = mapPart("Spire_Belfry_Stage__Dress", Vector3.new(0, 0, 290), 25)
local dressMid = mapPart("Arcade_Bay_60__Dress", Vector3.new(0, 0, 330), 25)
local dressFar = mapPart("Arcade_Bay_60__Dress_2", Vector3.new(0, 0, 370), 25)
local frostNear = mapPart("Bastion_Face__Frost", Vector3.new(0, 0, 410), 25)
local frostFar = mapPart("Bastion_Face__Frost", Vector3.new(0, 0, 500), 25)
local pinNear = mapPart("Spire_Base_Oct__Pinnacles", Vector3.new(0, 0, 590), 25)
local pinFar = mapPart("Spire_Base_Oct__Pinnacles", Vector3.new(0, 0, 700), 25)
local pinKept = mapPart("Spire_Base_Oct__Pinnacles", Vector3.new(0, 0, 700), 25, true)
local stoneFar = mapPart("Spire_Base_Oct__Stone", Vector3.new(0, 0, 700), 25)
local d = Budget.new()
for _, p in { dressNear, dressMid, dressFar, frostNear, frostFar, pinNear, pinFar, pinKept, stoneFar } do attach(currentMap, p) end
d:Refresh()
check("gargoyles 290 studs away stay drawn", dressNear.LocalTransparencyModifier == 0 and dressNear.Transparency == 0)
check("gargoyles at 330 are half faded and still drawn", near(dressMid.LocalTransparencyModifier, 0.5) and dressMid.Transparency == 0)
check("gargoyles beyond 360 are dropped", dressFar.Transparency == 1)
check("ledge frost at 410 stays", frostNear.LocalTransparencyModifier == 0 and frostNear.Transparency == 0)
check("ledge frost beyond 480 is dropped", frostFar.Transparency == 1)
check("pinnacles at 590 hold the skyline", pinNear.LocalTransparencyModifier == 0 and pinNear.Transparency == 0)
check("pinnacles beyond 680 are dropped", pinFar.Transparency == 1)
check("keep-far pinnacles stay at 700", pinKept.LocalTransparencyModifier == 0 and pinKept.Transparency == 0)
check("silhouette stone beside them stays at 700", stoneFar.LocalTransparencyModifier == 0 and stoneFar.Transparency == 0)
d:Destroy()

-- LodDetail canopy sub-meshes are big enough to pass the 38-stud keep; they fade from 300 to 340 studs while the
-- mass crown stays. AsuraHeroFoliage keeps its detail.
fresh()
currentMap = newRoot("Map_Overworld")
local function lod(name, z, hero)
	local p = mapPart(name, Vector3.new(0, 0, z), 30)
	p.Attrs.LodDetail, p.Attrs.AsuraHeroFoliage = true, hero
	return p
end
local detailNear, detailMid, detailFar = lod("Oak_A__Leaves_Detail", 290), lod("Oak_A__Leaves_Detail", 320), lod("Oak_A__Leaves_Detail", 360)
local heroDetail = lod("Oak_Hero__Leaves_Detail", 500, true)
local mass = mapPart("Oak_A__Leaves_Mass", Vector3.new(0, 0, 500), 30)
local l = Budget.new()
for _, p in { detailNear, detailMid, detailFar, heroDetail, mass } do attach(currentMap, p) end
l:Refresh()
check("canopy detail 290 studs away stays drawn", detailNear.LocalTransparencyModifier == 0 and detailNear.Transparency == 0)
check("canopy detail at 320 is half faded and still drawn", near(detailMid.LocalTransparencyModifier, 0.5) and detailMid.Transparency == 0)
check("canopy detail beyond 340 is dropped", detailFar.Transparency == 1)
check("hero foliage keeps its detail at 500", heroDetail.LocalTransparencyModifier == 0 and heroDetail.Transparency == 0)
check("the mass crown stays at 500", mass.LocalTransparencyModifier == 0 and mass.Transparency == 0)
l:Destroy()
check("Destroy gives canopy detail back", detailFar.Transparency == 0 and detailMid.LocalTransparencyModifier == 0)

-- The Sanctuary (the sky-island lobby) drops past 900 studs only outside the lobby; in the lobby its horizon stays.
fresh()
local sanctuary = newRoot("Sanctuary")
local crag = mapPart("Karst_Crag", Vector3.new(0, 0, 1500), 60, nil, sanctuary)
local cragNear = mapPart("Karst_Crag", Vector3.new(0, 0, 500), 60, nil, sanctuary)
local s = Budget.new()
attach(sanctuary, crag); attach(sanctuary, cragNear)
s:Refresh()
check("outside the lobby the Sanctuary beyond 900 studs is dropped", crag.Transparency == 1)
check("Sanctuary meshes within 900 stay", cragNear.Transparency == 0 and cragNear.LocalTransparencyModifier == 0)
player.attrs.AsuraRegion = "Sanctuary"
s:Refresh()
check("in the lobby the Sanctuary horizon beyond 900 stays drawn", crag.Transparency == 0 and crag.LocalTransparencyModifier == 0)
s:Destroy()

-- Foliage shadows. Slice and biome dressing arrive with the server's size rule applied: ground cover built without a
-- shadow keeps none. Casters lose theirs beyond AsuraShadowDistance (+6 hysteresis). Other tagged foliage (bamboo) is
-- built casting, so its first read is not trusted.
fresh()
local function foliage(name, z, casting, attrs)
	local p = inst("MeshPart", name, fakeWorkspace)
	p.Position, p.CastShadow, p.Size = Vector3.new(0, 0, z), casting, Vector3.new(4, 4, 4)
	for key, value in attrs do p.Attrs[key] = value end
	function p:IsA(c) return c == "MeshPart" or c == "BasePart" end
	function p:IsDescendantOf(x) return x == fakeWorkspace end
	return p
end
local fern = foliage("Fern_A", 20, false, { SliceSub = "Fronds", AsuraShadowDistance = 120 })
local crown = foliage("Oak_A", 20, true, { BiomeSub = "Leaves", AsuraShadowDistance = 120 })
local farCrown = foliage("Oak_B", 200, true, { BiomeSub = "Leaves", AsuraShadowDistance = 120 })
local bamboo = foliage("BambooLowerSpray", 20, false, { AsuraShadowDistance = 80 })
for _, p in { fern, crown, farCrown, bamboo } do table.insert(tagSet("AsuraFoliageShadow"), p) end
local f = Budget.new()
check("ground cover keeps the server's no-shadow at 20 studs", fern.CastShadow == false)
check("a dressing canopy casts within 120 studs", crown.CastShadow == true)
check("a dressing canopy 200 studs off casts none", farCrown.CastShadow == false)
check("bamboo casts within 80 studs even when first read without a shadow", bamboo.CastShadow == true)
check("LandscapeFoliageShadows counts the casters", player.attrs.LandscapeFoliageShadows == 2)
camera.CFrame = CFrame.new(0, 0, 190)
f:Refresh()
check("shadows follow the camera", farCrown.CastShadow == true and crown.CastShadow == false and bamboo.CastShadow == false)
check("ground cover stays shadowless as the camera passes", fern.CastShadow == false)
local lateFern = foliage("Grass_A", 195, false, { BiomeSub = "Blades", AsuraShadowDistance = 120 })
addTag(lateFern, "AsuraFoliageShadow")
f:Refresh()
check("ground cover streamed in later stays shadowless", lateFern.CastShadow == false)
removeTag(crown, "AsuraFoliageShadow")
check("tag removal gives a tracked caster its shadow back", crown.CastShadow == true)
f:Destroy()
check("Destroy leaves ground cover shadowless", fern.CastShadow == false and lateFern.CastShadow == false)
check("Destroy gives casters their shadow back", farCrown.CastShadow == true and bamboo.CastShadow == true)

-- Arena lights (AsuraArenaFill / AsuraArenaLight, outside the map roots) dim from 380 to 460 studs and switch off past it.
fresh()
local function arenaLight(z, brightness)
	local anchor = inst("Part", "ArenaFillLight", fakeWorkspace)
	anchor.Position = Vector3.new(0, 0, z)
	local light = inst("PointLight", "PointLight", anchor)
	light.Brightness, light.Enabled, light.Range = brightness, true, 60
	function light:IsA(c) return c == "PointLight" or c == "Light" end
	return light
end
local fill = arenaLight(300, 0.9)
local brazier = arenaLight(420, 3)
table.insert(tagSet("AsuraArenaFill"), fill)
local a = Budget.new()
addTag(brazier, "AsuraArenaLight")
a:Refresh()
check("a fill light 300 studs off keeps its brightness", near(fill.Brightness, 0.9) and fill.Enabled == true)
check("a brazier 420 studs off is at half brightness", near(brazier.Brightness, 1.5) and brazier.Enabled == true)
camera.CFrame = CFrame.new(0, 0, -100)
a:Refresh()
check("past 460 studs an arena light is off", brazier.Enabled == false and near(brazier.Brightness, 0))
check("a light 400 studs off dims by a quarter", near(fill.Brightness, 0.675) and fill.Enabled == true)
check("LandscapeActiveLights counts lit arena lights", player.attrs.LandscapeActiveLights == 1)
camera.CFrame = CFrame.new(0, 0, 400)
a:Refresh()
check("close again: full brightness and on", near(brazier.Brightness, 3) and brazier.Enabled == true)
camera.CFrame = CFrame.new(0, 0, -2000)
a:Refresh()
a:Destroy()
check("Destroy relights the arena", near(fill.Brightness, 0.9) and fill.Enabled == true and near(brazier.Brightness, 3) and brazier.Enabled == true)

-- Registration: only Sanctuary and Map_* roots are watched, never the whole workspace. Rows leave at once when their
-- instance leaves a root (stream-out, reparent) or the root itself goes, and get their own values back.
fresh()
currentMap = newRoot("Map_Overworld")
local chars = inst("Folder", "Characters", fakeWorkspace)
chars.DescendantAdded, chars.DescendantRemoving = signal(), signal()
table.insert(fakeWorkspace.Kids, chars)
local w = Budget.new()
check("no workspace-wide DescendantAdded listener", #fakeWorkspace.DescendantAdded.fns == 0)
check("the map root is watched, other workspace children are not", #currentMap.DescendantAdded.fns == 1 and #chars.DescendantAdded.fns == 0)
local lateMap = newRoot("Map_Late")
fakeWorkspace.ChildAdded:Fire(lateMap)
check("a map root that arrives later is watched", #lateMap.DescendantAdded.fns == 1 and #lateMap.DescendantRemoving.fns == 1)
local rockFar = mapPart("Rock_A", Vector3.new(0, 0, 1500), 10)
local rockNear = mapPart("Rock_B", Vector3.new(0, 0, 50), 10)
attach(currentMap, rockFar); attach(currentMap, rockNear)
w:Refresh()
check("two meshes tracked, the far one dropped", #w.Parts == 2 and rockFar.Transparency == 1 and player.attrs.LandscapeHiddenMeshes == 1)
detach(currentMap, rockFar)
check("a mesh leaving its root leaves the list at once", #w.Parts == 1)
check("and gets its own transparency back", rockFar.Transparency == 0 and rockFar.LocalTransparencyModifier == 0)
w:Refresh()
check("the hidden count follows the removal", player.attrs.LandscapeHiddenMeshes == 0)
local rockLate = mapPart("Rock_C", Vector3.new(0, 0, 1500), 10, nil, lateMap)
attach(lateMap, rockLate)
w:Refresh()
check("a mesh in the later root is tracked and dropped", rockLate.Transparency == 1 and #w.Parts == 2)
table.remove(fakeWorkspace.Kids, table.find(fakeWorkspace.Kids, lateMap))
fakeWorkspace.ChildRemoved:Fire(lateMap)
check("a removed root takes its rows with it, restored", #w.Parts == 1 and rockLate.Transparency == 0 and #lateMap.DescendantAdded.fns == 0)
w:Refresh()
check("rows tracked and the peak frame cost are published", player.attrs.LandscapeTracked == 1 and type(player.attrs.LandscapePeakMs) == "number")
w:Destroy()
check("Destroy disconnects the roots", #currentMap.DescendantAdded.fns == 0 and #fakeWorkspace.ChildAdded.fns == 0)

-- The pass is sliced across frames: each Heartbeat revisits its share of the rows, one Period covers them all, and a
-- camera jump or a lobby change settles every row in that same frame.
fresh()
currentMap = newRoot("Map_Overworld")
camera.CFrame = CFrame.new(0, 0, 150)
local rocks = {}
for i = 1, 100 do rocks[i] = mapPart("Rock_" .. i, Vector3.new(0, 0, 1000), 10) end
local g = Budget.new()
for _, p in rocks do attach(currentMap, p) end
g:Refresh()
local function dropped() local n = 0; for _, p in rocks do if p.Transparency == 1 then n += 1 end end; return n end
check("all drawn 850 studs away", dropped() == 0)
camera.CFrame = CFrame.new(0, 0, 50) -- 950 studs: past the cut; a 100-stud move is not a jump
heartbeat:Fire(0.1)
check("one 0.1 s frame revisits a quarter of the meshes", dropped() == 25)
for _ = 1, 3 do heartbeat:Fire(0.1) end
check("one Period revisits every mesh", dropped() == 100)
camera.CFrame = CFrame.new(0, 0, 700) -- a 650-stud jump to 300 studs from the meshes
heartbeat:Fire(1 / 60)
check("a camera jump settles every mesh in one frame", dropped() == 0)
g:Destroy()
fresh()
currentMap = newRoot("Map_Overworld")
local spire = mapPart("Spire_Needle_Tip__Iron", Vector3.new(0, 0, 1500), 10, true)
local h = Budget.new()
attach(currentMap, spire)
h:Refresh()
check("a keep-far spire is drawn at 1500 outside the lobby", spire.Transparency == 0)
player.attrs.AsuraRegion = "Sanctuary"
heartbeat:Fire(1 / 60)
check("entering the lobby settles every mesh in the same frame", spire.Transparency == 1)
player.attrs.AsuraRegion = "Forest"
heartbeat:Fire(1 / 60)
check("leaving the lobby restores them in the same frame", spire.Transparency == 0)
h:Destroy()

print(string.format("landscape far: %d passed, %d failed", passed, failed))
if failed > 0 then error("landscape far toggle failed") end
