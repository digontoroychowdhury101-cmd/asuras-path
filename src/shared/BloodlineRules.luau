--!strict
-- ModuleScript: ReplicatedStorage/AsurasPath/Shared/BloodlineRules
-- Bloodline rolls (docs/design/BLOODLINE_ROLLS_DRAFT.md, route B by the orchestrator on 16 Dec 2026; the creator's
-- final word is still open). Pure and engine-free: the tables, the saved state, the odds shown before a roll, the
-- roll with its pity counts, earned tokens, and the stat tilt that duels never see. The server decides and saves a
-- roll (BloodlineService) before any client sees it.
--
-- OFF by default (Config.Enabled). Nothing here is sold: the bloodline roll is never sold, and no Robux product,
-- pass or prompt exists for the look roll either. Every name and gift below is a DRAFT placeholder, not canon.
local Rules = {}

Rules.Config = {
	Enabled = false,
	-- Chance the free first roll lands a bloodline at all (the interview said "a low chance to start with one";
	-- the orchestrator chose everyone for now). Below 1, the rest start Unmarked.
	StartChance = 1.0,
	-- "Kept": every bloodline rolled stays owned, the newest is worn, and a shrine may switch back (no shrine UI yet).
	-- "Replace": a reroll replaces the old one.
	RerollRule = "Kept" :: "Kept" | "Replace",
	RarePity = 15, -- the 15th roll since a Rare-or-better is one
	LegendaryPity = 80, -- the 80th roll since a Legendary is one
	MaxTokens = 99, -- a storage bound, not a design cap (the hold limit is still an open question)
	-- Every bloodline's total strength: tilt plus its gift's share. Rare ones differ in kind, not in size.
	PowerBand = { Min = 0.05, Max = 0.07 },
}

export type Rarity = "Common" | "Uncommon" | "Rare" | "Legendary"
Rules.Rarities = table.freeze({ "Common", "Uncommon", "Rare", "Legendary" } :: { Rarity })
Rules.Chance = table.freeze({ Common = 70, Uncommon = 24, Rare = 5, Legendary = 1 } :: { [Rarity]: number })
-- What a gift is worth inside the band, by rarity: the rarer, the more of the band is its gift and the less its tilt.
local GIFT = { Common = 0, Uncommon = 0.02, Rare = 0.03, Legendary = 0.04 }

-- Stat tilts are fractions of the stat (0.06 = +6%). Gifts are draft text, not built.
export type Bloodline = { Name: string, Rarity: Rarity, Tilt: { [string]: number }, Gift: string?, Land: string?, Draft: boolean }
Rules.Bloodlines = table.freeze({
	-- Commons: a clear lean, no gift.
	Ironvein = { Name = "Ironvein (draft)", Rarity = "Common", Tilt = { MaxHP = 0.06 }, Draft = true },
	Stillbreath = { Name = "Stillbreath (draft)", Rarity = "Common", Tilt = { MaxStamina = 0.06 }, Draft = true },
	Stonebrow = { Name = "Stonebrow (draft)", Rarity = "Common", Tilt = { PostureCapacity = 0.06 }, Draft = true },
	Ashpalm = { Name = "Ashpalm (draft)", Rarity = "Common", Tilt = { SpellScale = 0.06 }, Draft = true },
	-- Uncommons: the lean plus a quiet passive.
	Mournbell = { Name = "Mournbell (draft)", Rarity = "Uncommon", Tilt = { StrengthScale = 0.04 }, Gift = "Draft: a short rally after a perfect deflect", Draft = true },
	Reedstep = { Name = "Reedstep (draft)", Rarity = "Uncommon", Tilt = { DexterityScale = 0.04 }, Gift = "Draft: a dash costs a little less stamina", Draft = true },
	Lanternkin = { Name = "Lanternkin (draft)", Rarity = "Uncommon", Tilt = { MaxQi = 0.04 }, Gift = "Draft: Qi returns faster at rest", Draft = true },
	-- Rares: their own move and mark.
	Cairnborn = { Name = "Cairnborn (draft)", Rarity = "Rare", Tilt = { MaxHP = 0.03 }, Gift = "Draft: an active stone-skin brace", Land = "SlumberingTitan", Draft = true },
	Thornwake = { Name = "Thornwake (draft)", Rarity = "Rare", Tilt = { StrengthScale = 0.03 }, Gift = "Draft: an active rooted lunge", Land = "VenerableBaize", Draft = true },
	-- Legendaries: own ability, aura and voice, tied to a sovereign's land.
	Stormcrowned = { Name = "Stormcrowned (draft)", Rarity = "Legendary", Tilt = { SpellScale = 0.02 }, Gift = "Draft: a thunder ability", Land = "AzureWyrm", Draft = true },
	Bellsworn = { Name = "Bellsworn (draft)", Rarity = "Legendary", Tilt = { PostureCapacity = 0.02 }, Gift = "Draft: a bell-toll ability", Land = "GrandmasterShen", Draft = true },
} :: { [string]: Bloodline })

-- Looks: no power at all. The look roll has its own token and its own pity count.
export type Look = { Name: string, Rarity: Rarity, Draft: boolean }
Rules.Looks = table.freeze({
	EmberThread = { Name = "Ember thread (draft)", Rarity = "Common", Draft = true },
	AshVeil = { Name = "Ash veil (draft)", Rarity = "Common", Draft = true },
	DuskCrest = { Name = "Dusk crest (draft)", Rarity = "Common", Draft = true },
	PaleEyes = { Name = "Pale eyes (draft)", Rarity = "Common", Draft = true },
	BronzeHalo = { Name = "Bronze halo (draft)", Rarity = "Uncommon", Draft = true },
	MoonCrest = { Name = "Moon crest (draft)", Rarity = "Uncommon", Draft = true },
	MistMantle = { Name = "Mist mantle (draft)", Rarity = "Uncommon", Draft = true },
	StormEyes = { Name = "Storm eyes (draft)", Rarity = "Rare", Draft = true },
	BloodMoonAura = { Name = "Blood moon aura (draft)", Rarity = "Rare", Draft = true },
	StarlessAura = { Name = "Starless aura (draft)", Rarity = "Legendary", Draft = true },
	UnrungCrest = { Name = "Unrung crest (draft)", Rarity = "Legendary", Draft = true },
} :: { [string]: Look })

-- Earned tokens: each source pays once per save. Sovereign first kills (the Twins count as two souls) pay both kinds;
-- the four named underlings pay a bloodline token.
Rules.Sources = table.freeze({
	Boss_GrandmasterShen = { Blood = 1, Look = 1 }, Boss_VenerableBaize = { Blood = 1, Look = 1 },
	Boss_SlumberingTitan = { Blood = 1, Look = 1 }, Boss_SovereignWu = { Blood = 1, Look = 1 },
	Boss_TwinSentinels = { Blood = 2, Look = 2 }, Boss_AzureWyrm = { Blood = 1, Look = 1 },
	Miniboss_HollowBellWarden = { Blood = 1 }, Miniboss_GraveRobberCaptain = { Blood = 1 },
	Miniboss_TollCaptain = { Blood = 1 }, Miniboss_DeserterQuartermaster = { Blood = 1 },
} :: { [string]: { Blood: number?, Look: number? } })

export type Kind = "Blood" | "Look"
export type Track = { Active: string?, Owned: { [string]: boolean }, Tokens: number, RarePity: number, LegendaryPity: number, Serial: number, Last: string? }
export type State = { Rolled: boolean, Blood: Track, Look: Track, Grants: { [string]: boolean } }
export type OddsRow = { Rarity: string, Chance: number, Each: number, Ids: { string } }

local UNMARKED = "Unmarked"
Rules.Unmarked = UNMARKED

local function table_(kind: Kind): { [string]: any }
	return if kind == "Blood" then Rules.Bloodlines else Rules.Looks
end

-- Ids of one rarity, sorted so a draw maps to the same id on every server.
local function idsOf(kind: Kind, rarity: string): { string }
	local ids = {}
	for id, entry in table_(kind) do
		if entry.Rarity == rarity then
			table.insert(ids, id)
		end
	end
	table.sort(ids)
	return ids
end

local function track(): Track
	return { Active = nil, Owned = {}, Tokens = 0, RarePity = 0, LegendaryPity = 0, Serial = 0, Last = nil }
end

function Rules.default(): State
	return { Rolled = false, Blood = track(), Look = track(), Grants = {} }
end

-- The weights of the next roll of `kind`, in percent before rounding, with the pity counts applied.
local function weights(state: State, kind: Kind): { [string]: number }
	local t = state[kind]
	local c = Rules.Config
	if t.LegendaryPity + 1 >= c.LegendaryPity then
		return { Legendary = 100 }
	end
	if t.RarePity + 1 >= c.RarePity then
		local rare, legendary = Rules.Chance.Rare, Rules.Chance.Legendary
		return { Rare = 100 * rare / (rare + legendary), Legendary = 100 * legendary / (rare + legendary) }
	end
	return { Common = Rules.Chance.Common, Uncommon = Rules.Chance.Uncommon, Rare = Rules.Chance.Rare, Legendary = Rules.Chance.Legendary }
end

local function first(state: State, kind: Kind): boolean
	return kind == "Blood" and not state.Rolled
end

-- What the roll screen shows before the next roll: every outcome with its chance in percent (two decimals, summing to
-- exactly 100), and each id's own chance. Pity and the starting chance are already in these numbers.
function Rules.odds(state: State, kind: Kind): { OddsRow }
	local w = weights(state, kind)
	local marked = if first(state, kind) then math.clamp(Rules.Config.StartChance, 0, 1) else 1
	local rows: { OddsRow } = {}
	for _, rarity in Rules.Rarities do
		if w[rarity] and w[rarity] > 0 and marked > 0 then
			local ids = idsOf(kind, rarity)
			table.insert(rows, { Rarity = rarity, Chance = w[rarity] * marked, Each = 0, Ids = ids })
		end
	end
	if marked < 1 then
		table.insert(rows, { Rarity = UNMARKED, Chance = (1 - marked) * 100, Each = 0, Ids = {} })
	end
	-- Round to hundredths and hand the rounding remainder to the largest row, so the shown total is exactly 100.
	local total, largest = 0, rows[1]
	for _, row in rows do
		row.Chance = math.floor(row.Chance * 100 + 0.5) / 100
		total += math.floor(row.Chance * 100 + 0.5)
		if row.Chance > largest.Chance then
			largest = row
		end
	end
	largest.Chance = (math.floor(largest.Chance * 100 + 0.5) + (10000 - total)) / 100
	for _, row in rows do
		row.Each = if #row.Ids > 0 then math.floor(row.Chance / #row.Ids * 100 + 0.5) / 100 else row.Chance
	end
	return rows
end

-- One roll, decided from `draws` (three numbers in [0, 1) drawn before the save transaction, so a retried transaction
-- lands the same result). `serial` is the client's count of its own rolls of this kind plus one: the same serial again
-- replays the saved result and spends nothing; any other is refused. Mutates `state` only when it returns "Rolled".
function Rules.roll(state: State, kind: Kind, serial: number, draws: { number }): (string, string?)
	local t = state[kind]
	if serial == t.Serial and t.Last ~= nil then
		return "Duplicate", t.Last
	end
	if serial ~= t.Serial + 1 then
		return "Stale", nil
	end
	local free = first(state, kind)
	if not free and t.Tokens <= 0 then
		return "NoToken", nil
	end
	local result: string
	if free and draws[3] >= math.clamp(Rules.Config.StartChance, 0, 1) then
		result = UNMARKED
	else
		local w = weights(state, kind)
		local sum = 0
		for _, rarity in Rules.Rarities do
			sum += w[rarity] or 0
		end
		local pick, at = "Common", draws[1] * sum
		for _, rarity in Rules.Rarities do
			local weight = w[rarity] or 0
			if weight > 0 then
				pick = rarity
				if at < weight then
					break
				end
				at -= weight
			end
		end
		local ids = idsOf(kind, pick)
		result = ids[math.min(#ids, 1 + math.floor(draws[2] * #ids))]
		local rarity = table_(kind)[result].Rarity
		t.RarePity = if rarity == "Rare" or rarity == "Legendary" then 0 else t.RarePity + 1
		t.LegendaryPity = if rarity == "Legendary" then 0 else t.LegendaryPity + 1
		if kind == "Blood" and Rules.Config.RerollRule == "Replace" then
			t.Owned = {}
		end
		t.Owned[result] = true
		t.Active = result
	end
	if free then
		state.Rolled = true
	else
		t.Tokens -= 1
	end
	t.Serial += 1
	t.Last = result
	return "Rolled", result
end

-- Pays a source's tokens once. Returns whether it paid.
function Rules.grant(state: State, source: string): boolean
	local pay = Rules.Sources[source]
	if not pay or state.Grants[source] then
		return false
	end
	state.Grants[source] = true
	for _, kind in { "Blood", "Look" } :: { Kind } do
		local amount = (pay :: any)[kind]
		if amount then
			state[kind].Tokens = math.min(state[kind].Tokens + amount, Rules.Config.MaxTokens)
		end
	end
	return true
end

-- Wears an owned bloodline or look again (the shrine's job under the "Kept" rule).
function Rules.switch(state: State, kind: Kind, id: string): boolean
	local t = state[kind]
	if not t.Owned[id] or (kind == "Blood" and Rules.Config.RerollRule ~= "Kept") then
		return false
	end
	t.Active = id
	return true
end

-- A bloodline's total strength inside the band: its tilts plus its gift's share.
function Rules.power(id: string): number
	local entry = Rules.Bloodlines[id]
	local total = GIFT[entry.Rarity]
	for _, amount in entry.Tilt do
		total += amount
	end
	return total
end

-- The stats a fighter fights with. Duels (ranked or casual, the Colosseum included) never see a bloodline, and
-- nothing changes while the switch is off. Returns `stats` itself when untouched.
function Rules.apply(stats: { [string]: any }, state: State?, inDuel: boolean): { [string]: any }
	local id = if state then state.Blood.Active else nil
	local entry = if id then Rules.Bloodlines[id] else nil
	if not Rules.Config.Enabled or inDuel or not entry then
		return stats
	end
	local out = table.clone(stats)
	for stat, amount in entry.Tilt do
		if type(out[stat]) == "number" then
			out[stat] *= 1 + amount
		end
	end
	return out
end

-- Save shape checks: strict validate, and a migration that never loses tokens or owned entries it can read.
local function count(value: any, low: number, high: number): boolean
	return type(value) == "number" and value == value and value % 1 == 0 and value >= low and value <= high
end
local function validTrack(t: any, kind: Kind): boolean
	if type(t) ~= "table" or type(t.Owned) ~= "table" then
		return false
	end
	local known = table_(kind)
	for id, owned in t.Owned do
		if known[id] == nil or owned ~= true then
			return false
		end
	end
	return (t.Active == nil or (t.Active ~= UNMARKED and t.Owned[t.Active] == true))
		and count(t.Tokens, 0, Rules.Config.MaxTokens) and count(t.RarePity, 0, 1e6) and count(t.LegendaryPity, 0, 1e6)
		and count(t.Serial, 0, 9007199254740991) and (t.Last == nil or t.Last == UNMARKED or known[t.Last] ~= nil)
end

function Rules.validate(state: any): (boolean, string?)
	if type(state) ~= "table" or type(state.Rolled) ~= "boolean" or type(state.Grants) ~= "table" then
		return false, "Invalid bloodline record"
	end
	for source, paid in state.Grants do
		if Rules.Sources[source] == nil or paid ~= true then
			return false, "Invalid bloodline grant"
		end
	end
	if not validTrack(state.Blood, "Blood") or not validTrack(state.Look, "Look") then
		return false, "Invalid bloodline track"
	end
	return true, nil
end

function Rules.migrate(raw: any): State
	local state = Rules.default()
	if type(raw) ~= "table" then
		return state
	end
	state.Rolled = raw.Rolled == true
	if type(raw.Grants) == "table" then
		for source, paid in raw.Grants do
			if Rules.Sources[source] and paid == true then
				state.Grants[source] = true
			end
		end
	end
	for _, kind in { "Blood", "Look" } :: { Kind } do
		local saved, t = raw[kind], state[kind]
		if type(saved) == "table" then
			local known = table_(kind)
			if type(saved.Owned) == "table" then
				for id, owned in saved.Owned do
					if known[id] and owned == true then
						t.Owned[id] = true
					end
				end
			end
			t.Active = if type(saved.Active) == "string" and t.Owned[saved.Active] then saved.Active else nil
			t.Tokens = if count(saved.Tokens, 0, Rules.Config.MaxTokens) then saved.Tokens else 0
			t.RarePity = if count(saved.RarePity, 0, 1e6) then saved.RarePity else 0
			t.LegendaryPity = if count(saved.LegendaryPity, 0, 1e6) then saved.LegendaryPity else 0
			t.Serial = if count(saved.Serial, 0, 9007199254740991) then saved.Serial else 0
			t.Last = if saved.Last == UNMARKED or (type(saved.Last) == "string" and known[saved.Last]) then saved.Last else nil
		end
	end
	return state
end

return Rules
