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

local function start(authored: Sound): Sound
	local track = authored:Clone()
	track.Name = "AsuraBossScore"
	track.Parent, track.Looped = SoundService, true
	Audio.group(track, "Music")
	return track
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
	incoming:Play()
	if incoming.IsLoaded then ready() else score.Connection = incoming.Loaded:Once(ready) end
end

function Music.set(score: Score, bossId: string, intensity: number)
	if score.Boss and score.Boss ~= bossId then Music.stop(score) end
	local base = SoundService:FindFirstChild("BossMusic_" .. bossId)
	local phase2 = if intensity >= 2 and Rules.nextPhaseToWarm(bossId, 1)
		then SoundService:FindFirstChild("BossMusic_" .. bossId .. "_P2") else nil
	local previous = score.Intensity
	score.Boss, score.Intensity = bossId, intensity
	if previous == 0 then
		if base and base:IsA("Sound") then
			score.Track = start(base)
			score.Track:Play()
		else
			score.Track = Audio.play("BossDrone", SoundService, 0.38, true) -- about 1.5 dB over the overworld theme
			Audio.group(score.Track, "Music")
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
