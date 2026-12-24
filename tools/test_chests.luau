--!nonstrict
-- Every open-world chest stands on the ground where a player can walk up to it, and every chest opened raises exactly one
-- message that names all it pays. Run: python3 tools/lune_compat.py tools/test_chests.luau
local fs = require("@lune/fs")
local roblox = require("@lune/roblox") :: any
local Rig = require("./rig_scene")
local O = require("../src/shared/Overworld") :: any
local Arsenal = require("../src/shared/ArsenalCatalog") :: any
local Inventory = require("../src/simulation/ArsenalInventory") :: any
local Spells = require("../src/simulation/SpellSchema") :: any
local Weapons = require("../src/simulation/WeaponSchema") :: any
local Biome = require("../src/shared/BiomeDressing") :: any
local Slice = require("../src/shared/SliceDressing") :: any

local passed, failed = 0, 0
local function check(name: string, condition: any)
	if condition then passed += 1 else failed += 1; print("FAIL " .. name) end
end
local function ground(x: number, z: number): number return O.heightAt(x, z) + 2 end -- the written terrain surfaces 2 above heightAt

-- 1. On the ground, on level ground, clear of every solid piece, and joined to a road a player can walk from.
local BOTTOM, REACH = 0.9, 90
for id, at in O.Caches do
	local c = Arsenal.Caches[id]
	local gap = c.Y - BOTTOM - ground(c.X, c.Z)
	check(string.format("%s stands on the ground (gap %.2f)", id, gap), gap >= 0 and gap <= 1)
	local low, high = math.huge, -math.huge
	for a = 0, 315, 45 do
		local h = ground(c.X + 4 * math.cos(math.rad(a)), c.Z + 4 * math.sin(math.rad(a)))
		low, high = math.min(low, h), math.max(high, h)
	end
	check(string.format("%s has level ground round it (%.2f)", id, high - low), high - low <= 1 and high < c.Y + BOTTOM)

	local placements, pieces = nil, Biome.Pieces
	if at.Region == "Forest" then placements, pieces = Slice.build().Placements, Slice.Pieces else placements = Biome.plan(at.Region).Placements end
	local solid = {}
	for _, p in placements do
		local def = pieces[p.Piece]
		if def and def.Structure and math.abs(p.X - c.X) < 120 and math.abs(p.Z - c.Z) < 120 then
			local s, k = def.Size, p.Scale or 1
			table.insert(solid, { p.X, p.Z, math.rad(p.Yaw or 0), (s.X or s[1]) * k / 2, (s.Z or s[3]) * k / 2, p.Piece })
		end
	end
	local function inside(x: number, z: number, room: number): string?
		for _, b in solid do
			local dx, dz = x - b[1], z - b[2]
			if math.abs(dx * math.cos(b[3]) - dz * math.sin(b[3])) < b[4] + room and math.abs(dx * math.sin(b[3]) + dz * math.cos(b[3])) < b[5] + room then return b[6] end
		end
		return nil
	end
	check(id .. " is inside no building: " .. tostring(inside(c.X, c.Z, 1.5)), inside(c.X, c.Z, 1.5) == nil)

	local best, rx, rz = math.huge, 0, 0
	for _, r in O.terrainData().Roads do
		for k = 2, #r.Points do
			local a, b = r.Points[k - 1], r.Points[k]
			local dx, dz = b[1] - a[1], b[2] - a[2]
			local t = math.clamp(((c.X - a[1]) * dx + (c.Z - a[2]) * dz) / math.max(dx * dx + dz * dz, 1e-9), 0, 1)
			local d = math.sqrt((a[1] + dx * t - c.X) ^ 2 + (a[2] + dz * t - c.Z) ^ 2)
			if d < best then best, rx, rz = d, a[1] + dx * t, a[2] + dz * t end
		end
	end
	local steep, wall = 0, nil
	local n = math.max(1, math.ceil(best / 2))
	for k = 1, n do
		local x0, z0, x1, z1 = rx + (c.X - rx) * (k - 1) / n, rz + (c.Z - rz) * (k - 1) / n, rx + (c.X - rx) * k / n, rz + (c.Z - rz) * k / n
		steep = math.max(steep, math.abs(ground(x1, z1) - ground(x0, z0)) / math.max(best / n, 1))
		wall = wall or inside(x1, z1, 0.5)
	end
	check(string.format("%s can be walked to from the road (%d studs, steepest %.2f, in the way %s)", id, best, steep, tostring(wall)), best <= REACH and steep <= 1 and wall == nil)
end

-- 2. The line names everything the chest pays.
local MATERIAL = { SpiritIronOre = "Spirit Iron Ore", StarfallShard = "Starfall Shard" }
for id, c in Arsenal.Caches do
	local line = Arsenal.FoundLines[id] or ""
	local names = {}
	if c.Weapon then table.insert(names, Weapons.Weapons[c.Weapon].Name) end
	for _, w in c.Extras or {} do table.insert(names, Weapons.Weapons[w].Name) end
	for _, s in c.Spells do table.insert(names, Spells.get(s).Name) end
	for m, count in c.Materials or {} do table.insert(names, count .. " " .. MATERIAL[m]) end
	for _, name in names do check(id .. " names " .. name, string.find(line, name, 1, true) ~= nil) end
	check(id .. " fits the message (two rows)", #line > 0 and #line <= 120)
end

-- 3. The real LootService: one cue for the first claim, none for a second, and the client shows that cue as its one line.
do
	local function copy(t: any): any if type(t) ~= "table" then return t end local o = {} for k, v in t do o[k] = copy(v) end return o end
	local cues, sent, profile, claim, where = {}, {}, nil, nil, nil
	local remote = { FireClient = function(_, _, packet) table.insert(sent, packet) end, OnServerEvent = { Connect = function() return {} end } }
	local entity = { Root = {}, Fighter = { State = "Idle" }, Respawning = false }
	local modules = {
		ArsenalCatalog = Arsenal, WorldDefinitions = { Sanctuary = { Loggia = { X = 0, Y = 0, Z = 0 } } }, ArsenalProtocol = {}, IntentProtocol = {}, ArsenalInventory = Inventory, WeaponSchema = Weapons,
		CharacterService = { GetActor = function() return entity end, Cue = function(kind, user, data) table.insert(cues, { kind, user, data }) end, RefreshProgression = function() end },
		PersistenceService = { Get = function() return copy(profile) end, -- the store hands out copies
		 Transaction = function(_, change) return pcall(change, profile) end },
		MagicService = { Cooldowns = function() return {} end },
		LootWorld = { build = function(fn) claim = fn; return {}, {} end },
	}
	local folder = setmetatable({}, { __index = function(_, name) return modules[name] end })
	local shared = { Shared = folder, Simulation = folder, Net = { WaitForChild = function() return remote end } }
	local players = { PlayerRemoving = { Connect = function() return {} end } }
	local game = { GetService = function(_, name) return if name == "Players" then players else { WaitForChild = function() return shared end } end }
	local Loot = Rig.load("src/server/Services/LootService.luau", { game = game, script = { Parent = folder }, Vector3 = roblox.Vector3, require = function(m) return m end })
	Loot.Start()
	local player = { UserId = 7, Parent = true }
	for id, c in Arsenal.Caches do
		profile = { souls = { inventory = Inventory.defaults() }, inventory = { Materials = {}, Armor = {} }, equippedLoadout = {} }
		profile.souls.inventory.weapons = {}
		entity.Root.Position = roblox.Vector3.new(c.X + 3, c.Y + 2, c.Z)
		table.clear(cues)
		claim(player, id)
		check(id .. " opened raises one message", #cues == 1 and cues[1][1] == "MaterialFound" and cues[1][2] == 7 and cues[1][3].message == Arsenal.FoundLines[id] and cues[1][3].cache == id)
		check(id .. " calls everything new to a newcomer", #cues[1][3].had == 0)
		claim(player, id)
		check(id .. " opened twice raises no second", #cues == 1)
	end
	do -- a scroll forged earlier is not called new
		local c = Arsenal.Caches.FrostWatchpost
		profile = { souls = { inventory = Inventory.defaults() }, inventory = { Materials = {}, Armor = {} }, equippedLoadout = {} }
		profile.souls.inventory.weapons, profile.souls.inventory.spells.WindSlash = {}, true
		entity.Root.Position = roblox.Vector3.new(c.X, c.Y, c.Z)
		table.clear(cues); claim(player, "FrostWatchpost")
		check("a scroll the player had is told apart", #cues == 1 and cues[1][3].had[1] == "WindSlash")
	end
	-- Gao's forge: one word of what a remembrance became, none when it is refused.
	entity.Root.Position = roblox.Vector3.new(5, 3, 0)
	for id, r in Arsenal.Recipes do
		profile = { souls = { inventory = Inventory.defaults() }, inventory = { Materials = {}, Armor = {} }, equippedLoadout = {} }
		table.clear(cues); Loot.Forge(player, id)
		check(id .. " refused says nothing was made", #cues == 0)
		profile.souls.inventory.weapons = {}; Inventory.award(profile.souls.inventory, r.Boss)
		table.clear(cues); Loot.Forge(player, id)
		check(id .. " forged tells what it is", #cues == 1 and cues[1][3].recipe == id and string.find(cues[1][3].message, r.Name, 1, true) ~= nil)
	end
	local ui = fs.readFile("src/client/Controllers/InterfaceController.luau")
	local branch = string.match(ui, 'cue%.Kind == "MaterialFound" and cue%.Source == own then.-\n(.-)\n%s*elseif') or ""
	check("the gift card is asked first", string.find(ui, 'cue.Kind == "MaterialFound" and cue.Source == own and GiftCard.give(data) then', 1, true) ~= nil)
	check("the client shows the chest's own line, once", string.find(branch, "ShowToast(data.message or ", 1, true) ~= nil and select(2, string.gsub(branch, "ShowToast", "")) == 1)
end

print(string.format("chests: %d passed, %d failed", passed, failed))
if failed > 0 then error("chest checks failed") end
