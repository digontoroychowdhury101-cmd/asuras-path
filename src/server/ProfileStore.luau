--!strict
-- ModuleScript: ServerScriptService/AsurasPath/Services/ProfileStore
-- Pure, injectable storage engine plus the Asura's Path Souls progression record. Update callbacks
-- never yield or grant outside the stored record. Every profile carries a `souls` section that the
-- engine migrates and validates alongside the account schema it is constructed with.
local hasScript = pcall(function()
	return script.Parent
end)
local Settings: any, Weapons: any, World: any, Arsenal: any, Overworld: any
if hasScript then
	local Shared = game:GetService("ReplicatedStorage"):WaitForChild("AsurasPath")
	Settings = require(Shared.Shared.CombatSettings)
	Weapons = require(Shared.Simulation.WeaponSchema)
	World = require(Shared.Shared.WorldDefinitions)
	Arsenal = require(Shared.Simulation.ArsenalInventory)
	Overworld = require(Shared.Shared.Overworld)
else
	Settings = require("../shared/CombatSettings")
	Weapons = require("../simulation/WeaponSchema")
	World = require("../shared/WorldDefinitions")
	Arsenal = require("../simulation/ArsenalInventory")
	Overworld = require("../shared/Overworld")
end

local Bridge: any = if hasScript then require(script.Parent.ProfileBridge) else require("./ProfileBridge")
local Progression: any = if hasScript then require(game:GetService("ReplicatedStorage").AsurasPath.Shared.ProgressionRules) else require("../shared/ProgressionRules")
local ArmorRules: any = if hasScript then require(game:GetService("ReplicatedStorage").AsurasPath.Shared.ArmorRules) else require("../shared/ArmorRules")

export type AttributeName = "Vigor" | "Endurance" | "Strength" | "Dexterity" | "ArcaneQi"
export type Attributes = { [AttributeName]: number }
export type Bloodstain = { region: string, x: number, y: number, z: number, essence: number, death: number }
export type Elixirs = { charges: number, max: number, potency: number }
-- reinforcement: blacksmith upgrade level per weapon (absent = 0), 1..Store.ReinforceMax.
export type Inventory = {
	spells: {[string]: boolean}, spellSlots: {string}, remembrances: {[string]: any}, spentRemembrances: {[string]: boolean}, caches: {[string]: boolean},
	weapons: { [string]: boolean },
	mainhand: string,
	offhand: string,
	elixirs: Elixirs,
	reinforcement: { [string]: number },
}
export type WorldState = { altars: { [string]: boolean }, activeAltar: string, bosses: { [string]: boolean }, unpaidBosses: { [string]: boolean }?, bloodstain: Bloodstain?, tutorial: { [string]: boolean }?, story: { [string]: boolean }?, minibosses: { [string]: boolean }?, discoveries: { [string]: boolean }? }
export type Souls = {
	version: number,
	level: number,
	attributes: Attributes,
	essence: number,
	inventory: Inventory,
	world: WorldState,
	deaths: number,
}
export type DerivedStats = {
	MaxQi: number, RallyScale: number, SpellScale: number, InfusionBurn: number, InfusionStun: number, GuardPierce: number, VoidScale: number, SignatureFinisher: boolean,
	MaxHP: number,
	MaxStamina: number,
	PostureCapacity: number,
	Protection: number,
	ArmorSpeed: number,
	StrengthScale: number,
	DexterityScale: number,
}

type Schema = {
	Migrate: (raw: any, id: number) -> any,
	Validate: (profile: any) -> (boolean, string?),
	Level: (xp: number) -> number,
}

type Options = {
	owner: string,
	now: () -> number,
	wait: (seconds: number) -> any,
	attempts: number,
	leaseSeconds: number,
	startingAltar: string?,
}

type DataStore = { UpdateAsync: (self: any, key: string, transform: (old: any) -> any) -> any }

local Store = {}
Store.__index = Store

export type Engine = typeof(setmetatable(
	{} :: {
		dataStore: DataStore,
		schema: Schema,
		options: Options,
		profiles: { [number]: any },
		busy: { [number]: boolean },
		releasing: { [number]: boolean? },
		loading: { [number]: boolean },
		closed: boolean,
		operation: number,
	},
	Store
))

local function copy(v: any): any
	if type(v) ~= "table" then
		return v
	end
	local out = {}
	for k, child in v do
		out[k] = copy(child)
	end
	return out
end
Store.Copy = copy

-- Conservative JSON upper bound: even fully escaped keys fit below the platform
-- record limit. Never remove deduplication keys to make a record fit.
local MAX_RECORD_BYTES = 3500000
local function jsonBound(value: any): number
	if type(value) == "string" then
		return #value * 6 + 2
	end
	if type(value) ~= "table" then
		return 32
	end
	local bytes = 2
	for key, child in value do
		bytes += jsonBound(key) + 1 + jsonBound(child) + 1
		if bytes > MAX_RECORD_BYTES then
			break
		end
	end
	return bytes
end
Store.JsonByteUpperBound = jsonBound
Store.NoAnswer = "The record store did not answer: " -- how a write's error begins when the store failed, not the write itself

local OVER_BUDGET = "Profile byte budget exceeded; archival required"
local function bounded(record: any): any
	assert(jsonBound(record) <= MAX_RECORD_BYTES, OVER_BUDGET)
	return record
end

-------------------------------------------------------------------------------------------------
-- Souls progression schema
-------------------------------------------------------------------------------------------------

-- v2: weapon reinforcement levels.
local SOULS_VERSION = 4
local MAX_SAFE_INTEGER = 9007199254740991
local ATTRIBUTE_BASE = 10
local ATTRIBUTE_MAX = 99
local ATTRIBUTES: { AttributeName } = { "Vigor", "Endurance", "Strength", "Dexterity", "ArcaneQi" }
local MAX_IDENTIFIER = 64
local MAX_WORLD_ENTRIES = 512
local COORDINATE_LIMIT = 1e6
-- New records begin at the Sanctuary bonfire; the id lives only in WorldDefinitions.
local DEFAULT_ALTAR: string = World.Regions.Sanctuary.Altars.SanctuaryBonfire.Id
assert(DEFAULT_ALTAR == (World :: any).startingAltar().Id, "The Sanctuary bonfire must remain the starting altar")
local STARTING_WEAPONS = { "Unarmed", "Jian" }
local REINFORCE_MAX = 10
local REINFORCE_STEP = 0.1
local ELIXIR = Settings.Elixir

Store.Attributes = table.freeze(table.clone(ATTRIBUTES))
Store.AttributeBase = ATTRIBUTE_BASE
Store.AttributeMax = ATTRIBUTE_MAX

local WEAPON_SET: { [string]: boolean } = {}
for _, name in Weapons.WeaponKeys do
	WEAPON_SET[name] = true
end

local function finite(value: any): boolean
	return type(value) == "number" and value == value and math.abs(value) < math.huge
end

local function integer(value: any, low: number, high: number): boolean
	return finite(value) and value >= low and value <= high and value % 1 == 0
end

local function identifier(value: any): boolean
	return type(value) == "string" and #value > 0 and #value <= MAX_IDENTIFIER and string.match(value, "^[%w_]+$") ~= nil
end

function Store.SoulLevel(attributes: Attributes): number
	local total = 0
	for _, name in ATTRIBUTES do
		total += attributes[name]
	end
	return total - ATTRIBUTE_BASE * #ATTRIBUTES + 1
end

-- Essence required to advance from `level` to `level + 1`.
function Store.LevelCost(level: number): number
	return Progression.levelCost(level)
end

-- Piecewise soft caps: full value per point to 40, reduced to 60, minimal beyond.
local function softCap(points: number, early: number, mid: number, late: number): number
	local spent = math.max(points - ATTRIBUTE_BASE, 0)
	local first = math.min(spent, 30)
	local second = math.clamp(spent - 30, 0, 20)
	local third = math.max(spent - 50, 0)
	return first * early + second * mid + third * late
end

Store.ReinforceMax = REINFORCE_MAX

-- Essence the blacksmith asks to raise a weapon from `level` to `level + 1`.
function Store.ReinforceCost(level: number): number
	local cost = Progression.upgradeCost(level)
 return cost
end

function Store.ReinforceLevel(souls: Souls, weapon: string): number
	local levels = souls.inventory.reinforcement
	return if levels then levels[weapon] or 0 else 0
end

function Store.DeriveStats(souls: Souls): DerivedStats
 local stats = Progression.stats(souls.attributes, Store.ReinforceLevel(souls, souls.inventory.mainhand))
 local rpg=(souls :: any).rpg
 local weapon=souls.inventory.mainhand
 local infusion=if rpg and rpg.Weapons[weapon] then rpg.Weapons[weapon].Infusion else nil
 local affinity=Progression.affinity(infusion,souls.attributes)
 local signature=rpg~=nil and Progression.masteryRank(rpg.Mastery[weapon] or 0)>=5
 local armor=ArmorRules.worn(rpg and rpg.Armor,rpg and rpg.ArmorSet) -- a stripped view (ranked sets rpg=nil) wears nothing
 local beads=0 -- vow beads (M1-09): one per claimed mini-boss flag; a ranked view drops the world, so it has none
 local flags=souls.world and souls.world.minibosses
 if flags then for _ in flags do beads+=1 end end
 local beadHP,beadPosture=Progression.vowBonus(beads)
 return {InfusionBurn=affinity.Burn,InfusionStun=affinity.Stun,GuardPierce=affinity.GuardPierce,VoidScale=affinity.VoidScale,SignatureFinisher=signature,
  MaxHP=Settings.Health.MaxHP+stats.HPBonus+beadHP, MaxStamina=Settings.Stamina.Max+stats.StaminaBonus,
  PostureCapacity=Settings.Posture.StanceBreakThreshold+stats.PostureBonus+armor.Posture+beadPosture, Protection=armor.Protection, ArmorSpeed=armor.Speed, StrengthScale=stats.StrengthScale,
  DexterityScale=stats.DexterityScale, MaxQi=stats.MaxQi, RallyScale=stats.RallyScale, SpellScale=stats.SpellScale}
end

function Store.DefaultSouls(startingAltar: string?): Souls
	local weapons: { [string]: boolean } = {}
	for _, name in STARTING_WEAPONS do
		weapons[name] = true
	end
	local altar = startingAltar or DEFAULT_ALTAR
	return {
		version = SOULS_VERSION,
		level = 1,
		attributes = { Vigor = ATTRIBUTE_BASE, Endurance = ATTRIBUTE_BASE, ArcaneQi = ATTRIBUTE_BASE, Strength = ATTRIBUTE_BASE, Dexterity = ATTRIBUTE_BASE },
		essence = 0,
		inventory = {
			weapons = weapons,
			mainhand = "Jian",
			offhand = "Unarmed",
			elixirs = { charges = ELIXIR.BaseCharges, max = ELIXIR.BaseCharges, potency = 0 },
			reinforcement = {},
			spells = {ThunderclapPalm=true,GaleStep=true}, spellSlots={"ThunderclapPalm","GaleStep"}, remembrances={}, spentRemembrances={}, caches={},
		},
		-- tutorial: opening-training steps completed (TutorialRules ids, "Skipped" when declined).
		-- story: six-sovereign ending flags (EndingRules.Flags); they only ever gain entries.
		-- minibosses: optional foes whose one-time reward was claimed (World.Mobs[...].Reward.Flag).
		-- discoveries: overworld finds already made. Additive optional field, schema stays 4; an older server drops it on its next save.
		world = { altars = { [altar] = true }, activeAltar = altar, bosses = {}, bloodstain = nil, unpaidBosses = {}, tutorial = {}, story = {}, minibosses = {}, discoveries = {} },
		deaths = 0,
	}
end

local function validBloodstain(stain: any): boolean
	if type(stain) ~= "table" then
		return false
	end
	for key in stain do
		if key ~= "region" and key ~= "x" and key ~= "y" and key ~= "z" and key ~= "essence" and key ~= "death" then
			return false
		end
	end
	return identifier(stain.region)
		and finite(stain.x) and math.abs(stain.x) <= COORDINATE_LIMIT
		and finite(stain.y) and math.abs(stain.y) <= COORDINATE_LIMIT
		and finite(stain.z) and math.abs(stain.z) <= COORDINATE_LIMIT
		and integer(stain.essence, 0, MAX_SAFE_INTEGER)
		and integer(stain.death, 0, MAX_SAFE_INTEGER)
end

local function validFlagSet(set: any): boolean
	if type(set) ~= "table" then
		return false
	end
	local count = 0
	for key, value in set do
		count += 1
		if count > MAX_WORLD_ENTRIES or not identifier(key) or value ~= true then
			return false
		end
	end
	return true
end

function Store.ValidateSouls(raw: any): (boolean, string?)
	if type(raw) ~= "table" then
		return false, "Missing souls record"
	end
	if raw.version ~= SOULS_VERSION then
		return false, "Unsupported souls version"
	end
	local attributes = raw.attributes
	if type(attributes) ~= "table" then
		return false, "Missing attributes"
	end
	for _, name in ATTRIBUTES do
		if not integer(attributes[name], ATTRIBUTE_BASE, ATTRIBUTE_MAX) then
			return false, "Invalid attribute " .. name
		end
	end
	for key in attributes do
		if table.find(ATTRIBUTES, key) == nil then
			return false, "Unknown attribute"
		end
	end
	if raw.level ~= Store.SoulLevel(attributes) then
		return false, "Level does not match attributes"
	end
	if not integer(raw.essence, 0, MAX_SAFE_INTEGER) or not integer(raw.deaths, 0, MAX_SAFE_INTEGER) then
		return false, "Invalid essence or deaths"
	end
	local inventory = raw.inventory
	if type(inventory) ~= "table" or type(inventory.weapons) ~= "table" then
		return false, "Missing inventory"
	end
	if not Arsenal.validate(inventory) then return false, "Invalid arsenal inventory" end
	for name, owned in inventory.weapons do
		if not WEAPON_SET[name] or owned ~= true then
			return false, "Invalid weapon ownership"
		end
	end
	if inventory.weapons.Unarmed ~= true then
		return false, "Unarmed discipline must remain unlocked"
	end
	if type(inventory.mainhand) ~= "string" or inventory.weapons[inventory.mainhand] ~= true then
		return false, "Mainhand must be unlocked"
	end
	if inventory.offhand ~= "None" and (type(inventory.offhand) ~= "string" or inventory.weapons[inventory.offhand] ~= true) then
		return false, "Offhand must be unlocked or None"
	end
	local elixirs = inventory.elixirs
	if type(elixirs) ~= "table" or not integer(elixirs.max, ELIXIR.BaseCharges, ELIXIR.MaxCharges)
		or not integer(elixirs.charges, 0, elixirs.max) or not integer(elixirs.potency, 0, 10) then
		return false, "Invalid elixirs"
	end
	if type(inventory.reinforcement) ~= "table" then
		return false, "Missing reinforcement"
	end
	for name, level in inventory.reinforcement do
		if not WEAPON_SET[name] or not integer(level, 1, REINFORCE_MAX) then
			return false, "Invalid reinforcement"
		end
	end
	local world = raw.world
	if type(world) ~= "table" or not validFlagSet(world.altars) or not validFlagSet(world.bosses) then
		return false, "Invalid world state"
	end
	if world.unpaidBosses ~= nil and not validFlagSet(world.unpaidBosses) then
		return false, "Invalid unpaid bosses"
	end
	if not identifier(world.activeAltar) or world.altars[world.activeAltar] ~= true then
		return false, "Active altar must be activated"
	end
	if world.tutorial ~= nil and not validFlagSet(world.tutorial) then
		return false, "Invalid tutorial progress"
	end
	if world.story ~= nil and not validFlagSet(world.story) then
		return false, "Invalid story progress"
	end
	if world.minibosses ~= nil and not validFlagSet(world.minibosses) then
		return false, "Invalid miniboss progress"
	end
	if world.discoveries ~= nil and not validFlagSet(world.discoveries) then
		return false, "Invalid discoveries"
	end
	if world.bloodstain ~= nil and not validBloodstain(world.bloodstain) then
		return false, "Invalid bloodstain"
	end
	return true, nil
end

-- A stain outside every active region (its home was retired) would be unreachable and forfeit on the
-- next death: move it, essence untouched, to the active altar's spawn, else the glade.
local function anchorStain(souls: any)
	local stain = souls.world.bloodstain
	if not stain or World.regionAt(stain.x, stain.y, stain.z) then
		return
	end
	local altar = World.Altars[souls.world.activeAltar] or World.Altars[Overworld.Gateway] or World.startingAltar()
	stain.region, stain.x, stain.y, stain.z = altar.Region, altar.Spawn.X, altar.Spawn.Y, altar.Spawn.Z
end

function Store.MigrateSouls(raw: any, startingAltar: string?): Souls
	local souls = Store.DefaultSouls(startingAltar)
	if type(raw) ~= "table" then
		return souls
	end
	if finite(raw.version) and raw.version > SOULS_VERSION then
		error("Souls record is newer than this server supports", 0)
	end
	if raw.version == SOULS_VERSION then assert(Arsenal.validate(raw.inventory),"Corrupt arsenal inventory") end
	if type(raw.attributes) == "table" then
		for _, name in ATTRIBUTES do
			local value = raw.attributes[name]
            if value == nil then value = if name == "Vigor" then raw.attributes.Vitality elseif name == "Endurance" then raw.attributes.Qi else nil end
			if integer(value, ATTRIBUTE_BASE, ATTRIBUTE_MAX) then
				souls.attributes[name] = value
			end
		end
	end
	souls.level = Store.SoulLevel(souls.attributes)
	if integer(raw.essence, 0, MAX_SAFE_INTEGER) then
		souls.essence = raw.essence
	end
	if integer(raw.deaths, 0, MAX_SAFE_INTEGER) then
		souls.deaths = raw.deaths
	end
	local inventory = raw.inventory
	if type(inventory) == "table" then
		if type(inventory.weapons) == "table" then
			for name, owned in inventory.weapons do
				if WEAPON_SET[name] and owned == true then
					souls.inventory.weapons[name] = true
				end
			end
		end
		if type(inventory.mainhand) == "string" and souls.inventory.weapons[inventory.mainhand] then
			souls.inventory.mainhand = inventory.mainhand
		end
		if inventory.offhand == "None" or (type(inventory.offhand) == "string" and souls.inventory.weapons[inventory.offhand]) then
			souls.inventory.offhand = inventory.offhand
		end
		local elixirs = inventory.elixirs
		if type(elixirs) == "table" then
			if integer(elixirs.max, ELIXIR.BaseCharges, ELIXIR.MaxCharges) then
				souls.inventory.elixirs.max = elixirs.max
			end
			if integer(elixirs.charges, 0, souls.inventory.elixirs.max) then
				souls.inventory.elixirs.charges = elixirs.charges
			else
				souls.inventory.elixirs.charges = souls.inventory.elixirs.max
			end
			if integer(elixirs.potency, 0, 10) then
				souls.inventory.elixirs.potency = elixirs.potency
			end
		end
		if type(inventory.reinforcement) == "table" then
			for name, level in inventory.reinforcement do
				if WEAPON_SET[name] and integer(level, 1, REINFORCE_MAX) then
					souls.inventory.reinforcement[name] = level
				end
			end
		end
	end
	local world = raw.world
	if type(world) == "table" then
		if validFlagSet(world.altars) then
			for id in world.altars do
				souls.world.altars[id] = true
			end
		end
		if validFlagSet(world.tutorial) then -- older records simply start the training fresh
			for id in world.tutorial do
				(souls.world.tutorial :: { [string]: boolean })[id] = true
			end
		end
		if validFlagSet(world.story) then -- older records have made no ending choice yet
			for id in world.story do
				(souls.world.story :: { [string]: boolean })[id] = true
			end
		end
		if validFlagSet(world.bosses) then
			for id in world.bosses do
				souls.world.bosses[id] = true
			end
		end
		if validFlagSet(world.unpaidBosses) then
			local unpaidBosses = (souls.world :: any).unpaidBosses
			for id in world.unpaidBosses do
				unpaidBosses[id] = true
			end
		end
		if validFlagSet(world.minibosses) then -- older records have claimed none
			for id in world.minibosses do
				(souls.world.minibosses :: { [string]: boolean })[id] = true
			end
		end
		if validFlagSet(world.discoveries) then -- older records have found none
			for id in world.discoveries do
				(souls.world.discoveries :: { [string]: boolean })[id] = true
			end
		end
		local active = world.activeAltar
		-- A retired altar respawns at its mapped successor (kept in `altars`, never offered for travel).
		if identifier(active) and not World.Altars[active] and Overworld.RetiredAltars[active] then
			active = Overworld.RetiredAltars[active]
		end
		if identifier(active) and souls.world.altars[active] then
			souls.world.activeAltar = active
		end
		-- A corrupt bloodstain is dropped rather than repaired: its essence was already forfeit.
		if world.bloodstain ~= nil and validBloodstain(world.bloodstain) then
			souls.world.bloodstain = copy(world.bloodstain)
			anchorStain(souls)
		end
	end
	local migratedArsenal = Arsenal.migrate(if type(raw)=="table" then raw.inventory else nil)
	for key,value in migratedArsenal do (souls.inventory :: any)[key]=value end
	for bossId in souls.world.bosses do
		-- A win under a tenth of the damage has not earned its remembrance yet; who already holds one keeps it (Arsenal.migrate).
		if not (souls.world :: any).unpaidBosses[bossId] then Arsenal.award(souls.inventory,bossId) end
	end
	assert(Store.ValidateSouls(souls))
	return souls
end

-- Wraps an account schema so every migrated profile carries a validated `souls` section.
function Store.WithSouls(schema: Schema, startingAltar: string?): Schema
	return {
		Migrate = function(raw: any, id: number): any
			local profile = schema.Migrate(raw, id)
			profile.souls = Store.MigrateSouls(if type(raw) == "table" then raw.souls else nil, startingAltar)
			Bridge.toSouls(profile)
			return profile
		end,
		Validate = function(profile: any): (boolean, string?)
			local ok, err = schema.Validate(profile)
			if not ok then
				return ok, err
			end
			return Store.ValidateSouls(profile.souls)
		end,
		Level = schema.Level,
	}
end

-------------------------------------------------------------------------------------------------
-- Storage engine
-------------------------------------------------------------------------------------------------

function Store.new(dataStore: DataStore, schema: Schema, options: Options): Engine
	local self = {
		dataStore = dataStore,
		schema = Store.WithSouls(schema, options.startingAltar),
		options = options,
		profiles = {},
		busy = {},
		releasing = {},
		loading = {},
		closed = false,
		operation = 0,
	}
	return setmetatable(self, Store) :: any
end

function Store.Retry(self: Engine, fn: () -> any, stop: (() -> boolean)?): (boolean, any)
	local err: any
	for attempt = 1, self.options.attempts do
		local ok, value = pcall(fn)
		if ok then
			return true, value
		end
		err = value
		if stop and stop() then break end
		if attempt < self.options.attempts then
			self.options.wait(math.min(2 ^ (attempt - 1), 4))
		end
	end
	return false, tostring(err)
end

function Store.Load(self: Engine, id: number): (any, string?)
	if self.closed then
		return nil, "Server is closing"
	end
	local held = if self.releasing[id] then nil else self:Get(id) -- a record whose lease has run out is asked for again
	if held then
		return held, nil
	end
	if self.busy[id] then
		return nil, "Profile is busy"
	end
	self.busy[id] = true
	self.loading[id] = true
	local now = self.options.now
	local offered: any = nil
	local ok, record = self:Retry(function()
		if self.closed then return nil end
		return self.dataStore:UpdateAsync("Player_" .. id, function(old: any): any
			if self.closed then return nil end
			if old ~= nil and type(old) ~= "table" then
				error("Corrupt profile record")
			end
			local envelope = old and old.storageVersion ~= nil
			if envelope and old.storageVersion ~= 2 then
				error("Unsupported storage version")
			end
			if envelope and (type(old.profile) ~= "table" or type(old.revision) ~= "number") then
				error("Invalid storage envelope")
			end
			local lease = envelope and old.session
			if lease and (type(lease) ~= "table" or type(lease.id) ~= "string" or type(lease.expires) ~= "number") then
				error("Invalid lease")
			end
			if lease and lease.id ~= self.options.owner and lease.expires > now() then
				return nil
			end
			local raw = if envelope then old.profile else old
			if raw and raw.userId ~= nil and raw.userId ~= id then
				error("Profile owner mismatch")
			end
			local profile = self.schema.Migrate(raw, id)
			assert(self.schema.Validate(profile))
			offered = bounded({
				storageVersion = 2,
				revision = (if envelope then old.revision else 0) + 1,
				profile = profile,
				session = { id = self.options.owner, expires = now() + self.options.leaseSeconds },
			})
			return offered
		end)
	end, function()
		return self.closed
	end)
	self.busy[id] = nil
	if self.closed then
		local releaseError: string? = nil
		-- A failed request can still have created a lease. Release checks the stored owner.
		if offered then
			self.profiles[id] = if ok and record then record else offered
			local _, err = self:Release(id)
			if err ~= "Profile ownership lost" then releaseError = err end
			self.profiles[id] = nil
		end
		self.loading[id] = nil
		if releaseError then return nil, "Shutdown lease release failed: " .. releaseError end
		return nil, "Server is closing"
	end
	self.loading[id] = nil
	if not ok or not record then
		return nil, if ok then "Profile is active on another server" else record
	end
	self.profiles[id] = record
	return self:Get(id), nil
end

function Store.Get(self: Engine, id: number): any
	local record = self.profiles[id]
	if self.loading[id] or not record or not record.session or record.session.expires <= self.options.now() then
		return nil
	end
	return copy(record.profile)
end

local transactionHolders = setmetatable({} :: { [Engine]: { [number]: thread } }, { __mode = "k" })

-- A mutation can return false to cancel an idempotent write. Errors cancel it with a refusal.
function Store.Transaction(self: Engine, id: number, mutate: (profile: any) -> ...boolean, release: boolean?): (boolean, string?)
	local holders = transactionHolders[self]
	if not holders then
		holders = {}
		transactionHolders[self] = holders
	end
	local caller = coroutine.running()
	if holders[id] == caller then
		return false, "Profile is busy"
	end
	if self.busy[id] and not release then
		local deadline = self.options.now() + 10
		repeat
			self.options.wait(0.05)
			if self.options.now() >= deadline then
				return false, "Profile is busy"
			end
		until not self.busy[id]
	end
	-- Looked at before `busy`: a leave that comes late, while the next visit loads, must give up here and not wait for that visit's record.
	local localRecord = self.profiles[id]
	if not localRecord or not localRecord.session or localRecord.session.expires <= self.options.now() then
		if release and not self.busy[id] then self.profiles[id] = nil end -- a lease that has run out needs no giving back
		return false, "Profile session unavailable"
	end
	if self.busy[id] then
		return false, "Profile is busy"
	end
	self.operation += 1
	local operationId = self.options.owner .. ":" .. self.operation
	local refused: string? = nil
	local unchanged = false
	self.busy[id] = true
	self.releasing[id] = release
	holders[id] = caller
	local retryCompleted, ok, result = pcall(self.Retry, self, function()
		return self.dataStore:UpdateAsync("Player_" .. id, function(old: any): any
			refused = nil
			unchanged = false
			if not old or old.storageVersion ~= 2 or not old.session or old.session.id ~= self.options.owner
				or old.session.expires <= self.options.now() then
				return nil
			end
			if old.lastOperation == operationId then
				return old
			end
			local candidate = self.schema.Migrate(old.profile, id)
			local baseline = Bridge.snapshot(candidate)
			local mutated, outcome = pcall(mutate, candidate)
			if not mutated then
				refused = (string.gsub(tostring(outcome), "^.-:%d+: ", ""))
				return nil
			end
			if outcome == false and not release then
				unchanged = true
				return nil
			end
			Bridge.reconcile(candidate, baseline)
			candidate.lastSaveTime = self.options.now()
			-- An invalid or oversized record fails the same way on every attempt, so it is refused at once rather
			-- than retried with backoff while the profile stays locked.
			local valid, invalid = self.schema.Validate(candidate)
			if not valid then
				refused = invalid or "Profile failed validation"
				return nil
			end
			local record = {
				storageVersion = 2,
				revision = old.revision + 1,
				profile = candidate,
				lastOperation = operationId,
				session = if release then nil else { id = self.options.owner, expires = self.options.now() + self.options.leaseSeconds },
			}
			if jsonBound(record) > MAX_RECORD_BYTES then
				refused = OVER_BUDGET
				return nil
			end
			return record
		end)
	end, function()
		return refused ~= nil or unchanged
	end)
	holders[id] = nil
	self.busy[id] = nil
	self.releasing[id] = nil
	if not retryCompleted then error(ok, 0) end
	if refused then return false, refused end
	if unchanged then return true, nil end
	if not ok or not result then
		-- Ownership refusal invalidates local access immediately. API errors leave only the last confirmed cache, and a release not
		-- even that: it may have been written, so the next visit asks the store; if it was not, the lease runs out by itself.
		if ok or release then
			self.profiles[id] = nil
		end
		return false, if ok then "Profile ownership lost" else Store.NoAnswer .. result
	end
	self.profiles[id] = if release then nil else result
	return true, nil
end

function Store.Save(self: Engine, id: number): (boolean, string?)
	return self:Transaction(id, function() end)
end

function Store.Release(self: Engine, id: number): (boolean, string?)
	return self:Transaction(id, function() end, true)
end

function Store.Receipt(self: Engine, id: number, purchaseId: any, productId: number, grant: (profile: any) -> ()): (boolean, string?)
	if type(purchaseId) ~= "string" or #purchaseId == 0 or #purchaseId > 200 then
		return false, "Invalid receipt ID"
	end
	return self:Transaction(id, function(p)
		local previous = p.receipts[purchaseId]
		if previous then
			assert(previous == productId, "Receipt product mismatch")
			return
		end
		local count = 0
		for _ in p.receipts do
			count += 1
		end
		assert(count < 10000, "Receipt ledger full; archival required") -- Never evict an idempotency key.
		grant(p)
		p.receipts[purchaseId] = productId
	end)
end

function Store.ApplyResult(self: Engine, id: number, matchId: string, result: any): (boolean, string?)
	return self:Transaction(id, function(p)
		if p.appliedMatches[matchId] then
			p.pendingMatches[matchId] = nil
			return
		end
		assert(p.pendingMatches[matchId], "Result was not registered before match start")
		assert(result.userId == id and result.mode == "Ranked1v1", "Invalid ranked result")
		local count = 0
		for _ in p.appliedMatches do
			count += 1
		end
		assert(count < 10000, "Result ledger full; archival required")
		p.elo = math.clamp(p.elo + result.eloDelta, 0, 5000)
		p.peakElo = math.max(p.peakElo, p.elo)
		p.qiEssence += result.cash
		if result.outcome == "Win" then
			p.wins += 1
			p.winStreak += 1
		elseif result.outcome == "Draw" then
			p.draws += 1
			p.winStreak = 0
		else
			p.losses += 1
			p.winStreak = 0
		end
		local style = assert(p.styles[result.style])
		assert(style.unlocked)
		style.xp += result.xp -- no paid multiplier (GEN-27)
		style.level = self.schema.Level(style.xp)
		p.appliedMatches[matchId] = true
		p.pendingMatches[matchId] = nil
	end)
end

-------------------------------------------------------------------------------------------------
-- Souls progression transactions. Each pre-checks against the confirmed cache, then re-checks
-- inside the write so a refused change is a no-op rather than a retried error.
-------------------------------------------------------------------------------------------------

function Store.Souls(self: Engine, id: number): Souls?
	local profile = self:Get(id)
	return if profile then profile.souls else nil
end

function Store.ActivateAltar(self: Engine, id: number, altarId: string, setActive: boolean, refillElixirs: boolean): (boolean, string?)
	if not identifier(altarId) then
		return false, "Invalid altar"
	end
	return self:Transaction(id, function(p)
		local world = p.souls.world
		local count = 0
		for _ in world.altars do
			count += 1
		end
		if not world.altars[altarId] and count < MAX_WORLD_ENTRIES then
			world.altars[altarId] = true
		end
		if setActive and world.altars[altarId] then
			world.activeAltar = altarId
		end
		if refillElixirs then
			p.souls.inventory.elixirs.charges = p.souls.inventory.elixirs.max
		end
	end)
end

function Store.SetElixirCharges(self: Engine, id: number, charges: number): (boolean, string?)
	if not integer(charges, 0, ELIXIR.MaxCharges) then
		return false, "Invalid charges"
	end
	return self:Transaction(id, function(p)
		local elixirs = p.souls.inventory.elixirs
		elixirs.charges = math.min(charges, elixirs.max)
	end)
end

local function increaseElixirCapacity(p: any)
	local elixirs = p.souls.inventory.elixirs
	if elixirs.max < ELIXIR.MaxCharges then
		elixirs.max += 1
		elixirs.charges = math.min(elixirs.charges + 1, elixirs.max)
	end
end

function Store.AddElixirCapacity(self: Engine, id: number): (boolean, string?)
	local souls = self:Souls(id)
	if not souls then
		return false, "Profile session unavailable"
	end
	if souls.inventory.elixirs.max >= ELIXIR.MaxCharges then
		return false, "Gourd already at capacity"
	end
	return self:Transaction(id, increaseElixirCapacity)
end

function Store.GrantEssence(self: Engine, id: number, amount: number): (boolean, string?)
	if not integer(amount, 0, MAX_SAFE_INTEGER) then
		return false, "Invalid essence amount"
	end
	if amount == 0 then
		return true, nil
	end
	return self:Transaction(id, function(p)
		p.souls.essence = math.min(MAX_SAFE_INTEGER, p.souls.essence + amount)
	end)
end

-- Death: unbanked session essence joins the carried total, all of it drops into a new bloodstain,
-- and any previous unrecovered bloodstain is destroyed. Returns the essence now in the stain.
function Store.RecordDeath(self: Engine, id: number, region: string, x: number, y: number, z: number, unbanked: number): (boolean, string?, number)
	if not identifier(region) or not finite(x) or not finite(y) or not finite(z) or not integer(unbanked, 0, MAX_SAFE_INTEGER) then
		return false, "Invalid death record", 0
	end
	local dropped = 0
	local ok, err = self:Transaction(id, function(p)
		local souls = p.souls
		souls.deaths = math.min(MAX_SAFE_INTEGER, souls.deaths + 1)
		dropped = math.min(MAX_SAFE_INTEGER, souls.essence + unbanked)
		souls.essence = 0
		souls.world.bloodstain = if dropped > 0
			then {
				region = region,
				x = math.clamp(x, -COORDINATE_LIMIT, COORDINATE_LIMIT),
				y = math.clamp(y, -COORDINATE_LIMIT, COORDINATE_LIMIT),
				z = math.clamp(z, -COORDINATE_LIMIT, COORDINATE_LIMIT),
				essence = dropped,
				death = souls.deaths,
			}
			else nil
		anchorStain(souls)
	end)
	return ok, err, if ok then dropped else 0
end

function Store.RecoverBloodstain(self: Engine, id: number, deathIndex: number): (boolean, string?, number)
	local souls = self:Souls(id)
	local stain = souls and souls.world.bloodstain
	if not stain or stain.death ~= deathIndex then
		return false, "No matching bloodstain", 0
	end
	local recovered = 0
	local ok, err = self:Transaction(id, function(p)
		local current = p.souls.world.bloodstain
		if current and current.death == deathIndex then
			recovered = current.essence
			p.souls.essence = math.min(MAX_SAFE_INTEGER, p.souls.essence + current.essence)
			p.souls.world.bloodstain = nil
		end
	end)
	return ok, err, if ok then recovered else 0
end

function Store.LevelAttribute(self: Engine, id: number, attribute: AttributeName): (boolean, string?)
	local canonical: any = attribute
	if canonical == "Vitality" then canonical = "Vigor" end
	if canonical == "Qi" then canonical = "Endurance" end
	if table.find(ATTRIBUTES, canonical) == nil then
		return false, "Unknown attribute"
	end
	attribute = canonical
	local souls = self:Souls(id)
	if not souls then
		return false, "Profile session unavailable"
	end
	if souls.attributes[attribute] >= ATTRIBUTE_MAX then
		return false, "Attribute at maximum"
	end
	local cost = Store.LevelCost(souls.level)
	if souls.essence < cost then
		return false, "Not enough essence"
	end
	local applied = false
	local ok, err = self:Transaction(id, function(p)
		local s = p.souls
		local price = Store.LevelCost(s.level)
		if s.essence >= price and s.attributes[attribute] < ATTRIBUTE_MAX then
			s.essence -= price
			s.attributes[attribute] += 1
			s.level = Store.SoulLevel(s.attributes)
			applied = true
		end
	end)
	if ok and not applied then
		return false, "Level refused"
	end
	return ok, err
end

-- `credited` false (M2-03, creator 3 Dec: under a tenth of the damage) records the defeat, so progression moves,
-- but grants no remembrance, materials or Essence. The remembrance can still come from a later credited victory.
-- helped: they fought beside the one whose win it is (Anselm's lake, without his relic). Paid once, marked in world.story; no win and no
-- remembrance. A win of their own later brings both, but not the same pay again.
function Store.RecordBossDefeat(self: Engine, id: number, bossId: string, essence: number, credited: boolean?, helped: boolean?): (boolean, string?, { essence: number, materials: { [string]: number }, owed: boolean }?)
	if not identifier(bossId) or not integer(essence, 0, MAX_SAFE_INTEGER) then
		return false, "Invalid boss record", nil
	end
	local paid
	local ok, err = self:Transaction(id, function(p)
		paid = { essence = 0, materials = {}, owed = false }
		local souls = p.souls
		local bosses = souls.world.bosses
		local unpaidBosses = souls.world.unpaidBosses
		local alreadyDefeated = bosses[bossId] == true
		local owed = unpaidBosses[bossId] == true
		local count = 0
		for _ in bosses do
			count += 1
		end
		local firstDefeat = not alreadyDefeated and count < MAX_WORLD_ENTRIES
		local win, mark = not helped or alreadyDefeated, "Helped" .. bossId
		souls.world.story = souls.world.story or {}
		local story = souls.world.story :: { [string]: boolean }
		if firstDefeat and win then
			bosses[bossId] = true
		end
		if credited == false then
			if firstDefeat and win and not owed then
				local unpaidCount = 0
				for _ in unpaidBosses do
					unpaidCount += 1
				end
				if unpaidCount < MAX_WORLD_ENTRIES then
					unpaidBosses[bossId] = true
				end
			end
			return
		end

		if win then Arsenal.award(souls.inventory, bossId) end
		local function pay()
			local gems = { "CrimsonFireGem", "CelestialLightningGem", "AbyssalVoidGem" }
			local otherBosses = if alreadyDefeated then count - 1 else count
			local gem = gems[(otherBosses % #gems) + 1]
			local grants = { SpiritIronOre = 8, StarfallShard = 4, DragoniteCore = 2, [gem] = 1 }
			local materials = p.inventory.Materials
			for material, quantity in grants do
				materials[material] = (materials[material] or 0) + quantity
			end
			local banked = math.min(MAX_SAFE_INTEGER - souls.essence, essence)
			souls.essence += banked
			paid = { essence = banked, materials = grants, owed = owed }
		end
		if firstDefeat or owed then
			if not story[mark] then pay() end
			if win then unpaidBosses[bossId] = nil else story[mark] = true end
		end
	end)
	return ok, err, if ok then paid else nil
end

-- Optional foes (the Hollow-Bell Warden): the first defeat sets world.minibosses[flag] and banks
-- `essence`; a gourd charge comes with it when `elixirCapacity` and the gourd is below its cap.
-- Kept apart from RecordBossDefeat so no sovereign flag, arsenal award or ending count moves.
-- Returns whether this call claimed the reward (false on every later defeat).
function Store.RecordMinibossDefeat(self: Engine, id: number, flag: string, essence: number, elixirCapacity: boolean): (boolean, string?, boolean)
	if not identifier(flag) or not integer(essence, 0, MAX_SAFE_INTEGER) then
		return false, "Invalid miniboss record", false
	end
	local claimed = false
	local ok, err = self:Transaction(id, function(p)
		local world = p.souls.world
		world.minibosses = world.minibosses or {}
		local flags = world.minibosses :: { [string]: boolean }
		local count = 0
		for _ in flags do
			count += 1
		end
		if flags[flag] or count >= MAX_WORLD_ENTRIES then
			return
		end
		flags[flag] = true
		p.souls.essence = math.min(MAX_SAFE_INTEGER, p.souls.essence + essence)
		if elixirCapacity then increaseElixirCapacity(p) end
		claimed = true
	end)
	return ok, err, ok and claimed
end

-- Returns whether this call added the discovery and its optional first-read reward.
function Store.RecordDiscovery(self: Engine, id: number, discovery: string, essence: number?): (boolean, string?, boolean)
	local reward = essence or 0
	if not identifier(discovery) or not integer(reward, 0, MAX_SAFE_INTEGER) then
		return false, "Invalid discovery", false
	end
	local recorded = false
	local ok, err = self:Transaction(id, function(p)
		local world = p.souls.world
		world.discoveries = world.discoveries or {}
		local found = world.discoveries :: { [string]: boolean }
		local count = 0
		for _ in found do
			count += 1
		end
		recorded = false
		if count >= MAX_WORLD_ENTRIES then
			return
		end
		-- The tablet rule takes its flag set through LoreEntries. Give it the existing world discovery set.
		local reading = { inventory = { LoreEntries = found }, qiEssence = p.qiEssence }
		recorded = Progression.discover(reading, discovery, reward)
		p.qiEssence = reading.qiEssence
	end)
	return ok, err, ok and recorded
end

function Store.UnlockWeapon(self: Engine, id: number, weapon: string): (boolean, string?)
	if not WEAPON_SET[weapon] then
		return false, "Unknown weapon"
	end
	return self:Transaction(id, function(p)
		p.souls.inventory.weapons[weapon] = true
	end)
end

-- World relics teach spells (the Fallen Abbot's beads teach the Sutra). Validate rejects ids the spell schema does not know.
function Store.UnlockSpell(self: Engine, id: number, spell: string): (boolean, string?)
	return self:Transaction(id, function(p)
		p.souls.inventory.spells[spell] = true
	end)
end

-- Blacksmith: spends banked essence to raise one weapon's reinforcement by a level.
-- Returns the new level on success.
function Store.ReinforceWeapon(self: Engine, id: number, weapon: string): (boolean, string?, number)
	if not WEAPON_SET[weapon] then
		return false, "Unknown weapon", 0
	end
 local reached=0
 local ok,err=self:Transaction(id,function(p: any)
  Progression.upgrade(p,weapon);reached=p.inventory.Weapons[weapon].Level
 end)
 return ok,err,reached
end

function Store.EquipLoadout(self: Engine, id: number, mainhand: string, offhand: string): (boolean, string?)
	local souls = self:Souls(id)
	if not souls then
		return false, "Profile session unavailable"
	end
	local weapons = souls.inventory.weapons
	if not weapons[mainhand] or (offhand ~= "None" and not weapons[offhand]) then
		return false, "Weapon is locked"
	end
	return self:Transaction(id, function(p)
		local inventory = p.souls.inventory
		if inventory.weapons[mainhand] and (offhand == "None" or inventory.weapons[offhand]) then
			inventory.mainhand = mainhand
			inventory.offhand = offhand
		end
	end)
end

return Store
