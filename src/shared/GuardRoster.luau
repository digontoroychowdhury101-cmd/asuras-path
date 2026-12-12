--!strict
-- ModuleScript: ReplicatedStorage/AsurasPath/Shared/GuardRoster
-- Mini-bosses ("guards", expansion DESIGN.md section 2): the planned roster and the knot rules they share.
-- Engine-free, so the server, the client and the local Luau runner read the same rows and rules.
-- A guard is built as a WorldDefinitions.Mobs row with Knots = 2 and a placement in Overworld.Minibosses;
-- its row here then moves from Planned to Built (tools/test_guard_roster.luau holds the two in step).

export type Status = "Built" | "Planned"
export type Guard = {
	Id: string, -- the foe's WorldDefinitions.Mobs id once built; never changes
	Description: string, -- working description from DESIGN.md 2.3; display names come with each guard's card
	Region: string, -- an Overworld.Regions id (Vesperhold stands inside Snowfields)
	Site: string,
	Archetype: string, -- a key of GuardRoster.Archetypes
	Lesson: string, -- a key of GuardRoster.Lessons, unused by any other guard in the region (EX-02)
	Flag: string, -- world.minibosses flag of the one-time reward
	Status: Status,
	Lore: string,
}

-- The current state of one guard's knots. Count comes from its row; Opened marks a spent quiet opener.
export type Knots = { Count: number, Left: number, Opened: boolean }

type WeaponMeshEntry = { Kind: string, Asset: string }

-- The CombatRules fighter fields the knot rules write.
type Body = {
	State: string,
	StateEnd: number,
	KOProtected: boolean,
	PendingKO: boolean,
	ActiveHP: number,
	MaxHP: number,
	RecoverableHP: number,
	PermanentDeficit: number,
	Posture: number,
}

local GuardRoster = {}

-- Each mesh draws over its kind's stock part, so reach still comes from the kind.
GuardRoster.WeaponMeshes = table.freeze({
	GraveRobberCaptain = { Kind = "Guandao", Asset = "AsuraWeapon_GraveRobberPickStaff" },
	TollCaptain = { Kind = "Guandao", Asset = "AsuraWeapon_TollPole" },
	DeserterQuartermaster = { Kind = "Jian", Asset = "AsuraWeapon_QuartermasterBlade" },
} :: { [string]: WeaponMeshEntry })

-- The server publishes a guard's remaining knots on its model under this attribute; the UI only draws it.
GuardRoster.KnotAttribute = "KnotsLeft"
-- The quiet opener is a strike from close by: the longest melee reach is 12.5 studs (WeaponSchema).
GuardRoster.OpenerReach = 14

-- DESIGN.md 2.2: the shape of a fight.
GuardRoster.Archetypes = table.freeze({
	VowKeeper = "A lone duelist still keeping its vow: deflect timing",
	Brute = "A big body that grabs and sweeps: jump or dodge",
	CaptainAndCrew = "Two or three of the crew first, then the captain",
	Pair = "Two sworn foes at once: keep both in view",
	Hunter = "Thrown or ranged attacks: close the distance",
	Beast = "Lunges: keep your spacing",
} :: { [string]: string })

-- Defaults for future perilous moves. An authored attack can choose a different answer.
GuardRoster.ArchetypeAnswers = table.freeze({
	VowKeeper = "Deflect",
	Brute = "Dodge",
	CaptainAndCrew = "Deflect",
	Pair = "Deflect",
	Hunter = "Dodge",
	Beast = "Dodge",
} :: { [string]: string })

-- EX-02: the one counter each guard tests.
GuardRoster.Lessons = table.freeze({
	Thrust = "A perilous thrust: deflect it",
	Sweep = "A low sweep: jump or dodge it",
	Grab = "A grab: dodge it",
	Lunge = "A long lunge: step aside",
	FastString = "A fast string of strikes: deflect each in time",
	Shockwave = "A ringing blast: get clear",
	Thrown = "Thrown attacks: close the distance",
	Positioning = "Two foes together: keep both in view",
} :: { [string]: string })

local function guard(id: string, description: string, region: string, site: string, archetype: string, lesson: string, status: Status, lore: string): Guard
	local row: Guard = {
		Id = id, Description = description, Region = region, Site = site, Archetype = archetype,
		Lesson = lesson, Flag = id, Status = status, Lore = lore,
	}
	table.freeze(row :: any) -- rows are read-only at runtime; the type stays plain for callers
	return row
end

-- DESIGN.md 2.3, region by region. Each guard keeps two vows, and the player breaks them one at a time.
GuardRoster.Guards = table.freeze({
	-- The Bellwood
	guard("HollowBellWarden", "Hollow-Bell Warden", "Forest", "The Bell Graves", "Brute", "Shockwave", "Built",
		"Sworn to ring for every burial at the Bell Graves. It still strikes its cracked bell over graves no one visits."),
	guard("CrackedBellCaptain", "A cracked-bell captain", "Forest", "The Bell Terrace road", "CaptainAndCrew", "Thrust", "Planned",
		"Leads the Bell Wardens' road watch. Its bell split in the Splintering, and the watch still marches to the flat note."),
	guard("SwornGatekeeper", "A sworn gate-keeper", "Forest", "A Bellwood gatehouse", "VowKeeper", "FastString", "Planned",
		"Swore to open its gate for the abbot alone. Since the Feast it has opened it for no one."),
	-- Amberfall Ravine
	guard("BridgeSentinel", "A bridge sentinel", "GoldenRavine", "The Amberfall rope bridges", "VowKeeper", "Thrust", "Planned",
		"Holds the middle of a rope bridge for the Cliff Monastery. Its orders say no one crosses while the bells ring."),
	guard("CliffBellRinger", "A cliff-monastery bell-ringer", "GoldenRavine", "The Cliff Monastery belfry", "Hunter", "Thrown", "Planned",
		"Rings the Cliff Monastery's hours from the belfry ropes, and throws the spare clappers at anyone who climbs uninvited."),
	-- The Saltreach
	guard("GraveRobberCaptain", "Grave-robber captain", "AridBasin", "The Canyon Tomb forecourt", "CaptainAndCrew", "Sweep", "Built",
		"Runs a Salt Compact dig crew at the Canyon Tomb. Bell-bronze from old graves sells well in Qasr Melh."),
	guard("TollCaptain", "Salt-road toll captain", "AridBasin", "The Basin Cistern to Dune Ruin road", "CaptainAndCrew", "Thrust", "Built",
		"Guarded the Compact's caravans until the Compact stopped paying. Now it robs them and sells the ore back."),
	guard("CisternThiefMaster", "A cistern thief-master", "AridBasin", "The Qasr Melh cistern court", "Hunter", "Thrown", "Planned",
		"Runs the bazaar's thieves from the dry cistern. Most of what goes missing in Qasr Melh passes through its hands."),
	-- Frostmere Heads
	guard("OssuaryWarden", "An ossuary warden", "Snowfields", "The Frostmere ossuary", "VowKeeper", "FastString", "Planned",
		"Keeps the door of the Chapter's ossuary at Frostmere. Anyone who comes to ring the dead instead of burying them is turned away."),
	guard("FrozenFisher", "A frozen fisher", "Snowfields", "The Frostmere fishing huts", "Hunter", "Grab", "Planned",
		"Fishes the frozen lake through a single hole and hauls in whatever takes the hook."),
	guard("GraveRobberDigBoss", "A grave-robber dig boss", "Snowfields", "The Frostmere graves", "CaptainAndCrew", "Lunge", "Planned",
		"Bosses a Compact dig in the Frostmere graves. Its tally counts bowls and bells, and never the names."),
	-- Vesperhold, inside Frostmere Heads
	guard("CharnelKeeper", "A charnel keeper", "Snowfields", "The Vesperhold charnel house", "Brute", "Sweep", "Planned",
		"Stacks the bones in Vesperhold's charnel house and sweeps out anyone who does not belong among them."),
	guard("ChapterExile", "A Chapter exile", "Snowfields", "The Vesperhold precincts", "VowKeeper", "Thrust", "Planned",
		"Cast out of the Ossuary Chapter for ringing a bell over a grave. It keeps every other rule to the letter."),
	guard("GraveRobberCrew", "A grave-robber crew", "Snowfields", "The Vesperhold graves over graves", "Pair", "Positioning", "Planned",
		"Two diggers sworn to split every find. They work Vesperhold's graves over graves and never turn their backs on each other."),
	-- The Ashen Stair
	guard("ChainedRockBrute", "A chained-rock brute", "MountainAscent", "The chained rocks", "Brute", "Grab", "Planned",
		"Hauled chained rock up the Ashen Stair for the summit temple. The chain is still on its wrist."),
	guard("DeserterQuartermaster", "Quartermaster Seln", "MountainAscent", "The Pass Foot guard post on the Ashen Stair", "VowKeeper", "FastString", "Built",
		"Seln keeps the toll box at Pass Foot and counts each coin for a garrison that marched away."),
} :: { Guard })

local archetypeById: { [string]: string } = {}
for _, row in GuardRoster.Guards do
	archetypeById[row.Id] = row.Archetype
end

-- Returns the Archetype of the guard whose Id matches mobId, or nil for non-guard foes.
function GuardRoster.archetypeOf(mobId: string): string?
	return archetypeById[mobId]
end

-- A foe has one knot unless its row says more. One knot is the ordinary rule, so it gets no knot state.
function GuardRoster.newKnots(count: number?): Knots?
	if type(count) ~= "number" or count < 2 then
		return nil
	end
	local whole = math.floor(count)
	return { Count = whole, Left = whole, Opened = false }
end

-- A new fight (spawn, a walk home, a region reset): every knot back and the opener ready again.
-- While more than one knot is left the guard cannot fall: CombatRules stops its health at 1.
function GuardRoster.arm(knots: Knots, f: Body)
	knots.Left = knots.Count
	knots.Opened = false
	f.KOProtected = knots.Left > 1
end

-- A finish (or the quiet opener) takes one knot. With knots left the guard stands again whole, health full
-- and posture empty ("Rise"). The last knot's finish kills it ("Fall"); CombatRules ends the finish in a KO.
function GuardRoster.takeKnot(knots: Knots, f: Body): "Rise" | "Fall"
	knots.Left = math.max(knots.Left - 1, 0)
	if knots.Left == 0 then
		f.KOProtected = false
		f.ActiveHP = 0
		f.PendingKO = true
		return "Fall"
	end
	f.PermanentDeficit = 0
	f.RecoverableHP = 0
	f.ActiveHP = f.MaxHP
	f.Posture = 0
	f.PendingKO = false
	f.KOProtected = knots.Left > 1
	if f.State == "StanceBroken" then
		-- An opener that also broke the guard's stance must not leave it open to a finish: it stands again.
		f.State = "Idle"
		f.StateEnd = math.huge
	end
	return "Rise"
end

-- EX-03: a strike can open a fight quietly only if the guard has not seen the striker (idle, on patrol, or
-- alerted by a noise with no one sighted) and the striker stands within melee distance. An alerted guard
-- remembers only its latest target, so once it has sighted anyone (target ~= 0) no one gets the opener:
-- in co-op, a player it saw first and then lost to a second sighting has still been seen.
function GuardRoster.quiet(mode: string, target: number, striker: number, distance: number): boolean
	if distance > GuardRoster.OpenerReach then
		return false
	end
	local _ = striker -- kept in the signature: the server passes who struck, for the record
	return mode == "Idle" or mode == "Patrol" or (mode == "Alert" and target == 0)
end

-- A guard that has sighted anyone has been seen coming: the opener is spent for this fight. The server calls
-- this on every sighting, so a target that later clears (out of reach, untargetable) gives no one a fresh one.
function GuardRoster.sighted(knots: Knots)
	knots.Opened = true
end

-- The quiet opener takes one knot, once per fight, and never the last one.
function GuardRoster.opener(knots: Knots, f: Body, unseen: boolean): boolean
	if not unseen or knots.Opened or knots.Left < 2 then
		return false
	end
	knots.Opened = true
	GuardRoster.takeKnot(knots, f)
	return true
end

return table.freeze(GuardRoster)
