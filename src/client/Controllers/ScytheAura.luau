--!strict
-- Unrung Midnight's aura (docs/design/SIGNATURE_WEAPONS.md, "Aura and effects"): runes breathing between two colours,
-- shadow-flame wisps off the blade, crimson ash and a low light at the collar, a haft-to-edge trail in the active frames
-- only, and a flare on the heavy reap. Everything hangs off the weapon model's attachments, so unequip, respawn and
-- stream-out clean it up. Each Robux aura aspect is one row of Aspects (looks only, GEN-27).
-- shortcut: no controller calls dress yet; the scythe mesh and its weapon id are not in game. Wire it at equip when they land.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("AsurasPath"):WaitForChild("Shared")
local Assets = require(Shared:WaitForChild("PresentationAssets")) :: any
local Effects = require(Shared:WaitForChild("EffectsPreference")) :: any

local Aura = {}

export type Aspect = { RuneLow: Color3, RuneHigh: Color3, Wisp: Color3, WispCore: Color3, Ash: Color3, Light: Color3, Haft: Color3, Edge: Color3 }
local rgb = Color3.fromRGB
Aura.Aspects = table.freeze({
	-- crimson, not pink: Neon brightens a deep red (weapon styles on film s8, 15 Dec: 205,28,60 read magenta)
	-- agy on s9 (16 Dec): runes breathe 215,25,30 to 110,10,15; body 145-190 crimson; a hot salmon leading edge and reap flash
	BloodMoon = { RuneLow = rgb(215, 25, 30), RuneHigh = rgb(110, 10, 15), Wisp = rgb(170, 18, 24), WispCore = rgb(30, 18, 20),
		Ash = rgb(230, 70, 50), Light = rgb(150, 20, 24), Haft = rgb(24, 6, 10), Edge = rgb(255, 226, 214) }, -- white-hot with a red cast (s11, agy: the 250,150,120 edge read salmon)
	AshenVigil = { RuneLow = rgb(222, 216, 204), RuneHigh = rgb(118, 116, 126), Wisp = rgb(196, 192, 186), WispCore = rgb(66, 66, 72),
		Ash = rgb(240, 236, 228), Light = rgb(220, 212, 196), Haft = rgb(40, 40, 46), Edge = rgb(236, 232, 224) },
	Starless = { RuneLow = rgb(104, 46, 176), RuneHigh = rgb(30, 16, 54), Wisp = rgb(72, 32, 124), WispCore = rgb(8, 4, 18),
		Ash = rgb(156, 112, 228), Light = rgb(112, 60, 196), Haft = rgb(8, 4, 14), Edge = rgb(146, 92, 236) },
	BellBronzeEmber = { RuneLow = rgb(204, 142, 52), RuneHigh = rgb(92, 60, 30), Wisp = rgb(122, 80, 32), WispCore = rgb(30, 20, 10),
		Ash = rgb(255, 182, 72), Light = rgb(232, 150, 60), Haft = rgb(40, 24, 10), Edge = rgb(242, 172, 70) },
} :: { [string]: Aspect })
Aura.Default = "BloodMoon"
Aura.Breath = 0.5 -- Hz
Aura.Flare = { Rate = 6, Seconds = 0.3, Fall = 0.6 }
Aura.Range = { Half = 40, Off = 80 } -- other players' scythes only
-- SIGNATURE_WEAPONS 6f0c5b14: a longer trail so it reads as torn shadow, longer still on the heavy reap
Aura.TrailLife, Aura.ReapTrailLife = 0.4, 0.6
local WISP_RATE, ASH_RATE = 10, 4
local TAIL_ASH = Color3.fromRGB(58, 54, 54)

export type Rig = { Model: Model, Aspect: Aspect, Runes: BasePart?, Trail: Trail, Edge: Trail, Wisps: { ParticleEmitter }, Ash: ParticleEmitter,
	Light: PointLight, Until: number, FlareAt: number, Rate: number }

local function find(model: Model, ...: string): Attachment?
	for _, name in { ... } do
		local a = model:FindFirstChild(name, true)
		if a and a:IsA("Attachment") then
			return a
		end
	end
	return nil
end

local function wisp(at: Attachment, aspect: Aspect): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Name, e.Texture, e.LockedToPart = "MidnightWisp", Assets.Textures.Smoke, false
	e.Color = ColorSequence.new(aspect.Wisp, aspect.WispCore)
	-- denser than before, so idle and recovery frames stay alive (agy on s9: idle wisps nearly invisible)
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(0.4, 1.2), NumberSequenceKeypoint.new(1, 1.7) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.15, 0.25), NumberSequenceKeypoint.new(1, 1) })
	e.Lifetime, e.Speed, e.SpreadAngle = NumberRange.new(0.5, 0.8), NumberRange.new(0.2, 0.6), Vector2.new(30, 30)
	e.Rotation, e.RotSpeed, e.Drag = NumberRange.new(0, 360), NumberRange.new(-35, 35), 1
	-- unlit: at half light influence the crimson sank into a night scene (agy on s10: wisps not visible)
	e.Acceleration, e.LightEmission, e.LightInfluence, e.Rate = Vector3.new(0, 0.7, 0), 0.5, 0, WISP_RATE
	e.Parent = at
	return e
end

-- Dresses a scythe model: needs Attachments named tip (or blade_tip), blade_mid and collar; blade_base is optional and
-- otherwise mirrored from tip through blade_mid. The part named Runes, if any, turns Neon and breathes.
function Aura.dress(model: Model, aspectName: string?): Rig
	local aspect = Aura.Aspects[aspectName or Aura.Default] or Aura.Aspects[Aura.Default]
	local tip = assert(find(model, "blade_tip", "tip"), "scythe needs a tip attachment")
	local mid = assert(find(model, "blade_mid"), "scythe needs a blade_mid attachment")
	local collar = assert(find(model, "collar"), "scythe needs a collar attachment")
	local base = find(model, "blade_base")
	if not base then
		local made = Instance.new("Attachment")
		made.Name, made.Position = "blade_base", mid.Position * 2 - tip.Position
		made.Parent = mid.Parent
		base = made
	end
	local trail = Instance.new("Trail")
	trail.Name, trail.Attachment0, trail.Attachment1 = "MidnightTrail", base, tip
	-- a torn shadow, not a plane: a hot thin leading edge (the newest of the trail), a dark body behind it, ash at the tail;
	-- little LightEmission so the dark body reads dark instead of washing to pink
	trail.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, aspect.Edge), ColorSequenceKeypoint.new(0.12, aspect.Wisp),
		ColorSequenceKeypoint.new(0.5, aspect.Wisp), ColorSequenceKeypoint.new(0.8, aspect.WispCore), ColorSequenceKeypoint.new(1, TAIL_ASH) })
	trail.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.05), NumberSequenceKeypoint.new(0.12, 0.15),
		NumberSequenceKeypoint.new(0.6, 0.45), NumberSequenceKeypoint.new(1, 1) })
	trail.Lifetime, trail.MinLength, trail.LightEmission, trail.FaceCamera = Aura.TrailLife, 0.05, 0.15, false
	trail.LightInfluence = 0
	-- a smoke texture stretched along the trail breaks its edges up, so it reads torn rather than a hard-edged plane
	trail.Texture, trail.TextureMode = Assets.Textures.Smoke, Enum.TextureMode.Stretch
	trail.WidthScale = NumberSequence.new(1, 0.35)
	trail.Enabled = false
	trail.Parent = tip.Parent
	-- the hot rim: a thin untextured trail along the arc the tip cuts, gone in a fifth of a second (s10: the light swings
	-- showed no leading edge, only a faint smoke body)
	local rim = Instance.new("Attachment")
	rim.Name, rim.Position = "blade_rim", tip.Position:Lerp(mid.Position, 0.12)
	rim.Parent = tip.Parent
	local edge = Instance.new("Trail")
	edge.Name, edge.Attachment0, edge.Attachment1 = "MidnightEdge", rim, tip
	edge.Color = ColorSequence.new(aspect.Edge, aspect.Wisp)
	edge.Transparency = NumberSequence.new(0, 1)
	edge.Lifetime, edge.MinLength, edge.LightEmission, edge.LightInfluence, edge.FaceCamera = 0.2, 0.05, 1, 0, false
	edge.Enabled = false
	edge.Parent = tip.Parent
	local ash = Instance.new("ParticleEmitter")
	ash.Name, ash.Texture, ash.Color = "MidnightAsh", Assets.Textures.Ash, ColorSequence.new(aspect.Ash, aspect.WispCore)
	ash.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.14), NumberSequenceKeypoint.new(1, 0) })
	ash.Transparency = NumberSequence.new(0.1, 1)
	ash.Lifetime, ash.Speed, ash.SpreadAngle = NumberRange.new(1.5, 2.5), NumberRange.new(0.3, 0.8), Vector2.new(25, 25)
	ash.Acceleration, ash.Drag, ash.LightEmission, ash.Rate = Vector3.new(0, 0.8, 0), 0.8, 0.7, ASH_RATE
	ash.Parent = collar
	local light = Instance.new("PointLight")
	light.Name, light.Color, light.Range, light.Brightness, light.Shadows = "MidnightGlow", aspect.Light, 6, 0.6, false
	light.Parent = collar
	local runes = model:FindFirstChild("Runes", true)
	local rig: Rig = { Model = model, Aspect = aspect, Runes = if runes and runes:IsA("BasePart") then runes else nil, Trail = trail, Edge = edge,
		Wisps = { wisp(mid, aspect), wisp(tip, aspect) }, Ash = ash, Light = light, Until = 0, FlareAt = -math.huge, Rate = 1 }
	if rig.Runes then
		rig.Runes.Material = Enum.Material.Neon
	end
	return rig
end

-- The trail draws only for a move's active frames.
function Aura.swing(rig: Rig, now: number, active: number)
	rig.Until = math.max(rig.Until, now + active)
end

-- Heavy reap: the wisps flare, and the runes flash to full and fade back.
function Aura.reap(rig: Rig, now: number)
	rig.FlareAt = now
end

-- The runes at a time: breath (0 low colour .. 1 high colour) and flash (0 .. 1, rising over MinRamp, never a hard flash).
function Aura.runeLevel(rig: Rig, now: number): (number, number)
	local breath = 0.5 - 0.5 * math.cos(now * Aura.Breath * 2 * math.pi)
	local since, rise, fall = now - rig.FlareAt, Effects.MinRamp, Aura.Flare.Fall
	local flash = if since < 0 then 0 elseif since < rise then since / rise elseif since < rise + fall then 1 - (since - rise) / fall else 0
	return breath, flash
end

-- Per frame. distance: from the camera, for other players' scythes (nil for your own: always full).
function Aura.step(rig: Rig, now: number, distance: number?)
	local reduced = Effects.reduced()
	local lod = if distance == nil or distance <= Aura.Range.Half then 1 elseif distance <= Aura.Range.Off then 0.5 else 0
	local flaring = not reduced and now - rig.FlareAt < Aura.Flare.Seconds
	local rate = lod * (if reduced then 0.5 elseif flaring then Aura.Flare.Rate else 1)
	if rate ~= rig.Rate then
		rig.Rate = rate
		for _, e in rig.Wisps do
			e.Rate = WISP_RATE * rate
		end
		rig.Ash.Rate = ASH_RATE * math.min(rate, 1)
	end
	rig.Light.Enabled = lod > 0
	rig.Trail.Enabled = now < rig.Until and lod > 0
	rig.Edge.Enabled = rig.Trail.Enabled
	rig.Trail.Lifetime = if now - rig.FlareAt < Aura.ReapTrailLife then Aura.ReapTrailLife else Aura.TrailLife
	if rig.Runes and lod > 0 then
		local breath, flash = Aura.runeLevel(rig, now)
		local a = rig.Aspect
		-- the flash heats toward the edge colour, not white (white over red reads pink)
		rig.Runes.Color = a.RuneLow:Lerp(a.RuneHigh, breath):Lerp(a.Edge:Lerp(Color3.new(1, 1, 1), 0.2), flash)
	end
end

function Aura.undress(rig: Rig)
	for _, item: Instance in { rig.Trail, rig.Edge, rig.Edge.Attachment0 :: Instance, rig.Ash, rig.Light, rig.Wisps[1], rig.Wisps[2] } do
		item:Destroy()
	end
end

return Aura
