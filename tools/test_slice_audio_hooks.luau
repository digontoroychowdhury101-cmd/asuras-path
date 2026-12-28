--!strict
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local task = require("@lune/task")
local Assets = require("../src/shared/PresentationAssets")
local Strike = require("../src/simulation/StrikeGeometry")
local Weapons = require("../src/simulation/WeaponSchema")
local Vector3 = roblox.Vector3

local passed, failed = 0, 0
local function check(ok: boolean, message: string)
	if ok then
		passed += 1
	else
		failed += 1
		print("FAIL " .. message)
	end
end

local function load(name: string, environment: {[string]: any}): any
	local path = "src/client/Controllers/" .. name .. ".luau"
	return luau.load(fs.readFile(path), { debugName = path, environment = environment })()
end

local function signal(): any
	local pending: {()->()} = {}
	return {
		Once = function(_, callback: ()->()) table.insert(pending, callback) end,
		Fire = function()
			local callbacks = table.clone(pending)
			table.clear(pending)
			for _, callback in callbacks do callback() end
		end,
	}
end

local instances: {any} = {}
local function new(class: string): any
	local item: any = { Name = class, TimeLength = 0, Destroying = signal(), Ended = signal(), Loaded = signal() }
	function item:IsA(name: string) return class == name or (class == "Part" and name == "BasePart") end
	function item:Play() self.IsPlaying = true end
	function item:Destroy()
		self.Parent, self.IsPlaying = nil, false
		self.Destroying:Fire()
		for _, child in instances do
			if child.Parent == self then child:Destroy() end
		end
	end
	function item:FindFirstChild(name: string): any
		for _, child in instances do
			if child.Parent == self and child.Name == name then return child end
		end
		return nil
	end
	function item:GetAttribute(name: string): any return self[name] end
	table.insert(instances, item)
	return item
end

local soundService, workspace = new("SoundService"), new("Workspace")
local forge = Vector3.new(-86, 603, 899)
local region = "Sanctuary"
local shared = {
	Simulation = { StrikeGeometry = Strike, WeaponSchema = Weapons },
	Shared = {
		PresentationAssets = Assets,
		SfxCues = require("../src/shared/SfxCues"),
		CombatCueNames = require("../src/shared/CombatCueNames"),
		CombatSettings = require("../src/shared/CombatSettings"),
		QuestRules = { Guard = "Fo01_A" },
		WorldDefinitions = { regionAt = function() return region end },
		EnvironmentProfiles = { acoustics = function() return "Open" end },
		Overworld = { Vesperhold = { X = 0, Y = 0, Z = 0, Yaw = 0 }, Nodes = {
			S4_LakeMargin = { Position = Vector3.zero }, G3_Crossing = { Position = Vector3.zero },
		}, Courts = { AzureWyrm = { Arena = { Center = Vector3.new(0, 0, 100000) }, Floor = 0 } } }, -- the crown sits far off: no summit wind here
		VesperholdLayout = { Firelight = {} },
		ShenLakeRules = { PhaseAttribute = "AsuraShenLakePhase" },
		LandmarkLayout = {
			Landmarks = { Bellwood = { Origin = Vector3.zero, Yaw = 0, Tunnel = { Path = {} }, Basin = { TempleTop = 0 } } },
			basinCentre = function() return Vector3.zero end,
			basinLevels = function() return 0, 0 end,
			gateSpot = function() return Vector3.zero end,
			templeSpot = function() return Vector3.zero end,
			basinEllipse = function() return math.huge end,
		},
	},
}
-- CollectionService: the soundscape files every AsuraAmbienceBed sound (the server's waterfall roar) on the Ambience bus.
local bedTag = "AsuraAmbienceBed"
local tagged: {any} = {}
local tagLinks: {[any]: boolean} = {}
local tags = {
	GetTagged = function(_, tag: string) return if tag == bedTag then table.clone(tagged) else {} end,
	GetInstanceAddedSignal = function(_, tag: string)
		return { Connect = function(_, callback: (any) -> ())
			local link: any = { Tag = tag, Callback = callback }
			link.Disconnect = function() tagLinks[link] = nil end
			tagLinks[link] = true
			return link
		end }
	end,
}
local function addTagged(item: any)
	table.insert(tagged, item)
	for link in tagLinks do
		if link.Tag == bedTag then link.Callback(item) end
	end
end
local function bedLinks(): number
	local count = 0
	for link in tagLinks do
		if link.Tag == bedTag then count += 1 end
	end
	return count
end
local services: {[string]: any} = {
	CollectionService = tags,
	SoundService = soundService,
	ContentProvider = { PreloadAsync = function() end },
	Players = { LocalPlayer = new("Player") },
	ReplicatedStorage = { WaitForChild = function() return shared end },
	TweenService = { Create = function(_, sound, _, goal)
		local complete = signal()
		return { Completed = complete, Play = function() sound.Volume = goal.Volume; complete:Fire() end }
	end },
}
local elapsed = 1
local environment = {
	game = { GetService = function(_, name: string) return assert(services[name], name) end },
	Instance = { new = new }, workspace = workspace, NumberRange = { new = function(low, high) return { Min = low, Max = high } end },
	Vector3 = Vector3, CFrame = roblox.CFrame, Color3 = roblox.Color3, Enum = roblox.Enum,
	TweenInfo = { new = function() return {} end }, task = task,
	Random = { new = function() return { NextNumber = function() return 1.05 end } end },
	require = function(module: any) return module end,
	os = { clock = function() return elapsed end }, pcall = pcall,
}
local Audio = load("SpatialAudio", environment)
local function noop() end
local presentation = { new = function()
	return { Event = noop, burst = noop, ring = noop, blood = noop, Destroy = noop }
end }
local controllers = table.clone(environment) :: any
controllers.script = { Parent = {
	SpatialAudio = Audio, CombatVfx = presentation, HitLooks = { on = function() return false end, parries = function() return false end, frames = function() end }, CombatFeedback = presentation, ParryClash = { told = function() return false end }, WeaponTrails = presentation,
	SkinWeaponFx = presentation, EnemyDissolve = presentation, FighterAnimations = presentation,
	Footsteps = { start = noop, stop = noop }, SkillAudio = { foe = noop },
} }
local GameFeel = load("GameFeelController", controllers)
local Soundscape = load("SoundscapeController", controllers)

local own: any = { Id = 1, Kind = "Player", Root = { Position = forge }, Model = new("Model"), Snapshot = { State = "Idle", ActiveHP = 100, MaxHP = 100 } }
local enemy: any = { Id = 2, Kind = "Enemy", Root = { Position = forge + Vector3.xAxis }, Model = new("Model") }
local other: any = { Id = 3, Kind = "Player", Root = { Position = forge + Vector3.zAxis }, Model = new("Model") }
local actors: {[number]: any} = { own, enemy, other }
local sendEvent, sendCue
local state = {
	Own = function() return own end,
	Get = function(_, id: number) return actors[id] end,
	OnEvent = function(_, callback) sendEvent = callback; return noop end,
	OnCue = function(_, callback) sendCue = callback; return noop end,
}
local feel = GameFeel.new(state, {})
local roar = new("Sound")
roar.Name = "WaterfallRoar"
table.insert(tagged, roar)
local space = Soundscape.new(setmetatable({ Entities = {} }, { __index = state }), { State = "" })
local ambience = soundService:FindFirstChild("Ambience")
check(ambience ~= nil and roar.SoundGroup == ambience and bedLinks() == 1,
	"a tagged server loop already streamed in is filed on the Ambience bus, and the soundscape listens for more")
local streamed, folder = new("Sound"), new("Folder")
addTagged(streamed)
addTagged(folder)
check(streamed.SoundGroup == ambience and folder.SoundGroup == nil, "one that streams in later is filed too; a tagged non-Sound is left alone")
local function event(kind: string, source: number, target: number, value: number?, time: number?)
	assert(sendEvent)({ Kind = kind, Source = source, Target = target, Value = value or 0, Time = time or 10.1 })
end
local function cue(source: number)
	assert(sendCue)({ Kind = "WeaponReinforced", Source = source, Data = { level = 1 } })
end
local function live(key: string): (any, number)
	local first, count = nil, 0
	for _, item in instances do
		if item.Name == "Asura_" .. key and item.Parent and item.IsPlaying then
			first, count = first or item, count + 1
		end
	end
	return first, count
end

local ids = Assets.Audio :: {[string]: string}
-- The hook checks start every slice slot blank and fill it themselves; the shipped ids are kept for the ledger check.
local shipped = table.clone(ids)
for _, key in { "BladeClash", "Deflect", "HeavyImpactArmour", "EnemyDefeat", "PlayerHurt", "StanceBreak", "HeartbeatLowHealth", "AnvilHammer", "ForgeInterior" } do
	ids[key] = ""
end
local upload = "rbxassetid://1"
local weapon = Weapons.get("Unarmed")
local function strike(move: any)
	enemy.Model.AsuraStrike = Strike.encode({ Arc = 90, Reach = 10, Lunge = 0, Yaw = 0, Start = 10, Active = 0.2,
		Weapon = weapon.Id, Move = move.Id, Baked = false, Bonus = 0, Scale = 1 })
end
local hooks = {
	{ Key = "BladeClash", Legacy = "Clash", Fire = function() event("Block", 1, 2) end },
	{ Key = "BladeClash", Legacy = "Clash", Fire = function() event("GuardBreak", 1, 2) end },
	{ Key = "Deflect", Legacy = "Clash", Fire = function() event("DeflectSpark", 1, 2) end },
	{ Key = "HeavyImpactArmour", Legacy = "Clash", Fire = function() event("Armored", 1, 2, 12) end },
	{ Key = "HeavyImpactArmour", Legacy = "Flesh", Fire = function() strike(weapon.Heavy); event("Hit", 2, 3, 12) end },
	{ Key = "HeavyImpactArmour", Legacy = "Flesh", Fire = function() strike(weapon.Heavy); event("CounterHit", 2, 3, 12) end },
	{ Key = "EnemyDefeat", Fire = function() event("KO", 1, 2) end },
	{ Key = "PlayerHurt", Fire = function() event("Hit", 2, 1, 10) end },
	{ Key = "PlayerHurt", Fire = function()
		assert(sendEvent)({ Kind = "Hit", Source = 2, Target = 1, Value = 10, Time = 10.1, Point = Vector3.zero })
	end },
	{ Key = "PlayerHurt", Fire = function() event("Block", 2, 1, 1) end },
	{ Key = "PlayerHurt", Fire = function() event("KO", 0, 1, 10) end },
	{ Key = "StanceBreak", Legacy = "Clash", Fire = function() event("StanceBreak", 1, 2) end },
	{ Key = "AnvilHammer", Fire = function() cue(1) end },
}
for index, hook in hooks do
	local label = hook.Key .. " hook " .. index
	hook.Fire()
	check(ids[hook.Key] == "" and live(hook.Key) == nil, label .. " stays silent with a blank ID")
	if hook.Legacy then check(live(hook.Legacy) ~= nil, label .. " keeps its current sound while blank") end
	Audio.destroy()
	ids[hook.Key] = upload
	hook.Fire()
	local sound, count = live(hook.Key)
	check(count == 1 and sound.SoundId == upload and sound.SoundGroup.Name == "Effects", label .. " plays on Effects with an ID")
	if hook.Legacy then check(live(hook.Legacy) == nil, label .. " replaces the corresponding legacy sound") end
	Audio.destroy()
	ids[hook.Key] = ""
	elapsed += 1
end

ids.BladeClash, ids.StanceBreak = upload, upload
event("Block", 1, 2)
elapsed += 0.079
event("GuardBreak", 1, 2)
event("StanceBreak", 1, 2)
local _, clashes = live("BladeClash")
check(clashes == 1 and live("StanceBreak") ~= nil and live("Clash") == nil, "79 ms suppresses the same key while other keys play")
elapsed += 0.002
event("Block", 1, 2)
_, clashes = live("BladeClash")
check(clashes == 2, "81 ms permits the next play of the same key")
ids.BladeClash, ids.StanceBreak = "", ""
Audio.destroy()

ids.EnemyDefeat, ids.PlayerHurt, ids.AnvilHammer, ids.HeavyImpactArmour = upload, upload, upload, upload
event("KO", 2, 3, 10)
event("KO", 2, 1, 0)
event("Hit", 2, 1, 0)
event("GuardBreak", 2, 1, 20)
cue(3)
check(live("EnemyDefeat") == nil, "player KOs stay silent on EnemyDefeat")
check(live("PlayerHurt") == nil, "damage-free events and another player's damage stay silent on PlayerHurt")
check(live("AnvilHammer") == nil, "another player's reinforcement stays silent")
Audio.destroy()
elapsed += 1
strike(weapon.Heavy)
event("Hit", 2, 3, 1, 12)
strike(weapon.Light[1])
event("Hit", 2, 3, 1)
check(live("HeavyImpactArmour") == nil, "stale heavy strike records and light hits stay silent on HeavyImpactArmour")
Audio.destroy()

local function tick() space:Update(0.15) end
own.Snapshot.ActiveHP = 29
tick()
check(ids.HeartbeatLowHealth == "" and live("HeartbeatLowHealth") == nil, "blank heartbeat ID stays silent at low health")
check(ids.ForgeInterior == "" and live("ForgeInterior") == nil, "blank forge ID stays silent at the smith")

ids.HeartbeatLowHealth = upload
own.Snapshot.ActiveHP = 30
tick()
check(live("HeartbeatLowHealth") == nil, "exactly 30 percent does not start the heartbeat")
own.Snapshot.ActiveHP = 29
tick()
local pulse = live("HeartbeatLowHealth")
check(pulse ~= nil and pulse.Looped and pulse.Volume == 0 and pulse.Parent == soundService and pulse.PlaybackSpeed == 1,
	"below 30 percent starts a silent, nonpositional loop ready to fade in")
space:Update(0.075)
check(pulse.Volume > 0 and pulse.Volume < 0.22, "heartbeat fades in between environment ticks")
own.Snapshot.ActiveHP = 40
for _ = 1, 5 do tick() end
local playing, pulses = live("HeartbeatLowHealth")
check(playing == pulse and pulses == 1 and pulse.Volume == 0.22, "40 percent holds a single heartbeat at the mix cap")
own.Snapshot.ActiveHP = 41
tick()
check(pulse.Volume > 0 and pulse.Volume < 0.22, "above 40 percent starts a fade out")
own.Snapshot.ActiveHP = 29
tick()
playing, pulses = live("HeartbeatLowHealth")
check(playing == pulse and pulses == 1, "dropping below 30 during a fade reuses the same heartbeat")
own.Snapshot.ActiveHP = 41
tick()
own.Snapshot.ActiveHP = 35
for _ = 1, 5 do tick() end
check(live("HeartbeatLowHealth") == nil, "the fade finishes in the hysteresis band after recovery")
own.Snapshot.ActiveHP = 29
tick()
own.Snapshot.State = "KO"
space:Update(0.01)
check(live("HeartbeatLowHealth") == nil, "KO immediately releases the heartbeat")
own.Snapshot.State = "Idle"
tick()
check(live("HeartbeatLowHealth") ~= nil, "a living low-health snapshot can start it again")
own.Root = { Position = forge }
own.Snapshot.ActiveHP = 35
space:Update(0.01)
check(live("HeartbeatLowHealth") == nil, "a replacement root clears the heartbeat and its hysteresis")

ids.ForgeInterior = upload
own.Root.Position = forge + Vector3.xAxis * 59
tick()
local bed = live("ForgeInterior")
check(bed ~= nil and bed.Looped and bed.Parent.Position == forge and bed.RollOffMaxDistance == 60,
	"inside 60 studs starts a positional loop at Gao's forge")
check(bed.SoundGroup == soundService:FindFirstChild("Ambience"), "the forge bed sits in the Ambience group, which dialogue ducks")
own.Root.Position = forge + Vector3.xAxis * 61
tick()
check(live("ForgeInterior") == nil and Audio.stats().Sources == 0, "outside 60 studs immediately releases the forge source")
own.Root.Position = forge
tick()
local _, beds = live("ForgeInterior")
check(beds == 1, "rapid reentry starts one forge loop")
region = "Forest"
tick()
check(live("ForgeInterior") == nil, "forge loop requires Sanctuary")
region = "Sanctuary"
own.Snapshot.ActiveHP = 25
tick()
local actor = own
own = nil
tick()
check(live("ForgeInterior") == nil and live("HeartbeatLowHealth") == nil, "losing the local character releases both loops")
own = actor
tick()
space:Destroy()
feel:Destroy()
check(Audio.stats().Voices == 0 and Audio.stats().Sources == 0, "controller teardown releases audio voices and sources")
check(bedLinks() == 0, "controller teardown disconnects its ambience-bed tag link")

-- The voice cap keeps speech: a full pool gives up its oldest effect, never a line being spoken, and only another
-- line may cut a line. Looped beds are never cut.
local cap = Assets.Limits.Voices
local lineKey: string? = nil
for key, id in Assets.Audio :: {[string]: string} do
	if key:sub(1, 6) == "Voice_" and id ~= "" then lineKey = key; break end
end
check(lineKey ~= nil, "a voiced dialogue key exists for the cap checks")
local spoken = lineKey or "Voice_Missing"
local effects = {}
for index = 1, cap do effects[index] = Audio.play("Clash", soundService, 0.5) end
check(Audio.stats().Voices == cap, "effects fill the pool to its cap")
local line = Audio.play(spoken, soundService, nil, false, 1, "ClipLength")
check(line ~= nil and line.Parent == soundService and effects[1].Parent == nil and effects[2].Parent == soundService,
	"a line in a full pool cuts the oldest effect only")
Audio.destroy()
local lines = {}
for index = 1, cap do lines[index] = Audio.play(spoken, soundService, nil, false, 1, "ClipLength") end
local refused = Audio.play("Clash", soundService, 0.5)
local kept = true
for _, sound in lines do kept = kept and sound.Parent == soundService end
check(refused == nil and kept and Audio.stats().Voices == cap, "an effect never cuts a line: a pool of speech refuses it")
local newest = Audio.play(spoken, soundService, nil, false, 1, "ClipLength")
check(newest ~= nil and lines[1].Parent == nil and lines[2].Parent == soundService, "a new line cuts the oldest line")
Audio.destroy()
local loops = {}
for index = 1, cap do loops[index] = Audio.play("Clash", soundService, 0.5, true) end
local looseEffect, looseLine = Audio.play("Clash", soundService, 0.5), Audio.play(spoken, soundService)
local held = true
for _, sound in loops do held = held and sound.Parent == soundService end
check(looseEffect == nil and looseLine == nil and held, "looped beds are never cut, by an effect or by a line")
Audio.destroy()
check(Audio.stats().Voices == 0 and Audio.stats().Sources == 0, "the cap checks leave no voice behind")

-- The upload ledger and the Audio slots agree: an Approved row is wired with its own id, any other row stays blank.
-- Rows are read by pattern (the Lune shim has no JSON decoder); each row lists cueKey and assetId first.
-- A canon re-voice (assets/CANON_REVOICE_UPLOADED.json) replaces its key's slice id in place: once Approved, the slot
-- carries the re-voice id and the slice row stands as history.
local revoiced: { [string]: string } = {}
local revoices = 0
for key, id, state in string.gmatch(fs.readFile("assets/CANON_REVOICE_UPLOADED.json"), '"cueKey": "([%w_]+)",%s*"assetId": "([^"]+)".-"moderationState": "(%a+)"') do
	revoices += 1
	if state == "Approved" then revoiced[key] = id end
end
check(revoices == 2, "the canon re-voice ledger lists both re-voices")
-- The monk's tagged retake (creator, 20 Dec) replaces its slice id the same way; the Group B ledger keeps the old id.
local monk = 0
for id, key, state in string.gmatch(fs.readFile("assets/SFX_GROUPB20_UPLOADED.json"), '"assetId": "(%d+)",[^}]-"key": "(Bark_[%w_]+)",[^}]-"moderationState": "(%a+)"') do
	monk += 1
	if state == "Approved" then revoiced[key] = "rbxassetid://" .. id end
end
check(monk == 1, "the Group B ledger replaces one slice bark")
-- Lin's second voice (creator, 24 Dec) replaces all twelve of her world lines; the older ledgers keep her first ids.
local lin = 0
for key, id, state in string.gmatch(fs.readFile("assets/SFX_LIN_WORLD_UPLOADED.json"), '"cueKey": "(Voice_Lin_%w+)",%s*"assetId": "([^"]+)".-"moderationState": "(%a+)"') do
	lin += 1
	if state == "Approved" then revoiced[key] = id end
	check(state == "Approved" and shipped[key] == id, key .. " speaks in Lin's second voice")
end
check(lin == 12, "the ledger of Lin's second voice lists her twelve world lines")
local ledger = fs.readFile("assets/RD_SLICE_AUDIO_UPLOADED.json")
local rows = 0
for key, id, state in string.gmatch(ledger, '"cueKey": "([%w_]+)",%s*"assetId": "([^"]+)".-"moderationState": "(%a+)"') do
	rows += 1
	local slot = shipped[key]
	check(type(slot) == "string", key .. " has an Audio slot")
	if revoiced[key] then
		check(slot == revoiced[key], key .. " carries its Approved re-voice id")
	elseif state == "Approved" then
		check(slot == id, key .. " carries its Approved ledger id")
	else
		check(slot == "", key .. " stays blank until moderation approves it")
	end
end
check(rows == 35, "the slice ledger lists all 35 uploads")

-- Damage with no combat event (falls, hazards, burns) plays PlayerHurt at 0.45, read from own.Snapshot as the
-- heartbeat reads it; one combat hit keeps one cue, its own, whichever of its event and health drop arrives first.
do
	(presentation :: any).new = function()
		return { Event = noop, burst = noop, ring = noop, blood = noop, Update = noop, Destroy = noop }
	end
	local hurt = GameFeel.new(state, {})
	local function frames(seconds: number)
		for _ = 1, math.round(seconds * 60) do
			elapsed += 1 / 60
			hurt:Update(1 / 60)
		end
	end
	local function fresh()
		Audio.destroy()
		elapsed += 1
	end
	own.Snapshot = { State = "Idle", ActiveHP = 100, MaxHP = 100 }
	ids.PlayerHurt = ""
	frames(0.1)
	own.Snapshot.ActiveHP = 90
	frames(0.5)
	check(live("PlayerHurt") == nil, "a fall stays silent while PlayerHurt is blank")
	ids.PlayerHurt = upload
	fresh()
	own.Snapshot.ActiveHP = 70
	frames(0.15)
	local fall, falls = live("PlayerHurt")
	frames(1)
	local _, after = live("PlayerHurt")
	check(falls == 1 and after == 1 and fall.Volume == 0.45 and fall.Parent == soundService,
		"a fall plays one nonpositional hurt cue at 0.45 within 0.15 s, and only once")

	fresh()
	event("Hit", 2, 1, 10)
	frames(1 / 60)
	own.Snapshot.ActiveHP = 60
	frames(1)
	local hit, hits = live("PlayerHurt")
	check(hits == 1 and hit.Volume == 0.65, "a hit whose event arrives first plays one hurt cue, the combat one")
	fresh()
	own.Snapshot.ActiveHP = 50
	frames(0.05)
	event("Hit", 2, 1, 10)
	frames(1)
	hit, hits = live("PlayerHurt")
	check(hits == 1 and hit.Volume == 0.65, "a hit whose health drop arrives first plays one hurt cue, the combat one")

	fresh()
	for _ = 1, 10 do
		own.Snapshot.ActiveHP -= 2
		frames(0.1)
	end
	frames(0.5)
	local _, burns = live("PlayerHurt")
	check(burns >= 1 and burns <= 3, "burn ticks every 0.1 s for 1 s play at least one and at most three hurt cues")
	fresh()
	for _ = 1, 7 do
		own.Snapshot.ActiveHP -= 0.125
		frames(1 / 30)
	end
	frames(0.2)
	local early = live("PlayerHurt")
	own.Snapshot.ActiveHP -= 0.125
	frames(0.2)
	local _, slow = live("PlayerHurt")
	check(early == nil and slow == 1, "a burn losing under 1 HP a sample sounds once its loss reaches 1 HP")

	fresh()
	own.Snapshot.ActiveHP = 90
	frames(0.5)
	check(live("PlayerHurt") == nil, "a heal plays no hurt cue")
	fresh()
	own.Snapshot.ActiveHP, own.Snapshot.MaxHP = 72, 80
	frames(0.5)
	check(live("PlayerHurt") == nil, "a lower maximum rescales health without a hurt cue")
	fresh()
	own.Snapshot.ActiveHP = 60
	frames(0.05)
	own.Snapshot.ActiveHP, own.Snapshot.State = 0, "KO"
	frames(0.5)
	check(live("PlayerHurt") == nil, "KO plays no hurt cue, not even for a loss still waiting on its event")
	fresh()
	own.Snapshot = nil
	frames(0.1)
	own.Model, own.Root = new("Model"), { Position = forge }
	own.Snapshot = { State = "Idle", ActiveHP = 100, MaxHP = 100 }
	frames(0.5)
	check(live("PlayerHurt") == nil, "a respawn from KO to full health plays no hurt cue")
	hurt:Destroy()
	Audio.destroy()
end

-- SG-1b: the bell's monk (QuestRules.Guard) speaks Q5 once a life, the first time he sees anyone near the Emissary,
-- and Q6 where he falls. Another foe, a far sighting and his second sighting stay quiet.
do
	local barks = GameFeel.new(state, {})
	local monk: any = { Id = 4, Kind = "Enemy", Root = { Position = forge + Vector3.new(20, 0, 0) }, Model = new("Model") }
	local stranger: any = { Id = 5, Kind = "Enemy", Root = { Position = forge + Vector3.new(12, 0, 0) }, Model = new("Model") }
	monk.Model.Parent, stranger.Model.Parent = workspace, workspace
	monk.Model.AsuraSpawn, stranger.Model.AsuraSpawn = "Fo01_A", "Fo09_A"
	actors[4], actors[5] = monk, stranger;
	(state :: any).Entities = { own, monk, stranger }
	local function poll()
		elapsed += 0.25
		barks:Update(0.25)
	end
	Audio.destroy()
	monk.Model.AsuraAIMode, stranger.Model.AsuraAIMode = "Patrol", "Alert"
	poll()
	check(live("Bark_Monk_Sighted") == nil, "the bell's monk is quiet on patrol, and another monk's sighting never speaks his line")
	monk.Root.Position = forge + Vector3.new(90, 0, 0)
	monk.Model.AsuraAIMode = "Alert"
	poll()
	check(live("Bark_Monk_Sighted") == nil, "a sighting beyond 70 studs of the Emissary stays quiet")
	monk.Root.Position = forge + Vector3.new(20, 0, 0)
	poll()
	local sighted, count = live("Bark_Monk_Sighted")
	check(count == 1 and sighted.Parent == monk.Root and sighted.SoundGroup.Name == "Dialogue",
		"the bell's monk speaks Q5 from his body, on the Dialogue group, once he sees someone near the Emissary")
	for _, mode in { "Combat", "Return", "Patrol", "Alert" } do
		monk.Model.AsuraAIMode = mode
		poll()
	end
	_, count = live("Bark_Monk_Sighted")
	check(count == 1, "Q5 plays once a life, not again on his next sighting")
	event("KO", 1, 5)
	check(live("Bark_Monk_Falls") == nil, "another monk's fall is silent on Q6")
	event("KO", 1, 4)
	local falls = live("Bark_Monk_Falls")
	check(falls ~= nil and falls.SoundGroup.Name == "Dialogue", "the bell's monk speaks Q6 where he falls");
	(state :: any).Entities = nil
	actors[4], actors[5] = nil, nil
	barks:Destroy()
	Audio.destroy()
end
-- Named per-action cues (CombatCueNames, 12 Dec): a named id or effect takes the stock cue's place, most specific
-- first; with none the stock cue plays exactly as before.
do
	local Names = require("../src/shared/CombatCueNames")
	local cues = GameFeel.new(state, {}) -- the newest controller receives the events
	check(table.concat(Names.chain("Hit", "GraveRobber", "Heavy"), ",") == "Hit_GraveRobber_Heavy,Hit_GraveRobber"
		and #Names.chain("Hit", nil, "Heavy") == 0 and table.concat(Names.chain("Death", "GraveRobber"), ",") == "Death_GraveRobber",
		"a cue chain runs actor and move, then actor; no actor gives no name")
	Audio.destroy()
	elapsed += 1
	ids.HeavyImpactArmour, ids.EnemyDefeat = "", upload
	enemy.Model.AsuraDefinition = "GraveRobber"
	strike(weapon.Heavy); event("Hit", 2, 3, 12)
	check(live("Flesh") ~= nil, "a grave robber's hit with no named id keeps the stock flesh sound")
	Audio.destroy(); elapsed += 1
	ids.Hit_GraveRobber = upload
	strike(weapon.Heavy); event("Hit", 2, 3, 12)
	check(live("Hit_GraveRobber") ~= nil and live("Flesh") == nil, "Hit_GraveRobber plays in place of the stock hit")
	Audio.destroy(); elapsed += 1
	ids.Hit_GraveRobber_Heavy = upload
	strike(weapon.Heavy); event("Hit", 2, 3, 12)
	check(live("Hit_GraveRobber_Heavy") ~= nil and live("Hit_GraveRobber") == nil, "the move-kind name wins over the actor name")
	Audio.destroy(); elapsed += 1
	event("KO", 1, 2)
	check(live("EnemyDefeat") ~= nil, "a grave robber's death with no named id keeps EnemyDefeat")
	Audio.destroy(); elapsed += 1
	ids.Death_GraveRobber, ids.Hurt_GraveRobber = upload, upload
	event("KO", 1, 2)
	check(live("Death_GraveRobber") ~= nil and live("EnemyDefeat") == nil, "Death_GraveRobber plays in place of EnemyDefeat")
	event("Hit", 1, 2, 10)
	check(live("Hurt_GraveRobber") ~= nil, "Hurt_GraveRobber plays when a grave robber takes damage")
	Audio.destroy(); elapsed += 1
	local stockBlood, seen = 0, nil
	cues.Vfx.blood = function() stockBlood += 1 end
	Names.register("Hit_GraveRobber", function(context) seen = context end)
	strike(weapon.Heavy); event("Hit", 2, 3, 12)
	check(seen ~= nil and seen.Kind == "Hit" and seen.Target == other.Model and stockBlood == 0,
		"a registered Hit_GraveRobber effect replaces the stock blood and gets the contact")
	Names.register("Hit_GraveRobber", function() error("broken effect") end)
	elapsed += 1; strike(weapon.Heavy); event("Hit", 2, 3, 12)
	check(stockBlood == 1, "a failing effect leaves the stock blood")
	Names.Effects.Hit_GraveRobber = nil
	-- While the new hit looks are off, the sword keeps the stock blood it throws today; a weapon that has its own wound today keeps that.
	for key, stock in { Jian = 1, Unarmed = 0 } do
		local spec, wounds = Weapons.get(key :: any), 0
		local name = "Hit_" .. key .. "_Heavy"
		Names.register(name, function() wounds += 1 end)
		own.Snapshot.Weapon, stockBlood = key, 0
		own.Model.AsuraStrike = Strike.encode({ Arc = 90, Reach = 10, Lunge = 0, Yaw = 0, Start = 10, Active = 0.2,
			Weapon = key, Move = spec.Heavy.Id, Baked = false, Bonus = 0, Scale = 1 })
		elapsed += 1; event("Hit", 1, 2, 12)
		check(stockBlood == stock and wounds == 1 - stock, key .. "'s blow draws today's wound with the new looks off")
		Names.Effects[name] = nil
	end
	own.Snapshot.Weapon, own.Model.AsuraStrike = nil, nil
	Audio.destroy(); elapsed += 1
	-- Swing: sounds as a nearby strike's window opens; a strike first seen after its window closed stays quiet.
	ids.Swing_GraveRobber_Heavy = upload;
	(state :: any).Entities = actors
	enemy.Root.CFrame = roblox.CFrame.new(enemy.Root.Position)
	local function swing(start: number)
		enemy.Model.AsuraStrike = Strike.encode({ Arc = 90, Reach = 10, Lunge = 0, Yaw = 0, Start = start, Active = 0.2,
			Weapon = weapon.Id, Move = weapon.Heavy.Id, Baked = false, Bonus = 0, Scale = 1 })
		cues:Update(0)
		task.wait(0.05)
	end
	workspace.GetServerTimeNow = function() return elapsed end
	local now = elapsed
	swing(now - 5)
	check(live("Swing_GraveRobber_Heavy") == nil, "a stale strike makes no swing sound")
	swing(now)
	check(live("Swing_GraveRobber_Heavy") ~= nil, "Swing_GraveRobber_Heavy plays as the strike's window opens")
	-- The server writes the weapon's key, which for these differs from its Id: their heavies must still count as heavies.
	for _, key in { "Dao", "Guandao" } do
		Audio.destroy(); elapsed += 1; now = elapsed
		enemy.Model.AsuraStrike = Strike.encode({ Arc = 90, Reach = 10, Lunge = 0, Yaw = 0, Start = now, Active = 0.2,
			Weapon = key, Move = key .. "_Heavy", Baked = false, Bonus = 0, Scale = 1 })
		cues:Update(0)
		task.wait(0.05)
		check(live("Swing_GraveRobber_Heavy") ~= nil, key .. "'s heavy sounds as a heavy")
	end
	Audio.destroy(); elapsed += 1; now = elapsed
	-- A boss move has no weapon kind: Swing_<Actor>_<Move> when that id exists, else Swing_<Actor> as before.
	local function bossSwing(move: string)
		enemy.Model.AsuraStrike = Strike.encode({ Arc = 90, Reach = 10, Lunge = 0, Yaw = 0, Start = now, Active = 0.2,
			Weapon = "", Move = move, Baked = false, Bonus = 0, Scale = 1 })
		cues:Update(0)
		task.wait(0.05)
	end
	ids.Swing_GraveRobber, ids.Swing_GraveRobber_MeteorPounce = upload, upload
	bossSwing("MeteorPounce")
	check(live("Swing_GraveRobber_MeteorPounce") ~= nil, "a move with its own Swing_<Actor>_<Move> id plays that id")
	bossSwing("FeralClaws")
	check(live("Swing_GraveRobber") ~= nil, "a move without one falls back to Swing_<Actor>");
	-- A boss special publishes only its warning mark: its sound starts from that, early by its lead, unless it is called off.
	Audio.destroy()
	ids.Swing_TwinSentinels_ThunderQuickstep = upload
	enemy.Boss, enemy.Model.AsuraDefinition, enemy.Model.AsuraStrike = true, "TwinSentinels", nil
	local home = enemy.Model.Parent
	enemy.Model.Parent = workspace
	local function mark(text: string?)
		enemy.Model.AsuraTelegraph, enemy.Model.AsuraBossAttack = text, "Tail"
		cues:Update(0)
	end
	mark(string.format("Perilous|ThunderQuickstep|%.3f", elapsed + 0.527 + 0.2))
	task.wait(0.1)
	check(live("Swing_TwinSentinels_ThunderQuickstep") == nil, "a boss special is quiet while it winds up")
	task.wait(0.2)
	check(live("Swing_TwinSentinels_ThunderQuickstep") ~= nil, "a boss special's sound starts its lead before the impact")
	Audio.destroy(); elapsed += 1
	mark(string.format("Perilous|ThunderQuickstep|%.3f", elapsed + 0.527 + 0.2))
	enemy.Model.AsuraBossAttack = nil -- the server leaves the mark
	task.wait(0.3)
	check(live("Swing_TwinSentinels_ThunderQuickstep") == nil, "a boss special called off first makes no sound")
	elapsed += 1
	mark(string.format("Perilous|ThunderQuickstep|%.3f", elapsed + 0.527 + 0.2))
	local held = enemy.Snapshot
	enemy.Snapshot = { State = "KO" }
	task.wait(0.3)
	check(live("Swing_TwinSentinels_ThunderQuickstep") == nil, "a boss felled in his windup makes no sound")
	elapsed += 1
	enemy.Snapshot = held
	mark(string.format("Perilous|ThunderQuickstep|%.3f", elapsed + 0.527 + 0.2))
	enemy.Model.Parent = nil
	task.wait(0.3)
	check(live("Swing_TwinSentinels_ThunderQuickstep") == nil, "a boss gone from the world makes no sound")
	enemy.Model.Parent, enemy.Model.AsuraBossAttack = home, nil
	-- Cairn's WorldTremor slams twice under one mark: the second slam sounds too, unless he is stopped between them.
	local tremor = "Swing_SlumberingTitan_WorldTremor"
	local again = 1.6
	ids[tremor], enemy.Model.AsuraDefinition, enemy.Model.Parent = upload, "SlumberingTitan", workspace
	for _, stopped in { false, true } do
		Audio.destroy(); elapsed += 5
		mark(string.format("Perilous|WorldTremor|%.3f", elapsed + 0.108 + 0.2))
		task.wait(0.4)
		check(live(tremor) ~= nil, "WorldTremor's first slam sounds")
		Audio.destroy()
		if stopped then enemy.Model.AsuraBossAttack = nil end
		task.wait(again - 0.1)
		check((live(tremor) ~= nil) == not stopped, if stopped then "stopped between the slams, he makes no second sound" else "WorldTremor's second slam sounds")
	end
	enemy.Model.AsuraBossAttack, enemy.Model.Parent, ids[tremor] = nil, home, nil
	enemy.Boss, enemy.Model.AsuraTelegraph, ids.Swing_TwinSentinels_ThunderQuickstep = nil, nil, nil;
	(state :: any).Entities = nil
	for _, key in { "Hit_GraveRobber", "Hit_GraveRobber_Heavy", "Death_GraveRobber", "Hurt_GraveRobber", "Swing_GraveRobber_Heavy", "Swing_GraveRobber", "Swing_GraveRobber_MeteorPounce" } do ids[key] = nil end
	enemy.Model.AsuraDefinition, enemy.Model.AsuraStrike, enemy.Root.CFrame, workspace.GetServerTimeNow = nil, nil, nil, nil
	cues:Destroy()
	Audio.destroy()
end
check(string.find(fs.readFile("src/server/Services/AIService.luau"), 'SetAttribute("AsuraSpawn", spawnId)', 1, true) ~= nil,
	"AIService names each spawned foe's spawn on its model, which the bark hook reads")

print(string.format("slice audio hooks: %d passed, %d failed", passed, failed))
assert(failed == 0, "slice audio hook regressions")
