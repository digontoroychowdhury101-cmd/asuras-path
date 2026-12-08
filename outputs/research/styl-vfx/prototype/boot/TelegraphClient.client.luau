--!strict
-- LocalScript: StarterPlayer/StarterPlayerScripts/StylVfxProtoClient (sandbox only)
-- Wires the telegraph player to the server's cues on this client. StarterPlayerScripts runs once per session, so a
-- respawn does not rebuild anything here. The probe StringValue carries stats and records out to the Studio checks.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")
local Stats = game:GetService("Stats")

local Proto = ReplicatedStorage:WaitForChild("StylVfxProto")
local Shared = Proto:WaitForChild("Shared")
local Client = Proto:WaitForChild("Client")
local Telegraph = require(Shared:WaitForChild("SlamTelegraph")) :: any
local TelegraphPlayer = require(Client:WaitForChild("TelegraphPlayer")) :: any
local RobloxDraw = require(Client:WaitForChild("RobloxDraw")) :: any
local EmberDraw = require(Client:WaitForChild("EmberDraw")) :: any
local InkDraw = require(Client:WaitForChild("InkDraw")) :: any
-- The look: the reference-standard ink look (8 Dec, after the nine reference clips) unless the Look attribute says
-- "Old" (the first prototype) or "Ember" (the superseded rework), both kept for side-by-side frames.
local lookName = Proto:GetAttribute("Look")
local useOld = lookName == "Old"
local Chosen = if useOld then RobloxDraw elseif lookName == "Ember" then EmberDraw else InkDraw
local remotes = Proto:WaitForChild("Remotes")
local localPlayer = Players.LocalPlayer

local fx = Instance.new("Folder")
fx.Name = "TelegraphFX"
fx.Archivable = false
fx.Parent = workspace

local probe = Instance.new("StringValue")
probe.Name = "TelegraphProbe"
probe.Archivable = false
probe.Parent = Proto

local frameSignal: RBXScriptSignal = (RunService :: any).PreRender or RunService.RenderStepped
local player: any = nil

local function memory(): { [string]: any }
	local out: { [string]: any } = { LuaHeapKb = gcinfo(), FxDescendants = #fx:GetDescendants(), WorkspaceDescendants = #workspace:GetDescendants() }
	local ok, count = pcall(function()
		return (Stats :: any).InstanceCount
	end)
	if ok then
		out.InstanceCount = count
	end
	local okTag, instancesMb = pcall(function()
		return Stats:GetMemoryUsageMbForTag(Enum.DeveloperMemoryTag.Instances)
	end)
	if okTag then
		out.InstancesMb = instancesMb
	end
	local okTotal, totalMb = pcall(function()
		return Stats:GetTotalMemoryUsageMb()
	end)
	if okTotal then
		out.TotalMb = totalMb
	end
	return out
end

local function publish(withMemory: boolean?)
	if not player then
		return
	end
	probe.Value = HttpService:JSONEncode({
		Stats = player:stats(),
		Records = player:records(),
		Draw = Chosen.Counts,
		Memory = if withMemory then memory() else nil,
		Time = workspace:GetServerTimeNow(),
	})
end

local function root(): BasePart?
	local character = localPlayer.Character
	local part = character and character:FindFirstChild("HumanoidRootPart")
	return if part and part:IsA("BasePart") then part else nil
end

player = TelegraphPlayer.new({
	now = function()
		return workspace:GetServerTimeNow()
	end,
	connectFrame = function(step: () -> ())
		return frameSignal:Connect(step)
	end,
	-- A streamed-out instance is parented to nil on this client; a destroyed one too.
	watchAnchor = function(anchor: any, gone: () -> ())
		return anchor.AncestryChanged:Connect(function()
			if not anchor:IsDescendantOf(workspace) then
				gone()
			end
		end)
	end,
	present = function(anchor: any)
		return typeof(anchor) == "Instance" and anchor:IsDescendantOf(workspace)
	end,
	position = function()
		local part = root()
		if part then
			local p = part.Position
			return p.X, p.Y, p.Z
		end
		return nil, nil, nil
	end,
	draw = if useOld
		then RobloxDraw.new({
		Root = fx,
		Template = function()
			local templates = Proto:FindFirstChild("Templates")
			return templates and templates:FindFirstChild("GroundSlam")
		end,
		Density = function()
			return if Proto:GetAttribute("ReducedEffects") == true then 0.5 else 1
		end,
		RibbonUp = Proto:GetAttribute("RibbonUp") ~= false,
		Handle1Sign = if type(Proto:GetAttribute("Handle1Sign")) == "number" then Proto:GetAttribute("Handle1Sign") :: any else 1,
		AheadTint = if type(Proto:GetAttribute("AheadTint")) == "string" then Proto:GetAttribute("AheadTint") :: any else nil,
	})
		else Chosen.new({
			Root = fx,
			Density = function()
				return if Proto:GetAttribute("ReducedEffects") == true then 0.5 else 1
			end,
		}),
	changed = function()
		publish(false)
	end,
	maxDistance = 600,
}, Telegraph)

remotes:WaitForChild("SlamCue").OnClientEvent:Connect(function(packet: any)
	player:play(packet)
end)
remotes:WaitForChild("SlamCancel").OnClientEvent:Connect(function(id: any)
	player:cancel(id)
end)

-- Studio check commands, written as attributes on the probe from the Client data model.
probe:GetAttributeChangedSignal("Measure"):Connect(function()
	publish(true)
end)
probe:GetAttributeChangedSignal("Pin"):Connect(function()
	local pin = probe:GetAttribute("Pin")
	player:pin(if type(pin) == "number" and pin >= 0 then pin else nil)
end)
probe:GetAttributeChangedSignal("Clear"):Connect(function()
	player:clear()
end)
publish(true)
