--!nonstrict
-- Studio QA (lag pass, 8 Dec 2026): measures altar travel (fix 2, PreStream before the pivot) as a player presses it,
-- without touching a real save. Unmapped; never saved. One file, two roles:
--   Server: inject it as a Script, ServerScriptService.QA_AltarTravel, before Play (in memory only, like PerfQA). Modules
--     required from the MCP's own VM are separate copies, so the steps go through its BindableFunction "Call":
--       Call:Invoke("place", altarId)  teleport the player to that overworld altar's spawn (default Altar_SnowRefuge);
--                                      the player then kneels there with E (user_keyboard_input), which kindles it;
--       Call:Invoke("arm")             watch every Heartbeat for WINDOW s and the step where the root jumps > JUMP studs;
--       Call:Invoke("read")            the steps around that pivot (below).
--   Client: run it with execute_luau (datamodel Client) with _G.AltarQA_Step = "arm" or "read": the same watch on
--     RenderStepped. Then the player opens Travel at the altar and clicks the destination with user_mouse_input.
-- "read" gives the worst step before the pivot, the pivot step, the worst in the AFTER s after it and every step over
-- 50 ms there.
-- Saves: in Studio, PersistenceService swaps in an in-memory store (Config.Backend.StudioLiveData = false), so the rest
-- writes ActivateAltar only to a table that dies with the Play session. The server half does nothing unless that store is
-- the in-memory one (checked on the game's own PersistenceService). This file never calls DataService, ProfileStore or
-- any save path itself.
-- Evidence type: Studio single-client diagnostic.
local Run = game:GetService("RunService")
local Players = game:GetService("Players")

local WINDOW = 120 -- seconds a watch runs
local JUMP = 400 -- studs in one step: the pivot, not a sprint or a fall
local AFTER = 10 -- seconds after the pivot read as its arrival

if not Run:IsStudio() then return "refused: not Studio" end

local function watch(player, signal)
	local w = { armed = os.clock(), steps = {}, jumpAt = nil, jumpStep = nil, jumpStuds = 0 }
	local function root()
		local character = player.Character
		return character and character:FindFirstChild("HumanoidRootPart")
	end
	local last = root() and root().Position
	w.conn = signal:Connect(function(dt)
		local t = os.clock() - w.armed
		table.insert(w.steps, { t = t, ms = dt * 1000 })
		local r = root()
		local p = r and r.Position
		if p and last and not w.jumpAt and (p - last).Magnitude > JUMP then
			w.jumpAt, w.jumpStep, w.jumpStuds = t, #w.steps, (p - last).Magnitude
		end
		last = p or last
		if t > WINDOW then
			w.conn:Disconnect()
			w.conn = nil
		end
	end)
	return w
end

local function read(side, w)
	if not w then return side .. ": not armed" end
	if not w.jumpAt then return side .. ": no pivot seen yet, " .. #w.steps .. " steps" end
	local before, arrival, over = 0, 0, {}
	for i, row in w.steps do
		if i < w.jumpStep and row.ms > before then before = row.ms end
		if i > w.jumpStep and row.t <= w.jumpAt + AFTER then
			if row.ms > arrival then arrival = row.ms end
			if row.ms > 50 then table.insert(over, string.format("%.0f@+%.2f", row.ms, row.t - w.jumpAt)) end
		end
	end
	return string.format("%s: pivot at %.2f s (%.0f studs); worst step before %.0f ms; pivot step %.0f ms; worst in the %d s after %.0f ms; over 50 ms after: %s",
		side, w.jumpAt, w.jumpStuds, before, w.steps[w.jumpStep].ms, AFTER, arrival, if #over > 0 then table.concat(over, " ") else "none")
end

if Run:IsClient() then
	local step = _G.AltarQA_Step or "read"
	if step == "arm" then
		local old = _G.AltarQA
		if old and old.conn then old.conn:Disconnect() end
		_G.AltarQA = watch(Players.LocalPlayer, Run.RenderStepped)
		return "client watch armed for " .. WINDOW .. " s"
	end
	return read("client", _G.AltarQA)
end

-- Server: the injected Script.
local SSS = game:GetService("ServerScriptService")
local Services = SSS:WaitForChild("AsurasPath"):WaitForChild("Services")
local Persistence = require(Services:WaitForChild("PersistenceService"))
if Persistence.IsMock ~= true then
	warn("[AltarTravelQA] refused: the profile store is not Studio's in-memory one")
	return
end
local C = require(Services:WaitForChild("CharacterService"))
local Overworld = require(game:GetService("ReplicatedStorage").AsurasPath.Shared.Overworld)
local current

local call = Instance.new("BindableFunction")
call.Name = "Call"
call.OnInvoke = function(op, arg)
	local player = Players:GetPlayers()[1]
	if not player then return "no player" end
	if op == "place" then
		local id = arg or "Altar_SnowRefuge"
		local altar = Overworld.Altars[id]
		if not altar then return "no overworld altar " .. tostring(id) end
		local s = altar.Spawn
		C.Teleport(player.UserId, CFrame.new(s.X, s.Y, s.Z) * CFrame.Angles(0, math.rad(s.Yaw), 0))
		return string.format("placed at %s spawn (%.0f, %.0f, %.0f); kindled now: %s", id, s.X, s.Y, s.Z,
			tostring(player:GetAttribute("AsuraAltars")))
	elseif op == "arm" then
		if current and current.conn then current.conn:Disconnect() end
		current = watch(player, Run.Heartbeat)
		return "server watch armed for " .. WINDOW .. " s"
	elseif op == "read" then
		return read("server", current)
	end
	return "unknown op " .. tostring(op)
end
call.Parent = script
