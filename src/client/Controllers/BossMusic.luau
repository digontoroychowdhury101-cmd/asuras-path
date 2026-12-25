--!strict
-- SoundService can supply BossMusic_<bossId> and an optional BossMusic_<bossId>_P2.
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Audio = require(script.Parent.SpatialAudio)
local Rules = require(game:GetService("ReplicatedStorage").AsurasPath.Shared.BossEncounterRules)
local Music = {}
export type Score = { Intensity: number, Beat: number, Boss: string?, Track: Sound?, Pending: Sound?, Connection: RBXScriptConnection? }
function Music.new(): Score
	return { Intensity = 0, Beat = 0, Track = nil, Connection = nil }
end

local function fadeOut(track: Sound)
	local fade = TweenService:Create(track, TweenInfo.new(0.7), { Volume = 0 })
	fade.Completed:Once(function() track:Destroy() end)
	fade:Play()
end

local function cancelPending(score: Score)
	if score.Connection then score.Connection:Disconnect(); score.Connection = nil end
	if score.Pending then score.Pending:Destroy(); score.Pending = nil end
end

function Music.stop(score: Score)
	score.Intensity, score.Boss = 0, nil
	cancelPending(score)
	local track = score.Track
	score.Track = nil
	if track then fadeOut(track) end
	Audio.bossScore(false)
	SoundService:SetAttribute("AsuraBossMusicIntensity", 0)
	SoundService:SetAttribute("AsuraBossMusic", nil)
end

-- Every score track plays through one group nested in the Music bus, so a stinger's duck is a gain of its own: it holds
-- through a crossfade's volume tweens and under a voice line's duck of the bus.
local duckGroup: SoundGroup? = nil
local duckToken = 0
local duckFade: Tween? = nil
local function bus(track: Sound)
	Audio.group(track, "Music")
	local parent = track.SoundGroup
	if not parent then return end
	local group = duckGroup
	if not group or group.Parent ~= parent then
		group = Instance.new("SoundGroup")
		group.Name = "AsuraBossScore"
		group.Parent = parent
		duckGroup = group
	end
	track.SoundGroup = group
end

-- A stinger's cut: the score drops `decibels` at once, holds for `seconds` and comes back over `release` seconds (30 ms
-- by default; the perilous sting's duck comes back slowly). The newest duck wins. A cut waits for a playing score;
-- 0 decibels also lifts one whose score has stopped, or the next boss would begin unheard.
function Music.duck(score: Score, decibels: number, seconds: number, release: number?)
	local group = duckGroup
	if not group or (decibels > 0 and not score.Track) then return end
	duckToken += 1
	local token = duckToken
	-- a release still fading would keep writing Volume over this cut, so it stops first
	if duckFade then duckFade:Cancel(); duckFade = nil end
	group.Volume = Rules.duckVolume(1, decibels)
	task.delay(seconds, function()
		if duckToken ~= token then return end
		duckFade = TweenService:Create(group, TweenInfo.new(release or 0.03), { Volume = 1 })
		duckFade:Play()
	end)
end

local function start(authored: Sound): Sound
	local track = authored:Clone()
	track.Name = "AsuraBossScore"
	track.Parent, track.Looped = SoundService, true
	bus(track)
	return track
end

-- A theme with an intro (a Sound named <theme>_Intro in SoundService) plays it once, then its loop from the top with no fade:
-- the intro ends on the sample before the loop's first (loops.json). The intro follows the loop's volume and speed, so a
-- crossfade or a stop fades it too, and it goes when the loop goes.
local function play(track: Sound, authored: Sound)
	local lead = SoundService:FindFirstChild(authored.Name .. "_Intro")
	if not (lead and lead:IsA("Sound")) then track:Play(); return end
	local intro = lead:Clone()
	intro.Name, intro.Looped, intro.Volume = "AsuraBossScoreIntro", false, track.Volume
	intro.SoundGroup = track.SoundGroup
	intro.Parent = track
	local follow = track.Changed:Connect(function() intro.Volume, intro.PlaybackSpeed = track.Volume, track.PlaybackSpeed end)
	intro.Ended:Once(function()
		follow:Disconnect()
		intro:Destroy()
		if track.Parent then track:Play() end
	end)
	intro:Play()
end

local function switch(score: Score, authored: Sound)
	local outgoing, pending = score.Track, score.Pending
	if outgoing and outgoing.SoundId == authored.SoundId then cancelPending(score); return end
	if pending and pending.SoundId == authored.SoundId then return end
	cancelPending(score)
	local incoming = start(authored)
	incoming.Volume = 0
	score.Pending = incoming
	local function ready()
		if score.Pending ~= incoming then return end
		if Rules.scoreChange(outgoing and outgoing.SoundId, incoming.SoundId, incoming.IsLoaded) == "Keep" then return end
		score.Track, score.Pending, score.Connection = incoming, nil, nil
		TweenService:Create(incoming, TweenInfo.new(0.7), { Volume = authored.Volume }):Play()
		if outgoing then fadeOut(outgoing) end
	end
	play(incoming, authored)
	if incoming.IsLoaded then ready() else score.Connection = incoming.Loaded:Once(ready) end
end

function Music.set(score: Score, bossId: string, intensity: number)
	local baseName, secondName = Rules.scoreTracks(bossId, intensity)
	local base = SoundService:FindFirstChild(baseName)
	if Rules.scoreNeedsTheme(bossId) and not (base and base:IsA("Sound")) then return end
	if score.Boss and score.Boss ~= bossId then Music.stop(score) end
	local phase2 = if secondName then SoundService:FindFirstChild(secondName) else nil
	local previous = score.Intensity
	score.Boss, score.Intensity = bossId, intensity
	if previous == 0 then
		if base and base:IsA("Sound") then
			score.Track = start(base)
			play(score.Track, base)
		else
			score.Track = Audio.play("BossDrone", SoundService, 0.38, true) -- about 1.5 dB over the overworld theme
			if score.Track then bus(score.Track) end
		end
	end
	if phase2 and phase2:IsA("Sound") then
		switch(score, phase2)
	elseif base and base:IsA("Sound") then
		switch(score, base)
	else
		cancelPending(score)
	end
	if not phase2 and score.Track and previous ~= intensity then
		TweenService:Create(score.Track, TweenInfo.new(0.7), { PlaybackSpeed = 1 + (intensity - 1) * 0.12 }):Play()
	end
	SoundService:SetAttribute("AsuraBossMusic", bossId)
	SoundService:SetAttribute("AsuraBossMusicIntensity", intensity)
	Audio.bossScore(true)
end
return Music
