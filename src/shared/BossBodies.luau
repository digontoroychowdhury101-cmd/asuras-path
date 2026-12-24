--!strict
-- ModuleScript: ReplicatedStorage/AsurasPath/Shared/BossBodies
-- Authoritative body shapes for the bosses that are not upright humanoids (batches 12-13). The
-- capsules are root-relative studs at scale 1 (CharacterService.ScaleEnemy multiplies them with the
-- model), use the existing injury regions, and are what the visual creature looks are authored
-- around, so a hit that lands on the body is a hit the server sees. Also holds the arena pillar
-- layout and the pure path maths that keep the beast from clipping through it.
local Bodies = {}

export type Capsule = { Region: string, A: { number }, B: { number }, Radius: number }
export type Shape = { Capsules: { Capsule }, Box: { number }, Reach: number, Swing: number? }
export type Pillar = { X: number, Z: number, Half: number, Top: number, Base: number }

local function c(region: string, a: { number }, b: { number }, radius: number): Capsule
	return { Region = region, A = a, B = b, Radius = radius }
end

-- Box = { centreY, halfX, halfY, halfZ } broad phase; Reach = furthest capsule surface from the root. Swing, when a
-- skinned body has one, is the furthest any limb swings ahead of the root in its walk and attack poses (studs at scale 1).
Bodies.Shapes = table.freeze({
	-- Venerable Baize: a low frost beast, head forward, forelegs as the "arms".
	Beast = { Capsules = {
		c("Head", { 0, 0.35, -2.25 }, { 0, 0.55, -2.75 }, 0.62),
		c("Torso", { 0, -0.55, -1.25 }, { 0, -0.45, 1.45 }, 1.05),
		c("LeftArm", { -0.75, -1.2, -1.2 }, { -0.75, -2.62, -1.3 }, 0.38),
		c("RightArm", { 0.75, -1.2, -1.2 }, { 0.75, -2.62, -1.3 }, 0.38),
		c("LeftLeg", { -0.8, -1.15, 1.25 }, { -0.8, -2.58, 1.4 }, 0.42),
		c("RightLeg", { 0.8, -1.15, 1.25 }, { 0.8, -2.58, 1.4 }, 0.42),
	}, Box = { -1.0, 1.8, 2.1, 3.6 }, Reach = 3.6 },
	-- Venerable Baize's phase 1 rig has staggered paws and a long, curled tail.
	-- Fitted to 346,060 rest vertices at scale 1: 65.0% lie inside the capsules and 89.7% inside or within 0.3 studs.
	-- The mane crest and outer tail tufts stand clear. The lowest paw is at y = -3.
	BaizeP1Sculpt = { Capsules = {
		c("Head", { -0.22, -0.56, -2.18 }, { -0.61, -1.19, -2.72 }, 0.91),
		c("Torso", { 0.16, -0.31, -2.1 }, { -0.27, -0.86, 2.48 }, 1.46),
		c("Torso", { -0.04, -1.2, 3.35 }, { 0.03, 0.38, 5.9 }, 0.85), -- the plumed tail
		c("LeftArm", { -0.96, -1.02, 0.31 }, { -2.1, -2.34, -2.03 }, 0.69),
		c("RightArm", { 1.49, -1.36, -1.02 }, { 1.63, -2.17, -3.03 }, 0.83),
		c("LeftLeg", { -0.09, -0.88, 2.08 }, { -0.83, -2.24, 4.04 }, 0.76),
		c("RightLeg", { 0.33, -0.67, 1.83 }, { 1.35, -2.29, 1.63 }, 0.71),
	}, Box = { -0.9, 2.8, 2.15, 6.8 }, Reach = 6.8 },
	-- Venerable Baize's sculpt (phase 2 rig, model 114892056678829): longer, lower-headed and wider-legged than the stand-in
	-- costume, so its skin carries its own body (BossSkin, Bodies.ByTemplate). Fitted 3 Dec 2026 to the rig's 311,774
	-- vertices in the root's frame at scale 1: 47% of them lie inside these capsules and 73% within 0.3 studs (fur tips and
	-- crest spikes stand clear); the stand-in capsules held 4%. Paws at y = -3, forelegs splayed to x 2.7, tail plume to z 5.4.
	BaizeSculpt = { Capsules = {
		c("Head", { -0.25, -0.4, -3.3 }, { -0.4, -0.75, -4.1 }, 0.95),
		c("Torso", { 0, 0.1, -2.3 }, { 0, -0.1, 2.0 }, 1.4),
		c("Torso", { -0.2, -0.4, 2.4 }, { 0.2, 1.2, 4.6 }, 0.8), -- the plumed tail
		c("LeftArm", { -2.65, -1.17, -2.29 }, { -2.7, -2.3, -3.7 }, 0.8),
		c("RightArm", { 2.65, -1.17, -2.29 }, { 2.7, -2.3, -3.7 }, 0.8),
		c("LeftLeg", { -1.4, -0.72, 2.1 }, { -2.6, -2.2, 3.8 }, 0.8),
		c("RightLeg", { 1.4, -0.72, 2.1 }, { 2.6, -2.2, 3.8 }, 0.8),
	}, Box = { -0.55, 3.5, 2.55, 5.4 }, Reach = 6.0 },
	-- The Slumbering Titan's sculpt (rig_colossus.py, 3.2 studs per sculpt unit): a hunched stone colossus, face sunk under
	-- the shoulder slab, its left arm hanging forward to the knee and its right hand on the ground at its side. Fitted
	-- 3 Dec 2026 to the sculpt's vertices in the root's frame at scale 1: 57% lie inside these capsules and 88% within
	-- 0.3 studs (antler tips and the root curtain stand clear). Feet at y = -3, the back column's cap at y = 3.1. The legs
	-- keep the LeftLeg/RightLeg regions, so the ankle visceral target still lands where the feet are.
	TitanSculpt = { Capsules = {
		c("Head", { 0.38, 1.33, -1.47 }, { 0.42, 1.2, -2.05 }, 0.38),
		c("Torso", { 0.03, 0.05, 0.06 }, { 0.16, 1.26, -0.13 }, 1.22),
		c("Torso", { 0.64, 2.03, 0.32 }, { 1.22, 2.93, 1.15 }, 0.42), -- the column on its back
		c("LeftArm", { -1.12, 0.94, -1.18 }, { -1.54, -1.55, -2.37 }, 0.51),
		c("RightArm", { 1.5, 0.75, -0.06 }, { 2.27, -2.32, -0.06 }, 0.51),
		c("LeftLeg", { -0.54, -0.4, -0.13 }, { -1.7, -2.39, -0.19 }, 0.54),
		c("RightLeg", { 0.67, -0.4, -0.22 }, { 1.22, -2.39, -0.77 }, 0.54),
	-- Swing: the left fist swings 3.55 studs ahead in the walk (rest 2.85), the furthest of the 33 poses that
	-- tools/blender/boss_import/phase_check.py sweeps, so the walk-in stops with its swinging fist short of the player.
	}, Box = { 0.05, 2.8, 3.05, 2.9 }, Reach = 3.8, Swing = 3.55 },
	-- Azure Wyrm: a horned dragon on four short legs; the tail is part of the body.
	Dragon = { Capsules = {
		c("Head", { 0, 0.55, -2.55 }, { 0, 1.05, -3.35 }, 0.7),
		c("Torso", { 0, -0.6, -1.7 }, { 0, -0.4, 1.7 }, 1.15),
		c("Torso", { 0, -0.6, 2.2 }, { 0, -1.5, 5.2 }, 0.5),
		c("LeftArm", { -0.9, -1.3, -1.2 }, { -0.95, -2.6, -1.35 }, 0.4),
		c("RightArm", { 0.9, -1.3, -1.2 }, { 0.95, -2.6, -1.35 }, 0.4),
		c("LeftLeg", { -0.95, -1.3, 1.2 }, { -1.0, -2.55, 1.35 }, 0.45),
		c("RightLeg", { 0.95, -1.3, 1.2 }, { 1.0, -2.55, 1.35 }, 0.45),
	}, Box = { -0.6, 2.1, 2.4, 4.9 }, Reach = 5.8 },
	-- The Azure Wyrm's sculpt (rig model 72410109820175, the same sculpt and size as 105400497517891 before it, template scale 5): a long, low dragon crouched with its head down
	-- and forward, wings half-folded over the back. Capsules follow the skeleton's joints (fit_dragon.py); fitted 5 Dec 2026
	-- to the rig's 347,050 rest vertices in the root's frame at scale 1: 78% lie inside and 99% within 0.3 studs. Paws at
	-- y = -3, muzzle at z -3.55, tail tip at z 5.96. The wings are thin Torso capsules (shoulder to wrist, then the finger).
	WyrmSculpt = { Capsules = {
		c("Head", { -0.01, -1.63, -2.64 }, { -0.01, -2.08, -3.51 }, 0.31),
		c("Head", { -0.01, -1.86, -2.66 }, { -0.01, -2.48, -3.34 }, 0.33), -- the jaw
		c("Torso", { -0.01, -1.58, -0.29 }, { -0.01, -1.63, -2.64 }, 0.55), -- the neck
		c("Torso", { -0.01, -1.76, 1.81 }, { -0.01, -1.58, -0.29 }, 0.42),
		c("Torso", { -0.01, -1.76, 1.81 }, { -0.01, -2.16, 4.31 }, 0.38), -- the tail
		c("Torso", { -0.01, -2.16, 4.31 }, { -0.01, -2.68, 5.96 }, 0.48), -- the tail fin
		c("LeftArm", { -0.41, -1.68, -0.24 }, { -0.76, -2.53, -0.69 }, 0.36),
		c("RightArm", { 0.39, -1.68, -0.44 }, { 0.69, -2.53, -1.79 }, 0.46),
		c("LeftLeg", { -0.41, -1.73, 1.71 }, { -0.51, -2.53, 1.71 }, 0.41),
		c("RightLeg", { 0.39, -1.73, 1.36 }, { 0.59, -2.53, 0.96 }, 0.41),
		c("Torso", { -0.36, -1.13, 0.01 }, { -1.41, -0.58, 2.91 }, 0.46), -- left wing
		c("Torso", { -1.41, -0.58, 2.91 }, { -1.71, -1.38, 4.36 }, 0.17),
		c("Torso", { 0.34, -1.13, 0.01 }, { 1.29, -0.23, 2.71 }, 0.48), -- right wing
		c("Torso", { 1.29, -0.23, 2.71 }, { 1.74, -0.68, 4.11 }, 0.17),
	}, Box = { -1.45, 1.95, 1.75, 6.45 }, Reach = 7.0 },
})

-- World-geometry hulls (size x,y,z then centre x,y,z) that stop the long bodies at pillars and walls.
-- TitanSculpt: the whole standing body above the knees, the hanging fists and the back stones included (Play, 3 Dec 2026:
-- the trunk-only box left the right fist 0.25 and the back stones 0.27 outside it, so a wall could take a fist). Only a
-- walking fist's forward swing (Swing) passes it. Colossus wears the same box from spawn, so the skin resizes a hull that
-- is already there (BossSkin applyBody).
local TITAN_HULL = { 5.25, 2.6, 5.05, 0.15, 0.4, -0.425 }
Bodies.Hulls = table.freeze({ Beast = { 2.2, 1.5, 5.0, 0, -0.45, 0.05 }, Dragon = { 2.6, 1.7, 6.2, 0, -0.45, 0.4 },
	BaizeP1Sculpt = { 2.8, 1.8, 6.35, -0.05, -0.52, -0.37 }, -- muzzle to haunch, above the paws
	BaizeSculpt = { 3.0, 1.8, 7.2, 0, -0.4, -1.0 }, -- the sculpt's trunk from muzzle to haunch; the splayed paws and tail plume stay out
	TitanSculpt = TITAN_HULL, Colossus = TITAN_HULL,
	WyrmSculpt = { 2.0, 1.7, 5.9, 0, -1.85, -0.65 } }) -- muzzle to haunch, above the paws; the wings and tail stay out

-- A production skin with its own proportions brings its own body: BossSkin swaps the hurt capsules and the hull when the
-- skin attaches and marks the actor AsuraBody = key, so the fight reads the body players see in that phase.
Bodies.ByTemplate = table.freeze({
	AsuraBoss_VenerableBaize_P1 = "BaizeP1Sculpt",
	AsuraBoss_VenerableBaize_P2 = "BaizeSculpt",
	AsuraBoss_SlumberingTitan_P1 = "TitanSculpt",
	AsuraBoss_AzureWyrm_P1 = "WyrmSculpt",
} :: { [string]: string })

-- The world hull an actor has now: its skin's body if one is attached, else its archetype's.
function Bodies.hullFor(model: Instance?, archetype: string?): { number }?
	local key = if model then model:GetAttribute("AsuraBody") else nil
	if type(key) == "string" and (Bodies.Hulls :: any)[key] then return (Bodies.Hulls :: any)[key] end
	return if archetype then (Bodies.Hulls :: any)[archetype] else nil
end

-- How far a walk keeps from a pillar: half the hull's length at this scale plus half a stud (AIService steering).
function Bodies.clearance(hull: { number }?, scale: number): number
	return if hull then hull[3] * 0.5 * scale + 0.5 else 0
end

-- The hurt shape an actor has now, chosen the same way as hullFor.
function Bodies.shapeFor(model: Instance?, archetype: string?): Shape?
	local key = if model then model:GetAttribute("AsuraBody") else nil
	if type(key) == "string" and (Bodies.Shapes :: any)[key] then return (Bodies.Shapes :: any)[key] end
	return Bodies.shape(archetype)
end

-- How far the body's front (muzzle, or foreclaws if they reach further) stands ahead of the root.
function Bodies.front(shape: Shape, scale: number): number
	local most = 0
	for _, capsule in shape.Capsules do
		most = math.max(most, -capsule.A[3] + capsule.Radius, -capsule.B[3] + capsule.Radius)
	end
	return most * scale
end

-- A beast that fights with its own jaws and claws (Unarmed) closes until its muzzle (or the furthest swing of a fist,
-- Swing) is MuzzleGap short of the
-- target's root, about half a stud clear of a player's chest, so the head never pushes into the player. Its swings
-- land ClawReach past the muzzle, so they connect from that spot and the strike lands at the face the player
-- sees. Both follow the body worn now, so the phase 2 sculpt stands further off than the costume. A boss that
-- holds a weapon keeps its weapon's reach and spacing: a bonus would let hits land past the visible blade.
Bodies.MuzzleGap = 1.5
Bodies.ClawReach = 2.5
-- The claw bonus is capped at 8 studs, or 4 per unit of scale for a giant (the scale-3 Titan's arm is three men long).
function Bodies.bonusCap(scale: number): number
	return math.max(8, 4 * scale)
end
function Bodies.bodyFight(shape: Shape?, weapon: string, scale: number, lightReach: number): (number?, number)
	if not shape or weapon ~= "Unarmed" then return nil, 0 end
	local front = math.max(Bodies.front(shape, scale), (shape.Swing or 0) * scale)
	return front + Bodies.MuzzleGap, math.clamp(front + Bodies.ClawReach - lightReach, 0, Bodies.bonusCap(scale))
end

-- How far a deathblow has to reach a stance-broken actor. A boss wearing a sculpt with its own body is measured on the
-- ground from its body's front, so the player strikes the stone they see; root to root, the scale-3 Titan's root sits
-- 8.6 studs inside its chest and 6 above a player's, and a deathblow asked them to stand inside it. Others: root to root.
function Bodies.deathblowDistance(victim: Instance?, victimAt: Vector3, attackerAt: Vector3): number
	local key = if victim then victim:GetAttribute("AsuraBody") else nil
	local shape = if type(key) == "string" then (Bodies.Shapes :: any)[key] :: Shape? else nil
	if not shape or not victim or not victim:IsA("Model") then return (victimAt - attackerAt).Magnitude end
	local dx, dz = victimAt.X - attackerAt.X, victimAt.Z - attackerAt.Z
	local flat = math.sqrt(dx * dx + dz * dz)
	return math.max(0, flat - Bodies.front(shape, victim:GetScale()))
end
Bodies.RootHeight = 3 -- root above the ground at scale 1 (HipHeight 2 + half the root)

function Bodies.shape(archetype: string?): Shape?
	return if archetype then (Bodies.Shapes :: any)[archetype] else nil
end

-- The frost pillars of Baize's arena (BossArenas builds them; AI and BossMotion avoid them).
-- Base is the ground they stand on, three studs under the boss spawn like the arena floor: 0 in the
-- old corridor, about 697 on the overworld summit. Top is the column's height above that ground.
function Bodies.pillars(boss: any): { Pillar }
	if not boss or boss.Archetype ~= "Beast" then return {} end
	local list: { Pillar } = {}
	for _, x in { -1, 1 } do
		for _, z in { -1, 1 } do
			table.insert(list, { X = boss.Arena.Center.X + x * 60, Z = boss.Arena.Center.Z + z * 50, Half = 4, Top = 30, Base = boss.Spawn.Y - 3 })
		end
	end
	return list
end

-- Root height standing on a pillar top: ground + column + root height + a small gap so feet never sink.
function Bodies.perchY(pillar: Pillar, scale: number): number
	return pillar.Base + pillar.Top + Bodies.RootHeight * scale + 0.2
end

-- Walking: if the straight line to (tx,tz) passes within `clear` of a pillar's footprint, return
-- the tangent point round the nearest such pillar on the shorter side (a path to a tangent point
-- never cuts the column's corner); otherwise the goal itself.
function Bodies.steer(fx: number, fz: number, tx: number, tz: number, pillars: { Pillar }, clear: number): (number, number)
	local dx, dz = tx - fx, tz - fz
	local length = math.sqrt(dx * dx + dz * dz)
	if length < 0.5 then return tx, tz end
	local ux, uz = dx / length, dz / length
	local best, bx, bz = math.huge, tx, tz
	for _, p in pillars do
		local radius = p.Half * math.sqrt(2) + clear
		local along = (p.X - fx) * ux + (p.Z - fz) * uz
		local side = (p.X - fx) * -uz + (p.Z - fz) * ux
		if along > -radius and along < length + radius and math.abs(side) < radius and along < best then
			best = along
			local rx, rz = fx - p.X, fz - p.Z
			local d = math.sqrt(rx * rx + rz * rz)
			local wide = radius + 1
			local options: { { number } } = {}
			if d <= wide then -- already in the margin: slide round the column
				for _, s in { -1, 1 } do table.insert(options, { fx - rz / d * s * wide, fz + rx / d * s * wide }) end
			else
				local base, turn = math.atan2(rz, rx), math.acos(wide / d)
				for _, s in { -1, 1 } do table.insert(options, { p.X + math.cos(base + s * turn) * wide, p.Z + math.sin(base + s * turn) * wide }) end
			end
			local cost = math.huge
			for _, o in options do
				local c = math.sqrt((o[1] - fx) ^ 2 + (o[2] - fz) ^ 2) + math.sqrt((tx - o[1]) ^ 2 + (tz - o[2]) ^ 2)
				if c < cost then cost, bx, bz = c, o[1], o[2] end
			end
		end
	end
	return bx, bz
end

local function smooth(u: number): number
	u = math.clamp(u, 0, 1)
	return u * u * (3 - 2 * u)
end

-- A leap that must stay at height `high` while within `clear` horizontal studs of the pillar it
-- leaves (`fromPillar`) or lands on (`toPillar`), so the body rises before it crosses the column
-- and leaves the top before it falls. u runs 0..1; points are { x, y, z }.
-- F07/F08: where a melee foe walks to engage: `stop` studs short of its target on the side it comes
-- from. Steered at the target's own root, a humanoid pushed into the player and climbed onto their
-- head (Studio: the Sparring Phantom stood 4 studs up at 0.8 flat and every swing passed beneath it).
function Bodies.closeIn(fx: number, fz: number, tx: number, tz: number, stop: number): (number, number)
	local dx, dz = fx - tx, fz - tz
	local d = math.sqrt(dx * dx + dz * dz)
	if d < 1e-3 then dx, dz, d = 0, 1, 1 end
	return tx + dx / d * stop, tz + dz / d * stop
end

-- A charge's end (expansion R-01): the closeIn point, but never more than `limit` studs from where the body started, so
-- a charge stops at its listed distance however far its target stands. A nearer target is closed on as before.
function Bodies.chargeStop(fx: number, fz: number, tx: number, tz: number, stop: number, limit: number): (number, number)
	local x, z = Bodies.closeIn(fx, fz, tx, tz, stop)
	local dx, dz = x - fx, z - fz
	local d = math.sqrt(dx * dx + dz * dz)
	if d <= limit or d < 1e-6 then return x, z end
	return fx + dx / d * limit, fz + dz / d * limit
end

-- How many studs of `want` a body may walk along the unit direction (wx, wz): never nearer than `gap` to the partner at (ox, oz) unless it
-- already stands nearer and this leads it away, and never outside `box`. Shortened, never turned.
function Bodies.stride(fx: number, fz: number, wx: number, wz: number, want: number, partner: { x: number, z: number, gap: number }?,
	box: { x: number, z: number, hx: number, hz: number }?): number
	local function free(n: number): boolean
		local x, z = fx + wx * n, fz + wz * n
		if box and (math.abs(x - box.x) > box.hx or math.abs(z - box.z) > box.hz) then return false end
		if not partner then return true end
		local before = (fx - partner.x) ^ 2 + (fz - partner.z) ^ 2
		local after = (x - partner.x) ^ 2 + (z - partner.z) ^ 2
		return after >= partner.gap * partner.gap or after > before
	end
	local n = want
	while n > 0 do
		if free(n) then return n end
		n -= 0.25
	end
	return 0
end

-- The engage point for one of two bodies closing on the same target (the Twins, F10: Zhao and the
-- Bull both stood on the same closeIn point, 0.6 studs apart): the closeIn point, swung round the
-- target until it is at least `gap` from the partner at (ox, oz).
function Bodies.flank(fx: number, fz: number, tx: number, tz: number, stop: number, ox: number, oz: number, gap: number): (number, number)
	local x, z = Bodies.closeIn(fx, fz, tx, tz, stop)
	if (x - ox) ^ 2 + (z - oz) ^ 2 >= gap * gap then return x, z end
	local po = math.max(math.sqrt((ox - tx) ^ 2 + (oz - tz) ^ 2), 1e-3)
	local c = (stop * stop + po * po - gap * gap) / (2 * stop * po)
	local delta = if c <= -1 then math.pi else math.acos(math.min(c, 1))
	local other = math.atan2(oz - tz, ox - tx)
	local diff = (math.atan2(z - tz, x - tx) - other + math.pi) % (2 * math.pi) - math.pi
	local angle = other + (if diff >= 0 then 1 else -1) * delta
	return tx + math.cos(angle) * stop, tz + math.sin(angle) * stop
end

function Bodies.arc(from: { number }, to: { number }, high: number, clear: number, fromPillar: boolean, toPillar: boolean, u: number): { number }
	local dx, dz = to[1] - from[1], to[3] - from[3]
	local distance = math.sqrt(dx * dx + dz * dz)
	local cramped = (fromPillar or toPillar) and distance <= clear * 1.05
	if cramped then
		-- Too close for a slope: rise then cross (landing), or cross then drop (leaving).
		local first, second = smooth(u * 2), smooth(u * 2 - 1)
		if toPillar then
			return { from[1] + dx * second, from[2] + (high - from[2]) * first, from[3] + dz * second }
		end
		return { from[1] + dx * first, high + (to[2] - high) * second, from[3] + dz * first }
	end
	local s = smooth(u)
	local travelled = distance * s
	local y: number
	if toPillar then
		y = from[2] + (high - from[2]) * math.clamp(travelled / math.max(distance - clear, 0.01), 0, 1) ^ 0.55
	elseif fromPillar then
		y = high + (to[2] - high) * math.clamp((travelled - clear) / math.max(distance - clear, 0.01), 0, 1) ^ 1.6
	else
		y = from[2] + (to[2] - from[2]) * s
	end
	return { from[1] + dx * s, y, from[3] + dz * s }
end

return table.freeze(Bodies)
