--!strict
-- ModuleScript: StarterPlayer/StarterPlayerScripts/AsurasPath/Controllers/StormSky
-- Lightning over the open land while the living weather storms (24 Dec 2026). WeatherController owns the one instance. When and where it strikes
-- comes from the shared clock (Profiles.strikes), so every player sees the same bolt; the thunder follows, later the farther it was.
-- Nobody is ever struck: a bolt is drawn NEAR studs away at least.
-- The land's light is ONE slow swell per strike, never two within 12 s. It is EffectsPreference's mood tier (up over MoodMinRamp, held
-- MoodMinHold, then down), because a quick flash may hardly brighten the picture at all. Reduced flashes or effects leave it out and keep
-- the bolt and the thunder. The bolt wears Skarn's own pictures: he is the weather (docs/canon/BOSS_SHEETS.md, sheet 6).
local Lighting = game:GetService("Lighting")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("AsurasPath").Shared
local Overworld = require(Shared.Overworld) :: any
local Profiles = require(Shared.EnvironmentProfiles)
local Effects = require(Shared.EffectsPreference)
local Audio = require(script.Parent.SpatialAudio) :: any

local Sky = {}
Sky.__index = Sky
Sky.Near, Sky.Far = 250, 900 -- studs: a strike farther off is drawn at Far on its bearing, since the storm's air hides what lies beyond
Sky.Rise, Sky.Hold, Sky.Fall = Effects.MoodMinRamp, Effects.MoodMinHold, 1.2 -- seconds
Sky.Day, Sky.Night = 0.06, 0.11 -- how much the picture brightens at the peak
Sky.Bolt = 2 * Effects.MinRamp -- seconds a bolt is seen, eased up and down
Sky.Sound, Sky.Soonest, Sky.Latest = 1100, 0.5, 3 -- studs per second; the thunder's delay is held between these
local HEIGHT, WIDTH = 460, 0.07 -- studs; and studs wide per stud away, so a near bolt covers no more of the picture than a far one
local PICTURES = { "rbxassetid://83634330863858", "rbxassetid://123627333531333", "rbxassetid://115877516403394" } -- WyrmEffects TEX.Bolt
Sky.Pale, Sky.Deck = Color3.fromRGB(214, 224, 255), 0.5 -- the clouds go this share of the way to Pale at the peak (WeatherController)
local CORE, ARC = Profiles.WyrmApex.LightningCore, Profiles.WyrmApex.Lightning

function Sky.new(): any
	return setmetatable({ Last = nil, Swell = nil, Flash = 0, Bolts = {}, Rolls = {}, Grade = nil }, Sky)
end

local function strip(part: Part, a: Attachment, b: Attachment, texture: string, color: Color3, width: number): Beam
	local beam = Instance.new("Beam")
	beam.Attachment0, beam.Attachment1, beam.Texture, beam.Color = a, b, texture, ColorSequence.new(color)
	beam.TextureMode, beam.TextureLength, beam.Segments, beam.FaceCamera = Enum.TextureMode.Stretch, 1, 1, true
	beam.LightEmission, beam.LightInfluence, beam.Brightness = 1, 0, 3
	beam.Width0, beam.Width1, beam.Transparency = width, width * 0.7, NumberSequence.new(1)
	beam.Parent = part
	return beam
end

local function bolt(self: any, foot: Vector3, dice: number, away: number)
	local part = Instance.new("Part")
	part.Name, part.Size, part.CFrame, part.Transparency = "StormBolt", Vector3.one, CFrame.new(foot), 1
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
	local function point(x: number, y: number): Attachment
		local a = Instance.new("Attachment")
		a.Position, a.Parent = Vector3.new(x, y, 0), part
		return a
	end
	local lean = (dice - 0.5) * 160
	local top, low = point(lean, HEIGHT), point(0, 0)
	local mid = point(lean * 0.6, HEIGHT * 0.62)
	local side = point(lean * 0.6 + (if dice > 0.5 then -130 else 130), HEIGHT * 0.3)
	local first = 1 + math.floor(dice * 997) % #PICTURES
	local width = away * WIDTH
	local beams = { strip(part, top, low, PICTURES[first], CORE, width), strip(part, mid, side, PICTURES[1 + first % #PICTURES], ARC, width * 0.45) }
	part.Parent = workspace
	table.insert(self.Bolts, { Part = part, Beams = beams, Age = 0 })
end

local function thunder(self: any, at: Vector3, distance: number, muffled: boolean)
	table.insert(self.Rolls, { In = math.clamp(distance / Sky.Sound, Sky.Soonest, Sky.Latest), At = at,
		Volume = (0.5 - 0.3 * math.clamp(distance / 3000, 0, 1)) * (if muffled then 0.5 else 1) })
end

-- t: world seconds. storm: how much of a storm this player is in (0..1). at: where they stand. day: 0..1 daylight. roofed: under a roof or rock.
function Sky.Update(self: any, dt: number, t: number, region: string, storm: number, at: Vector3, day: number, roofed: boolean)
	local last = self.Last
	self.Last = t
	if last and t > last and t - last < 5 and storm > 0.3 then
		local box = Overworld.Regions[region].Bounds
		for _, strike in Profiles.strikes(region, last, t) do
			local x, z = box.Center.X + (strike.U - 0.5) * box.Size.X, box.Center.Z + (strike.V - 0.5) * box.Size.Z
			local way = Vector3.new(x - at.X, 0, z - at.Z)
			local distance = way.Magnitude
			local away = math.clamp(distance, Sky.Near, Sky.Far)
			local seen = at + (if distance > 1 then way.Unit else Vector3.xAxis) * away
			local foot = Vector3.new(seen.X, Overworld.heightAt(seen.X, seen.Z), seen.Z)
			if not roofed then
				bolt(self, foot, strike.V, away)
				if not (Effects.reducedFlashes() or Effects.reduced()) then
					self.Swell = { Age = 0, Peak = storm * (Sky.Night + (Sky.Day - Sky.Night) * day) * (1.15 - 0.4 * math.clamp(distance / 3000, 0, 1)) }
				end
			end
			thunder(self, foot + Vector3.yAxis * 60, distance, roofed)
		end
	end
	for i = #self.Bolts, 1, -1 do
		local b = self.Bolts[i]
		b.Age += dt
		if b.Age >= Sky.Bolt then
			b.Part:Destroy()
			table.remove(self.Bolts, i)
		else
			local shown = Effects.flash(math.sin(math.pi * b.Age / Sky.Bolt) ^ 2)
			for j, beam in b.Beams do beam.Transparency = NumberSequence.new(1 - shown * (if j == 1 then 1 else 0.7)) end
		end
	end
	for i = #self.Rolls, 1, -1 do
		local r = self.Rolls[i]
		r.In -= dt
		if r.In <= 0 then
			table.remove(self.Rolls, i)
			local s = Audio.at("Skarn_ThunderRoll", r.At, r.Volume)
			Audio.group(s, "Ambience")
			if s then s.RollOffMinDistance, s.RollOffMaxDistance, s.PlaybackSpeed = 700, 4000, 0.85 end
		end
	end
	local swell = self.Swell
	if not swell then return end
	swell.Age += dt
	local k = math.clamp(math.min(swell.Age / Sky.Rise, 1 - (swell.Age - Sky.Rise - Sky.Hold) / Sky.Fall), 0, 1)
	k = k * k * (3 - 2 * k)
	self.Flash = k -- WeatherController pales the cloud deck by it
	if swell.Age >= Sky.Rise + Sky.Hold + Sky.Fall then
		self.Swell, self.Flash = nil, 0
		if self.Grade then self.Grade:Destroy(); self.Grade = nil end
		return
	end
	if not self.Grade then
		local grade = Instance.new("ColorCorrectionEffect")
		grade.Name, grade.Parent = "StormFlash", Lighting
		self.Grade = grade
	end
	self.Grade.Brightness, self.Grade.Contrast = swell.Peak * k, 0.5 * swell.Peak * k
	self.Grade.TintColor = Color3.new(1, 1, 1):Lerp(Sky.Pale, 0.5 * k)
end

function Sky.Destroy(self: any)
	for _, b in self.Bolts do b.Part:Destroy() end
	if self.Grade then self.Grade:Destroy() end
	self.Bolts, self.Rolls, self.Grade, self.Swell, self.Flash, self.Last = {}, {}, nil, nil, 0, nil
end

return Sky
