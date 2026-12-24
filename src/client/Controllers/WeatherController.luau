--!strict
-- Client weather (ticket 11). Owns only the precipitation FX; it never writes Lighting or GlobalWind.
--   * `:Profile(boss)` gives the single Lighting owner (EnvironmentController) the composed overworld profile,
--     or nil in the lobby, the Ash Colosseum domain, before the world clock arrives, and during a fight.
--   * `.Wind` is the one wind sample (Shared/Wind) for FoliageWind (sole GlobalWind writer), cloth and ambience.
-- Time and weather derive from the server's Workspace attribute AsuraWorldEpoch, so no remote is needed and a late
-- joiner sees the same sky. FX exist only while weather falls on a player in the open: every other state destroys them.
local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting") -- read only: the sun direction for the sunken-lane shafts (EnvironmentController writes it)
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("AsurasPath")
local Config = require(Shared:WaitForChild("Config") :: ModuleScript) :: any
local Overworld = require(Shared.Shared.Overworld)
local Profiles = require(Shared.Shared.EnvironmentProfiles)
local Wind = require(Shared.Shared.Wind)
local LandmarkLayout = require(Shared.Shared.LandmarkLayout) :: any
local Effects = require(Shared.Shared.EffectsPreference)
local Aftermath = require(Shared.Shared.CourtAftermath) :: any
local Atmosphere = require(script.Parent.VesperholdAtmosphere) :: any
local Ambience = require(script.Parent.OverworldAmbience) :: any
local StormSky = require(script.Parent.StormSky) :: any

local wyrmCourt = Overworld.Courts.AzureWyrm
local wyrmArena = wyrmCourt.Arena.Center
local WYRM_CENTER = Vector3.new(wyrmArena.X, wyrmCourt.Floor, wyrmArena.Z)
local wyrmModule = script.Parent:FindFirstChild("WyrmApexAtmosphere")
-- The light of Skarn's court sinks while his weather hangs still (Conducted.Still), stays down while the rain then falls on spots only (his
-- marks and bolts), and comes back slowly with the wind. HUSH_AFTER: seconds after the last spot. Without a conductor nothing changes.
local HUSH_DOWN, HUSH_BACK, HUSH_AFTER = 0.5, 1.2, 0.5
local starCourt = Overworld.Courts.SovereignWu
local STAR_CENTER = Vector3.new(starCourt.Arena.Center.X, starCourt.Floor, starCourt.Arena.Center.Z)
-- What a boss's rest does to the sky over the court, for the player who laid them to rest: Skarn's storm eases to the share EASED,
-- and the stars Hester gave up come back. It takes EASE_TIME seconds after the kill, is already so when the player returns, and a
-- rematch undoes it. Returns 0..1, eased.
local EASED, EASE_TIME, SAMPLE = 0.2, 12, 0.2
local function atRest(self: any, id: string, weight: number): number
	local player = Players.LocalPlayer
	local rest = player:GetAttribute("AsuraEncounter") ~= id and Aftermath.parseFelled(player:GetAttribute(Aftermath.Attribute))[id] == true
	local k = if weight == 0 then (if rest then 1 else 0) else math.clamp((self.Rest[id] or (if rest then 1 else 0)) + (if rest then SAMPLE else -SAMPLE) / EASE_TIME, 0, 1)
	self.Rest[id] = k
	return k * k * (3 - 2 * k)
end

local FX_TAG, SHELTER_TAG = "AsuraWeatherFx", "AsuraShelter"
-- Rate is particles per second at full intensity; Fall is the downward pull, Share how much of the wind carries them.
-- Rain is a velocity-aligned streak: Size is its length in studs (Fall * 0.02 s of motion blur, 1.4 studs), stretched by
-- Squash. VelocityParallel lays the particle along its velocity, and a POSITIVE squash widened it across that axis (the
-- horizontal dashes of 12e), so the sign is negative: tall along the fall line. Alpha is transparency. Live particles = Rate * Life * intensity, and the
-- sum over kinds is capped at Budget (comfort multiplies intensity by 0.35).
-- Rain Glow/Influence: bright, pale streaks that stay visible against sky and dark terrain (Influence = LightInfluence).
local KINDS: { [string]: any } = {
	Rain = { Rate = 540, Fall = 70, Share = 0.6, Life = 1.1, Size = 1.4, Squash = -2, Alpha = 0.3, Glow = 0.4, Influence = 0.5, Color = { 200, 215, 235 } },
	Snow = { Rate = 132, Fall = 2, Share = 1.15, Life = 2.2, Size = 0.24, Alpha = 0.34, Glow = 0.12, Color = { 245, 248, 255 }, Texture = "rbxasset://textures/particles/smoke_main.dds" },
	Dust = { Rate = 100, Fall = 1, Share = 1.5, Life = 4, Size = 2.8, Alpha = 0.55, Glow = 0, Color = { 222, 190, 140 }, Texture = "rbxasset://textures/particles/smoke_main.dds" },
}
-- The emitter box is a tall volume around the player (drops spawn anywhere in it, so rain fills head height).
local FX_SIZE, FX_LIFT = Vector3.new(40, 44, 40), 22
local SNOW_SIZE, SNOW_LIFT = Vector3.new(40, 12, 40), 4
local SNOW_EASE_SECONDS = 1
local FIGHT_EASE = 1.5 -- seconds the living weather's rain takes to leave a fight and to come back after it
local Controller = {}
Controller.__index = Controller
Controller.Kinds, Controller.Budget = KINDS, 600

function Controller.new(state: any): any
	Controller.Current = setmetatable({ State = state, Elapsed = 1, Rest = {}, Active = false, Fx = nil, Emitters = {}, Wind = nil, Composed = nil, Info = nil }, Controller)
	return Controller.Current -- a fight's effects reach this player's one weather as WeatherController.Current:Conduct
end

-- Rock overhead counts as cover too: halls cut into terrain (the Underhall, ceiling about 67 studs over a standing player)
-- have no tagged roof, and the forest's leaves fell inside it (11 Dec).
Controller.RockCover = 100
local function sheltered(position: Vector3, height: number): boolean
	local roofs = CollectionService:GetTagged(SHELTER_TAG)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	if #roofs > 0 then
		params.FilterDescendantsInstances = roofs
		if workspace:Raycast(position, Vector3.yAxis * height, params) then return true end
	end
	params.FilterDescendantsInstances = { workspace.Terrain }
	return workspace:Raycast(position, Vector3.yAxis * math.max(height, Controller.RockCover), params) ~= nil
end

function Controller.Counts(_self: any): { Parts: number, Emitters: number }
	local parts, emitters = 0, 0
	for _, part in CollectionService:GetTagged(FX_TAG) do
		parts += 1
		for _, child in part:GetChildren() do
			if child:IsA("ParticleEmitter") then emitters += 1 end
		end
	end
	return { Parts = parts, Emitters = emitters }
end

local function drop(self: any, kind: string)
	local emitter = self.Emitters[kind]
	if emitter then emitter:Destroy() end
	self.Emitters[kind] = nil
	if kind == "Snow" and self.SnowFx then
		self.SnowFx:Destroy()
		self.SnowFx, self.SnowIdle = nil, 0
	end
end

local function stopConducted(self: any)
	if self.Conducted then
		for _, b in self.Conducted do b.Part:Destroy() end
		self.Conducted, self.Conducting = nil, false
		if not self.Live then self.Falling = nil end
	end
end

-- Idle state: no FX, no profile, no wind, no attributes. Lobby, respawn, shelter-less domain and Destroy all land here.
function Controller.Reset(self: any)
	if self.Clouds then self.Clouds:Destroy(); self.Clouds = nil end
	if self.Ambience then self.Ambience:Destroy(); self.Ambience = nil end
	if self.Atmos then self.Atmos:Destroy(); self.Atmos = nil end
	if self.WyrmAtmos then self.WyrmAtmos:Destroy(); self.WyrmAtmos = nil end
	if self.StormSky then self.StormSky:Destroy(); self.StormSky = nil end
	self.WyrmLightning = false
	self.Falling, self.Open = nil, nil
	self.Ridge, self.Basin, self.Cavern, self.Stars = 0, 0, 0, 0
	for kind in table.clone(self.Emitters) do drop(self, kind) end
	stopConducted(self)
	if self.Fx then self.Fx:Destroy() end
	self.Fx, self.Active, self.Composed, self.Info, self.Wind, self.Live = nil, false, nil, nil, nil, nil
	local player = Players.LocalPlayer
	player:SetAttribute("AsuraWeather", nil)
	player:SetAttribute("AsuraSheltered", nil)
	if self.Wetted then player:SetAttribute("AsuraWetness", nil) end
	self.Wetted = false
end

local function makeAnchor(name: string, size: Vector3): Part
	local part = Instance.new("Part")
	part.Name, part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch = name, true, false, false, false
	part.CastShadow, part.Transparency, part.Size = false, 1, size
	part.Parent = workspace
	CollectionService:AddTag(part, FX_TAG)
	return part
end

local function moveAnchors(self: any, position: Vector3)
	if self.Fx then self.Fx.CFrame = CFrame.new(position + Vector3.new(0, FX_LIFT, 0)) end
	if self.SnowFx then self.SnowFx.CFrame = CFrame.new(position + Vector3.new(0, SNOW_LIFT, 0)) end
end

local function precipitation(self: any, position: Vector3, rates: { [string]: number }, suppressed: boolean)
	if suppressed then drop(self, "Snow") end
	local otherLive = 0
	for kind, spec in KINDS do
		local r = rates[kind] or 0
		if kind ~= "Snow" and r > 0.02 then otherLive += spec.Rate * spec.Life * math.min(r, 1) end
	end
	local snow = KINDS.Snow
	local snowRate = rates.Snow or 0
	local snowDemand = if snowRate > 0.02 then snow.Rate * math.min(snowRate, 1) else 0
	local live = otherLive + snowDemand * snow.Life
	local fit = if live > Controller.Budget then Controller.Budget / live else 1
	self.SnowRateTarget = snowDemand * fit
	local snowEmitter = self.Emitters.Snow
	if snowEmitter and otherLive > 0 then
		-- Reserve budget for snow still easing down during a weather change.
		fit = math.min(fit, (Controller.Budget - snowEmitter.Rate * snow.Life) / otherLive)
	end
	for kind, spec in KINDS do
		local isSnow = kind == "Snow"
		local rate = rates[kind] or 0
		local emitter = self.Emitters[kind]
		if rate <= 0.02 and not (isSnow and emitter) then
			if emitter then drop(self, kind) end
			continue
		end
		if not emitter then
			emitter = Instance.new("ParticleEmitter")
			emitter.Name, emitter.EmissionDirection, emitter.LockedToPart = kind, Enum.NormalId.Bottom, false
			emitter.Lifetime, emitter.SpreadAngle = NumberRange.new(spec.Life), Vector2.new(6, 6)
			emitter.Size, emitter.Transparency = NumberSequence.new(spec.Size), NumberSequence.new(spec.Alpha)
			emitter.Color = ColorSequence.new(Color3.fromRGB(spec.Color[1], spec.Color[2], spec.Color[3]))
			emitter.Speed = NumberRange.new(spec.Fall * 0.5, spec.Fall * 0.7)
			emitter.LightEmission, emitter.LightInfluence = spec.Glow, spec.Influence or 1
			-- Snow and dust use the soft smoke sprite; the default texture is an eight-point star that reads as glitter.
			if spec.Texture then emitter.Texture = spec.Texture end
			if spec.Squash then
				emitter.Orientation, emitter.Squash = Enum.ParticleOrientation.VelocityParallel, NumberSequence.new(spec.Squash)
			end
			if isSnow then
				self.SnowSize, self.SnowIdle = spec.Size * (1 - 0.62 * self.Ridge), 0
				emitter.Rate, emitter.Drag = 0, 0.35
				emitter.Shape, emitter.ShapeStyle = Enum.ParticleEmitterShape.Box, Enum.ParticleEmitterShapeStyle.Volume
				emitter.Speed = NumberRange.new(0.5, 1.8)
				emitter.Size = NumberSequence.new(self.SnowSize, self.SnowSize * 0.4)
				emitter.Transparency = NumberSequence.new(spec.Alpha, 1)
				self.SnowFx = makeAnchor("AsuraSnowFx", SNOW_SIZE)
				emitter.Parent = self.SnowFx
			else
				if not self.Fx then self.Fx = makeAnchor("AsuraWeatherFx", FX_SIZE) end
				emitter.Parent = self.Fx
			end
			self.Emitters[kind] = emitter
		end
		if not isSnow then emitter.Rate = spec.Rate * math.min(rate, 1) * fit end
		-- Sideways drift is the one wind sample, so rain slants the way the grass bends.
		local x, y, z = Wind.drift(self.Wind, spec.Fall * 0.2, spec.Share)
		emitter.Acceleration = Vector3.new(x, y, z)
	end
	if otherLive == 0 and self.Fx then self.Fx:Destroy(); self.Fx = nil end
	moveAnchors(self, position)
end

local function updateSnow(self: any, dt: number)
	local emitter = self.Emitters.Snow
	if not emitter then return end
	local spec = KINDS.Snow
	local ease = 1 - math.exp(-dt / SNOW_EASE_SECONDS)
	local rate = emitter.Rate + (self.SnowRateTarget - emitter.Rate) * ease
	if self.SnowRateTarget == 0 and rate < 0.25 then
		if emitter.Rate == 0 then self.SnowIdle += dt end
		emitter.Rate = 0
		if self.SnowIdle >= spec.Life then drop(self, "Snow") end
		return
	end
	emitter.Rate, self.SnowIdle = rate, 0
	local targetSize = spec.Size * (1 - 0.62 * self.Ridge)
	local size = self.SnowSize + (targetSize - self.SnowSize) * ease
	if math.abs(size - targetSize) < 0.0001 then size = targetSize end
	if size ~= self.SnowSize then
		self.SnowSize = size
		emitter.Size = NumberSequence.new(size, size * 0.4)
	end
end

-- Rain in a boss fight, conducted by the fight (Skarn is the weather itself; outputs/concepts/boss-study/SKARN_STORM_PLAN.md). Without a
-- conductor no weather falls in a fight. `sample(at, now)`, for a player standing at `at` and the server's time, returns nil (dry) or
--   Wind: studs per second, flat: the rain leans with it, and grass, cloth and sound follow the same wind    Rain: 0..1 of the full rate
--   Still: every drop slows down and hangs where it is    Spots, SpotRadius: floor points; rain falls only there, upright (one spot is a column)
-- It is asked every frame and only in its own fight; it does its own easing.
export type Conducted = { Wind: Vector3, Rain: number, Still: boolean?, Spots: { Vector3 }?, SpotRadius: number? }
function Controller.Conduct(self: any, encounter: string?, sample: ((Vector3, number) -> Conducted?)?)
	self.Conductor = if encounter and sample then { Encounter = encounter, Sample = sample } else nil
end
local SPOT_HEIGHT = 44
local STILL_IN, STILL_OUT = 0.25, 0.1 -- seconds from falling to hanging and back: dead still in one frame looks like a dropped one
local DROP_SPEED = KINDS.Rain.Fall * 0.6 -- a drop's mean speed at birth: against it the wind sets the lean

local function rainEmitter(): ParticleEmitter
	local spec = KINDS.Rain
	local e = Instance.new("ParticleEmitter")
	e.Name, e.EmissionDirection, e.LockedToPart, e.Rate = "Rain", Enum.NormalId.Bottom, false, 0
	e.Lifetime, e.SpreadAngle = NumberRange.new(spec.Life), Vector2.new(2, 2)
	e.Size, e.Transparency = NumberSequence.new(spec.Size), NumberSequence.new(spec.Alpha)
	e.Color = ColorSequence.new(Color3.fromRGB(spec.Color[1], spec.Color[2], spec.Color[3]))
	e.Speed, e.LightEmission, e.LightInfluence = NumberRange.new(spec.Fall * 0.5, spec.Fall * 0.7), spec.Glow, spec.Influence
	e.Orientation, e.Squash = Enum.ParticleOrientation.VelocityParallel, NumberSequence.new(spec.Squash)
	return e
end

local function box(size: Vector3, shape: Enum.ParticleEmitterShape): any
	local rain = rainEmitter()
	rain.Shape, rain.ShapeStyle = shape, Enum.ParticleEmitterShapeStyle.Volume
	local part = makeAnchor("AsuraConductedRain", size)
	rain.Parent = part
	return { Part = part, Rain = rain, Scale = 1, Idle = 0 }
end

local function conduct(self: any, dt: number, root: BasePart)
	local conductor = self.Conductor
	local now = workspace:GetServerTimeNow()
	if self.Covered then return stopConducted(self) end
	local is: Conducted? = if conductor and Players.LocalPlayer:GetAttribute("AsuraEncounter") == conductor.Encounter
		then conductor.Sample(root.Position, now) else nil
	if not is and not self.Conducted then return end
	local boxes = self.Conducted or {}
	self.Conducted, self.Conducting = boxes, is ~= nil
	local spec = KINDS.Rain
	local change = if is and is.Still then -dt / STILL_IN else dt / STILL_OUT
	local fed: { [any]: boolean } = {}
	local function rain(key: any, size: Vector3, shape: Enum.ParticleEmitterShape, cf: CFrame, rate: number)
		local b = boxes[key]
		if not b then
			b = box(size, shape)
			boxes[key] = b
		end
		if b.Part.Size ~= size then b.Part.Size = size end
		b.Part.CFrame, b.Rain.Rate, b.Idle, fed[key] = cf, rate, 0, true
		b.Rain.Acceleration = cf.UpVector * -spec.Fall * 0.2 -- gravity's pull along the same line, so a drop keeps its lean to the ground
	end
	if not is then -- over: the drops in the air finish their way, and the sky's own rain takes it from there
		if not self.Live then self.Falling = nil end
	else
		if self.Fx then -- the sky's own rain hands over: no new drops, those in the air finish as well
			boxes[self.Fx] = { Part = self.Fx, Rain = self.Emitters.Rain or self.Fx:FindFirstChildOfClass("ParticleEmitter"), Scale = 1, Idle = 0 }
			self.Fx, self.Emitters.Rain, self.Emitters.Dust = nil, nil, nil
		end
		local wind, spots, share = is.Wind, is.Spots, math.clamp(is.Rain, 0, 1)
		if is.Still then self.HushUntil = now + HUSH_DOWN + Effects.MoodMinHold
		elseif spots and self.HushUntil and now < self.HushUntil then self.HushUntil = math.max(self.HushUntil, now + HUSH_AFTER) end -- spots alone sink nothing
		self.Wind = { X = wind.X, Y = 0, Z = wind.Z, Speed = wind.Magnitude }
		self.Open, self.Falling = share, if is.Still then 0 else share
		local full = math.min(spec.Rate, Controller.Budget / spec.Life) * share
		if spots then
			local width = 2 * (is.SpotRadius or 10)
			for _, spot in spots do -- known by its place, so the others stay as they are when one is struck
				rain(spot, Vector3.new(width, SPOT_HEIGHT, width), Enum.ParticleEmitterShape.Cylinder, CFrame.new(spot + Vector3.yAxis * SPOT_HEIGHT / 2), full / #spots)
			end
		else
			local tilt = CFrame.identity
			if wind.Magnitude > 0.5 then tilt = CFrame.fromAxisAngle(wind.Unit:Cross(Vector3.yAxis), math.atan2(wind.Magnitude, DROP_SPEED)) end
			-- Reduced effects thin the open rain. Spots stay whole: there the rain is the warning.
			rain("open", FX_SIZE, Enum.ParticleEmitterShape.Box, CFrame.new(root.Position + Vector3.new(0, FX_LIFT, 0)) * tilt, full * (if self.Comfort then 0.35 else 1))
		end
	end
	for key, b in boxes do
		local scale = math.clamp(b.Scale + change, 0, 1)
		if b.Scale ~= scale then
			b.Scale = scale
			b.Rain.TimeScale = scale -- 0 freezes every drop where it is
		end
		if not fed[key] then -- the drops already in the air finish their way, no new ones come
			b.Rain.Rate = 0
			b.Idle += dt * b.Scale
			if b.Idle > spec.Life then
				b.Part:Destroy()
				boxes[key] = nil
			end
		end
	end
	if not is and next(boxes) == nil then self.Conducted = nil end
end

function Controller.Sample(self: any)
	local own = self.State:Own()
	if not own or not own.Root then return self:Reset() end
	local position: Vector3 = own.Root.Position
	local region = Overworld.regionAt(position.X, position.Y, position.Z)
	local epoch = workspace:GetAttribute("AsuraWorldEpoch")
	-- The domain keeps its own night; the lobby is outside every region box.
	if not region or region == "AshColosseum" or type(epoch) ~= "number" then return self:Reset() end
	local weights = Overworld.blendAt(position.X, position.Z, position.Y)
	-- a far arena keeps one clear midnight, whatever the hour and the weather at home (its light: Profiles.far)
	local far = Overworld.FarArenas == true and Overworld.awayAt(position.X, position.Y, position.Z) ~= nil
	local t = if far then (24 - Profiles.Clock.StartHour) / 24 * Profiles.Clock.DayLength else workspace:GetServerTimeNow() - epoch
	local player = Players.LocalPlayer
	local encounter = player:GetAttribute("AsuraEncounter")
	local ridge = if region == "Snowfields" then Overworld.vesperholdWeight(position.X, position.Z) else 0
	local summit = Profiles.wyrmApexWeight(position, WYRM_CENTER)
	local storm = summit * (1 - (1 - EASED) * atRest(self, wyrmCourt.Id, summit))
	local open = Profiles.starWeight(position, STAR_CENTER)
	local stars = open * atRest(self, starCourt.Id, open)
	self.Stars = stars
	local forest = weights.Forest or 0
	local basin = if forest > 0 then LandmarkLayout.basinWeight(position.X, position.Z) else 0
	local glade = Overworld.Altars.Altar_MonasteryGate.Placement
	local canopy = Profiles.canopyWeight(position.X - glade.X, position.Z - glade.Z, forest, basin)
	local lane = if forest > 0 then forest * Overworld.laneWood(position.X, position.Z, 120) else 0
	-- inside the Hollow's vault (LandmarkWorld flags it): a cave grade and no rain; the doorway band eases it at the wall
	local cavern = if workspace:GetAttribute("AsuraCavern") == true then basin else 0
	local covered = sheltered(position, if ridge > 0 then 230 else 60) or cavern > 0.5
	local live = if far then nil else Profiles.weatherAt(weights, t)
	if live then live = Profiles.toward(self.Live, live, Profiles.Living.Ease * SAMPLE) end
	self.Live = live -- .Wet is the ground's wetness here
	local mix = if far then { Clear = 1 } elseif live then live.Light else Profiles.weatherBlend(weights, t)
	local skyMix = if live then live.Sky else mix
	-- One volumetric deck over the whole overworld; the ridge thickens the same instance (Profiles.clouds), never a second one.
	local sky = Profiles.clouds({ Weights = weights, Mix = skyMix, Time = t, Vesperhold = ridge, WyrmApex = storm, Stars = stars })
	if sky then
		if not self.Clouds then
			local clouds = Instance.new("Clouds")
			clouds.Name = "OverworldClouds"
			clouds.Parent = workspace.Terrain
			self.Clouds = clouds
		end
		self.Clouds.Cover, self.Clouds.Density, self.DeckColor = sky.Cover * (1 - cavern), sky.Density, sky.Color -- no cloud deck under the vault
		self.Clouds.Enabled = not far -- a far arena stands above the deck: it would lie under the floor
		if not self.Atmos and not self.StormSky then self.Clouds.Color = sky.Color end -- with either of them Update writes it, every frame
	end
	self.Rates = Profiles.ambience({ Weights = weights, Mix = mix, Time = t, Stars = stars, Sheltered = covered,
		Comfort = Effects.reducedMotion() or Effects.reduced() })
	if self.Rates then self.Rates.GroundMist, self.Rates.Shafts = lane, lane end
	if not self.Ambience then
		self.Ambience = Ambience.new()
		-- Gloam's lavender sites: altar placements or route nodes, a little above the ground (EnvironmentProfiles.Gloam)
		local G, sites = Profiles.Gloam, {}
		for _, id in G.Sites do
			local altar, node = Overworld.Altars[id], Overworld.Nodes[id]
			local p: any = if altar then altar.Placement elseif node then node.Position else nil
			if p then table.insert(sites, Vector3.new(p.X, p.Y + G.Lift, p.Z)) end
		end
		self.Ambience.Sites, self.Ambience.LavenderSpec = sites, { Color = G.Color, Range = G.Range, Brightness = G.Brightness }
		-- candidate spots for the sunken lanes' light shafts, every 9 studs of the painted stretch, 5 studs off the centreline side to
		-- side; OverworldAmbience keeps a spaced, unevenly thinned few
		local spots = {}
		for _, ln in Overworld.terrainData().lanes do
			local P, cum, k, side = ln.P, ln.cum, 1, 1
			for along = ln.L.S0 + 30, ln.L.S1 - 30, 9 do
				while cum[k + 1] < along do k += 1 end
				local dx, dz = P[k + 1][1] - P[k][1], P[k + 1][2] - P[k][2]
				local len, u = math.sqrt(dx * dx + dz * dz), (along - cum[k]) / (cum[k + 1] - cum[k])
				local x, z = P[k][1] + dx * u + dz / len * 5 * side, P[k][2] + dz * u - dx / len * 5 * side
				table.insert(spots, Vector3.new(x, Overworld.heightAt(x, z), z))
				side = -side
			end
		end
		self.Ambience.ShaftSpots = spots
	end
	self.Basin, self.Cavern = basin, cavern
	self.Ridge, self.Comfort = ridge, Effects.reducedMotion() or Effects.reduced()
	if ridge > 0 and not self.Atmos then self.Atmos = Atmosphere.new() end
	local profile, info = Profiles.compose({ Weights = weights, Time = t, Mix = mix, Sky = skyMix, Fall = if live then live.Fall else nil,
		Sheltered = covered, Comfort = Effects.reducedMotion() or Effects.reduced(),
		Vesperhold = ridge, Basin = basin, Canopy = canopy, Lane = lane, Cavern = cavern, WyrmApex = storm, Stars = stars })
	self.Active, self.Composed, self.Info, self.Covered = true, profile, info, covered
	if not self.Conducting then self.Wind = Wind.sample(true, Config.Workspace.GlobalWind, info.WindGain) end
	self.WyrmLightning = false
	if summit > 0 then
		if not self.WyrmAtmos and wyrmModule and wyrmModule:IsA("ModuleScript") then
			self.WyrmAtmos = require(wyrmModule).new(WYRM_CENTER)
		end
		if self.WyrmAtmos then
			self.WyrmAtmos:SetCloudSea(summit, self.Comfort, self.Wind.X, self.Wind.Z)
			if encounter == wyrmCourt.Id and (not own.Snapshot or own.Snapshot.State ~= "KO") then
				for _, entity in self.State.Entities do
					if entity.Model:GetAttribute("AsuraEncounter") == wyrmCourt.Id
						and entity.Model:GetAttribute("AsuraBossAwaiting") ~= true and self.State:IsAlive(entity) then
						self.WyrmLightning = true
						break
					end
				end
			end
		end
	elseif self.WyrmAtmos then
		self.WyrmAtmos:Destroy()
		self.WyrmAtmos = nil
	end
	-- Weather stays out of a fight: the arena look and readability floor belong to the encounter.
	local fighting = type(encounter) == "string" and encounter ~= ""
	if not live then self.Open = if fighting then 0 else 1
	elseif not self.Conducting then
		local step = SAMPLE / FIGHT_EASE
		self.Open = if self.Open then self.Open + math.clamp((if fighting then 0 else 1) - self.Open, -step, step) elseif fighting then 0 else 1
	end
	local share = if self.Conducting then 0 else self.Open -- of the sky's own rain, snow and dust
	local rates = {}
	for kind, rate in info.Precip do rates[kind] = rate * share end
	precipitation(self, position, rates, share == 0 or covered)
	-- how much rain SoundscapeController lets you hear, 0..1; nil leaves it to the keep's own rule
	if not self.Conducting then self.Falling = if live then (live.Fall.Rain or 0) * share * (if covered then 0.5 else 1) else nil end
	-- lightning over the open land; the keep and a fight have their own
	if live and not self.StormSky then self.StormSky = StormSky.new() end
	self.Strikes = { Region = region, Storm = if fighting or ridge > 0 then 0 else live and live.Sky.Storm or 0, Day = info.Daylight }
	local best, most = "Clear", 0
	for state, w in mix do
		if w > most then best, most = state, w end
	end
	player:SetAttribute("AsuraWeather", best)
	player:SetAttribute("AsuraSheltered", covered)
	-- how wet the ground underfoot is (WetSlip); nil while dry, under a roof, in a fight and with the living weather off
	local wet = if live and not covered and not fighting then math.floor(live.Wet * 20 + 0.5) / 20 else 0
	if live or self.Wetted then -- with the living weather off nobody here touches it, so a test may set it by hand
		player:SetAttribute("AsuraWetness", if wet > 0 then wet else nil)
		self.Wetted = wet > 0
	end
end

function Controller.Profile(self: any, boss: any?): any?
	if boss and self.Active and Players.LocalPlayer:GetAttribute("AsuraEncounter") == wyrmCourt.Id then
		return Profiles.hushed(Profiles.get("Combat:AzureWyrm"), self.Hush or 0)
	end
	return if boss or not self.Composed then nil else Profiles.hushed(self.Composed, self.Hush or 0) -- struck down in the hush: no jump
end

function Controller.Update(self: any, dt: number)
	if (self.Conductor or self.Conducted) and self.Active then
		local own = self.State:Own()
		if own and own.Root then conduct(self, dt, own.Root) else stopConducted(self) end
	else
		stopConducted(self)
	end
	if self.Fx or self.SnowFx then
		local own = self.State:Own()
		if own and own.Root then
			moveAnchors(self, own.Root.Position)
			updateSnow(self, dt)
		end
	end
	if self.Atmos then
		local camera = workspace.CurrentCamera
		local own = self.State:Own()
		local at = if camera then camera.CFrame.Position elseif own and own.Root then own.Root.Position else nil
		if at then self.Atmos:Update(self.Ridge or 0, dt, at, self.Comfort == true) end
		if self.Clouds and self.DeckColor then -- a strike pulses the cloud layer pale blue-white
			self.Clouds.Color = self.DeckColor:Lerp(Color3.fromRGB(214, 224, 255), 0.85 * self.Atmos.Flash)
		end
	end
	if self.StormSky then
		local own, epoch, S = self.State:Own(), workspace:GetAttribute("AsuraWorldEpoch"), self.Strikes
		if own and own.Root and type(epoch) == "number" then
			self.StormSky:Update(dt, workspace:GetServerTimeNow() - epoch, S.Region, S.Storm, own.Root.Position, S.Day, self.Covered)
			if self.Clouds and self.DeckColor and self.Ridge == 0 then -- over the keep its own lightning pales them, above
				self.Clouds.Color = self.DeckColor:Lerp(StormSky.Pale, StormSky.Deck * self.StormSky.Flash)
			end
		end
	end
	if self.HushUntil then
		self.Hush = math.clamp((self.Hush or 0) + (if workspace:GetServerTimeNow() < self.HushUntil then dt / HUSH_DOWN else -dt / HUSH_BACK), 0, 1)
		if self.Hush == 0 then self.HushUntil = nil end
	end
	if self.WyrmAtmos then
		if self.HushUntil then self.WyrmAtmos.UntilStrike = math.max(self.WyrmAtmos.UntilStrike, 1) end -- no new far flash meanwhile
		self.WyrmAtmos:Update(dt, self.WyrmLightning and not Effects.reducedMotion() and not Effects.reduced())
	end
	if self.Ambience then
		local camera = workspace.CurrentCamera
		local own = self.State:Own()
		local at = if camera then camera.CFrame.Position elseif own and own.Root then own.Root.Position else nil
		self.Ambience.Sun = if Lighting then Lighting:GetSunDirection() else Vector3.zero -- nil in the Lune harness
		self.Ambience:Update(dt, at, self.Rates, self.Wind, own and own.Root)
	end
	self.Elapsed += dt
	if self.Elapsed < SAMPLE then return end
	self.Elapsed = 0
	self:Sample()
end

function Controller.Destroy(self: any)
	self:Reset()
end

return Controller
