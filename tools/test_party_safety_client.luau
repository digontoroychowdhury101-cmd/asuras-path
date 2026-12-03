--!strict
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local task = require("@lune/task")

local passed, failed = 0, 0
local function check(name: string, condition: boolean)
	if condition then
		passed += 1
	else
		failed += 1
		print("FAIL " .. name)
	end
end

local function signal(): any
	local listeners: { [() -> ()]: boolean } = {}
	return {
		Connect = function(_, listener)
			listeners[listener] = true
			return { Disconnect = function() listeners[listener] = nil end }
		end,
		Fire = function(_, ...)
			for listener in listeners do
				(listener :: any)(...)
			end
		end,
	}
end

local function character(): any
	local model = roblox.Instance.new("Model")
	local root = roblox.Instance.new("Part")
	root.Name, root.LocalTransparencyModifier, root.Parent = "HumanoidRootPart", 0, model
	local part = roblox.Instance.new("Part")
	part.LocalTransparencyModifier, part.Parent = 0.25, model
	return { model = model, root = root, part = part }
end

local function player(userId: number, body: any): any
	local attributes: { [string]: any } = {}
	local signals: { [string]: any } = {}
	return {
		UserId = userId, DisplayName = "Player " .. userId, Character = body.model,
		CharacterAdded = signal(), CharacterRemoving = signal(),
		GetAttribute = function(_, name) return attributes[name] end,
		SetAttribute = function(_, name, value)
			attributes[name] = value
			if signals[name] then
				signals[name]:Fire()
			end
		end,
		GetAttributeChangedSignal = function(_, name)
			signals[name] = signals[name] or signal()
			return signals[name]
		end,
	}
end

local myBody, otherBody = character(), character()
local own, other = player(1001, myBody), player(1002, otherBody)
local sent: { { channel: string, payload: any } } = {}
local net = {}
function net:WaitForChild(name)
	return {
		IsA = function(_, class) return class == "RemoteEvent" end,
		FireServer = function(_, payload) table.insert(sent, { channel = name, payload = payload }) end,
	}
end

local prompts: { any } = {}
local function activePrompt(root: any): any
	for _, prompt in prompts do
		if prompt.Parent == root then
			return prompt
		end
	end
	return nil
end

local players = {
	LocalPlayer = own, PlayerAdded = signal(), PlayerRemoving = signal(),
	GetPlayers = function() return { own, other } end,
}
local inputMap = luau.load(fs.readFile("src/shared/InputMap.luau"), { environment = { Enum = roblox.Enum } })()
local services = { Players = players, ReplicatedStorage = { AsurasPath = { Net = net, Shared = { InputMap = inputMap } } } }
local safety = luau.load(fs.readFile("src/client/Controllers/PartySafety.luau"), { environment = {
	game = { GetService = function(_, name) return services[name] end },
	script = { Parent = { BellCalls = { Start = function() end } } },
	require = function(module) return module end,
	task = task,
	Instance = { new = function(class)
		assert(class == "ProximityPrompt", class)
		local prompt = { Triggered = signal(), Destroy = function(self) self.Parent = nil end }
		table.insert(prompts, prompt)
		return prompt
	end },
} })()

local effects: { any } = {}
for _, class in { "BillboardGui", "ParticleEmitter", "Trail", "Beam" } do
	local on, off = roblox.Instance.new(class), roblox.Instance.new(class)
	on.Enabled, on.Parent = true, otherBody.part
	off.Enabled, off.Parent = false, otherBody.part
	table.insert(effects, { on = on, off = off })
end

local destroying = signal()
safety.Start({ Parent = true, Destroying = destroying })
check("local character never gets a prompt", #prompts == 1 and activePrompt(myBody.root) == nil)
local prompt = assert(activePrompt(otherBody.root))
check("stranger gets Walk on", prompt.Enabled and prompt.ActionText == "Walk on")
prompt.Triggered:Fire(own)
check("Walk on never sends a remote request", #sent == 0)
check("Walk on hides the whole character", otherBody.root.LocalTransparencyModifier == 1 and otherBody.part.LocalTransparencyModifier == 1)
check("hidden stranger gets Show again", prompt.Enabled and prompt.ActionText == "Show again")
for _, effect in effects do
	check("Walk on disables " .. effect.on.ClassName, not effect.on.Enabled and not effect.off.Enabled)
end
prompt.Triggered:Fire(own)
check("Show again restores the previous transparency", otherBody.root.LocalTransparencyModifier == 0
	and otherBody.part.LocalTransparencyModifier == 0.25 and prompt.ActionText == "Walk on")
for _, effect in effects do
	check("Show again restores " .. effect.on.ClassName .. " Enabled values", effect.on.Enabled and not effect.off.Enabled)
end
check("Show again stays client-local", #sent == 0)

prompt.Triggered:Fire(own)
own:SetAttribute("PartyId", "party")
own:SetAttribute("PartyLeader", tostring(other.UserId))
own:SetAttribute("PartyMembers", "1001,1002")
check("joining a party restores a hidden member", otherBody.root.LocalTransparencyModifier == 0 and otherBody.part.LocalTransparencyModifier == 0.25)
check("non-leader sees no action on a member", not prompt.Enabled and prompt.ActionText ~= "Walk on")
prompt.Triggered:Fire(own)
check("member cannot be hidden or removed by a non-leader", otherBody.root.LocalTransparencyModifier == 0 and #sent == 0)

own:SetAttribute("PartyLeader", tostring(own.UserId))
check("leader sees only Remove from party", prompt.Enabled and prompt.ActionText == "Remove from party" and #prompts == 1)
prompt.Triggered:Fire(own)
local remove = sent[1]
local fieldCount = 0
for _ in (if remove then remove.payload else {}) do
	fieldCount += 1
end
check("leader sends exactly the three remove fields on PartyRemote", #sent == 1 and remove.channel == "PartyRemote"
	and fieldCount == 3 and remove.payload.action == "remove" and remove.payload.partyId == "party"
	and remove.payload.targetUserId == other.UserId)
check("leader action leaves party member visible", otherBody.root.LocalTransparencyModifier == 0 and otherBody.part.LocalTransparencyModifier == 0.25)

own:SetAttribute("PartyId", "")
check("a marked stranger is hidden again after the party ends", otherBody.root.LocalTransparencyModifier == 1)
myBody.model:SetAttribute("AsuraDuel", "match")
otherBody.model:SetAttribute("AsuraDuel", "other match")
check("a stranger in a different duel stays hidden", otherBody.root.LocalTransparencyModifier == 1)
otherBody.model:SetAttribute("AsuraDuel", "match")
check("a matching duel restores the hidden opponent", otherBody.root.LocalTransparencyModifier == 0)
myBody.model:SetAttribute("AsuraDuel", nil)
check("ending the duel reapplies the hide preference", otherBody.root.LocalTransparencyModifier == 1)
myBody.model:SetAttribute("AsuraDuel", "match")
check("a matching local duel attribute also restores visibility", otherBody.root.LocalTransparencyModifier == 0)
prompt.Triggered:Fire(own)
otherBody.model:SetAttribute("AsuraDuel", nil)
myBody.model:SetAttribute("AsuraDuel", nil)
check("clearing the hide preference in a duel keeps the opponent visible afterward",
	otherBody.root.LocalTransparencyModifier == 0 and prompt.ActionText == "Walk on")

prompt.Triggered:Fire(own)
other.CharacterRemoving:Fire(otherBody.model)
check("clearCharacter restores every old part and removes the old prompt", otherBody.root.LocalTransparencyModifier == 0
	and otherBody.part.LocalTransparencyModifier == 0.25 and activePrompt(otherBody.root) == nil)
local respawn = character()
other.Character = respawn.model
other.CharacterAdded:Fire(respawn.model)
local respawnPrompt = activePrompt(respawn.root)
check("hidden state is reapplied after respawn", respawn.root.LocalTransparencyModifier == 1 and respawn.part.LocalTransparencyModifier == 1
	and respawnPrompt ~= nil and respawnPrompt.ActionText == "Show again")

players.PlayerRemoving:Fire(other)
check("leaving restores the last character and removes its prompt", respawn.root.LocalTransparencyModifier == 0
	and respawn.part.LocalTransparencyModifier == 0.25 and activePrompt(respawn.root) == nil)
local rejoinedBody = character()
players.PlayerAdded:Fire(player(other.UserId, rejoinedBody))
local rejoinedPrompt = activePrompt(rejoinedBody.root)
check("player leave clears the hide preference for the same user ID", rejoinedBody.root.LocalTransparencyModifier == 0
	and rejoinedPrompt ~= nil and rejoinedPrompt.Enabled and rejoinedPrompt.ActionText == "Walk on")
check("only leader removal used a remote through all transitions", #sent == 1)
destroying:Fire()

print(string.format("%d passed, %d failed", passed, failed))
if failed > 0 then
	process.exit(1)
end
