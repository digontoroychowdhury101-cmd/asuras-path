--!strict
-- Ground contact effects (styl-vfx coverage B1, 12 Dec 2026): every planted foot of every posed actor kicks up what it
-- stands on, a player's jump and landing push dust out, and a sprint kicks harder than a walk because each kick scales
-- with the actor's speed. Soft, lit dust that takes the scene's light (LightInfluence 1, no glow), never a flat shape.
-- Feet arrive through ActorPose.OnPlantFx, the effects twin of the footstep sound hook, so sound and dust stay apart.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("AsurasPath"):WaitForChild("Shared")
local Assets = require(Shared:WaitForChild("PresentationAssets") :: ModuleScript)
local Prefs = require(Shared:WaitForChild("EffectsPreference") :: ModuleScript)
local ActorPose = require(script.Parent:WaitForChild("ActorPose") :: ModuleScript)

local GroundFx = {}

local rgb = Color3.fromRGB
-- What each surface throws: Dust is the soft cloud, Bits the small heavier pieces that fall back.
-- Counts are per kick at a walk; speed scales them (see scale).
GroundFx.Kinds = table.freeze({
	Grass = { Dust = rgb(150, 140, 104), DustN = 2, Bits = rgb(96, 122, 62), BitsN = 3, BitTex = "Leaf", Lift = 1 },
	Earth = { Dust = rgb(132, 108, 80), DustN = 3, Bits = rgb(78, 60, 42), BitsN = 3, BitTex = "Ash", Lift = 1 },
	Mud = { Dust = rgb(92, 76, 58), DustN = 1, Bits = rgb(56, 44, 32), BitsN = 4, BitTex = "Ash", Lift = 0.7 },
	Sand = { Dust = rgb(206, 180, 136), DustN = 4, Bits = rgb(186, 156, 112), BitsN = 3, BitTex = "Ash", Lift = 1.2 },
	Snow = { Dust = rgb(236, 240, 246), DustN = 4, Bits = rgb(250, 252, 255), BitsN = 4, BitTex = "Ash", Lift = 1.3 },
	Stone = { Dust = rgb(160, 150, 134), DustN = 1, Bits = rgb(110, 106, 100), BitsN = 2, BitTex = "Ash", Lift = 0.8 },
	Wood = { Dust = rgb(140, 122, 98), DustN = 1, Bits = nil, BitsN = 0, BitTex = nil, Lift = 0.6 },
	Water = { Dust = rgb(214, 226, 232), DustN = 2, Bits = rgb(226, 236, 242), BitsN = 6, BitTex = "GithubSpark", Lift = 1.6 },
})

local BY_MATERIAL: { [string]: string } = {
	Grass = "Grass", LeafyGrass = "Grass",
	Ground = "Earth", Pebble = "Earth",
	Mud = "Mud",
	Sand = "Sand", Sandstone = "Sand", Salt = "Sand",
	Snow = "Snow", Glacier = "Snow", Ice = "Snow",
	Rock = "Stone", Slate = "Stone", Basalt = "Stone", Limestone = "Stone", Cobblestone = "Stone", Brick = "Stone",
	Concrete = "Stone", Granite = "Stone", Marble = "Stone", Pavement = "Stone", Asphalt = "Stone", CrackedLava = "Stone",
	Wood = "Wood", WoodPlanks = "Wood",
	Water = "Water",
}

-- The kind of ground under a foot, or nil for surfaces that throw nothing (metal, glass, fabric, neon...).
function GroundFx.kind(materialName: string): string?
	return BY_MATERIAL[materialName]
end

-- How hard a kick is: a walk (about 8 studs/s) gives about 1, a sprint about 1.6; a landing adds by fall speed.
function GroundFx.scale(speed: number, fall: number?): number
	local s = math.clamp(speed / 10, 0.5, 1.7)
	if fall then s += math.clamp(fall / 30, 0.6, 2.4) end
	return s
end

local CULL = 110 -- studs from the camera; past this a kick is a few pixels
local BUDGET = 90 -- particles a second across every actor, so a crowd never floods the frame

local holder: Attachment? = nil
local emitters: { [string]: { Dust: ParticleEmitter, Bits: ParticleEmitter? } } = {}
local spent, window = 0, 0
local ray = RaycastParams.new()
ray.FilterType = Enum.RaycastFilterType.Exclude
ray.IgnoreWater = false
local connections: { RBXScriptConnection } = {}

local function emitterFor(kindName: string)
	local made = emitters[kindName]
	if made then return made end
	local kind = (GroundFx.Kinds :: any)[kindName]
	local at = holder :: Attachment
	local dust = Instance.new("ParticleEmitter")
	dust.Name = kindName .. "Dust"
	dust.Texture = Assets.Textures.Smoke
	dust.Color = ColorSequence.new(kind.Dust)
	dust.LightInfluence, dust.LightEmission, dust.Brightness = 1, 0, 1
	-- film E (agy 15 Dec): footsteps and landings were too faint; 3-5 studs at full, about twice as opaque
	dust.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.1), NumberSequenceKeypoint.new(0.4, 3), NumberSequenceKeypoint.new(1, 4.6) })
	dust.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.12, 0.2), NumberSequenceKeypoint.new(1, 1) })
	dust.Lifetime = NumberRange.new(0.7, 1.3)
	dust.Speed = NumberRange.new(1.2, 3.2)
	dust.SpreadAngle = Vector2.new(75, 75)
	dust.EmissionDirection = Enum.NormalId.Top
	dust.Acceleration = Vector3.new(0, 0.6, 0)
	dust.Drag = 2.2
	dust.Rotation, dust.RotSpeed = NumberRange.new(0, 360), NumberRange.new(-30, 30)
	dust.Rate, dust.Enabled = 0, false
	dust.Parent = at
	local bits: ParticleEmitter? = nil
	if kind.Bits and kind.BitTex then
		local b = Instance.new("ParticleEmitter")
		b.Name = kindName .. "Bits"
		b.Texture = (Assets.Textures :: any)[kind.BitTex]
		b.Color = ColorSequence.new(kind.Bits)
		b.LightInfluence, b.LightEmission = 1, if kindName == "Water" then 0.15 else 0
		b.Size = NumberSequence.new(if kindName == "Water" then 0.22 else 0.16, 0.05)
		b.Transparency = NumberSequence.new(if kindName == "Water" then 0.25 else 0.1, 1)
		b.Lifetime = NumberRange.new(0.35, 0.6)
		b.Speed = NumberRange.new(4, 8)
		b.SpreadAngle = Vector2.new(45, 45)
		b.EmissionDirection = Enum.NormalId.Top
		b.Acceleration = Vector3.new(0, -38, 0)
		b.Rotation, b.RotSpeed = NumberRange.new(0, 360), NumberRange.new(-260, 260)
		b.Rate, b.Enabled = 0, false
		b.Parent = at
		bits = b
	end
	made = { Dust = dust, Bits = bits }
	emitters[kindName] = made
	return made
end

-- One kick at `at` (a point on or just above the ground), ignoring `model`. `strength` from GroundFx.scale.
function GroundFx.kick(model: Instance?, at: Vector3, strength: number)
	local camera = Workspace.CurrentCamera
	if not holder or not camera or (camera.CFrame.Position - at).Magnitude > CULL then return end
	local now = os.clock()
	if now - window >= 1 then window, spent = now, 0 end
	if spent >= BUDGET then return end
	ray.FilterDescendantsInstances = if model then { model } else {}
	local hit = Workspace:Raycast(at + Vector3.new(0, 1.5, 0), Vector3.new(0, -4, 0), ray)
	if not hit then return end
	local kindName = GroundFx.kind(hit.Material.Name)
	if not kindName then return end
	local kind = (GroundFx.Kinds :: any)[kindName]
	local made = emitterFor(kindName)
	local thin = if Prefs.reduced() then 0.5 else 1
	local dustN = math.max(1, math.floor(kind.DustN * strength * thin + 0.5))
	local bitsN = math.floor(kind.BitsN * strength * thin + 0.5)
	local host = holder :: Attachment
	host.WorldCFrame = CFrame.lookAt(hit.Position, hit.Position + hit.Normal) * CFrame.Angles(-math.pi / 2, 0, 0)
	made.Dust.Speed = NumberRange.new(1.2 * kind.Lift * strength, 3.2 * kind.Lift * strength)
	made.Dust:Emit(dustN)
	if made.Bits and bitsN > 0 then made.Bits:Emit(bitsN) end
	spent += dustN + bitsN
end

local function onPlant(model: Model, root: BasePart, _side: string, at: Vector3)
	local v = root.AssemblyLinearVelocity
	GroundFx.kick(model, at, GroundFx.scale(Vector2.new(v.X, v.Z).Magnitude))
end

-- The local player's own jumps and landings (other actors' feet are covered by their plants).
local function watch(character: Model)
	local humanoid = character:WaitForChild("Humanoid", 10) :: Humanoid?
	local root = character:WaitForChild("HumanoidRootPart", 10) :: BasePart?
	if not humanoid or not root then return end
	local fall = 0
	table.insert(connections, humanoid.StateChanged:Connect(function(_, new: Enum.HumanoidStateType)
		local foot = root.Position - Vector3.new(0, humanoid.HipHeight + root.Size.Y / 2, 0)
		if new == Enum.HumanoidStateType.Jumping then
			GroundFx.kick(character, foot, 1.2)
		elseif new == Enum.HumanoidStateType.Freefall then
			fall = 0
		elseif new == Enum.HumanoidStateType.Landed then
			local v = root.AssemblyLinearVelocity
			GroundFx.kick(character, foot, GroundFx.scale(Vector2.new(v.X, v.Z).Magnitude, fall))
		end
	end))
	table.insert(connections, root:GetPropertyChangedSignal("AssemblyLinearVelocity"):Connect(function()
		fall = math.max(fall, -root.AssemblyLinearVelocity.Y)
	end))
end

-- Clip-driven ground strikes (coverage B6): any clip's "Dig" or "GroundStrike" marker kicks the ground at the part its value
-- names (a shovel blade, a fist), else just ahead of the root. The grave-robber diggers' dig clip lights this up.
local MARKERS = { Dig = 1.6, GroundStrike = 2.4 }
local function strike(model: Model, name: string, value: string?)
	local part = if value and value ~= "" then model:FindFirstChild(value, true) else nil
	local root = model.PrimaryPart
	local at = if part and part:IsA("BasePart") then part.Position
		elseif root then root.Position + root.CFrame.LookVector * 2 - Vector3.new(0, 3, 0) else nil
	if at then GroundFx.kick(model, at, MARKERS[name]) end
end
local function watchClips(entity: any)
	local model = entity.Model
	local animator = model and model:FindFirstChildWhichIsA("Animator", true)
	if not animator then return end -- shortcut: a rig whose Animator arrives later is not watched; add DescendantAdded if a dig clip misses
	table.insert(connections, animator.AnimationPlayed:Connect(function(track: AnimationTrack)
		for name in MARKERS do
			local link = track:GetMarkerReachedSignal(name):Connect(function(value) strike(model, name, value) end)
			track.Stopped:Once(function() link:Disconnect() end)
		end
	end))
end

function GroundFx.start(state: any?): () -> ()
	local a = Instance.new("Attachment")
	a.Name = "AsuraGroundFx"
	a.Parent = Workspace.Terrain -- client-made, so it never replicates
	holder = a
	spent, window = 0, -math.huge
	ActorPose.OnPlantFx = onPlant
	if state then
		for _, entity in state.Entities do watchClips(entity) end
		table.insert(connections, { Disconnect = state:OnEntityAdded(watchClips) } :: any)
	end
	local player = Players.LocalPlayer
	if player then
		if player.Character then task.spawn(watch, player.Character) end
		table.insert(connections, player.CharacterAdded:Connect(watch))
	end
	return function()
		if ActorPose.OnPlantFx == onPlant then ActorPose.OnPlantFx = nil end
		for _, c in connections do c:Disconnect() end
		table.clear(connections)
		table.clear(emitters)
		a:Destroy()
		holder = nil
	end
end

return GroundFx
