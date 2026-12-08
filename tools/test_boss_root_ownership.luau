--!nonstrict
-- The server owns every boss root at all times (Studio queue 22c, 8 Dec 2026: the Titan's root belonged to the player's
-- client after an anchored flight ended, moved in steps with no velocity, and froze his stride). Anchoring a part drops
-- SetNetworkOwner(nil), so every line that can unanchor a root must hand ownership back to the server straight after, and
-- BossMotion.holdOwner, AIService's per-tick backstop, catches and counts any root that slipped. Studio 22d reads the count.
local fs = require("@lune/fs")
local process = require("@lune/process")
local Scene = require("./rig_scene")

local passed, failed = 0, 0
local function check(name: string, condition: any, detail: any?)
	if condition then passed += 1 else failed += 1; print("FAIL " .. name .. (if detail ~= nil then " " .. tostring(detail) else "")) end
end

-- 1. Every root unanchor in the server source is followed, within three lines, by an ownership re-assert.
local function walk(dir: string, out: { string })
	for _, name in fs.readDir(dir) do
		local path = dir .. "/" .. name
		if fs.isDir(path) then walk(path, out) elseif string.sub(name, -5) == ".luau" then table.insert(out, path) end
	end
	return out
end
local REASSERT = { "Motion%.own%(", "SetNetworkOwner%s*%(%s*nil%s*%)", "SetNetworkOwner%s*,%s*[%w%.]+%s*,%s*nil%s*%)" }
local unanchors = 0
for _, path in walk("src/server", {}) do
	local lines = string.split(fs.readFile(path), "\n")
	for i, line in lines do
		local value = string.match(line, "[Rr]oot%.Anchored%s*=%s*([^=].*)$")
		if not value or string.match(line, "^%s*%-%-") then continue end
		value = string.gsub(string.gsub(value, "%-%-.*$", ""), "%s+$", "")
		if value == "true" then continue end -- anchoring needs no owner
		unanchors += 1
		local ok = false
		for j = i, math.min(i + 3, #lines) do
			for _, pattern in REASSERT do
				if string.find(lines[j], pattern) then ok = true end
			end
		end
		check(string.format("%s:%d unanchors a root and re-asserts server ownership", path, i), ok, line)
	end
end
check("the scan found the known unanchor paths (BossMotion.cancel, AIService entry, townsfolk)", unanchors >= 3, unanchors)

-- 2. BossMotion.own and BossMotion.holdOwner on stand-in roots.
local Workspace = { Name = "Workspace" }
local function stub() return setmetatable({}, { __index = function() return {} end }) end
local services = { Players = { GetPlayers = function() return {} end }, Workspace = Workspace,
	ReplicatedStorage = { AsurasPath = { Shared = { WorldDefinitions = { Bosses = {} }, BossBodies = stub() }, Simulation = { WeaponSchema = stub() } } } }
local Motion = Scene.load("src/server/Services/BossMotion.luau", {
	game = { GetService = function(_, name) return services[name] end },
	script = { Parent = { CharacterService = { GetEntity = function() return nil end, StopMoving = function() end } } },
	Workspace = Workspace,
})

local function body(anchored: boolean, owner: any, auto: boolean)
	local calls = 0
	local root = { Anchored = anchored, owner = owner, auto = auto, inWorld = true }
	function root:IsDescendantOf(x) return x == Workspace and self.inWorld end
	function root:GetNetworkOwner() return self.owner end
	function root:GetNetworkOwnershipAuto() return self.auto end
	function root:SetNetworkOwner(player)
		if self.Anchored then error("Network Ownership API cannot be called on Anchored parts") end
		calls += 1
		self.owner, self.auto = player, false
	end
	local attrs = {}
	local model = { GetAttribute = function(_, k) return attrs[k] end, SetAttribute = function(_, k, v) attrs[k] = v end }
	return { Root = root, Model = model }, function() return calls end, attrs
end

do
	local e, calls = body(false, "player", true)
	Motion.own(e.Root)
	check("own hands an unanchored root to the server", e.Root.owner == nil and e.Root.auto == false and calls() == 1)
	local a, acalls = body(true, nil, true)
	Motion.own(a.Root)
	check("own leaves an anchored root alone (the API refuses anchored parts)", acalls() == 0)
end
do
	local e, calls, attrs = body(false, "player", false)
	check("holdOwner catches a player-owned boss root", Motion.holdOwner(e) == true and e.Root.owner == nil and calls() == 1)
	check("the catch is counted in AsuraOwnerReasserts", attrs.AsuraOwnerReasserts == 1, attrs.AsuraOwnerReasserts)
	check("a root the server already owns is not touched again", Motion.holdOwner(e) == false and calls() == 1 and attrs.AsuraOwnerReasserts == 1)
	local auto, autoCalls, autoAttrs = body(false, nil, true)
	check("holdOwner catches a root back on automatic ownership, even while no player owns it yet",
		Motion.holdOwner(auto) == true and autoCalls() == 1 and auto.Root.auto == false and autoAttrs.AsuraOwnerReasserts == 1)
	local held, heldCalls = body(true, nil, true)
	check("holdOwner skips an anchored root (a flight in progress)", Motion.holdOwner(held) == false and heldCalls() == 0)
	local gone, goneCalls = body(false, "player", true)
	gone.Root.inWorld = false
	check("holdOwner skips a root outside the workspace", Motion.holdOwner(gone) == false and goneCalls() == 0)
end

print(string.format("boss root ownership: %d passed, %d failed", passed, failed))
if failed > 0 then process.exit(1) end
