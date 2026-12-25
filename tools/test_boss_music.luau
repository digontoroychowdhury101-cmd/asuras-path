--!nonstrict
-- Boss music (9 Dec 2026, the audio plan's three code gaps): the Twins' enrage track, the minibosses' shared theme and a
-- stinger's duck. The real BossMusic runs on stub sounds, tweens and timers; the AIService hook is cut out of its source and
-- run on stub agents. No track exists yet and nothing here is heard: this checks which Sound is chosen, when, and at what gain.
-- Run from the project root: lune run tools/test_boss_music.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local Rules = require("../src/shared/BossEncounterRules")

local passed, failed = 0, 0
local function check(name: string, condition: any)
	if condition then passed += 1 else failed += 1; print("FAIL " .. name) end
end
local function near(a: number, b: number, slack: number?): boolean return math.abs(a - b) <= (slack or 1e-6) end

-- 1. Rules --------------------------------------------------------------------------------------------------------------
for _, id in { "GrandmasterShen", "VenerableBaize", "SovereignWu", "TwinSentinels" } do
	local base, second = Rules.scoreTracks(id, 2)
	check(id .. ": a second-act track from intensity 2", base == "BossMusic_" .. id and second == "BossMusic_" .. id .. "_P2")
	check(id .. ": the theme alone at intensity 1", select(2, Rules.scoreTracks(id, 1)) == nil)
end
for _, id in { "SlumberingTitan", "AzureWyrm", "Miniboss" } do
	check(id .. ": no second-act track", select(2, Rules.scoreTracks(id, 2)) == nil)
end
check("the Twins stay off the animation prewarm: they have no phase-2 form", Rules.nextPhaseToWarm("TwinSentinels", 1) == nil)
check("duck: 12 dB down is a quarter of the level", near(Rules.duckVolume(1, 12), 0.251189, 1e-5) and near(Rules.duckVolume(0.5, 6), 0.250594, 1e-5))
check("duck: zero or a negative figure never raises the level", Rules.duckVolume(0.5, 0) == 0.5 and Rules.duckVolume(0.5, -6) == 0.5)
do
	local told = {}
	check("announce: an entity is named once", Rules.scoreAnnounce(told, 7) and not Rules.scoreAnnounce(told, 7) and Rules.scoreAnnounce(told, 8))
	local playing, change = Rules.minibossScore(nil, false, "MinibossEngaged", 41)
	check("miniboss score: the first engage starts it", playing == 41 and change == "Start")
	playing, change = Rules.minibossScore(41, false, "MinibossEngaged", 41)
	check("miniboss score: a repeat keeps it", playing == 41 and change == "Keep")
	playing, change = Rules.minibossScore(41, false, "MinibossEngaged", 52)
	check("miniboss score: a second miniboss does not replace the first", playing == 41 and change == "Keep")
	playing, change = Rules.minibossScore(nil, true, "MinibossEngaged", 41)
	check("miniboss score: never over a boss fight", playing == nil and change == "Keep")
	playing, change = Rules.minibossScore(41, false, "MinibossDisengaged", 52)
	check("miniboss score: another foe breaking off changes nothing", playing == 41 and change == "Keep")
	playing, change = Rules.minibossScore(41, false, "MinibossDisengaged", 41)
	check("miniboss score: its own break-off stops it", playing == nil and change == "Stop")
	playing, change = Rules.minibossScore(41, false, "KO", 41)
	check("miniboss score: its KO stops it", playing == nil and change == "Stop")
	playing, change = Rules.minibossScore(nil, false, "KO", 41)
	check("miniboss score: a KO with nothing playing stops nothing", playing == nil and change == "Keep")
end

-- 2. The real BossMusic on stub sounds -----------------------------------------------------------------------------------
local clock, timers, tweens = 0, {}, {}
local function advance(seconds: number)
	clock += seconds
	for i = #timers, 1, -1 do
		local item = timers[i]
		if item.At <= clock + 1e-9 then table.remove(timers, i); item.Run() end
	end
end
local function sound(name: string, id: string, volume: number)
	local s = { Name = name, SoundId = id, Volume = volume, PlaybackSpeed = 1, Looped = false, IsLoaded = true, Playing = false, ClassName = "Sound" }
	function s:IsA(class) return class == "Sound" end
	function s:Clone() local copy = sound(self.Name, self.SoundId, self.Volume); self.Copy = copy; return copy end
	function s:Play() self.Playing = true end
	function s:Destroy() self.Playing, self.Dead, self.Parent = false, true, nil end
	s.Ended = { Once = function(_, run) s.OnEnded = run end }
	s.Changed = { Connect = function(_, run) s.OnChanged = run; return { Disconnect = function() s.OnChanged = nil end } end }
	s.Loaded = { Once = function() return { Disconnect = function() end } end }
	return s
end
local library, attributes = {}, {}
local SoundService = {}
function SoundService:FindFirstChild(name) return library[name] end
function SoundService:SetAttribute(key, value) attributes[key] = value end
local TweenService, lastTween = {}, nil
function TweenService:Create(object, _info, goal)
	local tween = { Completed = { Once = function() end } }
	function tween:Cancel() self.Cancelled = true end
	lastTween = tween
	function tween:Play()
		for key, value in goal do object[key] = value end -- lands at once: the stub has no frames
		if object.OnChanged then object.OnChanged() end
		table.insert(tweens, { Object = object, Goal = goal, At = clock })
	end
	return tween
end
local musicGroup = { Name = "Music", ClassName = "SoundGroup", Volume = 1 }
local scoreActive = false
local Audio = {
	group = function(s, _name) if s then s.SoundGroup = musicGroup end end,
	bossScore = function(active) scoreActive = active end,
	play = function(key, _parent, volume, looped) local s = sound(key, "rbxassetid://drone", volume); s.Looped, s.Playing = looped, true; return s end,
}
local game = { GetService = function(_, name)
	if name == "SoundService" then return SoundService end
	if name == "TweenService" then return TweenService end
	return { AsurasPath = { Shared = { BossEncounterRules = Rules } } }
end }
local Music = luau.load(fs.readFile("src/client/Controllers/BossMusic.luau"), { debugName = "BossMusic", environment = {
	game = game, script = { Parent = { SpatialAudio = Audio } }, require = function(module) return module end,
	Instance = { new = function(class) return { ClassName = class, Name = class, Volume = 1 } end },
	TweenInfo = { new = function(seconds) return { Time = seconds } end },
	task = { delay = function(seconds, run) table.insert(timers, { At = clock + seconds, Run = run }) end },
} })()
local function author(id: string, second: boolean?)
	library["BossMusic_" .. id] = sound("BossMusic_" .. id, "rbxassetid://" .. id, 0.5)
	if second then library["BossMusic_" .. id .. "_P2"] = sound("BossMusic_" .. id .. "_P2", "rbxassetid://" .. id .. "_P2", 0.5) end
end

author("TwinSentinels", true)
local score = Music.new()
Music.set(score, "TwinSentinels", 1)
check("Twins: the theme plays from the intro", score.Track ~= nil and score.Track.SoundId == "rbxassetid://TwinSentinels" and score.Track.Playing)
Music.set(score, "TwinSentinels", 2)
check("Twins: the enrage switches to the second-act track", score.Track ~= nil and score.Track.SoundId == "rbxassetid://TwinSentinels_P2")
Music.stop(score)

-- A theme with an intro plays it once, then its loop (10 Dec 2026). The intro is a Sound named <theme>_Intro.
do
	author("GrandmasterShen", true)
	local lead = sound("BossMusic_GrandmasterShen_Intro", "rbxassetid://ShenIntro", 0.9)
	library.BossMusic_GrandmasterShen_Intro = lead
	local s = Music.new()
	Music.set(s, "GrandmasterShen", 1)
	local intro, loop = lead.Copy, s.Track
	check("intro: it plays once at the loop's level while the loop waits, already the score's track", intro ~= nil and intro.Playing and not intro.Looped
		and intro.Volume == 0.5 and intro.Parent == loop and loop.SoundId == "rbxassetid://GrandmasterShen" and loop.Looped and not loop.Playing)
	Music.set(s, "GrandmasterShen", 1)
	check("intro: a repeated set starts nothing new", lead.Copy == intro and s.Track == loop and s.Pending == nil)
	intro.OnEnded()
	check("intro: when it ends the loop starts and the intro is gone", loop.Playing and intro.Dead and loop.OnChanged == nil)
	Music.stop(s)
	lead.Copy = nil
	Music.set(s, "GrandmasterShen", 1)
	intro, loop = lead.Copy, s.Track
	Music.stop(s)
	check("intro: a stop during it fades the intro with the loop", intro.Volume == 0 and loop.Volume == 0)
	loop:Destroy(); intro.OnEnded()
	check("intro: ending after the score was stopped starts no loop", not loop.Playing)
	library.BossMusic_GrandmasterShen_Intro = nil
end

author("SlumberingTitan", true) -- a stray _P2 in the place is not a reason to play it
score = Music.new()
Music.set(score, "SlumberingTitan", 1); Music.set(score, "SlumberingTitan", 2)
check("a boss off the second-act table keeps its theme at intensity 2", score.Track ~= nil and score.Track.SoundId == "rbxassetid://SlumberingTitan")
Music.stop(score)

score = Music.new()
Music.set(score, "AzureWyrm", 1)
check("a boss with no authored theme still gets the drone", score.Track ~= nil and score.Track.Name == "BossDrone" and attributes.AsuraBossMusic == "AzureWyrm")
check("the drone plays through the score's group too, so a stinger ducks it", score.Track.SoundGroup ~= musicGroup and score.Track.SoundGroup.Parent == musicGroup)
Music.stop(score)

score = Music.new()
Music.set(score, Rules.MinibossScore, 1)
check("miniboss: no theme in the place, no drone and no boss-music flag", score.Track == nil and attributes.AsuraBossMusic == nil and not scoreActive)
author(Rules.MinibossScore)
Music.set(score, Rules.MinibossScore, 1)
check("miniboss: with its theme in the place it plays", score.Track ~= nil and score.Track.SoundId == "rbxassetid://Miniboss"
	and attributes.AsuraBossMusic == "Miniboss" and scoreActive)
Music.stop(score)

-- The duck
score = Music.new()
Music.duck(score, 12, 0.045)
check("duck: nothing to duck while no score plays", #timers == 0)
Music.set(score, "TwinSentinels", 1)
local bus = score.Track.SoundGroup
check("the score plays through its own group inside the Music bus", bus ~= nil and bus ~= musicGroup and bus.Parent == musicGroup and bus.Volume == 1)
Music.duck(score, 12, 0.045)
check("duck: 12 dB down at once, on the group and not the track", near(bus.Volume, 0.251189, 1e-5) and score.Track.Volume == 0.5)
Music.set(score, "TwinSentinels", 2)
check("duck: a crossfade during the hold lands in the same ducked group", score.Track.SoundGroup == bus and near(bus.Volume, 0.251189, 1e-5))
advance(0.03)
check("duck: still down 30 ms in", near(bus.Volume, 0.251189, 1e-5))
advance(0.02)
check("duck: back to full after the hold", bus.Volume == 1)
Music.duck(score, 12, 0.045)
advance(0.03)
Music.duck(score, 12, 0.045)
advance(0.02)
check("duck: a second duck restarts the hold", near(bus.Volume, 0.251189, 1e-5))
advance(0.03)
check("duck: and releases once, after the newest hold", bus.Volume == 1)
-- a slow release still running when a new duck lands is cancelled, or it keeps writing and undoes the new cut (swarm 20 Dec)
Music.duck(score, 7, 0.3, 0.3)
advance(0.3)
local fading = lastTween
Music.duck(score, 12, 0.045)
check("duck: a new duck cancels a release still fading", fading ~= nil and fading.Cancelled == true and near(bus.Volume, 0.251189, 1e-5))
advance(0.05)
Music.stop(score)
-- a scene's long hush whose fight ends inside it: lifting it works without a track, or the next boss would begin unheard
Music.set(score, "TwinSentinels", 1)
bus = score.Track.SoundGroup
Music.duck(score, 40, 12, 0.3)
Music.stop(score)
Music.duck(score, 0, 0)
check("duck: a hush is lifted after the score has stopped", bus.Volume == 1)
advance(0.05)

-- 3. The AIService hook, cut from source ---------------------------------------------------------------------------------
local ai = fs.readFile("src/server/Services/AIService.luau")
local first = assert(string.find(ai, "-- A miniboss (a mob with a Reward) has a fight theme.", 1, true))
local hook = string.sub(ai, first, assert(string.find(ai, "local function rebuildIgnore()", first, true)) - 1)
local cues = {}
local entities = {}
local Characters = {
	GetEntity = function(id) return entities[id] end,
	Cue = function(kind, id, data) table.insert(cues, { Kind = kind, Source = id, To = "all", Mob = data.mob }) end,
	CueTo = function(player, kind, id, data) table.insert(cues, { Kind = kind, Source = id, To = player, Mob = data.mob }) end,
}
local api = luau.load(hook .. "\nreturn { announce = scoreAnnounce, release = scoreRelease, setMode = setMode }", { debugName = "AIService hook",
	environment = { Characters = Characters, BossRules = Rules } })()
local function agent(id: number, miniboss: boolean)
	return { Id = id, Definition = "HollowBellWarden", Mode = "Idle", ModeSince = 0, ScoreTold = if miniboss then {} else nil }
end
local playerA, playerB = { Id = 1, Player = "A" }, { Id = 2, Player = "B" }
local warden = agent(-10, true)
api.setMode(warden, "Engage", 1)
api.announce(warden, playerA); api.announce(warden, playerA); api.announce(warden, playerA)
check("hook: the player it fights is told once, however many thinks pass",
	#cues == 1 and cues[1].Kind == "MinibossEngaged" and cues[1].To == "A" and cues[1].Source == -10 and cues[1].Mob == "HollowBellWarden")
api.announce(warden, playerB)
check("hook: a second player who joins is told too", #cues == 2 and cues[2].To == "B")
api.announce(warden, { Id = -11 }) -- another foe, no Player
api.announce(warden, nil)
check("hook: a foe or nobody is told nothing", #cues == 2)
api.setMode(warden, "Combat", 2); api.setMode(warden, "StanceBroken", 3); api.setMode(warden, "Alert", 4)
check("hook: the fight's own modes and a search keep the theme", #cues == 2)
api.setMode(warden, "Return", 5)
check("hook: breaking off tells everyone, once", #cues == 3 and cues[3].Kind == "MinibossDisengaged" and cues[3].To == "all" and cues[3].Source == -10)
api.setMode(warden, "Idle", 6); api.release(warden)
check("hook: nothing more once it has been said", #cues == 3)
api.announce(warden, playerA)
check("hook: the next fight tells the same player again", #cues == 4 and cues[4].Kind == "MinibossEngaged")
api.release(warden)
check("hook: removal mid-fight ends it for everyone", #cues == 5 and cues[5].Kind == "MinibossDisengaged")
local sleeper = agent(-13, true)
api.announce(sleeper, playerA) -- struck while it stood idle
api.setMode(sleeper, "Idle", 1) -- and reset before it ever engaged
check("hook: a reset into the mode it is already in still ends the theme", #cues == 7 and cues[7].Kind == "MinibossDisengaged" and cues[7].Source == -13)
table.remove(cues); table.remove(cues)
local guard = agent(-12, false)
api.setMode(guard, "Engage", 1); api.announce(guard, playerA); api.setMode(guard, "Return", 2); api.release(guard)
check("hook: an ordinary foe sends neither cue", #cues == 5)

-- 4. Wiring (text) ---------------------------------------------------------------------------------------------------------
local function has(source: string, text: string): boolean return string.find(source, text, 1, true) ~= nil end
check("AIService: only a mob with a Reward keeps the told list",
	has(ai, 'ScoreTold = if kind == "Mob" and World.Mobs[definition] and World.Mobs[definition].Reward then {} else nil,'))
check("AIService: the foe it is fighting is told", has(ai, 'if target and (agent.Mode == "Combat" or agent.Mode == "Engage") then\n\t\tscoreAnnounce(agent, target)')
	or has(ai, 'if target and (agent.Mode == "Combat" or agent.Mode == "Engage") then\r\n\t\tscoreAnnounce(agent, target)'))
check("AIService: a player who strikes it is told", has(ai, "scoreAnnounce(victim, by)"))
check("AIService: its removal releases the theme", has(ai, "clearThreat(agent)\n\tscoreRelease(agent)\n\tBossTactics.reset(id)")
	or has(ai, "clearThreat(agent)\r\n\tscoreRelease(agent)\r\n\tBossTactics.reset(id)"))
local ui = fs.readFile("src/client/Controllers/InterfaceController.luau")
check("HUD: both miniboss cues reach the score", has(ui, 'cue.Kind == "MinibossEngaged" or cue.Kind == "MinibossDisengaged" then')
	and has(ui, "self:MinibossScore(cue.Kind, cue.Source)"))
check("HUD: the miniboss's KO ends its theme", has(ui, 'event.Kind == "KO" and event.Target == self.MinibossSource then') and has(ui, 'self:MinibossScore("KO", event.Target)'))
check("HUD: the rule decides, and the shared id names the theme",
	has(ui, "EncounterRules.minibossScore(self.MinibossSource, self.BossId ~= nil, kind, source)") and has(ui, "BossMusic.set(self.BossScore, EncounterRules.MinibossScore, 1)"))
check("HUD: a boss intro and the player's own KO forget the miniboss", select(2, string.gsub(ui, "self.MinibossSource = nil", "")) >= 2)
check("BossMusic no longer reads the animation prewarm for its second act", not has(fs.readFile("src/client/Controllers/BossMusic.luau"), "nextPhaseToWarm"))

print(string.format("boss music: %d passed, %d failed (track choice, duck gain and the miniboss cues on stubs; nothing heard, no Studio)", passed, failed))
if failed > 0 then error("boss music checks failed") end
