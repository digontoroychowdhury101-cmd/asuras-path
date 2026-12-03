--!strict
-- ModuleScript: ReplicatedStorage/AsurasPath/Shared/TwinsPresentationData
-- What the Twin Sentinels look and sound like on the client (Expansion M4-05). Pure data, read by
-- TwinsPresentation and its regression suite (tools/test_twins_entrance.luau).
--
-- The entrance runs inside the server's Intro shot (BossHandoff.Shots.Intro, 2.4 s). Zhao plays his
-- authored Intro from the first frame, then IntroReady when control returns. The Ox has no entrance
-- clip of his own. His oath clip (IronBull_P1_Transform, 2.0 s) beats maul on shield at 1.72 s, so he
-- plays its back half: from 1.1 s, when he has already risen with his arms wide, started 0.78 s into the
-- shot. The strike lands at 1.4 s, as Zhao's head lifts. No new clip is needed.
local Data = {}

Data.Boss = "TwinSentinels"

export type Plan = { Action: string, Start: number, From: number, Priority: string, Length: number, Then: string?, Contact: number?,
	Sound: { Key: string, Volume: number, Pitch: number, Rolloff: number }? }

-- Start: seconds into the shot; From: seconds into the clip; Length: the clip's length (a late arrival past it plays nothing).
Data.Entrance = table.freeze({
	GeneralZhao = table.freeze({ Action = "Intro", Start = 0, From = 0, Priority = "Action4", Length = 2.4, Then = "IntroReady" }),
	IronBull = table.freeze({ Action = "Transform", Start = 0.78, From = 1.1, Priority = "Action4", Length = 2.0, Contact = 1.72,
		Sound = table.freeze({ Key = "AnvilHammer", Volume = 0.8, Pitch = 0.85, Rolloff = 140 }) }),
}) :: { [string]: Plan }

-- Seconds into the shot at which a plan's contact frame lands.
function Data.beat(plan: Plan): number
	return plan.Start + ((plan.Contact or plan.From) - plan.From)
end

-- The sound follows the move, not the fighter: under the oath Zhao's borrowed hammer is iron and the Ox's
-- borrowed quickstep is lightning. ThunderQuickstep has no Element in BossAttackCatalog; it is Zhao's.
Data.Element = table.freeze({
	LightningSpear = "Lightning",
	ThunderQuickstep = "Lightning",
	IronCharge = "Iron",
	ColossalHammer = "Iron",
}) :: { [string]: string }

export type Layer = { Key: string, Anchor: "Cue" | "Impact", Onset: number, Volume: number, Pitch: number, Rolloff: number }

-- Windup layers play on a move's first warning; impact layers on every beat (Lightning Spear's three thrusts).
-- Anchor "Cue" counts Onset from the warning, "Impact" from the server's impact time. No project sound is a
-- thunderclap, so lightning is a charged riser and a dry crack with a fast air tail; iron is the forge anvil
-- and heavy stone. No key is shared between the two.
Data.Sfx = table.freeze({
	Lightning = table.freeze({
		Windup = { { Key = "NovaCharge", Anchor = "Impact", Onset = -0.75, Volume = 0.55, Pitch = 1.1, Rolloff = 110 } },
		Impact = {
			{ Key = "NovaInk", Anchor = "Impact", Onset = 0, Volume = 0.7, Pitch = 0.72, Rolloff = 130 },
			{ Key = "GithubWhooshLight", Anchor = "Impact", Onset = -0.1, Volume = 0.45, Pitch = 1.3, Rolloff = 90 },
		},
	}),
	Iron = table.freeze({
		Windup = { { Key = "AnvilHammer", Anchor = "Cue", Onset = 0, Volume = 0.55, Pitch = 0.7, Rolloff = 120 } },
		Impact = {
			{ Key = "GithubHeavyImpact", Anchor = "Impact", Onset = 0, Volume = 0.8, Pitch = 0.75, Rolloff = 140 },
			{ Key = "Stone", Anchor = "Impact", Onset = 0, Volume = 0.5, Pitch = 0.8, Rolloff = 100 },
		},
	}),
}) :: { [string]: { Windup: { Layer }, Impact: { Layer } } }

return table.freeze(Data)
