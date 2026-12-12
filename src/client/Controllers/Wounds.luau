--!strict
-- One flesh wound by the move's damage type (styl-vfx coverage B3, 12 Dec 2026). A cut sprays and stains as before; a
-- thrust jets a narrow spray out along the blow with fewer drops; a blunt blow knocks a lit puff of dust off the body with
-- only a few drops. Lit and soft, no glow, so nothing strobes (EffectsPreference MinRamp). Drawn through CombatVfx, so
-- it shares its carrier budget and cleanup; GameFeelController's damage branch calls Wounds.at (Combat lane wires it).
local Shared = game:GetService("ReplicatedStorage").AsurasPath
local Assets = require(Shared.Shared.PresentationAssets) :: any
local Comfort = require(Shared.Shared.EffectsPreference) :: any
local Surfaces = require(script.Parent.CombatSurfaces)

local Wounds = {}

local BLOOD = Color3.fromRGB(118, 8, 17)
local DUST = ColorSequence.new(Color3.fromRGB(176, 160, 136))
local puffSize = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 2.2) })
local puffFade = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(1, 1) })

-- `vfx` is the CombatVfx instance; `damageType` the move's WeaponSchema DamageType (nil draws a cut).
function Wounds.at(vfx: any, point: Vector3, direction: Vector3, damageType: string?, excludes: { Instance })
	if damageType == "Pierce" then
		vfx:thrust(point, direction, false)
		vfx:burst(point, direction, BLOOD, 9, 30, true)
		Surfaces.stain(vfx.Folder, point, direction, excludes)
	elseif damageType == "Blunt" then
		local carrier = vfx:burst(point, direction, BLOOD, 5, 14, true)
		local e = Instance.new("ParticleEmitter")
		e.Name, e.Texture, e.Enabled, e.Rate, e.EmissionDirection = "BluntPuff", Assets.Textures.Smoke, false, 0, Enum.NormalId.Front
		e.SpreadAngle, e.Drag, e.Speed, e.Lifetime = Vector2.new(60, 60), 6, NumberRange.new(4, 9), NumberRange.new(0.25, 0.45)
		e.Size, e.Transparency, e.Color = puffSize, puffFade, DUST
		e.LightEmission, e.LightInfluence, e.Rotation, e.RotSpeed = 0, 1, NumberRange.new(0, 360), NumberRange.new(-90, 90)
		e.Parent = carrier
		e:Emit(if Comfort.reduced() then 2 else 5)
	else
		vfx:blood(point, direction, excludes)
	end
end

return Wounds
