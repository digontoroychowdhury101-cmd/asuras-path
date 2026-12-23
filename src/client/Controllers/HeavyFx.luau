--!strict
-- What two weapons' heavies do to a foe, drawn from the server's cues.
-- The Chain Scythe's Distant Snare: its chain snakes out as the wind-up ends (SpellStartup "Pull"), snaps straight while it
-- drags (WeaponEffect "Pull": the foe to the player, or the player to a boss), then goes slack and is reeled in.
-- The Twin Daggers' Airborne Launch (WeaponEffect "Launch"): the ground bursts under the foe, torn dust is dragged up after
-- the body, and it lands in dust again.
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("AsurasPath"):WaitForChild("Shared")
local Assets = require(Shared:WaitForChild("PresentationAssets") :: ModuleScript) :: any
local Prefs = require(Shared:WaitForChild("EffectsPreference") :: ModuleScript) :: any
local Audio = require(script.Parent:WaitForChild("SpatialAudio") :: ModuleScript) :: any
local GroundFx = require(script.Parent:WaitForChild("GroundFx") :: ModuleScript) :: any

local Heavy = {}
Heavy.Throw, Heavy.Wait, Heavy.Drag, Heavy.Reel = 0.16, 0.15, 0.22, 0.34 -- seconds; Wait is for news of a catch to arrive, and the server drags for 0.18
Heavy.Reach, Heavy.Link, Heavy.Max = 15, 0.4, 44 -- studs, studs a link, links
Heavy.Aloft = 0.42 -- seconds a launched foe is off the ground (the server throws it up at 40 studs/s)
local LINK, WEIGHT = Vector3.new(0.09, 0.27, 0.46), Vector3.one * 0.6
local STEEL = Color3.fromRGB(92, 94, 100)
local AWAY = Vector3.new(0, 500, 0)
local SWINGING = { Startup = true, Active = true, Recovery = true }

-- Where the chain is `t` seconds after it left the hand, caught at `caught` (nil: it met nobody). `Out` is how far along the
-- throw the weight is, `Slack` how loose the line hangs (0 straight). Nil once it is home.
function Heavy.at(t: number, caught: number?): { Out: number, Slack: number }?
	local held = if caught then caught + Heavy.Drag else Heavy.Throw + Heavy.Wait
	if t < held then
		if caught and t >= caught then return { Out = 1, Slack = 0 } end
		local u = math.clamp(t / Heavy.Throw, 0, 1)
		return { Out = 1 - (1 - u) ^ 2, Slack = 1 - 0.6 * u }
	end
	local u = (t - held) / Heavy.Reel
	if u >= 1 then return nil end
	return { Out = 1 - u * u, Slack = math.min(1, u * 4) }
end

-- The line's point `u` of the way from the hand to the weight: it sags and snakes by its slack, and is still at both ends.
function Heavy.point(from: Vector3, to: Vector3, u: number, slack: number, t: number): Vector3
	local along = to - from
	local side = along:Cross(Vector3.yAxis)
	side = if side.Magnitude > 0.01 then side.Unit else Vector3.xAxis
	local loose = math.sin(math.pi * u) * slack * math.min(along.Magnitude / 8, 1)
	return from + along * u + side * (loose * 0.7 * math.sin(u * 11 - t * 26)) - Vector3.yAxis * (loose * 1.1)
end

type Line = { Source: any, Target: any?, Began: number, Reach: number?, Caught: number?, Tip: Vector3, Parts: { BasePart }, Folder: Folder }

local function body(entity: any): Vector3?
	local model = entity and entity.Model
	local part = model and model.Parent and (model:FindFirstChild("UpperTorso") or entity.Root)
	return if part then (part :: BasePart).Position else nil
end

local function link(folder: Folder, weight: boolean, at: Vector3): BasePart
	local p = Instance.new("Part")
	if weight then p.Shape = Enum.PartType.Ball end
	p.Size, p.Color, p.Material = if weight then WEIGHT else LINK, STEEL, Enum.Material.Metal
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.CFrame = CFrame.new(at)
	p.Parent = folder
	return p
end

-- Dust the body drags up behind it: thrown down from its hips while it rises, left where it was thrown, lit by the scene.
local function trail(root: BasePart)
	local at = Instance.new("Attachment")
	at.Name, at.Position = "LaunchDust", Vector3.new(0, -1.5, 0)
	local dust = Instance.new("ParticleEmitter")
	dust.Texture = Assets.Textures.Smoke
	dust.Color = ColorSequence.new(Color3.fromRGB(168, 158, 142))
	dust.LightInfluence, dust.LightEmission = 1, 0
	dust.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6, 0.3), NumberSequenceKeypoint.new(0.4, 2.2, 0.9), NumberSequenceKeypoint.new(1, 3.4, 1.2) })
	dust.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.15, 0.35), NumberSequenceKeypoint.new(1, 1) })
	dust.Lifetime, dust.Speed = NumberRange.new(0.35, 0.8), NumberRange.new(2, 9)
	dust.EmissionDirection, dust.SpreadAngle = Enum.NormalId.Bottom, Vector2.new(38, 38)
	dust.Rotation, dust.RotSpeed = NumberRange.new(0, 360), NumberRange.new(-120, 120)
	dust.Drag, dust.Rate = 3, if Prefs.reduced() then 30 else 75
	dust.Parent = at
	at.Parent = root
	task.delay(Heavy.Aloft * 0.5, function() dust.Enabled = false end) -- it rises for half its time aloft
	task.delay(Heavy.Aloft * 0.5 + 0.9, function() at:Destroy() end)
end

local function launched(entity: any)
	local root, model = entity.Root :: BasePart, entity.Model
	local function burst(strength: number)
		if root.Parent then GroundFx.kick(model, root.Position - Vector3.new(0, 2.5, 0), strength) end
	end
	burst(3.2)
	trail(root)
	Audio.at("GithubWhooshHeavy", root.Position, 0.4)
	task.delay(Heavy.Aloft, burst, 2.4)
end

function Heavy.start(state: any): () -> ()
	local path = RaycastParams.new()
	path.FilterType = Enum.RaycastFilterType.Exclude
	local lines: { [number]: Line } = {}
	local function drop(id: number)
		local line = lines[id]
		if line then
			line.Folder:Destroy()
			lines[id] = nil
		end
	end
	local function throw(id: number, began: number): Line?
		local source = state:Get(id)
		local at = body(source)
		if not at then return nil end
		drop(id)
		local folder = Instance.new("Folder")
		folder.Name = "SnareChain"
		folder.Parent = Workspace
		local parts = {}
		for n = 1, Heavy.Max do parts[n] = link(folder, n == 1, at - AWAY) end
		local line: Line = { Source = source, Began = began, Tip = at, Parts = parts, Folder = folder }
		lines[id] = line
		return line
	end
	local offCue = state:OnCue(function(cue: any)
		local data, now = cue.Data, Workspace:GetServerTimeNow()
		if cue.Kind == "SpellStartup" and data.spell == "Pull" and type(data.release) == "number" then
			throw(cue.Source, data.release - Heavy.Throw)
		elseif cue.Kind == "WeaponEffect" and data.effect == "Launch" then
			local struck = state:Get(data.target)
			if body(struck) then launched(struck) end
		elseif cue.Kind == "WeaponEffect" and data.effect == "Pull" then
			local line = lines[cue.Source] or throw(cue.Source, now - Heavy.Throw)
			if line then
				line.Target, line.Caught = state:Get(data.target), math.max(now - line.Began, 0)
				Audio.at("VesperChain", body(line.Target) or line.Tip, 0.6)
			end
		end
	end)
	local stepped = RunService.PreRender:Connect(function()
		local now = Workspace:GetServerTimeNow()
		for id, line in lines do
			local t = now - line.Began
			local source = line.Source
			local chest = body(source)
			local shape = Heavy.at(t, line.Caught)
			local doing = source.Snapshot and source.Snapshot.State
			local struckOut = not line.Caught and t >= 0 and t < Heavy.Throw and doing and not SWINGING[doing]
			if not chest or not shape or struckOut then
				drop(id)
				continue
			end
			if t < 0 then continue end -- still winding up: the links wait out of sight
			local hand = source.Model:FindFirstChild("RightHand") or source.Root
			local from = (hand :: BasePart).Position
			local held = line.Caught and t < line.Caught + Heavy.Drag and body(line.Target)
			if held then
				line.Tip = held
			elseif not line.Caught and not line.Reach then -- as it leaves the hand: it stops at the first body or wall in its way
				local ahead = source.Root.CFrame.LookVector
				path.FilterDescendantsInstances = { source.Model }
				local met = Workspace:Spherecast(chest, 1, ahead * Heavy.Reach, path)
				line.Reach = if met then met.Distance + 1 else Heavy.Reach
				line.Tip = chest + ahead * line.Reach
			end
			local to = from:Lerp(line.Tip, shape.Out)
			local count = math.clamp(math.ceil((to - from).Magnitude / Heavy.Link), 2, Heavy.Max)
			local frames = table.create(Heavy.Max)
			for n = 1, Heavy.Max do -- the weight first, then back link by link to the hand; the spare ones stay out of sight
				local u = 1 - (n - 1) / (count - 1)
				if u < 0 then
					frames[n] = CFrame.new(from - AWAY)
				else
					local at = Heavy.point(from, to, u, shape.Slack, t)
					local ahead = Heavy.point(from, to, u + 0.02, shape.Slack, t)
					local facing = if (ahead - at).Magnitude > 1e-3 then CFrame.lookAt(at, ahead) else CFrame.new(at)
					frames[n] = facing * CFrame.Angles(0, 0, (n % 2) * math.pi / 2) -- links lie crosswise, one to the next
				end
			end
			Workspace:BulkMoveTo(line.Parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
		end
	end)
	return function()
		offCue()
		stepped:Disconnect()
		for id in table.clone(lines) do drop(id) end
	end
end

return Heavy
