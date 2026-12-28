--!nonstrict
-- The new look of Anselm's lake (src/shared/LakeLook, EnvironmentProfiles' "Lake:" keys, LakeLight): run with tools/lune_compat.py.
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local luau = require("@lune/luau")
local process = require("@lune/process")
local failed = 0
local function check(what, good)
	print((if good then "ok   " else "FAIL ") .. what)
	if not good then failed += 1 end
end
local function has(path, text) return string.find(fs.readFile(path), text, 1, true) ~= nil end

local Overworld = require("../src/shared/Overworld")
local on, try, turns = false, nil, nil
local Look = luau.load(fs.readFile("src/shared/LakeLook.luau"), { debugName = "LakeLook", environment = {
	script = { Parent = { Overworld = Overworld } }, require = function(m) return m end,
	workspace = { GetAttribute = function(_, name) return if name == "AsuraLakeTry" then try elseif name == "AsuraLakeRed" then turns else on end },
	CFrame = roblox.CFrame, Vector3 = roblox.Vector3, math = math, table = table } })()

check("off unless the attribute is exactly true", not Look.on())
on = true
check("on with it", Look.on())
check("his second form keeps the first one's light until the red turn is switched on", Look.key(true, 2) == "Lake:Fight#1")
turns = true
check("walking, first form, second form", Look.key(false, 2) == "Lake:Walk" and Look.key(true, 1) == "Lake:Fight#1" and Look.key(true, 2) == "Lake:Unbound#1")
try = 3
check("the trial's number picks the setting", Look.key(true, 2) == "Lake:Unbound#3")

local lake = Overworld.shenLake()
local mid, size, inside = lake.Arena.Center, lake.Arena.Size, lake.Gate.Inside
local feet = Look.lanterns()
check("six lanterns", #feet == 6)
local clear, sunk, gate = true, true, math.huge
for _, foot in feet do
	local p = foot.Position
	local r = lake.Arena.Radius -- the wide ring (AsuraWideLake)
	if r then clear = clear and math.sqrt((p.X - mid.X) ^ 2 + (p.Z - mid.Z) ^ 2) > r + 4
	elseif math.abs(p.X - mid.X) < size.X / 2 + 4 and math.abs(p.Z - mid.Z) < size.Z / 2 + 4 then clear = false end
	if p.Y >= lake.StillTop then sunk = false end
	gate = math.min(gate, (roblox.Vector3.new(p.X, 0, p.Z) - roblox.Vector3.new(inside.X, 0, inside.Z)).Magnitude)
end
check("none stands in the ring", clear)
check("each foot is under the water", sunk)
check("no lantern stands in the way the player walks in", gate > 45)

local Profiles = luau.load(fs.readFile("src/shared/EnvironmentProfiles.luau"), { debugName = "EnvironmentProfiles",
	environment = { Color3 = roblox.Color3, Vector3 = roblox.Vector3 } })()
local L = Profiles.luminance
local C, V = roblox.Color3, roblox.Vector3
local nothing = function() return {} end
local nothing2 = function() return nil end
local LakeLight = luau.load(fs.readFile("src/client/Controllers/LakeLight.luau"), { debugName = "LakeLight", environment = {
	script = { Parent = {} }, game = { GetService = function() return { WaitForChild = function(self) return self end } end }, require = function() return {} end,
	Color3 = C, Vector3 = V, CFrame = roblox.CFrame, string = string, math = math, os = os, table = table, Instance = { new = nothing } } })()
for key, set in LakeLight.Sets do
	local p = Profiles.get(key)
	check(key .. " has no sun, no rays, a bloom within the glare limits and a shade over the night floor", p.Lighting.Brightness == 0 and p.CB_SunRays.Intensity == 0
		and p.CB_Bloom.Intensity <= Profiles.Glare.Bloom and p.CB_Bloom.Threshold >= Profiles.Glare.Threshold and L(p.Lighting.Ambient) > Profiles.Night.Ambient)
	-- Film 1240 (26 Dec 2026) had air of 0.47, open towards the temple (Light.Open): of today's contrast the great tower kept 94 %, the doorway 86 %. Thicker is not filmed.
	check(key .. " leaves the temple across the lake readable", p.CB_Atmosphere.Density <= 0.47)
	check(key .. " keeps the mist off the fighters and its lights within Roblox's 60 studs", p.CB_Atmosphere.StartDistance >= 45 and (function()
		for _, row in set.Lights do if row.Range > 60 or V.new(row.Away, row.Up, 0).Magnitude > row.Range * 0.85 then return false end end
		return true
	end)())
end
for n = 1, 6 do
	check("setting " .. n .. " has both forms, and in each he is lit from more than the player's side", (function()
		for _, form in { "Lake:Fight#", "Lake:Unbound#" } do
			local other = 0
			for _, row in LakeLight.Sets[form .. n].Lights do if row.From ~= "Front" then other += 1 end end
			if other == 0 then return false end
		end
		return true
	end)())
end
do -- the mist thins for whoever looks at the temple or stands up at it, and stays behind Anselm as it was
	local mid, temple = V.new(0, 0, 0), V.new(-460, 0, 0)
	local at, there = V.new(-120, 5, 0), V.new(-1, -0.2, 0)
	local open = LakeLight.open
	check("the mist is thin for a lens on the temple", open(at, there, mid, temple) == 1)
	check("and as thick as ever behind him, with his back to it", open(at, V.new(1, -0.2, 0), mid, temple) == 0 and open(at, V.new(0, 0, 1), mid, temple) < 0.001)
	local thin, up = open(V.new(-390, 113, 0), V.new(1, -0.2, 0), mid, temple)
	check("up in the hall it is thin whichever way one looks, and the shade lighter", thin == 1 and up == 1 and select(2, open(at, there, mid, temple)) == 0)
	check("a lens straight down or on the very spot breaks nothing", open(at, V.new(0, -1, 0), mid, temple) == 0 and open(temple, there, mid, temple) == 1)
	local before, jump = open(at, V.new(-1, 0, 0), mid, temple), 0
	for deg = 1, 180 do
		local now = open(at, V.new(-math.cos(math.rad(deg)), 0, math.sin(math.rad(deg))), mid, temple)
		jump = math.max(jump, math.abs(now - before)); before = now
	end
	check("it never jumps as the lens turns", jump < 0.04)
	check("thinner than either form's own mist", (function()
		for _, form in { "Lake:Fight#1", "Lake:Unbound#1" } do
			local air = Profiles.get(form).CB_Atmosphere
			if air.Density <= LakeLight.Open.Density or air.Haze <= LakeLight.Open.Haze then return false end
		end
		return true
	end)())
end
for n = 1, 6 do
	local red, still = LakeLight.water("Lake:Unbound#" .. n, 1), LakeLight.water("Lake:Unbound#" .. n, 0)
	local c, first = red.WaterColor, LakeLight.Sets["Lake:Fight#" .. n]
	check("setting " .. n .. ": in his second form the water itself is red, and it starts from the first form's", c.R > 0.25 and c.G < c.R * 0.15 and c.B < c.R * 0.15
		and red.WaterReflectance < 1 and still.WaterColor == first.Water and math.abs(still.WaterReflectance - (first.Mirror or 1)) < 1e-6)
end
-- A full mirror showed the dark ceiling as black flecks (film 1240). What the water gives of itself, (1 - mirror) x colour, was too little to lift them at 15.
-- At 50 the near water was still 24 in green where the wanted picture has 36; this is that step, not filmed yet.
do
	local first = LakeLight.Sets["Lake:Fight#1"]
	local own = (1 - first.Mirror) * ((first.Water.G + 0.055) / 1.055) ^ 2.4 * 1000
	check("the first form's water has enough colour of its own that no trough is black, and is not milk", own > 20 and own < 45)
	local his, front = 0, 0
	for _, row in first.Lights do if row.From == "Front" then front = row.Brightness elseif row.From == "Left" and not row.Own then his = row.Brightness end end
	check("less light on his hair and robe than burnt them out in film 1240, more on his face and hands", his >= 1.4 and his < 2 and front > 1 and front <= 1.2)
end
do
	local a, b, gaps, swings = LakeLight.trail(1, 0, 0.7), LakeLight.trail(1, 3, 0.7), 0, 0
	for k = 2, #a - 1 do
		if a[k] < 0.5 * math.max(a[k - 1], a[k + 1]) then gaps += 1 end
		swings = math.max(swings, math.abs(a[k] - b[k]))
	end
	check("a lantern's streak is broken across, moves, and has no hard end", gaps >= 2 and swings > 0.15 and a[1] == 0 and a[#a] == 0 and math.max(table.unpack(a)) <= 1)
end
local red = LakeLight.water("Lake:Unbound#5", 1)
check("the red goes as softly as it comes", LakeLight.water("Lake:Walk", 0, red).WaterColor == red.WaterColor and LakeLight.water("Lake:Walk", 1, red).WaterColor == LakeLight.Sets["Lake:Walk"].Water)
check("walking and the first form pour their own water at once", LakeLight.water("Lake:Walk", 0).WaterColor == LakeLight.Sets["Lake:Walk"].Water
	and LakeLight.water("Lake:Fight#2", 0).WaterColor == LakeLight.Sets["Lake:Fight#2"].Water)
local ring, hall = V.new(size.X, 0, size.Z), lake.Relic
check("the light reaches the temple's upper hall", (V.new(hall.X, hall.Y, hall.Z) - V.new(mid.X, mid.Y, mid.Z)).Magnitude < LakeLight.Reach)
local function near(at) local n, most = 0, 0; for _, w in LakeLight.walls(at, V.zero, ring) do if w.Share > 0 then n += 1; most = math.max(most, w.Share) end end return n, most end
check("no wall shows itself in the middle, at the player's first place, or 13 studs off", near(V.zero) == 0 and near(V.new(size.X / 2 - 13, 3, 0)) == 0
	and near(V.new(inside.X - mid.X, 0, inside.Z - mid.Z)) == 0)
check("8 studs off one wall half shows, in a corner two do, at the wall it stands full", select(2, near(V.new(size.X / 2 - 8, 3, 0))) == 0.5
	and near(V.new(size.X / 2 - 5, 0, 5 - size.Z / 2)) == 2 and select(2, near(V.new(0, 0, size.Z / 2 - 2))) == 1)
local foot = LakeLight.walls(V.new(-size.X / 2 + 6, 3, 20), V.zero, ring)[2].At
check("the mist lies on the wall beside him and looks outward", math.abs(foot.Position.X + size.X / 2) < 0.01 and math.abs(foot.Position.Z - 20) < 0.01 and foot.LookVector.X < -0.99)
local him, own, eye = V.new(0, 3, 0), V.new(0, 3, 12), V.new(0, 8, 24)
local behind = LakeLight.place({ From = "Behind", Away = 20, Up = 10 }, him, own, eye)
local front = LakeLight.place({ From = "Front", Away = 20, Up = 10 }, him, own, eye)
local _, both = LakeLight.place({ From = "Over", Away = 0, Up = 40, Both = true }, him, own, eye)
check("behind him is the far side from the lens, before him the near side", behind.Z < -19 and front.Z > 19 and behind.Y == 13)
local left, right = LakeLight.place({ From = "Left", Away = 5, Up = 5 }, him, own, eye), LakeLight.place({ From = "Right", Away = 5, Up = 5 }, him, own, eye)
check("his own two lamps stand behind him, one at each shoulder", left.Z < -2 and right.Z < -2 and left.X * right.X < -9)
for form, name in { "Lake:Fight#1", "Lake:Unbound#1" } do
	local set, own_, low = LakeLight.Sets[name], 0, him.Y + 4 -- `low`: how high the player's root is over the water, at the most
	local short, hers = true, 0
	for _, row in set.Lights do
		local at, on_ = LakeLight.place(row.From == "Blade" and { From = "Front", Away = 1, Up = 0 } or row, him, own, eye)
		if row.Own then
			own_ += row.Brightness
			short = short and math.abs(on_.Z - own.Z) < 0.01 and (at - own).Magnitude < row.Range * 0.85
		elseif row.From == "Left" then hers = row.Brightness end
		if row.Own or row.From == "Front" then
			local far, up, lens = V.new(at.X - eye.X, 0, at.Z - eye.Z).Magnitude, at.Y + low - him.Y, eye.Y + low - him.Y
			short = short and V.new(far * up / (lens + up), up, 0).Magnitude > row.Range
		end
	end
	check(name .. ": the player's own two lamps stand at him, half as strong as his, and none before the lens glints in the water", short and math.abs(own_ - hers) < 0.01)
	local stone = set.Hall
	check(name .. ": up at the temple the shade has green and blue enough for grey stone", stone and math.min(stone.G, stone.B) > stone.R * 0.8 and stone.G > 0.5)
end
do
	local c = LakeLight.Stain.Color
	check("the clouds in the red never end in black, however many lie over one another", c.R > 0.18 and c.G < 0.03 and c.B < 0.03)
	local edge, good = LakeLight.Edge, 0
	for _, points in edge.Blades do
		local whole = #points == #edge.Wide
		for _, p in points do whole = whole and math.max(math.abs(p.X), math.abs(p.Y), math.abs(p.Z)) <= 0.9 end
		if whole then good += 1 end
	end
	check("the pale line runs along the blade of both forms and thins away at both ends", good == 2 and edge.Wide[1] == 0 and edge.Wide[#edge.Wide] == 0)
end
local Figures = luau.load(fs.readFile("src/client/Controllers/LakeFigures.luau"), { debugName = "LakeFigures" })()
local Brothers = luau.load(fs.readFile("src/client/Controllers/LakeBrothers.luau"), { debugName = "LakeBrothers",
	environment = { game = { GetService = nothing }, script = { Parent = {} }, require = function() return Figures end, Vector3 = V, Vector2 = roblox.Vector2, Color3 = C, math = math, table = table,
		string = string, buffer = buffer, assert = assert, tonumber = tonumber, workspace = { CurrentCamera = { CFrame = { LookVector = V.new(-0.8, 0, -0.6) } } } } })()
do
	local lens, flatWay, e = V.new(40, 7, 30), V.new(40, 0, 30), 7
	local true_, bare, faint, red, solid = true, true, 0, true, 0
	for i = 1, 6 do
		for _, u in { 0, 0.3, 0.6, 0.9, 1 } do for _, v in { 0, 0.5, 1 } do
			local side, up = Brothers.point(i, u, v, 0, 3)
			local lies, twin = Brothers.lay(side, up, flatWay, e), V.new(-30, 0, 40).Unit * side - V.yAxis * up
			local want = lens + (twin - lens) * (lens.Y / (lens.Y - twin.Y))
			if (lies - want).Magnitude > 0.01 then true_ = false end
		end end
		for _, state in { "Whole", "Torn" } do
			local dots, w, h = Brothers.paint(i, state)
			for y = 0, h - 1 do for x = 0, w - 1 do
				local at = (y * w + x) * 4
				local r, g, b, a = buffer.readu8(dots, at), buffer.readu8(dots, at + 1), buffer.readu8(dots, at + 2), buffer.readu8(dots, at + 3)
				if a > 0 and (x < 2 or y < 2 or x >= w - 2 or y >= h - 2) then bare = false end
				-- what the first form's dim room leaves of a colour on the screen (measured in film 1103), not the colour in the file: a rim that shows is nearly white there
				if state == "Whole" then faint = math.max(faint, math.max(0.25 * (r - 37), 0.37 * (g - 8), 0.36 * (b - 20)) * a / 255); solid += a / 255
				elseif a > 25 and math.max(r, g, b) * a / 255 > 60 and (r < g or g < b) then red = false end
			end end
		end
	end
	check("a brother lies on the water where the lens would see his mirrored twin", true_)
	check("each picture has an empty border, so no edge smears out over the water", bare)
	check("whole they stay faint, with no white in them, and they are there", faint > 40 and faint < 90 and solid > 3000)
	check("torn they glow like embers only: red before green before blue", red)
	local function man(i) return { Foot = V.zero, At = {}, Points = {}, Whole = {}, Torn = {}, Mesh = { BatchSetValues = function(self, _, list) self.Moved = #list end }, Id = i } end
	local list = { List = {}, Next = 1 }
	for i = 1, 6 do list.List[i] = man(i) end
	Brothers.step(list, lens, table.create(6, 0), {}, 1, 3)
	local first = list.List[1]
	check("one step lays all six on the water, whole", (function()
		for _, b in list.List do if b.Mesh.Moved ~= Brothers.Rows * Brothers.Cols or b.Whole.LocalTransparencyModifier ~= 0 or math.abs(b.Whole.Transparency - 0.02) > 1e-6 or b.Torn.Transparency ~= 1 then return false end end
		return first.At[1].Y < first.At[#first.At].Y
	end)())
	LakeLight.turn({ Tear = { [3] = 1 } })
	Brothers.step(list, lens, LakeLight.tears(0, os.clock()), { [5] = 0 }, 1, 3)
	check("brother 3 torn alone, brother 5 gone alone", (function()
		for i, b in list.List do
			if (b.Torn.Transparency < 0.5) ~= (i == 3) or (b.Whole.Transparency < 0.5) ~= (i ~= 3) or (b.Whole.LocalTransparencyModifier == 1) ~= (i == 5) then return false end
		end
		return true
	end)())
	check("never quite solid, or Studio draws a black plate", (function() for _, b in list.List do if b.Whole.Transparency < 0.02 - 1e-6 or b.Torn.Transparency < 0.02 - 1e-6 then return false end end return true end)())
	local heart = Brothers.heart(list, 3, lens)
	check("his heart lies on the water between his place and the lens", heart ~= nil and heart.Y == 0 and heart.X > 0 and heart.X < 40 and heart.Z > 0 and heart.Z < 30 and Brothers.heart(list, 7, lens) == nil)
end
do
	local far, ways = {}, {}
	for i in LakeLight.First.Ways do
		local a, b = LakeLight.run(i, 0)
		local x, y = LakeLight.run(i, 1)
		far[i], ways[i] = math.sqrt(x * x + y * y), math.deg(math.atan2(y, x)) % 360
		if math.abs(a) + math.abs(b) > 1e-6 then far[i] = 0 end
	end
	table.sort(far); table.sort(ways)
	local gap = math.max(ways[2] - ways[1], ways[3] - ways[2], ways[1] + 360 - ways[3])
	check("the first dark clouds start where the bead falls and run off to two or three sides, none as far as the next: no ring", #far == 3 and far[1] > 8 and far[2] > far[1] * 1.5 and far[3] > far[2] * 1.4 and gap > 130)
end
do
	local function sum(list) local n = 0; for _, x in list do n += x end; return n end
	local now = os.clock()
	LakeLight.turn({ Tear = { 0, 0, 0, 0, 0, 0 } })
	check("a scene that holds them whole is obeyed while the water reddens", sum(LakeLight.tears(1, now + 1)) == 0)
	LakeLight.turn({ Red = 0.5, Lamps = { [2] = 0 } }); LakeLight.turn(nil)
	check("and if it breaks off, all six end torn", sum(LakeLight.tears(1, now + 60)) == 6)
	LakeLight.clear()
	local half, before = LakeLight.tears(0.5, now), 1
	check("left to themselves they tear one after the other with the red, and all are torn at its end", sum(LakeLight.tears(0, now)) == 0 and sum(LakeLight.tears(1, now)) == 6 and (function()
		for _, x in half do if x > before then return false end; before = x end
		return half[1] == 1 and half[6] == 0
	end)())
end
do -- the quiet ground behind him while he rises, played through frame by frame with stand-ins for the engine
	local clock, beat, terrain = 0, nil, { WaterTransparency = 0.3, WaterWaveSize = 0, WaterReflectance = 0.5, WaterWaveSpeed = 0, WaterColor = C.new() }
	local tints, dyes = { Grass = C.fromRGB(168, 180, 140), Ground = C.fromRGB(176, 166, 152), Mud = C.fromRGB(236, 228, 218), Rock = C.fromRGB(204, 190, 170) }, 0
	function terrain:GetMaterialColor(material) return tints[material.Name] end
	function terrain:SetMaterialColor(material, tone) tints[material.Name] = tone; dyes += 1 end
	local still, shown, born = false, 0, 0
	local class = { IsA = function(self, name) return self.ClassName == name end, Destroy = function(self) self.Gone = true end, Emit = nothing2, FindFirstChild = nothing2, GetAttribute = nothing2, SetAttribute = nothing2 }
	local made = {}
	local function make(name) local one = setmetatable({ ClassName = name }, { __index = class }); table.insert(made, one); return one end
	local spot = { Arena = { Center = V.zero, Radius = 165, Size = V.new(330, 24, 330) }, StillTop = 0, Relic = V.new(-460, 0, 0) }
	local any_ = setmetatable({ Material = setmetatable({}, { __index = function(_, name) return { Name = name } end }) }, { __index = function(self) return self end })
	local function plain(...) return { ... } end
	local place = { Terrain = terrain, CurrentCamera = { CFrame = roblox.CFrame.new(-13, 7, 0) }, FindFirstChild = nothing2, GetAttribute = function() return still end }
	local modules = { Overworld = { shenLake = function() return spot end }, EffectsPreference = { reduced = function() return false end }, PresentationAssets = { Textures = {} },
		LakeLook = { lanterns = nothing, brothers = function() return { V.new(70, 0, 0) } end, Lantern = { Flame = 5 }, Brother = Look.Brother, Six = true }, ShenLakeRules = { walkable = function(s) return s == "true" end, StateAttribute = "x" },
		LakeBrothers = { new = function() born += 1; return {} end, step = function(_, _, _, seen) shown = seen[1] end, clear = nothing2 } }
	local kids = setmetatable({}, { __index = function(self, name) return if name == "WaitForChild" then function(_, n) return self[n] end else setmetatable({ Module = name }, getmetatable(self)) end })
	local services = { Workspace = place, CollectionService = { GetTagged = nothing }, Players = { GetPlayers = nothing }, RunService = { Heartbeat = { Connect = function(_, f) beat = f; return { Disconnect = function() beat = nil end } end } } }
	local light = luau.load(fs.readFile("src/client/Controllers/LakeLight.luau"), { debugName = "LakeLight", environment = {
		script = { Parent = kids }, game = { GetService = function(_, name) return services[name] or kids end }, require = function(m) return modules[m.Module] or {} end, workspace = place,
		Color3 = C, Vector3 = V, Vector2 = roblox.Vector2, CFrame = roblox.CFrame, string = string, math = math, os = { clock = function() return clock end }, table = table, Instance = { new = make },
		Enum = any_, RaycastParams = { new = function() return {} end }, NumberRange = { new = plain }, NumberSequence = { new = plain }, NumberSequenceKeypoint = { new = plain }, ColorSequence = { new = plain } } })()
	local own, air = { Position = V.new(-400, 5, 0), Parent = true, FindFirstChild = nothing2 }, { Color = C.new(), Density = 0.24, Haze = 1.2 }
	local function run(seconds) for _ = 1, seconds * 30 do clock += 1 / 30; if _ % 6 == 1 then light.step("Lake:Walk", own) end; if beat then beat(1 / 30) end end end
	do -- the red, seen from the ring and from up at the temple
		local eye, red = place.CurrentCamera.CFrame, light.Sets["Lake:Unbound#1"]
		still, red.Lights = true, {} -- the stand-in parts have no place of their own
		local function seen(from)
			place.CurrentCamera.CFrame = roblox.CFrame.new(from, from + V.new(0, 0, 1))
			light.step("Lake:Unbound#1", own); clock += 3; beat(1 / 30); light.step("Lake:Unbound#1", own)
			return terrain.WaterColor
		end
		check("in the ring the red is the setting's own", L(seen(V.new(10, 7, 0))) == L(red.Water))
		check("from up at the temple it is far darker", L(seen(V.new(-440, 110, 0))) == L(red.Far) and L(red.Far) < 0.6 * L(red.Water))
		light.clear(); place.CurrentCamera.CFrame, still = eye, false
	end
	do -- the wall's dye, the lanterns' glass and the light along the rock
		local set, lamps = light.Sets["Lake:Fight#1"], light.Sets["Lake:Fight#1"].Lights
		set.Lights, still = {}, true -- the stand-in parts have no place of their own; only a stilled lake shows the streaks
		local feet = { roblox.CFrame.lookAt(V.new(0, 0, 173), V.zero), roblox.CFrame.lookAt(V.new(0, 0, -173), V.zero) }
		local function pane(z) return { Name = "Bell_Lantern_Post__Glow", Position = V.new(1, 5, z), Color = C.fromRGB(255, 150, 64), IsA = function(_, name) return name == "BasePart" end } end
		local first, second = pane(173), pane(-173)
		local loaded = { second, first }
		local stand = { GetDescendants = function() return loaded end }
		modules.LakeLook.lanterns, modules.LakeLook.flames = function() return feet end, function() return { V.new(0, 5, 173), V.new(0, 5, -173) } end
		place.FindFirstChild = function(_, name) return if name == "AsuraArenaLighting" then { FindFirstChild = function() return stand end } else nil end
		place.Raycast = function(_, from, way) return if way.Z > 0 then { Position = from + V.new(0, 0, 90) } else nil end -- rock behind the first alone
		local function same(name, tone) return L(tints[name]) == L(C.fromRGB(table.unpack(tone))) end
		dyes = 0
		light.step("Lake:Walk", own); clock += 3; beat(1 / 30); light.step("Lake:Walk", own)
		check("before the fight, and so from the tunnel, the wall is as today", dyes == 0)
		table.clear(made)
		light.step("Lake:Fight#1", own); clock += 1; light.step("Lake:Fight#1", own)
		check("the wall's colour comes softly", L(tints.Grass) < L(C.fromRGB(168, 180, 140)) and L(tints.Grass) > L(light.Dye.Grass))
		clock += 3; light.step("Lake:Fight#1", own); beat(1 / 30)
		check("in the fight grass, gravel and mud wear the rock's colour, the rock its own", tints.Grass == light.Dye.Grass and tints.Ground == light.Dye.Ground and tints.Mud == light.Dye.Mud and same("Rock", { 204, 190, 170 }))
		local count = dyes; light.step("Lake:Fight#1", own); light.step("Lake:Fight#1", own)
		check("and nothing is written again while it stands", dyes == count)
		local rocks, flames = {}, {}
		for _, one in made do
			if one.ClassName == "PointLight" and one.Parent.Name == "RockLight" then table.insert(rocks, one) elseif one.ClassName == "PointLight" and one.Parent.Name == "LanternLight" then table.insert(flames, one) end
		end
		check("one lamp close before the rock, only where there is rock", #rocks == 1 and rocks[1].Parent.CFrame.Position.Z == 173 + 90 - light.Rake.Off and rocks[1].Brightness > 0.6)
		local streaks = {}
		for _, one in made do if one.ClassName == "Beam" and one.Texture then table.insert(streaks, one) end end
		local lens, one = place.CurrentCamera.CFrame.Position, streaks[1]
		local ends = { one.Attachment0.Position, one.Attachment1.Position }
		check("each flame has a streak on the water from its foot towards the lens, longer than to where a mirror would show it, and not up to the player", #streaks == 2 and one.Enabled and ends[1].Y == 0 and ends[2].Y == 0
			and ends[2].Unit:Dot((lens * V.new(1, 0, 1) - V.new(0, 0, 173)).Unit) > 0.999 and ends[1].Magnitude < 3 and ends[2].Magnitude > 173 * 5 / (5 + lens.Y) and ends[2].Magnitude <= math.min(light.Trail.Long, 167))
		light.turn({ Lamps = { 0, 1 } }); beat(1 / 30)
		check("a lantern that goes out is dark: its lamp, its glass, its light on the rock, its streak on the water; the other burns on", flames[1].Brightness == 0 and rocks[1].Brightness == 0 and L(first.Color) < 0.2 * L(light.Lamp.Glass) and not streaks[1].Enabled
			and flames[2].Brightness > 1 and L(second.Color) == L(light.Lamp.Glass) and streaks[2].Enabled)
		light.turn({ Lamps = { 1, 1 } }); beat(1 / 30)
		check("and it catches fire again", flames[1].Brightness > 1 and rocks[1].Brightness > 0.6 and L(first.Color) == L(light.Lamp.Glass) and streaks[1].Enabled)
		loaded = { second }; light.step("Lake:Fight#1", own)
		local let = L(first.Color) == L(C.fromRGB(255, 150, 64))
		loaded = { second, first }; light.step("Lake:Fight#1", own); beat(1 / 30)
		check("glass that streams out is let go, and is amber again when it returns", let and L(first.Color) == L(light.Lamp.Glass))
		light.turn({ Lamps = { 0, 0 } }); beat(1 / 30); light.step(nil)
		check("whoever leaves has the ground and the glass as they were", same("Grass", { 168, 180, 140 }) and same("Ground", { 176, 166, 152 }) and same("Mud", { 236, 228, 218 }) and L(first.Color) == L(C.fromRGB(255, 150, 64)))
		light.turn(nil); light.clear()
		modules.LakeLook.lanterns, modules.LakeLook.flames, place.FindFirstChild, place.Raycast, set.Lights, still = nothing, nothing, nothing2, nothing2, lamps, false
	end
	-- the glowing stones of the shallows
	local teal = C.fromRGB(90, 220, 210)
	local bare, lit = { LocalTransparencyModifier = 0 }, { LocalTransparencyModifier = 0 }
	local lamp = { Light = { Color = teal }, Color = teal, Mist = { Rate = 0 } }
	local list: any = { [bare] = false, [lit] = lamp }
	light.pale(list, 1)
	check("in a fight the glowing stones are gone, their lamps pale, a wisp each", bare.LocalTransparencyModifier == 1 and lit.LocalTransparencyModifier == 1 and lamp.Light.Color == light.Wisp.Lamp and lamp.Mist.Rate > 0)
	light.pale(list, 0)
	check("before it and after it they are as today", bare.LocalTransparencyModifier == 0 and lit.LocalTransparencyModifier == 0 and L(lamp.Light.Color) == L(teal) and lamp.Mist.Rate == 0)
	light.step("Lake:Walk", own)
	light.room("CB_Atmosphere", air, { Color = C.fromRGB(34, 48, 48), Density = 0.24, Haze = 1.2 })
	run(3)
	check("nobody asked: the awakening's air and water are as they were", math.abs(air.Density - 0.24) < 0.001 and terrain.WaterTransparency == 0.3)
	local rises = roblox.CFrame.new(0, 0, 0)
	light.behind(rises, true)
	check("the water is solid at once", terrain.WaterTransparency == 0)
	run(0.5); local early = air.Density
	run(2)
	check("the ground behind him comes softly and stays quiet", early > 0.24 and early < 0.3 and math.abs(air.Density - light.Behind.Air.Density) < 0.003 and air.Density > Profiles.get("Lake:Fight#1").CB_Atmosphere.Density and L(air.Color) < L(Profiles.get("Lake:Fight#1").CB_Atmosphere.Color))
	still = true -- the lake grows still while he rises: this file's own water comes in, and must not take the solid water for the map's
	run(3)
	check("it stays solid while the lake grows still", terrain.WaterTransparency == 0 and terrain.WaterColor == light.Sets["Lake:Walk"].Water)
	check("while he rises none of the six is to be seen", shown == 0)
	light.behind(rises)
	check("his head is out: the water is the stilled lake's again, the ground stays", math.abs(terrain.WaterTransparency - 0.12) < 1e-6)
	run(1); check("and it does not come back", math.abs(terrain.WaterTransparency - 0.12) < 1e-6 and air.Density > 0.4)
	light.behind(nil); run(2.5)
	check("then they are there", shown == 1)
	check("let go, the air goes back softly to what it was", math.abs(air.Density - 0.24) < 0.003)
	light.clear()
	check("and the map gets its own water back", terrain.WaterTransparency == 0.3)
	do -- the picture's brightness, down at the lake and up at the temple
		local eye, set, room = place.CurrentCamera.CFrame, light.Sets["Lake:Fight#1"], { Ambient = C.new(), OutdoorAmbient = C.new(), ExposureCompensation = 0.4 }
		local lamps = set.Lights; set.Lights = {} -- the stand-in parts have no place of their own
		light.step("Lake:Fight#1", own); light.room("Lighting", room, Profiles.get("Lake:Fight#1").Lighting)
		clock += 3; beat(1 / 30); local low = room.ExposureCompensation
		place.CurrentCamera.CFrame = roblox.CFrame.new(V.new(-440, 110, 0), V.new(-440, 110, 1)); beat(1 / 30)
		check("the fight has its setting's own brightness, up at the temple the lions get more", math.abs(low - Profiles.get("Lake:Fight#1").Lighting.ExposureCompensation) < 0.003 and math.abs(room.ExposureCompensation - low - set.Bright) < 0.01)
		light.clear(); set.Lights = lamps; place.CurrentCamera.CFrame = eye
	end
	modules.LakeLook.Six, born = Look.Six, 0; run(1)
	check("the six brothers wait: a still lake makes none of them", Look.Six == false and born == 0 and light.heart(1) == nil)
	light.clear(); modules.LakeLook.Six = true; run(1)
	check("and all of them once they are wanted", born == 1)
	light.clear()
	light.behind(rises, true); light.behind(nil)
	check("without the new look it is solid and back just the same", terrain.WaterTransparency == 0.3)
	-- the mist on the wide ring's edge
	table.clear(made); still = "Fight"
	light.edge({ Position = V.new(163, 5, 0), Parent = true }); beat(1 / 30)
	local puffs
	for _, one in made do if one.ClassName == "ParticleEmitter" then puffs = one end end
	check("the mist at the edge takes no lamp's light: beside the temple steps they burnt it out white", puffs.LightInfluence == 0 and puffs.LightEmission == 0)
	check("it rises outside the ring, so nobody at the edge stands in it", puffs.Rate > 0 and puffs.Parent.CFrame.Position.X >= 165 + 3)
	still = false; light.edge(nil)
end
check("the line on his blade is whole from where the player stands, and gone close to the lens", LakeLight.near(9, 70) == 1 and LakeLight.near(5, 70) == 0)
check("a longer lens sees it larger, so it goes earlier", LakeLight.near(9, 40) == 0 and LakeLight.near(18, 40) == 1)
check("the light over the pair looks between them", both.Z == 6)
check("a lens straight over him still gives a place", LakeLight.place({ From = "Behind", Away = 20, Up = 10 }, him, own, him).Z < -19)
check("shadows only come on for the new look", has("src/client/Controllers/EnvironmentController.luau", "if lake then Lighting.GlobalShadows = true end"))
check("nothing in the game turns it on", not has("src/client/Bootstrap.client.luau", "AsuraLakeLook") and not has("src/server/Services/ArenaLighting.luau", "SetAttribute(LakeLook"))
if failed > 0 then print(failed .. " failed"); process.exit(1) end
print("all good")
