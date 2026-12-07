--!nonstrict
-- The Wandering Hermit buys back his wares: the real ForgeService, ShopService, DialogueActions, ProfileStore and DialogueView
-- with engine fakes. Run from the project root: python3 tools/lune_compat.py tools/test_merchant_sell.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local clock = require("@lune/task")
local Catalog = require("../src/shared/NarrativeCatalog")
local Schema = require("../src/shared/ProfileSchema")
local Store = require("../src/server/ProfileStore")
local Progress = require("../src/shared/ProgressionRules")
local Armor = require("../src/shared/ArmorRules")
local Weapons = require("../src/simulation/WeaponSchema")

local passed, failed = 0, 0
local function check(name: string, condition: any)
	if condition then passed += 1 else failed += 1; print("FAIL " .. name) end
end
local function load(path: string, environment: { [string]: any }): any
	return luau.load(fs.readFile(path), { debugName = path, environment = environment })()
end
local function identity(module: any): any return module end
local function size(t: { [any]: any }): number local n = 0; for _ in t do n += 1 end; return n end

local V = {}
V.__index = function(v, key) if key == "Magnitude" then return math.sqrt(v.X * v.X + v.Y * v.Y + v.Z * v.Z) end return nil end
V.__sub = function(a, b) return setmetatable({ X = a.X - b.X, Y = a.Y - b.Y, Z = a.Z - b.Z }, V) end
local function vec(x: number, y: number, z: number): any return setmetatable({ X = x, Y = y, Z = z }, V) end

-- Counts every UpdateAsync call and every committed write. `between` runs once, after the cache pre-check and before
-- the stored record reaches the transaction, so a test can make the cache stale.
local data: { [string]: any } = {}
local calls, writes = 0, 0
local between: (() -> ())? = nil
local db = { UpdateAsync = function(_self: any, key: string, fn: (any) -> any): any
	calls += 1
	local hook = between; between = nil
	if hook then hook() end
	local updated = fn(Store.Copy(data[key]))
	if updated then data[key] = Store.Copy(updated); writes += 1 end
	return Store.Copy(updated)
end }
local store = Store.new(db, Schema, { owner = "merchant", now = function() return 1000 end, wait = function() end, attempts = 4, leaseSeconds = 180 })
assert(store:Load(1))
local function stored(): any return data.Player_1.profile end
local function give(qi: number, materials: { [string]: number })
	assert(store:Transaction(1, function(p)
		p.qiEssence = qi
		table.clear(p.inventory.Materials)
		for id, n in materials do p.inventory.Materials[id] = n end
	end))
end

local hermit = Catalog.NPCs.Hermit
local beside = vec(hermit.X, hermit.Y, hermit.Z)
local actor = { Fighter = { State = "Idle" }, Root = { Position = beside } }
local actors = { [1] = actor, [2] = { Fighter = { State = "Idle" }, Root = { Position = beside } } }
local persistence = { Get = function(id) return store:Get(id) end, Transaction = function(id, fn) return store:Transaction(id, fn) end }
local characters = { GetActor = function(id) return actors[id] end }
local Forge = load("src/server/ForgeService.luau", {
	game = { GetService = function(_, name) assert(name == "ReplicatedStorage", name); return { AsurasPath = { Shared = { ProgressionRules = Progress, ArmorRules = Armor, NarrativeCatalog = Catalog } } } end },
	script = { Parent = { PersistenceService = persistence, CharacterService = characters } },
	require = identity, Vector3 = { new = vec },
})

-- 1. Prices: the economy table, every sell below its buy.
local SELL = { SpiritIronOre = 10, StarfallShard = 60, DragoniteCore = 175, CrimsonFireGem = 150, CelestialLightningGem = 150, AbyssalVoidGem = 150, LastBreathTalisman = 100 }
for id, t in Catalog.Trades do
	check(id .. " sells for its economy price", t.Sell == SELL[id])
	check(id .. " sells below its buy price", type(t.Sell) == "number" and t.Sell % 1 == 0 and t.Sell > 0 and t.Sell < t.Price)
end
for id in SELL do check(id .. " is one of the Hermit's wares", Catalog.Trades[id] ~= nil) end
give(10000, {})
for id, t in Catalog.Trades do
	local qi = stored().qiEssence
	local bought = Forge.Trade(1, id)
	local sold = Forge.Sell(1, id, 1)
	check(id .. ": buying then selling back costs the spread", bought and sold and stored().qiEssence == qi - t.Price + t.Sell and stored().qiEssence < qi)
	check(id .. ": the one bought is the one sold", stored().inventory.Materials[id] == 0)
end

-- 2. A count that is not a whole number from 1 to 99 refuses before the store is touched.
give(500, { SpiritIronOre = 150 })
local counts = { { 0, "0" }, { -1, "-1" }, { 1.5, "1.5" }, { 100, "100" }, { 0 / 0, "NaN" }, { math.huge, "infinity" }, { -math.huge, "-infinity" },
	{ "1", "a string" }, { nil, "nil" }, { true, "a boolean" } }
for _, case in counts do
	local touched = calls
	local ok, why = Forge.Sell(1, "SpiritIronOre", case[1])
	check("count " .. case[2] .. " refuses before the store", not ok and why == "Sell 1 to 99 at a time" and calls == touched)
	check("count " .. case[2] .. " moves nothing", stored().qiEssence == 500 and stored().inventory.Materials.SpiritIronOre == 150)
end

-- 3. The stored record decides: a stale cache cannot sell what the store no longer holds.
for _, left in { 0, 2 } do
	give(500, { SpiritIronOre = 5 })
	local touched, wrote = calls, writes
	between = function() stored().inventory.Materials.SpiritIronOre = left end
	local ok, why = Forge.Sell(1, "SpiritIronOre", 3)
	check("a store holding " .. left .. " refuses a sale of 3 inside the transaction", not ok and why == "Not enough Spirit Iron Ore" and calls == touched + 1)
	check("the refused sale writes nothing", writes == wrote and stored().qiEssence == 500 and stored().inventory.Materials.SpiritIronOre == left)
end

-- 4. A sale is one write: count items out, count x Sell Essence in.
give(500, { StarfallShard = 4, SpiritIronOre = 7, LastBreathTalisman = 1 })
local touched, wrote = calls, writes
local sold, said = Forge.Sell(1, "StarfallShard", 3)
check("a sale reads plainly", sold and said == "Sold 3 Starfall Shard for 180 Essence")
check("a sale is one write", calls == touched + 1 and writes == wrote + 1)
check("a sale moves count x Sell Essence and count items", stored().qiEssence == 500 + 3 * 60 and stored().inventory.Materials.StarfallShard == 1)
check("a sale leaves the other wares alone", stored().inventory.Materials.SpiritIronOre == 7 and stored().inventory.Materials.LastBreathTalisman == 1)
check("the cache follows the sale", store:Get(1).qiEssence == 680 and store:Get(1).inventory.Materials.StarfallShard == 1)
local one, line = Forge.Sell(1, "SpiritIronOre", 1)
check("one ore sells for 10 Essence", one and line == "Sold 1 Spirit Iron Ore for 10 Essence" and stored().qiEssence == 690)
local ward, wardLine = Forge.Sell(1, "LastBreathTalisman", 1)
check("the talisman sells under its short name", ward and wardLine == "Sold 1 Last Breath Talisman for 100 Essence")
check("the last one sold leaves an empty stack", stored().inventory.Materials.LastBreathTalisman == 0)
touched = calls
local short, shortWhy = Forge.Sell(1, "StarfallShard", 2)
check("selling more than the cache holds refuses before the store", not short and shortWhy == "Not enough Starfall Shard" and calls == touched)
give(500, { SpiritIronOre = 150 })
check("99 is the largest single sale", (Forge.Sell(1, "SpiritIronOre", 99)) and stored().qiEssence == 500 + 990 and stored().inventory.Materials.SpiritIronOre == 51)

-- 5. Only the seven catalogue ids are for sale: no weapon, armour, inscription or unknown id, held or not.
give(500, { SpiritIronOre = 3, Jian = 2 })
local refused: { any } = { "NoSuchItem", "", "Pillars", 7, true }
for _, id in Weapons.WeaponKeys do table.insert(refused, id) end
for id in Armor.Sets do table.insert(refused, id) end
for _, item in refused do
	touched = calls
	local ok, why = Forge.Sell(1, item, 1)
	check(string.format("%q is not for sale", tostring(item)), not ok and why == "Unknown trade" and calls == touched)
end
check("a missing id is not for sale", not Forge.Sell(1, nil, 1))
check("refused ids move nothing", stored().qiEssence == 500 and stored().inventory.Materials.Jian == 2 and stored().inventory.Materials.SpiritIronOre == 3)

-- 6. Only beside the Hermit, idle and outside a duel; checked again inside the write.
touched, wrote = calls, writes
actor.Root.Position = vec(hermit.X + 30, hermit.Y, hermit.Z)
local far, farWhy = Forge.Sell(1, "SpiritIronOre", 1)
check("a sale away from the Hermit refuses before the store", not far and farWhy == "Visit the Wandering Hermit" and calls == touched)
actor.Root.Position = beside; actor.Duel = true
check("a duellist cannot sell", not Forge.Sell(1, "SpiritIronOre", 1) and calls == touched)
actor.Duel = nil; actor.Fighter.State = "Attacking"
check("a fighter mid-swing cannot sell", not Forge.Sell(1, "SpiritIronOre", 1) and calls == touched)
actor.Fighter.State = "Idle"
between = function() actor.Root.Position = vec(hermit.X, hermit.Y, hermit.Z + 30) end
local walked, walkedWhy = Forge.Sell(1, "SpiritIronOre", 1)
check("walking away before the write refuses inside the transaction", not walked and walkedWhy == "Visit the Wandering Hermit" and writes == wrote and stored().qiEssence == 500)
actor.Root.Position = beside
local nobody, nobodyWhy = Forge.Sell(2, "SpiritIronOre", 1)
check("a player with no loaded record cannot sell", not nobody and nobodyWhy == "Your record is unavailable")

-- 7. Routing: ShopService exports the sale and DialogueActions answers it only on the Hermit's trade panel.
local Shop = load("src/server/ShopService.luau", {
	game = { GetService = function(_, name)
		if name == "Players" then return { PlayerRemoving = { Connect = function() end } } end
		assert(name == "ReplicatedStorage", name); return { AsurasPath = { ShopCatalog = {}, ProfileSchema = Schema, Config = {} } }
	end },
	script = { Parent = { PersistenceService = persistence, ForgeService = Forge } },
	require = identity, Random = { new = function() return {} end },
})
check("the shop exports the forge's sale", Shop.Sell == Forge.Sell and Shop.Trade == Forge.Trade)
local Actions = load("src/server/Services/DialogueActions.luau", {
	game = { GetService = function(_, name) assert(name == "ReplicatedStorage", name); return { AsurasPath = { Shared = { ProgressionRules = Progress, NarrativeCatalog = Catalog, EndingRules = {}, QuestRules = {} } } } end },
	script = { Parent = { PersistenceService = persistence, CharacterService = characters, AIService = {}, WorldService = { Flush = function() end }, ShopService = Shop, LootService = {} } },
	require = identity,
})
local player = { UserId = 1 }
local function valid(): boolean return true end
give(500, { SpiritIronOre = 4 })
local routed, routedWhy = Actions.run(player, { Panel = "Trade" }, { action = "Sell", id = "SpiritIronOre", count = 2 }, valid)
check("a sale on the trade panel reaches the forge", routed and routedWhy == "Sold 2 Spirit Iron Ore for 20 Essence" and stored().inventory.Materials.SpiritIronOre == 2)
wrote = writes
local elsewhere, elsewhereWhy = Actions.run(player, { Panel = "Forge" }, { action = "Sell", id = "SpiritIronOre", count = 1 }, valid)
check("a sale on any other panel is unavailable", not elsewhere and elsewhereWhy == "Choice unavailable" and writes == wrote)
local uncounted, uncountedWhy = Actions.run(player, { Panel = "Trade" }, { action = "Sell", id = "SpiritIronOre" }, valid)
check("a sale without a count is refused", not uncounted and uncountedWhy == "Sell 1 to 99 at a time" and writes == wrote)

-- 8. The trade panel: buy rows as before, then a muted note and one "Sell 1" row per held ware; a sale sends one item and locks.
local items: { any } = {}
local UiKit = { Theme = { Muted = "Muted", Gold = "Gold", Ivory = "Ivory", Ink = "Ink", Ember = "Ember", Edge = "Edge", Surface = "Surface", BodyFont = "Body", TitleFont = "Title" } }
function UiKit.button(_parent, text, variant, run) local b = { Kind = "Button", Text = text, Variant = variant, Run = run, Enabled = true }; table.insert(items, b); return b end
function UiKit.setEnabled(b, on) b.Enabled = on end
local Kit = { label = function(_parent, text, _size, _font, color) local n = { Kind = "Note", Text = text, Color = color }; table.insert(items, n); return n end }
local Enum = setmetatable({}, { __index = function() return setmetatable({}, { __index = function(_, key) return key end }) end })
local function dim(...) return { ... } end
local View = load("src/client/Controllers/DialogueView.luau", {
	game = { GetService = function(_, name) assert(name == "ReplicatedStorage", name); return { AsurasPath = { Shared = { NarrativeCatalog = Catalog, DialogueRules = require("../src/shared/DialogueRules"), ProgressionRules = Progress, LevelPreview = {}, ForgeQuote = {}, EffectsPreference = {} } } } end },
	script = { Parent = { HudKit = Kit, UiKit = UiKit, ArmorView = {}, CodexView = {} } },
	require = identity, task = clock, Enum = Enum, Vector2 = { new = dim }, UDim2 = { new = dim },
})
local function panel(materials: { [string]: number }, qi: number): (any, { any })
	table.clear(items)
	local v = { Title = {}, Status = {}, Subtitle = { FindFirstChildOfClass = function() return nil end }, List = { GetChildren = function() return {} end },
		Buttons = {}, Links = {}, Enabled = {}, Locked = false, Serial = 0, Order = 0 }
	local sent = {}
	View.render(v, { npc = "Hermit", node = "Trade", panel = "Trade", view = { qi = qi, inventory = { Materials = materials } } }, function(packet) table.insert(sent, packet) end)
	return v, sent
end
local ids = {}
for id in Catalog.Trades do table.insert(ids, id) end
table.sort(ids)
local v, sent = panel({ SpiritIronOre = 4, StarfallShard = 0, LastBreathTalisman = 1 }, 300)
for i, id in ids do
	local t = Catalog.Trades[id]
	check("buy row " .. id .. " is unchanged", items[i].Kind == "Button" and items[i].Text == t.Name .. " · " .. t.Price .. " Essence" and items[i].Enabled == (300 >= t.Price))
end
local note, ward, ore = items[#ids + 1], items[#ids + 2], items[#ids + 3]
check("a muted note follows the buy rows", note.Kind == "Note" and note.Color == "Muted" and note.Text == "The Hermit buys back what he sells, for less than he asks.")
check("each held ware gets one sell row", ward.Text == "Sell 1 Last Breath Talisman · 100 Essence (1 held)" and ore.Text == "Sell 1 Spirit Iron Ore · 10 Essence (4 held)")
local rows = 0
for _, item in items do if string.find(item.Text, "^Sell ") then rows += 1 end end
check("wares held at 0 or not at all get no row, and nothing offers to sell all", rows == 2)
local fee, lastSell = nil, 0
for i, item in items do
	if item.Kind == "Note" and item.Text == "Master Smith Gao charges " .. Progress.InfusionCost .. " Essence to set a gem into a blade." then fee = i end
	if string.find(item.Text, "^Sell ") then lastSell = i end
end
check("Gao's fee for setting a gem follows the sell rows, so a bought gem's full price is plain", fee ~= nil and fee > lastSell and items[fee].Color == "Muted")
ore.Run()
check("a sell click sends one item by id and nothing more", #sent == 1 and size(sent[1]) == 3 and sent[1].action == "Sell" and sent[1].id == "SpiritIronOre" and sent[1].count == 1)
local locked = v.Locked
for _, b in v.Buttons do if b.Enabled then locked = false end end
check("a sale locks the panel until the server answers", locked)
ward.Run()
check("a second click while locked sends nothing", #sent == 1)
panel({}, 300)
rows = 0
for _, item in items do if string.find(item.Text, "^Sell ") then rows += 1 end end
check("an empty pack shows no sell rows", rows == 0)

print(string.format("merchant sell: %d passed, %d failed", passed, failed))
if failed > 0 then error("merchant sell regression failed") end
