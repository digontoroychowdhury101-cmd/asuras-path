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
local Vfx = require(script.Parent.CombatVfx)
local Names = require(Shared.Shared.CombatCueNames) :: any
local Weapons = require(Shared.Simulation.WeaponSchema) :: any

local ContactFx = {}

local BLOOD = Color3.fromRGB(118, 8, 17)
local DUST = ColorSequence.new(Color3.fromRGB(176, 160, 136))
-- film I (16 Dec, 8 fps): every hit read as the same round ball, the puffs (2.2 to 8 studs) were bigger than their travel
-- under drag 6 (1.5-3.5 studs); smaller puffs that travel further so a fan, a jet and a burst draw their own shapes
local puffSize = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.2), NumberSequenceKeypoint.new(1, 4.5) })
local PUFF_DRAG = 2.5
local puffFade = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(1, 1) })
-- the instant of contact: a hot white-gold core held about a fifth of a second (film E, agy 15 Dec: a tenth never
-- registered), a point the size of a fist, never a screen flash (3-4 studs drew a striped ball over every hit, film I)
local coreSize = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.4), NumberSequenceKeypoint.new(1, 2.2) })
local coreFade = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
-- Blood mist: the volume a cut or a thrust needs to read at fight distance (12 Dec Play take: drops alone were specks).
local MIST = ColorSequence.new(Color3.fromRGB(122, 22, 26), Color3.fromRGB(70, 18, 20))
-- The same volume without blood (CombatSurfaces.bloodless): ember light that goes to dark ash. Grey alone was lost in evening light.
local ASH = ColorSequence.new(Color3.fromRGB(204, 120, 62), Color3.fromRGB(8, 7, 8))

-- A lit puff riding a CombatVfx carrier, thrown along the carrier's facing. `spread` and `speed` give each contact its own
-- silhouette (agy critique, 12 Dec: a narrow cone for a thrust, a wide ring for a blunt blow); `streak` stretches a jet.
local function puff(carrier: Instance, color: ColorSequence, count: number, spread: (number | Vector2)?, speed: number?, streak: boolean?)
	local e = Instance.new("ParticleEmitter")
	e.Name, e.Texture, e.Enabled, e.Rate, e.EmissionDirection = "ContactPuff", Assets.Textures.Smoke, false, 0, Enum.NormalId.Front
	local s = speed or 6
	local cone = if typeof(spread) == "Vector2" then spread else Vector2.new(spread or 60, spread or 60)
	e.SpreadAngle, e.Drag, e.Speed, e.Lifetime = cone, PUFF_DRAG, NumberRange.new(s * 0.7, s * 1.4), NumberRange.new(0.35, 0.6)
	if streak then e.Orientation, e.Squash = Enum.ParticleOrientation.VelocityParallel, NumberSequence.new(-1.2) end
	e.Size, e.Transparency, e.Color = puffSize, puffFade, color
	e.LightEmission, e.LightInfluence, e.Rotation, e.RotSpeed = if color == ASH then 0.15 else 0, if color == ASH then 0.5 else 1, NumberRange.new(0, 360), NumberRange.new(-90, 90)
	e.Parent = carrier
	local reduced = Comfort.reduced()
	e:Emit(if reduced then count else count * 2)
	local core = Instance.new("ParticleEmitter")
	core.Name, core.Texture, core.Enabled, core.Rate, core.Speed = "ContactCore", Assets.Textures.Smoke, false, 0, NumberRange.new(0)
	core.Size, core.Transparency, core.Lifetime, core.LockedToPart = coreSize, coreFade, NumberRange.new(0.18, 0.22), true
	core.Color, core.LightEmission, core.LightInfluence = ColorSequence.new(Color3.fromRGB(255, 240, 200), color.Keypoints[1].Value), 1, 0
	core.Parent = carrier
	core:Emit(if reduced then 1 else 2)
end

-- `vfx` is the CombatVfx instance; `damageType` the move's WeaponSchema DamageType (nil draws a cut).
function ContactFx.wound(vfx: any, point: Vector3, direction: Vector3, damageType: string?, excludes: { Instance })
	if workspace:GetAttribute("AsuraNewHitLooks") == true then return end -- HitLooks draws the whole of it, without blood
	local mist = if Surfaces.bloodless() then ASH else MIST
	if damageType == "Pierce" then
		vfx:thrust(point, direction, false)
		-- a narrow fast jet (agy on c5: Pierce still read as a diffuse cloud)
		puff(vfx:burst(point, direction, BLOOD, 9, 30, true), mist, 4, 6, 30, true)
		Surfaces.stain(vfx.Folder, point, direction, excludes)
	elseif damageType == "Blunt" then
		puff(vfx:burst(point, direction, BLOOD, 5, 14, true), DUST, 8, 88, 10)
	else
		vfx:blood(point, direction, excludes)
		-- the cut: mist thrown sideways across the blow, as the blade passed; soft, never stretched (film E: stretched
		-- 8-stud sprites read as a flat red X)
		local across = direction:Cross(Vector3.yAxis)
		puff(vfx:burst(point, if across.Magnitude > 0.1 then across.Unit else direction, BLOOD, 6, 24, true), mist, 5, Vector2.new(70, 8), 18) -- a flat fan, the arc of the cut (agy on c5: Slash read as an orb)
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

-- Registers every contact against the combat cue names (outputs/combat-system-2026-12-07/CUE_NAMES.md), so each takes
-- the place of the stock effect: Hit_<weapon>_<move> reads by that move's damage type, <Block|GuardBreak|StanceBreak>
-- _<weapon> by what the blow did to the guard. Returns a stop that unregisters them.
-- shortcut: player weapons only; enemy definitions keep the stock effect until their strikes' damage types are mapped.
local MOVE_KINDS = { "Light", "Heavy", "RunningAttack", "WeaponArt" }
function ContactFx.start(): () -> ()
	local folder = Instance.new("Folder")
	folder.Name, folder.Parent = "AsuraContactFx", workspace
	local vfx = Vfx.new(folder)
	local registered: { string } = {}
	local function add(name: string, handler: (any) -> ())
		Names.register(name, handler)
		table.insert(registered, name)
	end
	for _, id in Weapons.WeaponKeys do
		local weapon = Weapons.Weapons[id]
		for _, kind in MOVE_KINDS do
			local move = weapon and Weapons.moveForKind(weapon, kind)
			local damageType = move and move.DamageType
			add("Hit_" .. id .. "_" .. kind, function(c)
				local excludes = {}
				if c.Source then table.insert(excludes, c.Source) end
				if c.Target then table.insert(excludes, c.Target) end
				ContactFx.wound(vfx, c.Point, c.Direction, damageType, excludes)
			end)
		end
		for _, kind in { "Block", "GuardBreak", "StanceBreak" } do
			add(kind .. "_" .. id, function(c)
				ContactFx.guard(vfx, c.Point, c.Direction, kind, c.Target and c.Target.PrimaryPart)
			end)
		end
	end
	return function()
		for _, name in registered do
			if Names.Effects[name] then Names.Effects[name] = nil end
		end
		folder:Destroy()
	end
end

return ContactFx
