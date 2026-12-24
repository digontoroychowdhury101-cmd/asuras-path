--!strict
-- Bounded local voice pool. 3D sources always live on a part/attachment, never a Folder.
-- Every voice is released exactly once, whichever comes first: Ended, the lifetime bound (assets
-- that fail permission checks or never load), voice eviction, destruction of the sound or any
-- ancestor, or shutdown. A release never destroys from inside a Destroying callback: that used
-- to re-enter the source part's own destruction and throw locked-Parent errors.
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("AsurasPath")
local Assets = require(Shared.Shared.PresentationAssets)
local Audio = {}
local LIFETIME = 12
local CLIP_LOAD_TIMEOUT = 30
local CLIP_END_MARGIN = 1
local voices: {Sound} = {}
local sources: {[Sound]: BasePart} = {} -- positional voice -> the source part it owns
local timeouts: {[Sound]: thread} = {}
local released: {[Sound]: boolean} = setmetatable({}, {__mode = "k"}) :: any
local zone = "Open"
local rng = Random.new()
-- Bus levels (audio.md section 6): music sits 1.9 dB and ambience 3.1 dB under dialogue and effects, so the score
-- reads over the beds. Each duck multiplies these levels; none resets a bus to unity.
local MUSIC_LEVEL, AMBIENCE_LEVEL = 0.8, 0.7
local function soundGroup(name: string, level: number): SoundGroup
	local existing = SoundService:FindFirstChild(name)
	local group = if existing and existing:IsA("SoundGroup") then existing :: SoundGroup else Instance.new("SoundGroup")
	group.Name, group.Volume, group.Parent = name, level, SoundService
	return group
end
local dialogueGroup = soundGroup("Dialogue", 1)
local effectsGroup = soundGroup("Effects", 1)
local musicGroup = soundGroup("Music", MUSIC_LEVEL)
local ambienceGroup = soundGroup("Ambience", AMBIENCE_LEVEL)
-- Music and ambience sit 5 dB lower while any voice line or bark plays (audio.md section 6: duck 4 to 6 dB);
-- ambience sits a further 4 dB lower while a boss score plays, so the fight's music leads the region's beds.
local DUCK = 10 ^ (-5 / 20)
local BOSS_DUCK = 10 ^ (-4 / 20)
local speaking: {[Sound]: boolean} = {}
local ducked, bossScore = false, false
-- A hush (Audio.hush) takes both buses down a further HUSH dB at 1; it lifts by itself once nobody has called for HUSH_LAPSE seconds.
local HUSH, HUSH_LAPSE = 30, 0.5
local hushed, hushKept = 0, false
local fades: {Tween} = {}
local function mix(seconds: number)
	local gain = (if ducked then DUCK else 1) * 10 ^ (-HUSH * hushed / 20)
	local music, ambience = MUSIC_LEVEL * gain, AMBIENCE_LEVEL * gain * (if bossScore then BOSS_DUCK else 1)
	if seconds <= 0 or hushed > 0 then -- the hush is set frame by frame: a fade still running would write over it
		for _, tween in fades do tween:Cancel() end
		table.clear(fades)
		musicGroup.Volume, ambienceGroup.Volume = music, ambience
		return
	end
	local fade = TweenInfo.new(seconds)
	fades = { TweenService:Create(musicGroup, fade, { Volume = music }), TweenService:Create(ambienceGroup, fade, { Volume = ambience }) }
	for _, tween in fades do tween:Play() end
end
local function duck()
	local down = next(speaking) ~= nil
	if down == ducked then return end
	ducked = down
	mix(if down then 0.25 else 0.8)
end

-- Keep existing combat cues usable while the new owned masters are awaiting upload.
local FALLBACK: {[string]: string} = {
	Clash="rbxasset://sounds/unsheath.wav", Flesh="rbxasset://sounds/swordslash.wav",
	Blunt="rbxasset://sounds/action_jump_land.mp3", Stone="rbxasset://sounds/action_jump_land.mp3",
}
local function cancelTimeout(s: Sound)
	local timeout = timeouts[s]
	if timeout then
		timeouts[s] = nil
		task.cancel(timeout)
	end
end
-- Idempotent. `destroying` = called while `s` or an ancestor is already being destroyed.
local function release(s: Sound, destroying: boolean?)
	if released[s] then return end
	released[s] = true
	if speaking[s] then speaking[s] = nil; duck() end
	cancelTimeout(s)
	local index = table.find(voices, s)
	if index then table.remove(voices, index) end
	local source = sources[s]
	sources[s] = nil
	if destroying then
		-- Finish the source part after the current destruction instead of re-entering it.
		if source then task.defer(function() if source.Parent then source:Destroy() end end) end
	else
		(source or s):Destroy() -- its Destroying callback finds `s` already released
	end
end
local function scheduleRelease(s: Sound, seconds: number)
	cancelTimeout(s)
	timeouts[s] = task.delay(seconds, function()
		timeouts[s] = nil
		release(s)
	end)
end
function Audio.stop(s: Sound?)
	if s then release(s) end
end
function Audio.zone(value: string) zone = value end
function Audio.id(key: string): string
	local folder = SoundService:FindFirstChild("AsuraAudio")
	local template = folder and folder:FindFirstChild(key)
	if template and template:IsA("Sound") and template.SoundId ~= "" then return template.SoundId end
	local owned = (Assets.Audio :: {[string]: string})[key]
	return if owned and owned ~= "" then owned else FALLBACK[key] or ""
end
-- `region` plays one slice of the clip (a footstep out of a take of several); pass a lifetime that covers it.
function Audio.play(key: string, parent: Instance, volume: number?, looped: boolean?, pitch: number?, lifetime: (number | "ClipLength")?, region: NumberRange?): Sound?
	local id = Audio.id(key)
	if id == "" then return nil end
	for i = #voices, 1, -1 do if voices[i].Parent == nil then release(voices[i]) end end
	local dialogue = key:sub(1, 6) == "Voice_" or key:sub(1, 5) == "Bark_"
	if #voices >= Assets.Limits.Voices then
		-- Speech outranks effects. A full pool gives up its oldest effect first; only another line may cut a line,
		-- so a burst of combat sounds never silences an NPC mid-sentence. Looped beds are never cut.
		local victim: Sound? = nil
		for _, voice in voices do
			if not voice.Looped and voice.SoundGroup ~= dialogueGroup then victim = voice; break end
		end
		if not victim and dialogue then
			for _, voice in voices do if not voice.Looped then victim = voice; break end end
		end
		if not victim then return nil end
		release(victim)
	end
	local s = Instance.new("Sound")
	s.Name, s.SoundId, s.Volume = "Asura_" .. key, id, math.clamp(volume or 0.6, 0, 1.4) * ((Assets :: any).AudioGain and (Assets :: any).AudioGain[key] or 1)
	s.SoundGroup = if dialogue then dialogueGroup else effectsGroup
	s.RollOffMode, s.RollOffMinDistance, s.RollOffMaxDistance = Enum.RollOffMode.InverseTapered, 7, 120
	s.PlaybackSpeed = pitch or (if looped then 1 else rng:NextNumber(0.95, 1.05))
	s.Looped = looped == true
	local start = (Assets :: any).AudioStart and (Assets :: any).AudioStart[key]
	if start and not region then region = NumberRange.new(start, 60000) end -- 60000: to the clip's end (the engine's own default)
	if region then
		s.PlaybackRegionsEnabled, s.PlaybackRegion = true, region
	end
	if (Assets :: any).AudioRumble and (Assets :: any).AudioRumble[key] then
		local cut = Instance.new("EqualizerSoundEffect")
		cut.LowGain, cut.MidGain, cut.HighGain, cut.Parent = -40, 0, 0, s
	end
	if zone ~= "Open" and parent ~= SoundService then
		local reverb = Instance.new("ReverbSoundEffect")
		reverb.DecayTime = if zone == "Ravine" then 2.4 else 1.5
		reverb.Density, reverb.Diffusion, reverb.DryLevel, reverb.WetLevel = 0.6, 0.7, 0, -17
		reverb.Parent = s
		local eq = Instance.new("EqualizerSoundEffect")
		eq.LowGain, eq.MidGain, eq.HighGain, eq.Parent = 1.5, -1, -3, s
	end
	s.Parent = parent; table.insert(voices, s)
	s.Destroying:Once(function() release(s, true) end)
	if not s.Looped then
		s.Ended:Once(function() release(s) end)
		if lifetime == "ClipLength" then
			local function setClipTimeout()
				if released[s] then return end
				local seconds = if s.TimeLength > 0 and s.PlaybackSpeed > 0
					then s.TimeLength / s.PlaybackSpeed + CLIP_END_MARGIN else CLIP_LOAD_TIMEOUT
				scheduleRelease(s, seconds)
			end
			if not s.IsLoaded then s.Loaded:Once(setClipTimeout) end
			setClipTimeout()
		else
			scheduleRelease(s, lifetime or LIFETIME)
		end
	end
	s:Play()
	if dialogue then speaking[s] = true; duck() end
	return s
end
-- Soundscape and boss music file their looped beds here so a voice line can duck them.
function Audio.group(s: Sound?, name: "Music" | "Ambience")
	if s then s.SoundGroup = if name == "Music" then musicGroup else ambienceGroup end
end
-- BossMusic calls this as a boss score starts and ends: the region's ambience eases 4 dB down under the fight.
function Audio.bossScore(active: boolean)
	if active == bossScore then return end
	bossScore = active
	mix(0.8)
end
-- Skarn's hush: music and ambience sink to almost nothing at 1 and stand at their own levels at 0. Call it every frame while it
-- lasts (`quiet` is SkarnStorm's Quiet); tracks play on, so the score returns in time. Effects and speech are untouched.
function Audio.hush(quiet: number)
	hushKept = true
	quiet = math.clamp(quiet, 0, 1)
	if quiet == hushed then return end
	local fresh = hushed == 0
	hushed = quiet
	mix(0)
	if not fresh then return end
	task.spawn(function() -- the caller may vanish mid-hush (he dies, streams out, the player leaves): never stay silent
		while hushed > 0 do
			hushKept = false
			task.wait(HUSH_LAPSE)
			if hushed > 0 and not hushKept then hushed = 0; mix(0.8) end
		end
	end)
end
function Audio.voiceKey(npc: string, node: string): string
	return "Voice_" .. npc .. "_" .. node
end
function Audio.playDialogue(npc: string, node: string): Sound?
	return Audio.play(Audio.voiceKey(npc, node), SoundService, nil, false, 1, "ClipLength")
end
function Audio.characterDelay(length: number, count: number): number
	if length <= 0 or count <= 0 then return 0.022 end
	return math.clamp(length / count, 0.012, 0.06)
end
-- World-space cue on its own invisible source part; the part lives exactly as long as the voice.
function Audio.at(key: string, position: Vector3, volume: number?, looped: boolean?): Sound?
	if Audio.id(key) == "" then return nil end
	local p = Instance.new("Part")
	p.Name, p.Size, p.Position, p.Transparency = "AsuraAudioSource", Vector3.one * 0.1, position, 1
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.Parent = workspace
	local s = Audio.play(key, p, volume, looped)
	if s then sources[s] = p else p:Destroy() end
	return s
end
-- Fetches keys' clips in the background and keeps one silent Sound of each, so every play starts on time: a cold clip comes up to
-- 0.9 s late, and one that nothing holds went cold again within 8 s (heavy blows on Voss, film of version 846, 24 Dec).
local kept: {[string]: Sound} = {}
function Audio.preload(keys: {string})
	local sounds = {}
	for _, key in keys do
		local id = Audio.id(key)
		if id ~= "" and not kept[id] then
			local s = Instance.new("Sound")
			s.Name, s.SoundId = "Kept_" .. key, id
			s.Parent = SoundService
			kept[id] = s
			table.insert(sounds, s)
		end
	end
	if #sounds > 0 then
		task.spawn(function() pcall(game:GetService("ContentProvider").PreloadAsync, game:GetService("ContentProvider"), sounds) end)
	end
end
-- Live counts for diagnostics and regression checks (sources never outnumber voices).
function Audio.stats(): {Voices: number, Sources: number}
	local count = 0
	for _ in sources do count += 1 end
	return { Voices = #voices, Sources = count }
end
function Audio.destroy()
	for i = #voices, 1, -1 do release(voices[i]) end
	table.clear(voices); table.clear(speaking); duck(); Audio.bossScore(false); Audio.hush(0); zone = "Open"
end
return Audio
