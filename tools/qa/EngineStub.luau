-- A made-up world for `engine_run.py --stand-in`: just enough of Roblox for EngineRun.luau to run from first line to last without Studio.
local function signal() local list = {}; return { Connect = function(_, f) table.insert(list, f) end, Fire = function(_, ...) for _, f in list do f(...) end end } end
local now = 0
os = { clock = function() return now end }
typeof = type
local function thing(attributes)
	local changed, tags = {}, {}
	local self = { Tags = tags }
	function self.GetAttribute(_, name) return attributes[name] end
	function self.GetAttributeChangedSignal(_, name) changed[name] = changed[name] or signal(); return changed[name] end
	function self.SetAttribute(_, name, value) attributes[name] = value; if changed[name] then changed[name]:Fire() end end
	return self
end
local out
Enum = { MessageType = { MessageError = "E", MessageWarning = "W" } }
Instance = { new = function() out = { Value = "" }; return out end }
local character, body = thing({}), thing({ AsuraEncounter = "GrandmasterShen" })
local player = { Character = character }
local characters = { Entities = function() return { { Kind = "Player", Model = character, Fighter = {} }, { Id = 2, Kind = "Enemy", Model = body, Fighter = { State = "Idle", MaxHP = 100, ActiveHP = 100 } } } end }
local logged = signal()
local services = {
	RunService = { IsStudio = function() return true end },
	Players = { GetPlayers = function() return { player } end },
	CollectionService = { HasTag = function(_, m, t) return m.Tags[t] end, AddTag = function(_, m, t) m.Tags[t] = true end, GetTagged = function() return {} end },
	ReplicatedStorage = { WaitForChild = function(self) return self end },
	LogService = { GetLogHistory = function() return { { message = "a plain  warning", messageType = "W" }, { message = "hello", messageType = "I" } } end, MessageOut = logged },
	ServerStorage = {},
	ServerScriptService = { FindFirstChild = function() return characters end },
}
game = { GetService = function(_, name) return services[name] end }
require = function(module) return module end
workspace = thing({ AsuraReady = true, AsuraWideLake = true })
task = { wait = function() coroutine.yield() end, spawn = function(f) coroutine.resume(coroutine.create(f)) end }
local run = coroutine.create(function()
--[[PROGRAM]]
end)
local function turn(n) for _ = 1, n do now += 0.1; local ok, why = coroutine.resume(run); assert(ok, why) end end
turn(60) -- one line of the trial never gets past its first part
workspace:SetAttribute("EnginePhase", "fight")
turn(6)
for _ = 1, 3 do logged:Fire("[CharacterService] Step listener failed: x", "W") end
workspace:SetAttribute("EnginePhase", "second")
turn(4)
print(out.Value)
