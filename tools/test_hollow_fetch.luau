--!nonstrict
-- Lune regression: EnvironmentController.fetchMaps preloads the Hollow's maps 64 at a time and asks again, at most twice,
-- for any that report Failure (perf-lag, 10 Dec 2026: one 865-id PreloadAsync left 753 maps Failed for the session).
-- Run from the project root: python3 tools/lune_compat.py tools/test_hollow_fetch.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox") :: any

local passed, failed = 0, 0
local function check(name, condition)
	if condition then passed += 1 else failed += 1; print("FAIL " .. name) end
end

local asura = { Shared = { EnvironmentProfiles = "m", PresentationAssets = "m", WorldDefinitions = "m", LandmarkLayout = "m" } }
local services = { ReplicatedStorage = { WaitForChild = function() return asura end } }
local env = {
	game = { GetService = function(_, name) return services[name] or {} end },
	script = { Parent = { ArenaAsh = "m" } }, require = function() return {} end,
	TweenInfo = { new = function() return {} end }, Enum = roblox.Enum, Color3 = roblox.Color3, Vector3 = roblox.Vector3,
}
local Environment = luau.load(fs.readFile("src/client/Controllers/EnvironmentController.luau"), { debugName = "EnvironmentController", environment = env })()
local Status = roblox.Enum.AssetFetchStatus

-- A provider whose ids fail on their first `flaky[id]` requests.
local function provider(flaky)
	local p = { Batches = {}, Asked = {} }
	function p:PreloadAsync(list, done)
		table.insert(self.Batches, #list)
		for _, id in list do
			self.Asked[id] = (self.Asked[id] or 0) + 1
			done(id, if self.Asked[id] <= (flaky[id] or 0) then Status.Failure else Status.Success)
		end
	end
	return p
end

local ids = {}
for i = 1, 865 do ids[i] = "rbxassetid://" .. i end

do
	local p = provider({})
	local left = Environment.fetchMaps(p, ids)
	check("865 ids go in batches of at most 64", #p.Batches == 14 and p.Batches[1] == 64 and p.Batches[14] == 865 - 13 * 64)
	check("nothing failing means one pass and nothing left", #left == 0 and p.Asked[ids[1]] == 1)
end
do
	local flaky = {}
	for i = 1, 753 do flaky[ids[i]] = 1 end -- fail once, then load
	flaky[ids[800]] = 2 -- loads on the last retry
	flaky[ids[801]] = 99 -- never loads
	local p = provider(flaky)
	local left = Environment.fetchMaps(p, ids)
	check("a failed id is asked again", p.Asked[ids[1]] == 2)
	check("an id that loads on the second retry is loaded", p.Asked[ids[800]] == 3 and not table.find(left, ids[800]))
	check("asks at most three times in all and returns what still fails", p.Asked[ids[801]] == 3 and #left == 1 and left[1] == ids[801])
	check("ids that loaded are never asked again", p.Asked[ids[865]] == 1)
end
do
	local p = { PreloadAsync = function() error("throttled") end }
	local ok, left = pcall(Environment.fetchMaps, p, ids)
	check("a PreloadAsync error does not escape, and its ids come back as still failing", ok and #left == 865)
end
do
	-- The first call answers 10 ids, then throws; the ids it never answered are asked again.
	local calls, asked = 0, {}
	local p = { PreloadAsync = function(_, list, done)
		calls += 1
		for n, id in list do
			asked[id] = (asked[id] or 0) + 1
			if calls == 1 and n > 10 then error("dropped") end
			done(id, Status.Success)
		end
	end }
	local left = Environment.fetchMaps(p, { table.unpack(ids, 1, 64) })
	check("ids left unanswered by an error are retried", asked[ids[11]] == 2 and asked[ids[1]] == 1 and #left == 0)
end
do
	-- The callback may spell the id differently; matching is by asset number.
	local p = { PreloadAsync = function(_, list, done)
		for _, id in list do done("http://www.roblox.com/asset/?id=" .. string.match(id, "%d+$"), Status.Success) end
	end }
	check("a differently spelled callback id still counts as loaded", #Environment.fetchMaps(p, { table.unpack(ids, 1, 100) }) == 0)
end
check("the Hollow approach uses fetchMaps, not one PreloadAsync of every map",
	string.find(fs.readFile("src/client/Controllers/EnvironmentController.luau"), "Controller.fetchMaps(game:GetService(\"ContentProvider\")", 1, true) ~= nil)

print(string.format("test_hollow_fetch: %d passed, %d failed", passed, failed))
if failed > 0 then error("test_hollow_fetch failed") end
