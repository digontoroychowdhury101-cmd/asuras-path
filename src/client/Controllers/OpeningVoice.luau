--!strict
-- ModuleScript: StarterPlayer/StarterPlayerScripts/AsurasPath/Controllers/OpeningVoice
-- The voiced prologue (7 Dec 2026). Lin reads each card from one clip; the card's second line fades in as she
-- reaches it. Offsets are measured on the normalised clips (24 Dec 2026, Lin's second voice: evidence/cutscenes/lin_casting/CASTING.md).
-- The cards keep their own clock from this table, so a clip that is blank, blocked or slow changes nothing on
-- screen: a clip still unloaded `Late` seconds after its cue is stopped rather than allowed to start over the next card.
local ContentProvider = game:GetService("ContentProvider")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Audio = require(script.Parent:WaitForChild("SpatialAudio") :: ModuleScript) :: any

export type Card = { Key: string, Line: string, Sub: string, SubAt: number, Length: number }

local Voice = {}
Voice.Lead = 0.35 -- Lin starts this long after the card begins to fade in
Voice.Tail = 0.7 -- the card holds this long after her clip ends
Voice.Late = 0.7 -- a clip not loaded this long after its cue is dropped for its card. Equal to Tail, so a clip
-- that starts this late still ends inside its card's hold. Studio took 0.31-0.45 s to load a fresh, cached clip (8 Dec).
Voice.ChantVolume = 0.25 -- about 10 dB under Lin while she speaks, once the Music bus and its duck apply (measured)
Voice.ChantRise, Voice.ChantFall = 3, 2.5
Voice.PreloadWait = 1.5 -- the most the first card waits behind the veil for the clips to arrive

-- SubAt: where the second line's speech starts inside the clip. Length: the clip's length. Both in seconds.
-- Her first voice (ids noted in PresentationAssets) had, card by card: 4.58 of 5.72, 5.30 of 8.67, 5.58 of 9.87, 3.38 of 8.83.
Voice.Cards = table.freeze({
	table.freeze({ Key = "Voice_Opening_1", Line = "Anselm devoured the souls of his disciples.", Sub = "THE SPLINTERING", SubAt = 6.39, Length = 8.05 }),
	table.freeze({ Key = "Voice_Opening_2", Line = "The celestial pillars shattered. The Abyss awoke.",
		Sub = "Six Fallen Sovereigns bind the living to the dead.", SubAt = 6.02, Length = 10.20 }),
	table.freeze({ Key = "Voice_Opening_3", Line = "You are the Emissary, a phantom without an afterlife.",
		Sub = "The ferryman will not carry a soul still bound by six chains.", SubAt = 6.40, Length = 12.01 }),
	table.freeze({ Key = "Voice_Opening_4", Line = "Lay the six sovereigns to rest.",
		Sub = "Harvest Qi. Kindle the altars. Choose your path beyond death.", SubAt = 3.75, Length = 10.02 }),
}) :: { Card }

-- Seconds from the card's start: when its second line fades in, and when the card begins to fade out.
function Voice.subAt(card: Card): number
	return Voice.Lead + card.SubAt
end
function Voice.ends(card: Card): number
	return Voice.Lead + card.Length + Voice.Tail
end

-- Fetches the clips while the veil waits. Returns a check that reads true once the fetch is over, loaded or not.
function Voice.preload(): () -> boolean
	local done = false
	task.spawn(function()
		local sounds: { Sound } = {}
		for _, card in Voice.Cards do
			local id = Audio.id(card.Key)
			if id ~= "" then
				local probe = Instance.new("Sound")
				probe.SoundId = id
				table.insert(sounds, probe)
			end
		end
		if #sounds > 0 then pcall(ContentProvider.PreloadAsync, ContentProvider, sounds) end
		for _, probe in sounds do probe:Destroy() end
		done = true
	end)
	return function() return done end
end

-- Starts a card's clip on the Dialogue bus (music and ambience duck under it). Nil when the slot is blank.
function Voice.speak(card: Card): Sound?
	local clip = Audio.play(card.Key, SoundService, nil, false, 1, "ClipLength") :: Sound?
	if clip then
		task.delay(Voice.Late, function()
			if not clip.IsLoaded then Audio.stop(clip) end
		end)
	end
	return clip
end

-- The chant under the cards (75 s against a 48 s story; looped only so the voice pool never cuts it). Silent until its slot has
-- an id. While it sounds, Soundscape holds the region theme back: the Respite menu can replay the opening anywhere.
-- Returns the call that fades it away; skipping and finishing both end it that way.
function Voice.chant(): () -> ()
	local chant = Audio.play("Chant_Opening", SoundService, 0, true, 1) :: Sound?
	if not chant then return function() end end
	Audio.group(chant, "Music")
	SoundService:SetAttribute("AsuraChant", true)
	TweenService:Create(chant, TweenInfo.new(Voice.ChantRise), { Volume = Voice.ChantVolume }):Play()
	return function()
		SoundService:SetAttribute("AsuraChant", nil)
		TweenService:Create(chant, TweenInfo.new(Voice.ChantFall), { Volume = 0 }):Play()
		task.delay(Voice.ChantFall, Audio.stop, chant)
	end
end

-- Ends a clip now (skip, or the card is over). Safe on nil and on a clip already released.
function Voice.hush(clip: Sound?)
	Audio.stop(clip)
end

return Voice
