--!strict
-- Authored SoundService.BossMusic_<bossId> tracks override the built-in rhythmic placeholder.
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Audio = require(script.Parent.SpatialAudio)
local Music = {}
export type Score = { Intensity: number, Beat: number, Track: Sound?, Connection: RBXScriptConnection? }
function Music.new(): Score
	return { Intensity = 0, Beat = 0, Track = nil, Connection = nil }
end
function Music.stop(score: Score)
	score.Intensity = 0
	local track = score.Track
	score.Track = nil
	if track then
		-- The score fades out over 0.7 s when a fight ends instead of cutting off; the track goes once it is silent.
		local fade = TweenService:Create(track, TweenInfo.new(0.7), { Volume = 0 })
		fade.Completed:Once(function() track:Destroy() end)
		fade:Play()
	end
	if score.Connection then score.Connection:Disconnect(); score.Connection = nil end
	Audio.bossScore(false)
	SoundService:SetAttribute("AsuraBossMusicIntensity", 0)
	SoundService:SetAttribute("AsuraBossMusic", nil)
end
function Music.set(score: Score, bossId: string, intensity: number)
	if score.Intensity == 0 then
		local authored = SoundService:FindFirstChild("BossMusic_" .. bossId)
		if authored and authored:IsA("Sound") then
			local track = authored:Clone(); score.Track = track
			track.Parent = SoundService; track.Looped = true; track:Play()
		else
			score.Track = Audio.play("BossDrone", SoundService, 0.38, true) -- about 1.5 dB over the overworld theme
		end
		Audio.group(score.Track, "Music") -- a voice line ducks the boss score with the rest of the music
	end
	score.Intensity = intensity
	if score.Track then score.Track.PlaybackSpeed = 1 + (intensity - 1) * 0.12 end
	SoundService:SetAttribute("AsuraBossMusic", bossId)
	SoundService:SetAttribute("AsuraBossMusicIntensity", intensity)
	Audio.bossScore(true)
end
return Music
