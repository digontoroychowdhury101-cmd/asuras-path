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
local puffSize = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 2.2) })
local puffFade = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(1, 1) })

-- A lit puff riding a CombatVfx carrier, thrown along the carrier's facing.
local function puff(carrier: Instance, color: ColorSequence, count: number)
	local e = Instance.new("ParticleEmitter")
	e.Name, e.Texture, e.Enabled, e.Rate, e.EmissionDirection = "ContactPuff", Assets.Textures.Smoke, false, 0, Enum.NormalId.Front
	e.SpreadAngle, e.Drag, e.Speed, e.Lifetime = Vector2.new(60, 60), 6, NumberRange.new(4, 9), NumberRange.new(0.25, 0.45)
	e.Size, e.Transparency, e.Color = puffSize, puffFade, color
	e.LightEmission, e.LightInfluence, e.Rotation, e.RotSpeed = 0, 1, NumberRange.new(0, 360), NumberRange.new(-90, 90)
	e.Parent = carrier
	e:Emit(if Comfort.reduced() then math.ceil(count / 2) else count)
end

-- `vfx` is the CombatVfx instance; `damageType` the move's WeaponSchema DamageType (nil draws a cut).
function ContactFx.wound(vfx: any, point: Vector3, direction: Vector3, damageType: string?, excludes: { Instance })
	if damageType == "Pierce" then
		vfx:thrust(point, direction, false)
		vfx:burst(point, direction, BLOOD, 9, 30, true)
		Surfaces.stain(vfx.Folder, point, direction, excludes)
	elseif damageType == "Blunt" then
		puff(vfx:burst(point, direction, BLOOD, 5, 14, true), DUST, 5)
	else
		vfx:blood(point, direction, excludes)
	end
end

local SPARK = Color3.fromRGB(247, 196, 127)
local STEEL = ColorSequence.new(Color3.fromRGB(168, 166, 160))
-- `kind` is the Combat event kind (Block, GuardBreak or StanceBreak); `defender` the guarding actor's root, for its feet.
function ContactFx.guard(vfx: any, point: Vector3, direction: Vector3, kind: string, defender: BasePart?)
	if kind == "GuardBreak" then
		puff(vfx:burst(point, direction, SPARK, 30, 42), STEEL, 4)
	elseif kind == "StanceBreak" then
		puff(vfx:burst(point, -direction, SPARK, 22, 34), DUST, 6)
		if defender then
			local model = defender:FindFirstAncestorWhichIsA("Model")
			GroundFx.kick(model, defender.Position - Vector3.new(0, 3, 0), 2.6) -- the defender's footing gives
		end
	else
		vfx:burst(point, -direction, SPARK, 12, 34)
	end
end

return ContactFx
