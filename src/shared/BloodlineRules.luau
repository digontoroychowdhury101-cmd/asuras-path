--!strict
-- ModuleScript: ReplicatedStorage/AsurasPath/Shared/BloodlineRules
-- Bloodline rolls, looks only (creator, 19 Dec 2026: customisations people would like; never power, GEN-27). A
-- bloodline changes how a fighter looks (a body mark, a weapon trail, one effect woken by a set move), never a number.
-- Pure and engine-free: the table, the saved state, the odds shown before a roll, the roll with its pity counts, and
-- earned tokens. The server decides and saves a roll (BloodlineService) before any client sees it.
--
-- OFF by default (Config.Enabled). No Robux product, pass or prompt exists; one waits on the creator's typed yes.
-- Every name is a DRAFT placeholder, not canon. The art itself belongs to styl-vfx and the model chats.
local Rules = {}

Rules.Config = {
	Enabled = false,
	-- Chance the free first roll lands a bloodline at all (the interview said "a low chance to start with one";
	-- the orchestrator chose everyone for now). Below 1, the rest start Unmarked.
	StartChance = 1.0,
	RarePity = 15, -- the 15th roll since a Rare-or-better is one
	LegendaryPity = 80, -- the 80th roll since a Legendary is one
	MaxTokens = 99, -- a storage bound, not a design cap
}

export type Rarity = "Common" | "Uncommon" | "Rare" | "Legendary"
Rules.Rarities = table.freeze({ "Common", "Uncommon", "Rare", "Legendary" } :: { Rarity })
Rules.Chance = table.freeze({ Common = 70, Uncommon = 24, Rare = 5, Legendary = 1 } :: { [Rarity]: number })

-- Attach: the R15 parts the body look sits on. Trigger: the move that wakes its effect. Proposal and mock sheet:
-- Downloads/combat_bloodline_looks_2026-12-19 (19 Dec).
export type Trigger = "Deflect" | "Dash" | "Heavy" | "Cast" | "QiFull" | "Finisher"
export type Bloodline = { Name: string, Rarity: Rarity, Attach: { string }, Trigger: Trigger, Draft: boolean }
Rules.Bloodlines = table.freeze({
	Ironvein = { Name = "Ironvein (draft)", Rarity = "Common", Attach = { "LeftLowerArm", "RightLowerArm" }, Trigger = "Deflect", Draft = true },
	Stillbreath = { Name = "Stillbreath (draft)", Rarity = "Common", Attach = { "Head", "LowerTorso" }, Trigger = "Dash", Draft = true },
	Stonebrow = { Name = "Stonebrow (draft)", Rarity = "Common", Attach = { "Head", "RightHand" }, Trigger = "Heavy", Draft = true },
	Ashpalm = { Name = "Ashpalm (draft)", Rarity = "Common", Attach = { "LeftHand", "RightHand" }, Trigger = "Cast", Draft = true },

	Mournbell = { Name = "Mournbell (draft)", Rarity = "Uncommon", Attach = { "LowerTorso" }, Trigger = "Deflect", Draft = true },
	Reedstep = { Name = "Reedstep (draft)", Rarity = "Uncommon", Attach = { "LowerTorso" }, Trigger = "Dash", Draft = true },
	Lanternkin = { Name = "Lanternkin (draft)", Rarity = "Uncommon", Attach = { "UpperTorso", "Head" }, Trigger = "QiFull", Draft = true },

	Cairnborn = { Name = "Cairnborn (draft)", Rarity = "Rare", Attach = { "LeftUpperArm" }, Trigger = "Finisher", Draft = true },
	Thornwake = { Name = "Thornwake (draft)", Rarity = "Rare", Attach = { "LeftUpperArm", "RightUpperArm" }, Trigger = "Finisher", Draft = true },

	Stormcrowned = { Name = "Stormcrowned (draft)", Rarity = "Legendary", Attach = { "Head", "UpperTorso" }, Trigger = "Finisher", Draft = true },
	Bellsworn = { Name = "Bellsworn (draft)", Rarity = "Legendary", Attach = { "UpperTorso" }, Trigger = "Finisher", Draft = true },
} :: { [string]: Bloodline })

-- Earned reroll tokens: each source pays once per save. Sovereign first kills (the Twins count as two souls) and the
-- four named underlings.
Rules.Sources = table.freeze({
	Boss_GrandmasterShen = 1, Boss_VenerableBaize = 1, Boss_SlumberingTitan = 1, Boss_SovereignWu = 1,
	Boss_TwinSentinels = 2, Boss_AzureWyrm = 1,
	Miniboss_HollowBellWarden = 1, Miniboss_GraveRobberCaptain = 1, Miniboss_TollCaptain = 1, Miniboss_DeserterQuartermaster = 1,
} :: { [string]: number })

export type Track = { Active: string?, Owned: { [string]: boolean }, Tokens: number, RarePity: number, LegendaryPity: number, Serial: number, Last: string? }
export type State = { Rolled: boolean, Blood: Track, Grants: { [string]: boolean } }
export type OddsRow = { Rarity: string, Chance: number, Each: number, Ids: { string } }

local UNMARKED = "Unmarked"
Rules.Unmarked = UNMARKED

-- Ids of one rarity the player does not own yet, sorted so a draw maps to the same id on every server. A roll never
-- lands an owned bloodline: every roll, a bought one included, must give something new (Roblox paid random items).
local function idsOf(state: State, rarity: string): { string }
	local ids = {}
	for id, entry in Rules.Bloodlines do
		if entry.Rarity == rarity and not state.Blood.Owned[id] then
			table.insert(ids, id)
		end
	end
	table.sort(ids)
	return ids
end

function Rules.default(): State
	return { Rolled = false, Blood = { Active = nil, Owned = {}, Tokens = 0, RarePity = 0, LegendaryPity = 0, Serial = 0, Last = nil }, Grants = {} }
end

-- The weights of the next roll, in percent before rounding, over the rarities with something left to win, with the
-- pity counts applied. Empty when the player owns every bloodline.
local function weights(state: State): { [string]: number }
	local t, c = state.Blood, Rules.Config
	local left: { [string]: number } = {}
	for _, rarity in Rules.Rarities do
		if #idsOf(state, rarity) > 0 then
			left[rarity] = Rules.Chance[rarity]
		end
	end
	if t.LegendaryPity + 1 >= c.LegendaryPity and left.Legendary then
		return { Legendary = 100 }
	end
	-- A Legendary pity with every Legendary owned still owes a Rare-or-better.
	if (t.RarePity + 1 >= c.RarePity or t.LegendaryPity + 1 >= c.LegendaryPity) and (left.Rare or left.Legendary) then
		local sum = (left.Rare or 0) + (left.Legendary or 0)
		return { Rare = if left.Rare then 100 * left.Rare / sum else nil, Legendary = if left.Legendary then 100 * left.Legendary / sum else nil } :: any
	end
	return left
end

-- What the roll screen shows before the next roll: every outcome with its chance in percent (two decimals, summing to
-- exactly 100), and each id's own chance. Pity, the starting chance and owned bloodlines are already in these numbers.
function Rules.odds(state: State): { OddsRow }
	local w = weights(state)
	local marked = if not state.Rolled then math.clamp(Rules.Config.StartChance, 0, 1) else 1
	local sum = 0
	for _, weight in w do
		sum += weight
	end
	local rows: { OddsRow } = {}
	for _, rarity in Rules.Rarities do
		if w[rarity] and marked > 0 then
			table.insert(rows, { Rarity = rarity, Chance = 100 * w[rarity] / sum * marked, Each = 0, Ids = idsOf(state, rarity) })
		end
	end
	if marked < 1 then
		table.insert(rows, { Rarity = UNMARKED, Chance = (1 - marked) * 100, Each = 0, Ids = {} })
	end
	if #rows == 0 then
		return rows -- every bloodline owned: nothing to roll for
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
-- lands the same result). `serial` is the client's count of its own rolls plus one: the same serial again replays the
-- saved result and spends nothing; any other is refused. Mutates `state` only when it returns "Rolled".
function Rules.roll(state: State, serial: number, draws: { number }): (string, string?)
	local t = state.Blood
	if serial == t.Serial and t.Last ~= nil then
		return "Duplicate", t.Last
	end
	if serial ~= t.Serial + 1 then
		return "Stale", nil
	end
	local free = not state.Rolled
	if not free and t.Tokens <= 0 then
		return "NoToken", nil
	end
	local w = weights(state)
	if next(w) == nil then
		return "AllOwned", nil -- nothing new to win, so no token is spent
	end
	local result: string
	if free and draws[3] >= math.clamp(Rules.Config.StartChance, 0, 1) then
		result = UNMARKED
	else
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
		local ids = idsOf(state, pick)
		result = ids[math.min(#ids, 1 + math.floor(draws[2] * #ids))]
		local rarity = Rules.Bloodlines[result].Rarity
		t.RarePity = if rarity == "Rare" or rarity == "Legendary" then 0 else t.RarePity + 1
		t.LegendaryPity = if rarity == "Legendary" then 0 else t.LegendaryPity + 1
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
	state.Blood.Tokens = math.min(state.Blood.Tokens + pay, Rules.Config.MaxTokens)
	return true
end

-- Wears an owned bloodline again (every bloodline rolled stays owned; the shrine's job, no shrine UI yet).
function Rules.switch(state: State, id: string): boolean
	if not state.Blood.Owned[id] then
		return false
	end
	state.Blood.Active = id
	return true
end

-- Save shape checks: strict validate, and a migration that never loses tokens or owned entries it can read.
local function count(value: any, low: number, high: number): boolean
	return type(value) == "number" and value == value and value % 1 == 0 and value >= low and value <= high
end
local function validTrack(t: any): boolean
	if type(t) ~= "table" or type(t.Owned) ~= "table" then
		return false
	end
	local known = Rules.Bloodlines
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
	if not validTrack(state.Blood) then
		return false, "Invalid bloodline track"
	end
	return true, nil
end

-- Older records (16-18 Dec, never switched on) also held a separate Look track; it is dropped, Blood kept.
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
	local saved, t = raw.Blood, state.Blood
	if type(saved) == "table" then
		local known = Rules.Bloodlines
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
	return state
end

return Rules
