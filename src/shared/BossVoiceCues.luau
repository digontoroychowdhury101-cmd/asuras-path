--!strict
-- Which boss line or vocal sound plays on which fight beat (outputs/research/sfx-auditions-2026-12/BOSS_VOICE_SFX.md section 5;
-- words from docs/canon/BOSS_SHEETS.md). The client plays what pick returns with SpatialAudio.play from the boss's root;
-- a key with no id in PresentationAssets.Audio plays nothing, so this table can land before the uploads.
-- Beats: Intro (BossIntro), Phase (BossPhase), Fall (BossFinish, by the fallen twin), Oath (BossPhase with a survivor),
-- Kneel (BossKneel), Taunt (BossTaunt), Hit (a hit on the boss), Break (the StanceBreak event on the boss), Defeat (BossDefeated),
-- Victory (BossReset with wipe).
-- "Beat:Qualifier" rows (a twin's name, or a phase number) win over the plain beat.
-- Skarn's roar, breath, posture, hits and death play from clip markers in WyrmSoundPlayer, so only his other beats are here.
local SfxCues = if script then require(script.Parent.SfxCues) else require("./SfxCues")
type Cue = { [number]: string, Together: boolean? }
local Cues: { [string]: { [string]: Cue } } = {
	GrandmasterShen = { -- Anselm
		Intro = { "Voice_Anselm_Intro" },
		Phase = { "Voice_Anselm_Phase" },
		["Taunt:1"] = { "Voice_Anselm_Taunt1", "Voice_Anselm_Taunt2", "Voice_Anselm_Taunt3" }, -- the Host (phase 2) is not voiced yet
		["Hit:1"] = { "Anselm_HitBreath" }, -- a sharp breath through the nose, never a cry; the Host waits for his six voices
		["Break:1"] = { "Voice_Anselm_Hit" }, -- "No.", on a posture break only (sfx 19 Dec)
		Defeat = { "Voice_Anselm_Defeat" },
		Victory = { "Voice_Anselm_Victory" },
	},
	SlumberingTitan = { -- Cairn
		Intro = { "Voice_Cairn_Intro" },
		Kneel = { "Voice_Cairn_Kneel" },
		Taunt = { "Voice_Cairn_Taunt1", "Voice_Cairn_Taunt2", "Voice_Cairn_Taunt3" },
		Hit = { "Cairn_HitGroan" },
		Defeat = { "Cairn_WakingBreath" },
		Victory = { "Voice_Cairn_Victory" },
	},
	TwinSentinels = { -- Marshal Voss and the Horned Bulwark
		Intro = { "Voice_Voss_Intro", "Voice_Bulwark_Intro", Together = true },
		["Fall:Voss"] = { "Voice_Voss_Fall" },
		["Fall:Bulwark"] = { "Bulwark_FurnaceOut" },
		["Oath:Voss"] = { "Voice_Voss_Oath" },
		["Oath:Bulwark"] = { "Voice_Bulwark_Oath" },
		Taunt = { "Voice_Voss_Taunt1", "Voice_Voss_Taunt2", "Voice_Voss_Taunt3" },
		["Hit:Voss"] = { "Voice_Voss_Hit", "Voice_Voss_Hit2", "Voice_Voss_Hit3" },
		["Hit:Bulwark"] = { "Bulwark_HelmSnort" },
		["Victory:Voss"] = { "Voice_Voss_Victory" },
		["Victory:Bulwark"] = { "Bulwark_ChainDrag" },
	},
	SovereignWu = { -- Hester
		Intro = { "Voice_Hester_Intro" },
		Phase = { "Voice_Hester_Phase" },
		Taunt = { "Voice_Hester_Taunt1", "Voice_Hester_Taunt2", "Voice_Hester_Taunt3" },
		Hit = { "Hester_HitBreath" },
		["Hit:2"] = { "Hester_HitHiss" },
		Defeat = { "Voice_Hester_Defeat" },
		Victory = { "Voice_Hester_Victory" },
	},
	VenerableBaize = { -- Drust: wordless
		Intro = { "Drust_RoarWake" },
		Phase = { "Drust_RoarCrimson" },
		Taunt = { "Drust_Huff", "Drust_Rumble", "Drust_Click" },
		Hit = { "Drust_Hiss" },
		["Hit:2"] = { "Drust_HitHissP2" }, -- phase 2: the crystal-crackle hiss (creator's yes, 19 Dec)
		Defeat = { "Drust_Call" },
		Victory = { "Drust_Breath" },
	},
	AzureWyrm = { -- Skarn: wordless
		Taunt = { "Skarn_Rumble", "Skarn_RainSteam" }, -- his hit grunts play from his hit clips (WyrmSounds.HitGrunt)
		Victory = { "Skarn_StormFall" },
	},
}

-- Voss's Taunt3 ("Bulwark. Close.") is answered by the Bulwark's shield 0.4 s later.
local Answers: { [string]: { Key: string, Delay: number } } = {
	Voice_Voss_Taunt3 = { Key = "Bulwark_ShieldBite", Delay = 0.4 },
}

-- A boss's hit sound plays at most once per HitGap seconds per body, so multi-hit moves and damage ticks never stack
-- grunts. Same gap as the player's hurt cue (GameFeelController HURT_GAP).
-- OathAt: seconds into the oath's scene at which the survivor's recording starts, so that both speak from 2 s on, after the fallen's last word
-- (the Bulwark's opens on a second of breath), and the light goes in on their last words.
local VoiceCues = { Cues = Cues, Answers = Answers, HitGap = 0.35, OathAt = { Voss = 1.95, Bulwark = 0.9 } }
local lastHit: { [number]: number } = {}

-- Which twin a body is: Zhao's body is shown as Marshal Voss, the Bull's as the Horned Bulwark (BossRoster).
function VoiceCues.twinOf(lookKey: any): string
	return if lookKey == "GeneralZhao" then "Voss" else "Bulwark"
end

-- The beat a boss cue plays, or nil. A reset is a victory only when every participant fell (Combat's wipe flag); the Twins'
-- BossEnrage (a fall and an oath) is split by the caller, which knows which body is which.
local Beats = { BossIntro = "Intro", BossPhase = "Phase", BossEnrage = "Phase", BossKneel = "Kneel", BossTaunt = "Taunt", BossDefeated = "Defeat" }
local told: { [string]: string } = {}
-- A scene has said this line already (AnselmScene: "Six."): the boss's next cue for that beat is silent, the one after it speaks again. No beat: forget it, the lake sleeps again and that fight never came.
function VoiceCues.said(boss: string, beat: string?)
	told[boss] = beat
end
function VoiceCues.beat(kind: string, data: { [string]: any }): string?
	if kind == "BossReset" then return if data.wipe == true then "Victory" else nil end
	local beat = Beats[kind]
	if beat and data.boss and told[data.boss] == beat then
		told[data.boss] = nil
		return nil
	end
	return beat
end

local lastPick: { [Cue]: number } = {}
-- Keys to play for this beat: every key of a Together row, otherwise one picked by roll (0 to 1); without a roll never the
-- one it played last. Empty when the boss has nothing for the beat, as the Twins' survivor has nothing on Defeat.
function VoiceCues.pick(boss: string, beat: string, qualifier: (string | number)?, roll: number?): { string }
	local rows = Cues[boss]
	local cue = rows and ((qualifier ~= nil and rows[beat .. ":" .. tostring(qualifier)]) or rows[beat])
	if not cue then return {} end
	if cue.Together then return { table.unpack(cue :: { string }) } end
	if roll then return { cue[math.clamp(math.floor(roll * #cue) + 1, 1, #cue)] } end
	local index = SfxCues.pickStep(#cue, lastPick[cue], math.random())
	lastPick[cue] = index
	return { cue[index] }
end

-- Keys for a hit on this boss body (a model with AsuraEncounter set), or {} inside the gap. The qualifier is the twin's
-- name for the Twins and the boss phase for everyone else. beat "Break" (a posture break) skips the gap but restarts it.
function VoiceCues.hit(model: any, entityId: number, now: number, beat: string?): { string }
	local boss = model:GetAttribute("AsuraEncounter")
	if type(boss) ~= "string" or not Cues[boss] then return {} end
	local last = lastHit[entityId]
	if beat == nil and last and now - last < VoiceCues.HitGap then return {} end
	local keys = VoiceCues.pick(boss, beat or "Hit", if boss == "TwinSentinels" then VoiceCues.twinOf(model:GetAttribute("AsuraLookKey")) else model:GetAttribute("AsuraBossPhase"))
	if #keys > 0 then lastHit[entityId] = now end
	return keys
end

return table.freeze(VoiceCues)
