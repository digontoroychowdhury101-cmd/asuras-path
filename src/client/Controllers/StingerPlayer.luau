--!strict
-- Plays the 22 stingers (StingerCues) from cues and events that already exist: boss intro, phase, enrage, signature
-- Telegraphs and the fight's end for the player's own fight; the player's own ultimates, deathblows, signature finishers
-- and miniboss rewards. 2D on the Music bus, so a boss voice line ducks a stinger as it ducks the score (the voice
-- always reads); the stinger in turn cuts the boss score 12 dB for the 45 ms before its peak (AUDIO.md 4.2).
-- One stinger at a time: a new one cuts the last; a key heard inside StingerCues.Gap is skipped.
local SoundService = game:GetService("SoundService")
local Workspace = game:GetService("Workspace")
local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage").AsurasPath
local Cues = require(Shared.Shared.StingerCues) :: any
local Audio = require(script.Parent:WaitForChild("SpatialAudio") :: ModuleScript) :: any
local BossMusic = require(script.Parent:WaitForChild("BossMusic") :: ModuleScript) :: any

local Player = {}
local CUT, CUT_DB = 0.045, 12

function Player.start(state: any, ui: any): () -> ()
	local player = Players.LocalPlayer
	local own = state.LocalId
	local heard: { [string]: number } = {}
	local fetched: { [string]: boolean } = {}
	local playing: Sound? = nil
	local function play(key: string, peakAt: number?)
		local now = Workspace:GetServerTimeNow()
		if heard[key] and now - heard[key] < Cues.Gap then return end
		local lead = Cues.Lead[key] or 0
		local delay = if peakAt then peakAt - lead - now else 0
		if delay < -0.25 then return end -- the shape has passed (late join, lag): skipped, not played late
		heard[key] = now
		task.delay(math.max(delay, 0), function()
			if playing then Audio.stop(playing) end
			local sound = Audio.play(key, SoundService, Cues.Volume, false, 1, "ClipLength")
			Audio.group(sound, "Music")
			playing = sound
			if ui.BossScore then
				task.delay(math.max(lead - CUT, 0), function() BossMusic.duck(ui.BossScore, CUT_DB, CUT) end)
			end
		end)
	end
	local offCue = state:OnCue(function(cue: any)
		local data = if type(cue.Data) == "table" then cue.Data else {}
		if cue.Kind == "SpellStartup" and cue.Source == own then
			local key = Cues.Ultimate[tostring(data.spell)]
			if key then play(key, tonumber(data.release)) end
		elseif (cue.Kind == "SignatureFinisher" or cue.Kind == "MinibossReward") and cue.Source == own then
			play(Cues.Own[cue.Kind])
		elseif cue.Kind == "Telegraph" or string.sub(cue.Kind, 1, 4) == "Boss" then
			local entity = state:Get(cue.Source)
			local boss = data.boss or (entity and entity.Model and entity.Model:GetAttribute("AsuraEncounter"))
			if type(boss) ~= "string" then return end
			local participants = data.participants
			local mine = (type(participants) == "table" and table.find(participants, own) ~= nil)
				or boss == ui.BossId or boss == player:GetAttribute("AsuraEncounter")
			if not mine then return end
			if not fetched[boss] and Cues.Preload[boss] then fetched[boss] = true; Audio.preload(Cues.Preload[boss]) end
			if cue.Kind == "Telegraph" and data.class == "Perilous" then
				-- every cut is heard; the first carries the duck, later ones a lighter sting so a flurry doesn't crowd the score
				local p: any = if (tonumber(data.pulse) or 1) <= 1 then Cues.Perilous else Cues.PerilousLater
				local impact = tonumber(data.impact)
				local delay = if impact then impact - p.Lead - Workspace:GetServerTimeNow() else -1
				local model = entity and entity.Model
				local boss = model and model:GetAttribute("AsuraBossAttack") ~= nil
				if delay >= -0.25 then
					task.delay(math.max(delay, 0), function()
						-- skipped if the move was cancelled meanwhile: the server clears these when it stops (staggered, killed)
						local tell = model and model.Parent and model:GetAttribute("AsuraTelegraph")
						if type(tell) ~= "string" or not string.find(tell, "|" .. tostring(data.move) .. "|", 1, true) then return end
						if boss and model:GetAttribute("AsuraBossAttack") == nil then return end
						Audio.play(p.Key, SoundService, p.Volume, false, 1, "ClipLength")
						if p.DuckDb and ui.BossScore then BossMusic.duck(ui.BossScore, p.DuckDb, p.Hold, p.Release) end
					end)
				end
			end
			local key, peakAt = Cues.boss(cue.Kind, boss, data)
			if key then play(key, peakAt) end
		end
	end)
	local offEvent = state:OnEvent(function(event: any)
		if event.Kind == "Deathblow" and event.Source == own and event.Target ~= own then play(Cues.Own.Deathblow) end
	end)
	return function()
		offCue()
		offEvent()
		if playing then Audio.stop(playing) end
	end
end

return Player
