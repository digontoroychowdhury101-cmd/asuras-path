--!strict
local SoundService = game:GetService("SoundService")
local Players = game:GetService("Players")
local Tween = game:GetService("TweenService")
local Tags = game:GetService("CollectionService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("AsurasPath")
local World = require(Shared.Shared.WorldDefinitions)
local Profiles = require(Shared.Shared.EnvironmentProfiles)
local Audio = require(script.Parent.SpatialAudio)
local Wind = require(Shared.Shared.Wind)
local Overworld = require(Shared.Shared.Overworld)
local LandmarkLayout = require(Shared.Shared.LandmarkLayout)
local VesperholdLayout = require(Shared.Shared.VesperholdLayout)
local ShenLakeRules = require(Shared.Shared.ShenLakeRules)
local SfxCues = require(Shared.Shared.SfxCues)
local Footsteps = require(script.Parent.Footsteps)
local Sfx = require(script.Parent.SkillAudio)
local gate = Overworld.Vesperhold
local ridge = CFrame.new(gate.X, gate.Y, gate.Z) * CFrame.Angles(0, math.rad(gate.Yaw), 0)
-- Distance tests use the same rolloff as the played voice. The bell carries across the fork. These cues play on the
-- Ambience bus, so speech and a boss score duck them.
local ridgeCues = {
	{ Key = "VesperBellGreat", Position = ridge * Vector3.new(-57, 71, -170), Range = 710, Min = 85, Gain = 0.40, Delay = 41 },
	{ Key = "VesperBellDistant", Position = ridge * Vector3.new(-57, 71, -170), Range = 900, Min = 120, Gain = 1.0, Delay = 60, Distant = true },
	{ Key = "VesperTimber", Position = ridge * Vector3.new(104, -11, 87), Range = 115, Gain = 0.32, Delay = 19 },
	{ Key = "VesperRaven", Position = ridge * Vector3.new(-47, -15, 414), Range = 205, Gain = 0.31, Delay = 29 },
	{ Key = "VesperChain", Position = ridge * Vector3.new(104, -11, 87), Range = 90, Gain = 0.35, Delay = 31 },
}
local bellwood = LandmarkLayout.Landmarks.Bellwood
local basin = bellwood.Basin
local basinCentre = LandmarkLayout.basinCentre(bellwood)
local face = CFrame.new(bellwood.Origin.X, bellwood.Origin.Y, bellwood.Origin.Z) * CFrame.Angles(0, math.rad(bellwood.Yaw), 0)
local basinBed, basinWater = LandmarkLayout.basinLevels(bellwood)
local basinGate, basinTemple = LandmarkLayout.gateSpot(bellwood), LandmarkLayout.templeSpot(bellwood)
local ribbons = Vector3.new(basinGate.X, basinGate.Y + 17, basinGate.Z)
local defaultChimes = Vector3.new(basinTemple.X, basinTemple.Y + 18, basinTemple.Z)
local tunnel = bellwood.Tunnel.Path
local torchPositions = {}
for _, light in VesperholdLayout.Firelight do
	if light[1] == "Brazier" then
		table.insert(torchPositions, ridge * Vector3.new(light[2], light[3] + 3, light[4]))
	end
end
local ice = Overworld.Nodes.S4_LakeMargin.Position
local nearIce = Vector3.new(ice.X, ice.Y, ice.Z)
local ravine = Overworld.Nodes.G3_Crossing.Position
local ravineSound = Vector3.new(ravine.X, ravine.Y - 50, ravine.Z)
local crypt = ridge * Vector3.new(570, 286, -332)
local forge = Vector3.new(-86, 603, 899) -- Objectives.Opening.Smith
local FORGE_RANGE = 60
local HEARTBEAT_GAIN = 0.22 -- a survival alert on Effects (no voice duck), held about 7 dB under speech
local ambientKeys = { Snowfields = "FrostmereBlizzard", MountainAscent = "AshenStairWind" }
-- The creator's choice of 24 Dec from "The sound of the world": less wind, and each place's own sound over it. SnowNight
-- keeps its old distance under the blizzard, and rock keeps the blizzard out of the crypt.
local BED_GAIN = { BasinBirdsInsects = 1.2, VesperWindSpires = 0.60, FrostmereBlizzard = 0.75, AshenStairWind = 0.75 }
local CRYPT_SHARE, CRYPT_INNER, CRYPT_OUTER = 0.4, 45, 75
-- win-87 ElevenLabs score: one quiet theme across the five overworld regions, picked by time of day; the lobby keeps its own.
local overworld = { Forest = true, GoldenRavine = true, AridBasin = true, Snowfields = true, MountainAscent = true }
local MUSIC_GAIN = 0.32 -- over the stacked night beds once the Music and Ambience bus levels apply
local SCORE_GAIN = { VesperChoir = 0.12 } -- inside the keep the choir takes the theme's place, a little under it
-- The blades are the music: while a foe with the new fight (FoeTactics) is on somebody near you the theme falls away, leaving
-- feet, breath and steel. It returns once he has been down or gone for DUEL_HOLD seconds. Bosses keep their score.
local DUEL_RANGE, DUEL_HOLD = 40, 4
local FIGHTING = { Engage = true, Combat = true, StanceBroken = true }
local BREATH, BREATH_HURT, ROPE_GAP = 4.2, 2.6, 1 -- seconds between two of his breaths, the same once he is wounded, and between two sounds of his rope
local Controller = {}
Controller.__index = Controller
local function stop(s: Sound?, immediate: boolean?)
	if not s or not s.Parent then return end
	if immediate then
		Audio.stop(s)
		return
	end
	local tween = Tween:Create(s, TweenInfo.new(0.7), { Volume = 0 })
	tween.Completed:Once(function() s:Destroy() end); tween:Play()
end
-- Overworld: loudness follows the one wind sample; the lobby and domain (no weather wind) keep their fixed levels.
local function windVolume(self: any, region: string): number
	local w = if self.Weather then self.Weather.Wind else nil
	return if w then Wind.ambience(w) elseif region == "Sanctuary" then 0.12 else 0.155
end

local function setLoop(self: any, key: string, enabled: boolean, gain: number, at: Vector3?, min: number?, max: number?)
	local sound = self.EnvironmentLoops[key]
	if not enabled then
		stop(sound, key == "ForgeInterior")
		self.EnvironmentLoops[key] = nil
		return
	end
	if not sound or not sound.Parent then
		sound = if at then Audio.at(key, at, gain, true) else Audio.play(key, SoundService, gain, true)
		self.EnvironmentLoops[key] = sound
		Audio.group(sound, "Ambience")
		if sound and max then
			sound.RollOffMinDistance = min or 7
			sound.RollOffMaxDistance = max
		end
	elseif at then
		local source = sound.Parent
		if source and source:IsA("BasePart") then source.Position = at end
	end
end

local function stopHeartbeat(self: any)
	if self.Heartbeat then Audio.stop(self.Heartbeat) end
	self.Heartbeat, self.HeartbeatRoot, self.HeartbeatWanted = nil, nil, false
end

local function updateHeartbeat(self: any, own: any, dt: number)
	if not self.Heartbeat and Audio.id("HeartbeatLowHealth") == "" then return end
	local root = own and own.Root
	local snapshot = own and own.Snapshot
	if not root or not snapshot or snapshot.State == "KO" or snapshot.ActiveHP <= 0 then
		stopHeartbeat(self)
		return
	end
	if root ~= self.HeartbeatRoot then stopHeartbeat(self) end
	self.HeartbeatRoot = root
	local fraction = snapshot.ActiveHP / math.max(snapshot.MaxHP, 1)
	self.HeartbeatWanted = fraction < 0.3 or (self.HeartbeatWanted and fraction <= 0.4)
	local sound = self.Heartbeat
	if not sound or not sound.Parent then
		self.Heartbeat = if self.HeartbeatWanted then Audio.play("HeartbeatLowHealth", SoundService, 0, true, 1) else nil
	elseif self.HeartbeatWanted then
		sound.Volume = math.min(HEARTBEAT_GAIN, sound.Volume + HEARTBEAT_GAIN * dt / 0.45)
	else
		sound.Volume = math.max(0, sound.Volume - HEARTBEAT_GAIN * dt / 0.7)
		if sound.Volume == 0 then
			Audio.stop(sound)
			self.Heartbeat = nil
		end
	end
end

-- The lantern level (0 by day, 1 after dusk) is the night signal the whole overworld already shares.
local function night(self: any): boolean
	local rates = self.Weather and self.Weather.Rates
	return rates ~= nil and (rates.Lanterns or 0) > 0.5
end

local function score(self: any, key: string?)
	if self.MusicKey == key and (key == nil or (self.Music and self.Music.Parent)) then return end
	stop(self.Music)
	self.Music, self.MusicKey = if key then Audio.play(key, SoundService, SCORE_GAIN[key] or MUSIC_GAIN, true) else nil, key
	Audio.group(self.Music, "Music")
end

local function nearestTorch(position: Vector3): Vector3?
	local nearest, best = nil, 45
	for _, at in torchPositions do
		local d = (position - at).Magnitude
		if d < best then nearest, best = at, d end
	end
	return nearest
end

local function tunnelSource(p: Vector3): Vector3?
	local nearest, best = nil, 30
	for i = 3, #tunnel do
		local point = tunnel[i]
		local at = face:PointToWorldSpace(Vector3.new(-point[1], point[3], point[2]))
		local distance = (p - at).Magnitude
		if distance < best then nearest, best = at, distance end
	end
	return nearest
end

-- The Storm Crown's summit wind (SfxCues.Crown): a 2D bed over the region's own, easing in and out at the summit's edge.
local crown = Overworld.Courts.AzureWyrm
local function crownWind(self: any, position: Vector3)
	local spec = SfxCues.Crown
	local on = SfxCues.onCrown(crown.Arena.Center.X, crown.Arena.Center.Z, crown.Floor, position.X, position.Y, position.Z)
	local sound: Sound? = self.EnvironmentLoops[spec.Key]
	if on == (sound ~= nil and sound.Parent ~= nil) then return end
	if on then
		local fresh = Audio.play(spec.Key, SoundService, 0, true)
		self.EnvironmentLoops[spec.Key] = fresh
		Audio.group(fresh, "Ambience")
		if fresh then Tween:Create(fresh, TweenInfo.new(spec.Fade), { Volume = spec.Gain }):Play() end
	elseif sound then
		self.EnvironmentLoops[spec.Key] = nil
		local tween = Tween:Create(sound, TweenInfo.new(spec.Fade), { Volume = 0 })
		tween.Completed:Once(function() Audio.stop(sound) end)
		tween:Play()
	end
end

-- What the quiet lets through of the nearest one: his breath, harder once he is wounded, and the rope at his belt as he comes to a stand. His feet and
-- his blows sound by themselves (Footsteps, WeaponTrails).
local function heard(self: any, e: any)
	local at = e.Root.Position
	if self.DuelFoe ~= e then self.DuelFoe, self.DuelAt, self.DuelMoved = e, at, false end -- another Monk is nearest now: he has not moved, the eye has
	local still = self.DuelAt and (at - self.DuelAt).Magnitude < 0.4
	self.DuelAt = at
	local state = e.Snapshot and e.Snapshot.State
	if state ~= "Idle" and state ~= "Blocking" then self.DuelMoved = true; return end
	if not still then self.DuelMoved = true
	elseif self.DuelMoved and self.Time >= self.RopeAt then
		self.DuelMoved, self.RopeAt = false, self.Time + ROPE_GAP
		Sfx.foe(e, "Rope")
	end
	if self.Time >= self.BreathAt then
		local hurt = e.Model:GetAttribute("AsuraFoeHurt") == true
		self.BreathAt = self.Time + (if hurt then BREATH_HURT else BREATH)
		Sfx.foe(e, if hurt then "BreathHurt" else "Breath")
	end
end

local function duel(self: any, position: Vector3): boolean
	local foe, near = nil, DUEL_RANGE
	for _, e in self.State.Entities do
		local gap = if e.Root and e.Model:GetAttribute("AsuraFoeTactics") and FIGHTING[e.Model:GetAttribute("AsuraAIMode")]
			then (e.Root.Position - position).Magnitude else math.huge
		if gap < near then foe, near = e, gap end
	end
	if foe then
		self.DuelUntil = self.Time + DUEL_HOLD
		heard(self, foe)
		return true
	end
	return self.Time < self.DuelUntil
end

local function updateEnvironment(self: any, position: Vector3, region: string, insideKeep: boolean, ridgeWeight: number)
	local weather = Players.LocalPlayer:GetAttribute("AsuraWeather")
	local rain = weather == "Rain" or weather == "Storm"
	local ellipse = LandmarkLayout.basinEllipse(bellwood, position.X, position.Z)
	local nearBasin = region == "Forest" and ellipse <= 1 and position.Y >= basinBed - basin.Deep - 8
	local tunnelAt = if region == "Forest" and rain then tunnelSource(position) else nil
	local map = if nearBasin or tunnelAt then workspace:FindFirstChild(Overworld.Root) else nil
	local forest = map and map:FindFirstChild(bellwood.Region)
	local landmark = forest and forest:FindFirstChild("Landmark_Bellwood")
	local playableTop = landmark and landmark:GetAttribute("ColossalTemplePlayableTop")
	local basinCeiling = if typeof(playableTop) == "number" then playableTop else basinWater + basin.TempleTop
	local atBasin = nearBasin and position.Y <= basinCeiling and landmark ~= nil and landmark:GetAttribute("BasinSculpted") == true
	-- the Hollow's vault (LandmarkWorld sets workspace AsuraCavern): every sound in the basin rings like a cave
	local reverb = if atBasin and workspace:GetAttribute("AsuraCavern") == true then Enum.ReverbType.Cave else Enum.ReverbType.NoReverb
	if SoundService.AmbientReverb ~= reverb then SoundService.AmbientReverb = reverb end
	-- The birds fall silent from the relic's taking until Shen falls: through his storm and his fight on the lake
	-- (the phase reads "<State>:<server time>").
	local lake = workspace:GetAttribute(ShenLakeRules.PhaseAttribute)
	local lakeState = if type(lake) == "string" then string.match(lake, "^(%a+):") else nil
	local storm = lakeState == "Summoning" or lakeState == "Stilled" or lakeState == "Fight"
	local ambient = if atBasin and not storm then "BasinBirdsInsects" elseif ridgeWeight > 0.3 then "VesperWindSpires" else ambientKeys[region] or "Wind"
	if ambient ~= "Wind" and Audio.id(ambient) == "" then ambient = "Wind" end
	local gain = if ambient == "Wind" then windVolume(self, region) else BED_GAIN[ambient] or 0.30
	local snow = CRYPT_SHARE + (1 - CRYPT_SHARE) * math.clamp(((position - crypt).Magnitude - CRYPT_INNER) / (CRYPT_OUTER - CRYPT_INNER), 0, 1)
	if ambient == "FrostmereBlizzard" then gain *= snow end
	if self.AmbientKey ~= ambient or not (self.Ambient and self.Ambient.Parent) then
		stop(self.Ambient)
		self.Ambient = Audio.play(ambient, SoundService, gain, true)
		Audio.group(self.Ambient, "Ambience")
		self.AmbientKey = ambient
	else
		self.Ambient.Volume = gain
	end

	local dark = night(self)
	setLoop(self, "ForestDay", region == "Forest" and not atBasin and not dark, 1.35)
	setLoop(self, "ForestNight", region == "Forest" and not atBasin and dark, 1.0)
	setLoop(self, "SnowNight", region == "Snowfields" and ridgeWeight <= 0.3 and dark, 0.58 * snow)
	if self.EnvironmentLoops.SnowNight then self.EnvironmentLoops.SnowNight.Volume = 0.58 * snow end
	-- One score at a time: the keep's choir replaces the theme there, so it never plays against it or a boss score.
	local theme = if not overworld[region] or SoundService:GetAttribute("AsuraBossMusic") ~= nil or SoundService:GetAttribute("AsuraChant")
			or duel(self, position) then nil
		elseif insideKeep and ridgeWeight > 0 and Audio.id("VesperChoir") ~= "" then "VesperChoir"
		elseif ridgeWeight > 0.3 then "ThemeVesperhold" elseif dark then "ThemeNight" else "ThemeDay"
	score(self, theme)
	local falling = self.Weather and self.Weather.Falling -- 0..1 with the living weather or a fight that conducts the rain, else nil
	setLoop(self, "VesperRain", if falling then falling > 0.05 else ridgeWeight > 0 and rain, 0.9)
	local rainLoop = self.EnvironmentLoops.VesperRain
	if falling and rainLoop then rainLoop.Volume = 1.5 * falling end
	local torch = if ridgeWeight > 0 then nearestTorch(position) else nil
	setLoop(self, "VesperTorch", torch ~= nil, 1.05, torch, 6, 45)
	setLoop(self, "VesperCryptDrips", region == "Snowfields" and (position - crypt).Magnitude < 60, 0.75, crypt, 8, 60)
	setLoop(self, "ForgeInterior", region == "Sanctuary" and (position - forge).Magnitude < FORGE_RANGE, 0.35, forge, 8, FORGE_RANGE)
	setLoop(self, "BasinRainTunnel", tunnelAt ~= nil and landmark ~= nil and landmark:GetAttribute("BoreCarved") == true, 1.0, tunnelAt, 10, 70)
	local shore: Vector3? = nil
	if atBasin and ellipse > 1e-4 then
		local r = 1 / math.sqrt(ellipse)
		shore = Vector3.new(basinCentre.X + (position.X - basinCentre.X) * r, basinWater,
			basinCentre.Z + (position.Z - basinCentre.Z) * r)
	end
	setLoop(self, "BasinLake", shore ~= nil and (position - (shore :: Vector3)).Magnitude < 82, 0.50, shore, 8, 82)
	setLoop(self, "BasinRibbons", atBasin and (position - ribbons).Magnitude < 38, 0.78, ribbons, 5, 38)
	local templeChimes = landmark and landmark:GetAttribute("ColossalTempleChimes")
	local chimes = if typeof(templeChimes) == "Vector3" then templeChimes else defaultChimes
	setLoop(self, "BasinChimes", atBasin and (position - chimes).Magnitude < 45, 0.23, chimes, 5, 45)
	-- 180 studs, not 250: this roar and the Amberfall Monastery gorge's waterfall no longer overlap on the road between.
	setLoop(self, "AmberfallRoar", region == "GoldenRavine" and (position - ravineSound).Magnitude < 180, 0.30, ravineSound, 30, 180)
	local sea: Vector3? = nil
	if region == "AridBasin" then
		local frame = Overworld.Frame
		local candidate = if position.X - frame.MinX < frame.MaxZ - position.Z
			then Vector3.new(frame.MinX + 32, frame.WaterY, position.Z)
			else Vector3.new(position.X, frame.WaterY, frame.MaxZ - 32)
		if (position - candidate).Magnitude < 200 and Overworld.heightAt(candidate.X, candidate.Z) < candidate.Y then
			sea = candidate
		end
	end
	setLoop(self, "SaltreachSurf", sea ~= nil, 0.32, sea, 120, 200)
	crownWind(self, position)
	if region == "Snowfields" and self.Time >= self.IceAt and (position - nearIce).Magnitude < 200 then
		local sound = Audio.at("FrostmereIceCrack", nearIce, 0.35)
		Audio.group(sound, "Ambience")
		if sound then sound.RollOffMinDistance, sound.RollOffMaxDistance = 20, 200 end
		self.IceAt = self.Time + 28 + math.random() * 15
	end
end

-- Loops the server places in the world (the Amberfall falls' roar) carry this tag. Filing them on the Ambience bus lets
-- speech and a boss score duck them with the beds above; a bed that streams back in is filed again.
local AMBIENCE_BED = "AsuraAmbienceBed"
local function fileBed(item: Instance)
	if item:IsA("Sound") then Audio.group(item, "Ambience") end
end

function Controller.new(state: any, movement: any, weather: any?, camera: any?): any
	local self = setmetatable({ State = state, Movement = movement, Weather = weather, LastMovement = "", Loop = nil,
		Ambient = nil, AmbientKey = nil, EnvironmentLoops = {}, Water = nil, Tick = 0,
		BellAt = 9, IceAt = 17, RidgeAt = { 9, 23, 5, 7, 13 }, Time = 0, DuelUntil = 0, BreathAt = 0, RopeAt = 0, Links = {} }, Controller)
	for _, item in Tags:GetTagged(AMBIENCE_BED) do fileBed(item) end
	table.insert(self.Links, Tags:GetInstanceAddedSignal(AMBIENCE_BED):Connect(fileBed))
	Footsteps.start(state, camera) -- the camera shakes a little under Cairn's steps
	return self
end
function Controller.Update(self: any, dt: number)
	self.Time += dt; self.Tick += dt
	local environmentTick = self.Tick >= 0.15
	if not environmentTick and not self.Heartbeat then return end
	local own = self.State:Own()
	updateHeartbeat(self, own, dt)
	if not environmentTick then return end
	self.Tick = 0
	if not own or not own.Root then
		stop(self.Loop); stop(self.Ambient); stop(self.Water); score(self, nil)
		self.Loop, self.Ambient, self.Water, self.LastMovement = nil, nil, nil, ""
		for key, sound in self.EnvironmentLoops do stop(sound, key == "ForgeInterior") end
		table.clear(self.EnvironmentLoops)
		return
	end
	local p = own.Root.Position
	local region = World.regionAt(p.X, p.Y, p.Z) or tostring(Players.LocalPlayer:GetAttribute("AsuraRegion") or "Sanctuary")
	local insideKeep = region == "Snowfields" and p.X > gate.X + 120 and p.X < gate.X + 419
		and math.abs(p.Z - gate.Z) < 45 and p.Y >= gate.Y
	Audio.zone(if insideKeep then "Cloister" else Profiles.acoustics(region, p))
	local ridgeWeight = if region == "Snowfields" then Overworld.vesperholdWeight(p.X, p.Z) else 0
	if region == "Snowfields" then
		for i, cue in ridgeCues do
			local audible = if cue.Distant then ridgeWeight <= 0.3 else ridgeWeight > 0
			if audible and self.Time >= self.RidgeAt[i] and (p - cue.Position).Magnitude < cue.Range then
				local sound = Audio.at(cue.Key, cue.Position, cue.Gain)
				if sound then
					Audio.group(sound, "Ambience")
					sound.RollOffMaxDistance = cue.Range
					sound.RollOffMinDistance = cue.Min or 14
				end
				self.RidgeAt[i] = self.Time + cue.Delay + math.random() * 9
			end
		end
	end
	updateEnvironment(self, p, region, insideKeep, ridgeWeight)
	-- Water and bells are positioned in world space, so turning the camera changes their direction.
	if region == "DesecratedMonastery" and self.Time >= self.BellAt then
		self.BellAt = self.Time + 18 + math.random() * 14
		Audio.group(Audio.at("Bell", Vector3.new(-62, 18, -820), 0.38), "Ambience") -- under speech, not over it
	end
	local nearWater = region == "DesecratedMonastery" and p.Z < -940 and p.Z > -1080
	if nearWater and not self.Water then
		-- SpatialAudio owns the source part, so stopping the loop cannot re-enter its destruction.
		self.Water = Audio.at("Water", Vector3.new(55, 1, -1015), 0.3, true)
		Audio.group(self.Water, "Ambience")
	elseif not nearWater and self.Water then stop(self.Water); self.Water = nil end
	local active = own.Snapshot == nil or own.Snapshot.State ~= "KO"
	local move = if active then self.Movement.State else ""
	if move ~= self.LastMovement then
		stop(self.Loop); self.Loop = nil; self.LastMovement = move
		if move == "BulletJumping" then Audio.play("BulletJump", own.Root, 0.65)
		elseif move == "Gliding" or move == "Sliding" then
			self.Loop = Audio.play(if move == "Gliding" then "Glide" else "Slide", own.Root, 0.3, true)
		end
	end
end
function Controller.Destroy(self: any)
	Footsteps.stop()
	for _, link in self.Links do link:Disconnect() end
	table.clear(self.Links)
	stopHeartbeat(self)
	if self.Loop then self.Loop:Destroy() end
	if self.Ambient then self.Ambient:Destroy() end
	if self.Water then self.Water:Destroy() end
	if self.Music then self.Music:Destroy() end
	for _, sound in self.EnvironmentLoops do sound:Destroy() end
	table.clear(self.EnvironmentLoops)
	Audio.destroy()
end
return Controller
