--!nonstrict
-- Skarn's Orbit lap (w38, 16 Dec 2026). The Play take showed him clip a rim pillar (frame 19) and seem to jump about 2.5 s
-- before the dive. The lap now runs 20 studs further in, so his wings clear the Storm Crown's standing pillars, and the real
-- BossMotion lap holds one height with no vertical step. The w38 take found the jump: a one-frame yaw snap at the launch.
-- Run from the project root: lune run tools/test_wyrm_orbit_lap.luau
local Roblox = require("@lune/roblox") :: any -- a direct @lune import puts this suite in lune_compat --all (verify_all)
local Scene = require("./rig_scene")
local Catalog = require("../src/shared/BossAttackCatalog")
local Overworld = require("../src/shared/Overworld")
local Layout = require("../src/shared/StormCrownLayout")
local V3 = Scene.V3

local passed, failed = 0, 0
local function check(name: string, condition: any, detail: any?)
	if condition then passed += 1 else failed += 1; print("FAIL " .. name .. (if detail ~= nil then " " .. tostring(detail) else "")) end
end

-- 1. The lap radius, as BossAttackService.startWyrm takes it, and its clearance from the standing pillars.
local orbit
for _, a in Catalog.Wyrm do if a.Id == "Orbit" then orbit = a end end
local court = Overworld.Courts.AzureWyrm
local size = court.Arena.Size
local radius = math.min(orbit.OrbitRadius or 200, math.min(size.X, size.Z) / 2)
check("the lap runs 180 studs out, 20 inside the old 200", radius == 180, radius)
-- half his span at scale 5.8 (81 studs across in the w36 Play take), and a standing pillar's nearest corner
local HALF_SPAN = 40.5
local nearest, pillars = math.huge, 0
for _, e in Layout.place(court) do
	if e.Name == Layout.PIECES.PillarStanding or e.Name == Layout.PIECES.PillarSnapped then
		pillars += 1
		local d = math.sqrt((e.At.x - court.Arena.Center.X) ^ 2 + (e.At.z - court.Arena.Center.Z) ^ 2)
		nearest = math.min(nearest, d - Layout.PILLAR_PLINTH_HALF * math.sqrt(2))
	end
end
check("the crown has standing pillars to clear", pillars >= 6, pillars)
check("his wingtips pass at least 15 studs inside every standing pillar", nearest - (radius + HALF_SPAN) >= 15,
	string.format("nearest face %.1f, tips %.1f", nearest, radius + HALF_SPAN))

-- 2. The real BossMotion: the launch climbs at an even rate, then the lap holds one height all the way round.
local entity
local root = { Position = V3.new(150, 14, 0), Anchored = false, Size = V3.new(2, 2, 1), AssemblyLinearVelocity = V3.zero }
function root:SetNetworkOwner() end
local model = { GetAttribute = function() return nil end }
-- he faces back in toward the court at the cue, nearly opposite the launch line (the take's 90-180 deg snap)
root.CFrame = Roblox.CFrame.lookAt(root.Position, root.Position + V3.new(-1, 0, 0.2))
function model:PivotTo(cf) root.Position = cf.Position; root.CFrame = cf end
entity = { Id = 7, Root = root, Model = model, Fighter = { State = "Idle" }, Humanoid = { HipHeight = 3 } }
local function stub() return setmetatable({}, { __index = function() return {} end }) end
local Workspace = { Name = "Workspace" }
local services = { Players = { GetPlayers = function() return {} end }, Workspace = Workspace,
	ReplicatedStorage = { AsurasPath = { Shared = { WorldDefinitions = { Bosses = {} }, BossBodies = stub() }, Simulation = { WeaponSchema = stub() } } } }
local Motion = Scene.load("src/server/Services/BossMotion.luau", {
	game = { GetService = function(_, name) return services[name] end },
	script = { Parent = { CharacterService = { GetEntity = function() return entity end, StopMoving = function() end } } },
	Workspace = Workspace,
})
local CENTER = V3.new(0, 53, 0)
local impact = Motion.orbit(7, CENTER, radius, 1, orbit.Speed, 10, orbit.Crouch)
local launch = math.max(0.8, (V3.new(radius, 53, 0) - V3.new(150, 14, 0)).Magnitude / orbit.Speed)
local dt, lastY, maxStep, lapLow, lapHigh, offCircle = 1 / 60, root.Position.Y, 0, math.huge, -math.huge, 0
local lastYaw, maxTurn = math.atan2(root.CFrame.LookVector.X, root.CFrame.LookVector.Z), 0
local evenRise = (53 - 14) / (launch - orbit.Crouch) * dt -- the climb's own rate per frame
for t = 10 + dt, impact - 1e-3, dt do
	Motion.step(7, t)
	local y = root.Position.Y
	maxStep = math.max(maxStep, math.abs(y - lastY))
	if t > 10 + launch + dt then
		lapLow, lapHigh = math.min(lapLow, y), math.max(lapHigh, y)
		offCircle = math.max(offCircle, math.abs(V3.new(root.Position.X, 0, root.Position.Z).Magnitude - radius))
	end
	local yaw = math.atan2(root.CFrame.LookVector.X, root.CFrame.LookVector.Z)
	maxTurn = math.max(maxTurn, math.abs((yaw - lastYaw + math.pi) % (2 * math.pi) - math.pi))
	lastYaw = yaw
	lastY = y
end
check("no frame of the launch or the lap steps up or down more than the climb's even rate", maxStep <= evenRise + 1e-6,
	string.format("max %.3f, even %.3f studs a frame", maxStep, evenRise))
check("the lap holds one height", lapHigh - lapLow < 1e-6, string.format("%.4f..%.4f", lapLow, lapHigh))
check("the lap stays on its circle", offCircle < 1e-3, offCircle)
check("he turns onto the lap without a yaw snap: no frame turns more than 6 degrees", math.deg(maxTurn) <= 6, string.format("max %.1f deg a frame", math.deg(maxTurn)))

print(string.format("wyrm orbit lap: %d passed, %d failed", passed, failed))
if failed > 0 then error("wyrm orbit lap failed") end
