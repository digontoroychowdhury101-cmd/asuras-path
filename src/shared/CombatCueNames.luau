--!strict
-- ModuleScript: ReplicatedStorage/AsurasPath/Shared/CombatCueNames
-- Every combat action names its own sound and effect cue (creator, 12 Dec: "everything ... needs its unique sfx, foot
-- crunching on the ground, sword swing, the sounds of the grave robbers etc. same with vfx").
-- A name is <Action>_<Actor>_<Move> or <Action>_<Actor>: Actor is a player's weapon id (Jian_Sword) or an enemy's
-- Definition (GraveRobberCaptain), Move is the strike's move kind (Light, Heavy, RunningAttack, WeaponArt).
-- GameFeel tries a chain most specific first and plays the first name that exists: a PresentationAssets.Audio key
-- with an id, or an effect registered here. With none it plays today's stock cue at the same moment, so nothing goes
-- silent and no timing moves. elevenlabs-sfx adds ids under these names; styl-vfx registers effects.
local Names = {}

-- Which body names a cue: the striker's weapon for a sound the blade makes, the struck body for its own voice.
Names.Actions = table.freeze({
	Swing = "attacker", -- the strike's active window opens (no stock sound today except the Jian heavy's own)
	Whiff = "attacker", -- the window closed touching no one (stock: a whoosh)
	Hit = "attacker", -- Hit, CounterHit, Armored land (stock: flesh / impact / clash, blood or dust)
	Deathblow = "attacker", -- the finisher lands (stock: the Deathblow slice)
	Block = "defender", -- a guard takes it (stock: BladeClash, embers)
	Deflect = "defender", -- a timed guard turns it (stock: the Deflect slice and ParryBass, gold burst and ring)
	GuardBreak = "defender",
	StanceBreak = "defender",
	Hurt = "body", -- an enemy takes damage (stock: none; bosses also speak through BossVoiceCues)
	Death = "body", -- an enemy is knocked out (stock: EnemyDefeat)
	Dodge = "body", -- a strike met the dodger's invulnerable frames (stock: none here; the dash itself is MovementEffects)
})

-- Effect handlers by cue name, registered by client effect modules: fn(context) with Kind, Point, Direction,
-- Source and Target (models or nil). An error in a handler falls back to the stock effect.
Names.Effects = {} :: { [string]: (any) -> () }

function Names.register(name: string, handler: (any) -> ())
	Names.Effects[name] = handler
end

function Names.chain(action: string, actor: string?, move: string?): { string }
	local out = {}
	if actor and actor ~= "" then
		if move and move ~= "" then
			table.insert(out, action .. "_" .. actor .. "_" .. move)
		end
		table.insert(out, action .. "_" .. actor)
	end
	return out
end

-- The first name in `chain` that `has` accepts, else nil.
function Names.first(chain: { string }, has: (string) -> boolean): string?
	for _, name in chain do
		if has(name) then
			return name
		end
	end
	return nil
end

return table.freeze(Names)
