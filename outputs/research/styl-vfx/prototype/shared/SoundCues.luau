--!strict
-- ModuleScript: ReplicatedStorage/StylVfxProto/Shared/SoundCues
-- VFX rule 15 (creator, 8 Dec): every effect ships with matching sound. Each beat of an effect's timeline may name a
-- sound cue; the client plays it through SpatialAudio at the effect (client/CuePlayer). The cue names are fixed here.
-- The audio owner (elevenlabs-sfx) fills Assets with the uploaded ids, and a cue with no asset stays silent, so
-- effects can ship before their sounds do. `at` is on the same clock the effect's own apply/step uses: seconds from
-- impact for the slam (negative during the windup), seconds from the start for the hero effects.
-- Requires nothing, so Roblox and the Luau CLI load it the same way; tests check the times against the timelines.
local Cues = {}

export type Cue = { beat: string, at: number, sound: string? }

-- Cue name to asset id ("rbxassetid://..."), filled by the audio owner. Empty until the creator approves the sounds.
Cues.Assets = {} :: { [string]: string }

-- ColossalHammer and other slams: the windup length comes from the spec, so the list is built per slam.
--   Windup  the brush seal floods the ground and the streaks begin (the windup's first frame)
--   Commit  the commit ramp starts (SlamTelegraph.CommitFrames, 21 frames): the ring closes, the light peaks
--   Drop    the picture dips (KitTimeline.DipSeconds): the low-end drop before the contact
--   Impact  the star, shards and shake
--   Wave    the ground band clears the star and travels out
--   Settle  the cracks have cooled (EmberLook CoolDelay + CoolSeconds) and the aftermath starts to fade
function Cues.slam(windupSeconds: number): { Cue }
	return {
		{ beat = "Windup", at = -windupSeconds, sound = "Slam_Windup" },
		{ beat = "Commit", at = -21 / 60, sound = "Slam_Commit" },
		{ beat = "Drop", at = -0.15, sound = "Slam_Drop" },
		{ beat = "Impact", at = 0, sound = "Slam_Impact" },
		{ beat = "Wave", at = 0.1, sound = "Slam_Wave" },
		{ beat = "Settle", at = 2.9, sound = "Slam_Settle" },
	}
end

-- The hero recreations (HeroTimeline): X = Hero.X, Dash = Hero.Dash, Ult = Hero.Ult.
Cues.InkX = table.freeze({
	{ beat = "Slash", at = 0, sound = "InkX_Slash" },
	{ beat = "Cross", at = 0.06, sound = "InkX_Hit" }, -- Hero.X.CrossAt
} :: { Cue })
Cues.Dash = table.freeze({
	{ beat = "Start", at = 0, sound = "Dash_Start" },
	{ beat = "Arrive", at = 0.22, sound = "Dash_Arrive" }, -- Hero.Dash.Travel
} :: { Cue })
Cues.Ascend = table.freeze({
	{ beat = "Charge", at = 0, sound = "Ult_Charge" },
	{ beat = "Erupt", at = 1.2, sound = "Ult_Erupt" }, -- Hero.Ult.Charge
	{ beat = "Collapse", at = 3.0, sound = "Ult_Collapse" }, -- Hero.Ult.Collapse
} :: { Cue })

-- The cues whose time falls in (last, now]; `last` starts at -math.huge so a cue on the first frame plays. Scrubbing
-- backwards plays nothing.
function Cues.due(list: { Cue }, last: number, now: number): { Cue }
	local out = {}
	for _, cue in list do
		if cue.sound and last < cue.at and now >= cue.at then
			table.insert(out, cue)
		end
	end
	return out
end

-- The asset id for a cue name, or nil while it has none.
function Cues.asset(sound: string?): string?
	return if sound then Cues.Assets[sound] else nil
end

return Cues
