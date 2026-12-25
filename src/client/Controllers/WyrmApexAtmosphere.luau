--!strict
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("AsurasPath").Shared
local Storm = require(Shared.EnvironmentProfiles).WyrmApex
local Assets = require(Shared.PresentationAssets)
local Effects = require(Shared.EffectsPreference)

local BANKS = 8
local BANK_RATE = 0.8
local MIN_SEA_WEIGHT = 0.08
local PULSE_TIME = 2 * Effects.MinRamp
local SECOND_PULSE = PULSE_TIME + 0.12
local STRIKE_TIME = SECOND_PULSE + PULSE_TIME
local BOLTS = { "rbxassetid://83634330863858", "rbxassetid://123627333531333", "rbxassetid://115877516403394" } -- WyrmEffects' three
local BOLT_POINTS = {
	Vector3.new(-24, 340, 0), Vector3.new(5, 301, 8), Vector3.new(-13, 275, -6),
	Vector3.new(26, 232, 9), Vector3.new(16, 209, -4), Vector3.new(52, 165, 0),
	Vector3.new(56, 256, 6), Vector3.new(82, 227, -6),
}
local BOLT_LINKS = { { 1, 2 }, { 2, 3 }, { 3, 4 }, { 4, 5 }, { 5, 6 }, { 3, 7 }, { 7, 8 } }

local Atmosphere = {}
Atmosphere.__index = Atmosphere

local function anchor(parent: Folder, name: string, size: Vector3, frame: CFrame): Part
	local part = Instance.new("Part")
	part.Name, part.Size, part.CFrame = name, size, frame
	part.Anchored, part.Transparency, part.CastShadow = true, 1, false
	part.CanCollide, part.CanTouch, part.CanQuery = false, false, false
	part.Parent = parent
	return part
end

function Atmosphere.new(center: Vector3)
	return setmetatable({
		Center = center,
		Sea = nil :: Folder?,
		Banks = {} :: { ParticleEmitter },
		Bolt = nil :: Part?,
		Beams = {} :: { Beam },
		Rng = Random.new(),
		UntilStrike = 10,
		StrikeAge = STRIKE_TIME,
	}, Atmosphere)
end

function Atmosphere:SetCloudSea(weight: number, comfort: boolean, windX: number, windZ: number)
	local strength = math.clamp((weight - MIN_SEA_WEIGHT) / (0.5 - MIN_SEA_WEIGHT), 0, 1)
	if strength == 0 then
		if self.Sea then self:Destroy() end
		return
	end
	local rate = BANK_RATE * strength * (if comfort then 0.55 else 1)
	local drift = Vector3.new(windX * 0.02, 0, windZ * 0.02)
	if not self.Sea then
		local sea = Instance.new("Folder")
		sea.Name = "WyrmApexCloudSea"
		for index = 0, BANKS - 1 do
			local angle = index * 2 * math.pi / BANKS
			local offset = Vector3.new(math.sin(angle) * 530, if index % 2 == 0 then -215 else -170, math.cos(angle) * 530)
			local part = anchor(sea, "CloudBank", Vector3.new(360, 10, 205), CFrame.new(self.Center + offset) * CFrame.Angles(0, angle, 0))
			local cloud = Instance.new("ParticleEmitter")
			cloud.Name, cloud.Texture, cloud.Rate = "RollingCloud", Assets.Textures.Smoke, rate
			cloud.Shape, cloud.ShapeStyle = Enum.ParticleEmitterShape.Box, Enum.ParticleEmitterShapeStyle.Volume
			cloud.Lifetime, cloud.Speed = NumberRange.new(20, 25), NumberRange.new(0)
			cloud.Acceleration = drift
			cloud.Size = NumberSequence.new(172, 238)
			cloud.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.15, 0.22),
				NumberSequenceKeypoint.new(0.72, 0.34), NumberSequenceKeypoint.new(1, 1) })
			cloud.Color = ColorSequence.new(Storm.Sea)
			cloud.LightInfluence, cloud.LightEmission = 0.12, 0.13
			cloud.Rotation, cloud.RotSpeed = NumberRange.new(0, 360), NumberRange.new(-1, 1)
			cloud.Parent = part
			table.insert(self.Banks, cloud)
		end
		sea.Parent = workspace
		self.Sea = sea
		for _, cloud in self.Banks do cloud:Emit(math.floor(8 * rate / BANK_RATE)) end
	end
	for _, cloud in self.Banks do
		cloud.Rate, cloud.Acceleration = rate, drift
	end
end

local function pulse(age: number, start: number): number
	local progress = math.clamp((age - start) / PULSE_TIME, 0, 1)
	return math.sin(math.pi * progress) ^ 2
end

function Atmosphere:Update(dt: number, lightning: boolean)
	local sea = self.Sea
	if not sea then return end
	if not lightning then
		if self.Bolt then self.Bolt:Destroy() end
		self.Bolt = nil
		table.clear(self.Beams)
		self.UntilStrike, self.StrikeAge = 10, STRIKE_TIME
		return
	end
	self.UntilStrike -= dt
	if self.UntilStrike <= 0 then
		local bolt = self.Bolt
		if not bolt then
			bolt = anchor(sea, "DistantLightning", Vector3.one, CFrame.new())
			self.Bolt = bolt
			local points = {}
			for _, position in BOLT_POINTS do
				local point = Instance.new("Attachment")
				point.Position, point.Parent = position, bolt
				table.insert(points, point)
			end
			for index, link in BOLT_LINKS do
				local beam = Instance.new("Beam")
				beam.Attachment0, beam.Attachment1 = points[link[1]], points[link[2]]
				beam.Color = ColorSequence.new(Storm.LightningCore, Storm.Lightning)
				beam.Width0, beam.Width1 = if index < 6 then 2.6 else 1.4, if index < 6 then 1.9 else 0.7
				beam.FaceCamera, beam.LightEmission, beam.LightInfluence = true, 0.8, 0
				local new = tostring(workspace:GetAttribute("AsuraNewWarnings")) -- true, or the bosses that have it (GroundWarning.on)
				if new == "true" or string.find(new, "AzureWyrm", 1, true) then -- his own bolt pictures: a crooked thread, not a ruled line
					beam.Texture, beam.TextureMode, beam.TextureSpeed = BOLTS[index % #BOLTS + 1], Enum.TextureMode.Stretch, 0
					beam.Width0, beam.Width1 = beam.Width0 * 9, beam.Width1 * 7
					beam.CurveSize0, beam.CurveSize1 = (index % 3 - 1) * 9, (index % 2 - 0.5) * 14
				end
				beam.Enabled, beam.Parent = false, bolt
				table.insert(self.Beams, beam)
			end
		end
		local angle = self.Rng:NextNumber(0, 2 * math.pi)
		local offset = Vector3.new(math.sin(angle) * 1050, 0, math.cos(angle) * 1050)
		bolt.CFrame = CFrame.new(self.Center + offset) * CFrame.Angles(0, angle, 0)
		self.UntilStrike, self.StrikeAge = self.Rng:NextNumber(18, 34), 0
	elseif self.StrikeAge >= STRIKE_TIME then
		return
	else
		self.StrikeAge = math.min(self.StrikeAge + dt, STRIKE_TIME)
	end
	-- Two local swells leave the arena lighting steady.
	local age = self.StrikeAge
	local flash = Effects.flash(math.max(pulse(age, 0), 0.55 * pulse(age, SECOND_PULSE)))
	local transparency = NumberSequence.new(1 - flash * 0.8)
	for _, beam in self.Beams do
		beam.Transparency, beam.Enabled = transparency, flash > 0.01
	end
end

function Atmosphere:Destroy()
	if self.Sea then self.Sea:Destroy() end
	self.Sea, self.Bolt = nil, nil
	table.clear(self.Banks)
	table.clear(self.Beams)
	self.UntilStrike, self.StrikeAge = 10, STRIKE_TIME
end

return Atmosphere
