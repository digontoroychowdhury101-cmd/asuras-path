--!strict
-- ModuleScript: ReplicatedStorage/AsurasPath/Shared/SpellDodge
-- How a boss answers a spell he sees being cast. Off until Workspace.AsuraSpellDodge is true.
-- He is never made untouchable: his body really moves, or he sets his guard, and the spell strikes whatever is there when it lands.
local hasScript = pcall(function() return script.Parent end)
local Spells: any = if hasScript then require((script.Parent :: any).Parent.Simulation.SpellSchema) else require("../simulation/SpellSchema")
local Dodge = {}
export type Way = "Aside" | "Brace" | "Rise"
export type Seen = { Cast: any, Answers: boolean } -- the last cast he noticed, and whether he will answer it

Dodge.Sight = 0.35 -- seconds from the first of the cast until his body moves: a person's time to see, choose and move
Dodge.Notice = 0.1 -- he must be free and looking as it begins: one he finds already under way lands
Dodge.Chance = 0.5 -- the share of the casts he sees that he answers
Dodge.Rest = 5 -- seconds before he answers another: a cheap spell can draw it out of him
Dodge.View = math.cos(math.rad(70)) -- he sees what is within 70 degrees of where he looks
Dodge.Opening = 1 -- Skarn's rest on the ground: its first second is the player's, whatever is cast
Dodge.Lead = table.freeze({ Aside = 0.6, Brace = 0.6, Rise = 1.2 }) -- he moves so long before it lands, not at the start of a slow one
Dodge.Hold = 0.4 -- a raised guard stays up this long after the spell lands

-- A boss whose feet are planted, or behind the great shield, braces. Skarn takes to the air. Everybody else goes aside.
function Dodge.way(boss: string, planted: boolean, weapon: string): Way
	if boss == "AzureWyrm" then return "Rise" end
	return if planted or weapon == "IronBullMaul" then "Brace" else "Aside"
end

-- When a spell cast from `gap` studs away lands on him; nil: it does him no harm, or it cannot reach a body `bulk` studs thick.
function Dodge.lands(cast: any, gap: number, bulk: number): number?
	local s = Spells.get(cast.Id)
	if not s or s.Damage <= 0 or gap > s.Range + bulk then return nil end
	return cast.Release + (if s.Shape == "Pillars" then s.Delay else 0) + (if s.Speed > 0 then math.max(0, gap - bulk) / s.Speed else 0)
end

-- Is it time to answer? `seen` is what he remembers of the cast; `roll` is drawn once for each.
function Dodge.due(seen: Seen?, cast: any, way: Way, now: number, lands: number, rested: number, roll: () -> number): (boolean, Seen)
	local known = if seen and seen.Cast == cast then seen else { Cast = cast, Answers = now - cast.Start <= Dodge.Notice and roll() < Dodge.Chance }
	return known.Answers and now >= math.max(cast.Start + Dodge.Sight, lands - Dodge.Lead[way]) and now < lands and now >= rested, known
end

return table.freeze(Dodge)
