--!strict
-- The VFX demo's crimson/cobalt clash and layered sword wake, sized to real attack reach.
local G = require(script.Parent.SanguineGeometry)
local Smear = require(script.Parent.BladeSmear)
local Hits = require(script.Parent.HitLooks)
local Surfaces = require(script.Parent.CombatSurfaces)
local Combat = {}
local WHITE, GOLD = Color3.fromRGB(255, 245, 229), Color3.fromRGB(255, 195, 86)
local RED, BLUE, EMBER = Color3.fromRGB(218, 22, 42), Color3.fromRGB(60, 135, 245), Color3.fromRGB(226, 120, 52)
function Combat.slash(ctx: any, root: BasePart, move: any)
	if Smear.on() then return end -- the blade's own smear is the swing line
	local group = ctx:Group("SanguineWeaponCrescent", 0.45)
	if not group then return end
	local heavy = move.Kind ~= "Light"
	local reach = math.clamp(move.Reach, 1, 16)
	local half = math.rad(math.clamp(move.Arc, 15, 160) * 0.5)
	local cf = root.CFrame
	local color = if heavy then GOLD elseif (move.ComboIndex or 1) % 2 == 0 then BLUE else RED
	-- one thread along the edge of the swing, thin where it starts, broadest past its middle, a point at its end
	local function thick(k: number): number return 0.12 * math.max(0.05, math.sin(math.pi * k ^ 1.6)) end
	local previous: Vector3? = nil
	for i = 0, 12 do
		local angle = -half + half * 2 * i / 12
		local point = cf:PointToWorldSpace(Vector3.new(math.sin(angle) * reach, 0.25 + math.sin(angle) * 0.6, -math.cos(angle) * reach))
		if previous then G.line(ctx, group, previous, point, thick((i - 1) / 12), color, 0.24, thick(i / 12)) end
		previous = point
	end
end
function Combat.parry(ctx: any, position: Vector3, direction: Vector3, foe: Model?)
	Smear.clash(position)
	if Hits.parries(foe) then return Hits.parry(ctx, position, direction) end
	local group = ctx:Group("SanguineCrimsonCobaltParry", 0.65)
	if not group then return end
	local flat = Vector3.new(direction.X, 0, direction.Z)
	local forward = if flat.Magnitude > 0.01 then flat.Unit else Vector3.zAxis
	local right = forward:Cross(Vector3.yAxis)
	G.pulse(ctx, group, position, 1.1, WHITE, 0.18)
	G.lightning(ctx, group, position - right * 1.5 - Vector3.yAxis, position + right * 1.5 + Vector3.yAxis, BLUE, 0.24)
	G.lightning(ctx, group, position + right * 1.5 - Vector3.yAxis, position - right * 1.5 + Vector3.yAxis, RED, 0.24)
	G.ring(ctx, group, CFrame.new(position) * CFrame.Angles(math.pi / 2, 0, 0), 2.3, GOLD, 0.28)
	ctx:Emit(group, position, GOLD, 20)
end
-- `move`: the striker's move, if known; only the new look tells a cut from a thrust or a blunt blow. `from`: the striker.
function Combat.hit(ctx: any, position: Vector3, heavy: boolean, blocked: boolean?, direction: Vector3?, move: any?, from: Model?)
	if blocked then Smear.clash(position) end
	if Hits.strikes(from) then return Hits.hit(ctx, position, direction or Vector3.zAxis, heavy, blocked == true, move) end
	local group = ctx:Group(if blocked then "SanguineMetalContact" else "SanguineHitSpark", 0.55)
	if not group then return end
	local color = if blocked or heavy then GOLD elseif Surfaces.bloodless() then EMBER else RED
	G.pulse(ctx, group, position, if heavy then 1.2 else 0.55, WHITE, 0.16)
	if heavy then G.forks(ctx, group, position, 1.8, color, BLUE) end
	ctx:Emit(group, position, color, if heavy then 18 else 8)
end
-- A finishing blow, at the moment it lands (Player feel holds the event until then). Without blood it is the new look: light and dust.
function Combat.deathblow(ctx: any, position: Vector3, direction: Vector3?, move: any?)
	if Hits.on() or Surfaces.bloodless() then return Hits.deathblow(ctx, position, direction or Vector3.zAxis) end
	Combat.hit(ctx, position, true, false, direction, move)
end
return table.freeze(Combat)
