--!strict
-- Plays Skarn's clip-timed sounds (Shared.WyrmSounds) from the boss tracks his Animator is playing. Called each frame
-- by BossAnimations.sync for the AzureWyrm look.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Sounds = require(ReplicatedStorage.AsurasPath.Shared.WyrmSounds)
local Audio = require(script.Parent.SpatialAudio)

local Player = {}
local seen: { [AnimationTrack]: number } = {} -- each playing track's last TimePosition
local names: { [Model]: { [string]: string } } = {} -- asset id -> clip name, from the model's AsuraBossAnimation_* attributes
local nextTake: { [string]: string } = {} -- variant key -> the take its next cue plays, chosen ahead so its lead is known
local lastTake: { [string]: string } = {}
local rng = Random.new()

local function clipNames(model: Model): { [string]: string }
	local map = names[model]
	if map then return map end
	map = {}
	for attribute, id in model:GetAttributes() do
		local clip = string.match(attribute, "^AsuraBossAnimation_AzureWyrm_P%d+_(.+)$") or string.match(attribute, "^AsuraBossAnimation_AzureWyrm_(.+)$")
		if clip and type(id) == "string" then map[id] = clip end
	end
	names[model] = map
	model.Destroying:Once(function() names[model] = nil end)
	return map
end

-- The take a cue's key plays next: the key itself, or for a variant a random uploaded take (never the last one); nil
-- while no take of the variant has an id, so today's sound stays.
local function take(key: string): string?
	local takes = Sounds.Variants[key]
	if not takes then return key end
	local live = {}
	for _, k in takes do if Audio.id(k) ~= "" then table.insert(live, k) end end
	local k = nextTake[key]
	if k == nil or not table.find(live, k) then
		k = Sounds.pick(live, lastTake[key], rng:NextNumber())
		nextTake[key] = k :: any
	end
	return k
end

-- A key with no uploaded id plays nothing.
local function play(key: string, parent: Instance, volume: number, offset: number?, looped: boolean?): Sound?
	local sound = Audio.play(key, parent, volume, looped, 1, if looped then nil else "ClipLength")
	if not sound then return nil end
	-- he is 81 studs long and flies up to 50 studs over the arena: SpatialAudio's 7-120 stud rolloff would mute his beats
	sound.RollOffMinDistance, sound.RollOffMaxDistance = 30, 320
	if offset then sound.TimePosition = offset end
	return sound
end

function Player.step(model: Model)
	local root = model:FindFirstChild("HumanoidRootPart")
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
	if not root or not animator then return end
	local map = clipNames(model)
	for _, track in animator:GetPlayingAnimationTracks() do
		local now = track.TimePosition
		local was = seen[track]
		if was == nil then
			-- a fresh start hears its 0 s cues; a track that began mid-stroke (BossFlight.Beating carry) does not replay the past
			was = if now < 0.05 then -0.001 else now
			local beds = {}
			for _, c in Sounds.Cues[map[track.Animation and track.Animation.AnimationId or ""] or ""] or {} do
				local k = c.Loop and take(c.Key)
				if k then table.insert(beds, play(k, root, c.Volume, nil, true)) end
			end
			track.Stopped:Once(function()
				seen[track] = nil
				for _, s in beds do Audio.stop(s) end
			end)
		end
		-- his entrance clip is set to the scene's clock when it loads late: what it leapt over is past, not one heap of sound
		if now - was > 0.5 and map[track.Animation and track.Animation.AnimationId or ""] == "Arrival" then was = now end
		seen[track] = now
		local cues = track.WeightTarget > 0.5 and Sounds.Cues[map[track.Animation and track.Animation.AnimationId or ""] or ""]
		if cues then
			for _, c in cues do
				local k = not c.Loop and take(c.Key)
				if k and Sounds.crossed(was, now, Sounds.startAt(c.At, k, track.Length, track.Looped), track.Length) then
					play(k, root, c.Volume, c.Offset)
					if k ~= c.Key then lastTake[c.Key], nextTake[c.Key] = k, nil end
				end
			end
		end
	end
end

return Player
