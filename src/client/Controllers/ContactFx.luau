--!strict
-- Contact effects by what the contact was (styl-vfx coverage B3-B4, 12 Dec 2026). A wound reads by the move's damage
-- type: a cut sprays and stains as before, a thrust jets a narrow spray with fewer drops, a blunt blow knocks a lit puff
-- of dust off the body with a few drops. A guarded blow reads by what it did to the guard: a block sparks off the guard,
-- a guard break tears sparks and a puff through and past the defender, a stance break also knocks the defender's footing
-- (ground dust at the feet, GroundFx). Lit and soft, no glow, so nothing strobes (EffectsPreference MinRamp). Drawn through
-- CombatVfx, so it shares its carrier budget and cleanup. GameFeelController calls these (Combat lane wires them).
local Shared = game:GetService("ReplicatedStorage").AsurasPath
local Assets = require(Shared.Shared.PresentationAssets) :: any
local Comfort = require(Shared.Shared.EffectsPreference) :: any
local Surfaces = require(script.Parent.CombatSurfaces)
local GroundFx = require(script.Parent.GroundFx)

local ContactFx = {}

local BLOOD = Color3.fromRGB(118, 8, 17)
local DUST = ColorSequence.new(Color3.fromRGB(176, 160, 136))
-- film D (agy, 13 Dec, 4.5/10): hits still read as flecks at fight distance; 2.5x the volume, more opaque, twice the puffs
local puffSize = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2.2), NumberSequenceKeypoint.new(1, 8) })
local puffFade = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(1, 1) })
-- the instant of contact: a small hot core for about a tenth of a second, a spark-sized point, never a screen flash
local coreSize = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.4), NumberSequenceKeypoint.new(1, 3.2) })
local coreFade = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
-- Blood mist: the volume a cut or a thrust needs to read at fight distance (12 Dec Play take: drops alone were specks).
local MIST = ColorSequence.new(Color3.fromRGB(122, 22, 26), Color3.fromRGB(70, 18, 20))

-- A lit puff riding a CombatVfx carrier, thrown along the carrier's facing. `spread` and `speed` give each contact its own
-- silhouette (agy critique, 12 Dec: a narrow cone for a thrust, a wide ring for a blunt blow); `stretch` draws a streak.
local function puff(carrier: Instance, color: ColorSequence, count: number, spread: number?, speed: number?, stretch: boolean?)
	local e = Instance.new("ParticleEmitter")
	e.Name, e.Texture, e.Enabled, e.Rate, e.EmissionDirection = "ContactPuff", Assets.Textures.Smoke, false, 0, Enum.NormalId.Front
	local s = speed or 6
	e.SpreadAngle, e.Drag, e.Speed, e.Lifetime = Vector2.new(spread or 60, spread or 60), 6, NumberRange.new(s * 0.7, s * 1.4), NumberRange.new(0.35, 0.6)
	if stretch then e.Orientation, e.Squash = Enum.ParticleOrientation.VelocityParallel, NumberSequence.new(-1.6) end
	e.Size, e.Transparency, e.Color = puffSize, puffFade, color
	e.LightEmission, e.LightInfluence, e.Rotation, e.RotSpeed = 0, 1, NumberRange.new(0, 360), NumberRange.new(-90, 90)
	e.Parent = carrier
	local reduced = Comfort.reduced()
	e:Emit(if reduced then count else count * 2)
	local core = Instance.new("ParticleEmitter")
	core.Name, core.Texture, core.Enabled, core.Rate, core.Speed = "ContactCore", Assets.Textures.Smoke, false, 0, NumberRange.new(0)
	core.Size, core.Transparency, core.Lifetime, core.LockedToPart = coreSize, coreFade, NumberRange.new(0.08, 0.12), true
	core.Color, core.LightEmission, core.LightInfluence = ColorSequence.new(Color3.fromRGB(255, 236, 214), color.Keypoints[1].Value), 0.7, 0
	core.Parent = carrier
	core:Emit(if reduced then 1 else 2)
end

-- `vfx` is the CombatVfx instance; `damageType` the move's WeaponSchema DamageType (nil draws a cut).
function ContactFx.wound(vfx: any, point: Vector3, direction: Vector3, damageType: string?, excludes: { Instance })
	if damageType == "Pierce" then
		vfx:thrust(point, direction, false)
		puff(vfx:burst(point, direction, BLOOD, 9, 30, true), MIST, 4, 12, 14)
		Surfaces.stain(vfx.Folder, point, direction, excludes)
	elseif damageType == "Blunt" then
		puff(vfx:burst(point, direction, BLOOD, 5, 14, true), DUST, 8, 88, 9)
	else
		vfx:blood(point, direction, excludes)
		-- the cut: mist streaks out sideways across the blow, as the blade passed
		local across = direction:Cross(Vector3.yAxis)
		puff(vfx:burst(point, if across.Magnitude > 0.1 then across.Unit else direction, BLOOD, 6, 24, true), MIST, 5, 18, 11, true)
	end
end

local SPARK = Color3.fromRGB(247, 196, 127)
local STEEL = ColorSequence.new(Color3.fromRGB(168, 166, 160))
-- `kind` is the Combat event kind (Block, GuardBreak or StanceBreak); `defender` the guarding actor's root, for its feet.
function ContactFx.guard(vfx: any, point: Vector3, direction: Vector3, kind: string, defender: BasePart?)
	if kind == "GuardBreak" then
		puff(vfx:burst(point, direction, SPARK, 30, 42), STEEL, 7)
	elseif kind == "StanceBreak" then
		puff(vfx:burst(point, -direction, SPARK, 22, 34), DUST, 8)
		if defender then
			local model = defender:FindFirstAncestorWhichIsA("Model")
			GroundFx.kick(model, defender.Position - Vector3.new(0, 3, 0), 2.6) -- the defender's footing gives
		end
	else
		puff(vfx:burst(point, -direction, SPARK, 12, 34), STEEL, 2)
	end
end

return ContactFx
