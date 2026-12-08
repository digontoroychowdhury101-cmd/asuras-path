--!strict
-- ModuleScript: ReplicatedStorage/StylVfxProto/Client/CuePlayer
-- Plays an effect's sound cues (shared/SoundCues) through SpatialAudio: an AudioPlayer wired to an AudioEmitter on an
-- Attachment at the effect, heard by the listener SoundService.DefaultListenerLocation creates. The Attachment lives
-- under Terrain, so a tail outlives the effect that started it; it is removed when the sound ends. A cue with no
-- asset only counts in Requested, which the look-dev checks read.
local Shared = (script.Parent :: Instance).Parent:WaitForChild("Shared")
local Cues = require(Shared:WaitForChild("SoundCues")) :: any

local CuePlayer = {}
CuePlayer.Requested = {} :: { [string]: number }
-- Longest a cue may hold its Attachment if Ended never fires (an asset that fails to load).
CuePlayer.MaxSeconds = 12

function CuePlayer.play(sound: string, at: Vector3): Attachment?
	CuePlayer.Requested[sound] = (CuePlayer.Requested[sound] or 0) + 1
	local id = Cues.asset(sound)
	if not id then
		return nil
	end
	local holder = Instance.new("Attachment")
	holder.Name = "Cue_" .. sound
	holder.Position = at
	local emitter = Instance.new("AudioEmitter")
	emitter.Parent = holder
	local player = Instance.new("AudioPlayer")
	player.Asset = id
	player.Parent = holder
	local wire = Instance.new("Wire")
	wire.SourceInstance = player
	wire.TargetInstance = emitter
	wire.Parent = holder
	holder.Parent = workspace.Terrain
	player.Ended:Once(function()
		holder:Destroy()
	end)
	task.delay(CuePlayer.MaxSeconds, function()
		if holder.Parent then
			holder:Destroy()
		end
	end)
	player:Play()
	return holder
end

-- Plays every cue in `list` that falls in (last, now] at `at`; returns `now` to pass as the next `last`.
function CuePlayer.step(list: { any }, last: number, now: number, at: Vector3): number
	for _, cue in Cues.due(list, last, now) do
		CuePlayer.play(cue.sound, at)
	end
	return now
end

return CuePlayer
