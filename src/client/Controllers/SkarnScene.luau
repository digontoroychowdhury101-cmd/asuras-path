--!strict
-- ModuleScript: StarterPlayer/StarterPlayerScripts/AsurasPath/Controllers/SkarnScene
-- Plays Skarn's arrival (Shared.SkarnArrival) on this client: his clip on his own body, the camera's cuts, a moment of black
-- at the start, and his sting and score held back until the roar. The server owns the hold and its length; nothing here
-- decides a hit. EncounterHandoffController owns the shot, the closed input and the skip.
local Players = game:GetService("Players")
local SoundService = game:GetService("SoundService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("AsurasPath").Shared
local Rules = require(Shared:WaitForChild("SkarnArrival")) :: any
local Stings = require(Shared:WaitForChild("StingerCues")) :: any
local Anim = require(script.Parent:WaitForChild("BossAnimations")) :: any
local Audio = require(script.Parent:WaitForChild("SpatialAudio")) :: any
local Effects = require(Shared:WaitForChild("EffectsPreference")) :: any

local Scene = {}
Scene.__index = Scene

local DRIFT = 0.12 -- seconds the clip may stray from the camera's clock (a clip still loading) before it is put right
local PATIENCE = 1.6 -- seconds the dark waits for a clip still on its way; without it by then the scene is off
local SHAKE = 0.5 -- studs the lens jumps as he lands
local STING = "Stinger_Intro_Wyrm"
local LATEST = 3 -- seconds a cue may come late and the scene still catches up with the server

local function sting()
	Audio.group(Audio.play(STING, SoundService, Stings.Volume, false, 1, "ClipLength"), "Music")
end
Scene.toll = sting -- for a player whose body or clip of him is missing: the cue sounds no sting of its own on an arrival

-- Fetches his clip while he still sleeps: a first play loads for up to a second, and the scene is told of only as it begins. Once a second.
local warmed, looked = false, 0
function Scene.warm(state: any)
	if warmed or os.clock() - looked < 1 or not Rules.on() then return end
	looked = os.clock()
	for _, entity in state.Entities do
		local model = entity.Model
		local id = model and model:GetAttribute("AsuraBossAwaiting") == true and model:GetAttribute("AsuraBossAnimation_" .. Rules.Key)
		if type(id) == "string" then
			warmed = true
			local clip = Instance.new("Animation")
			clip.AnimationId = id
			task.spawn(function()
				local got = false
				pcall(function()
					game:GetService("ContentProvider"):PreloadAsync({ clip }, function(_, status) got = status == Enum.AssetFetchStatus.Success end)
				end)
				warmed = got -- not fetched: tried again
				clip:Destroy()
			end)
			return
		end
	end
end

-- nil when this is not his arrival, or his body or his clip is not here to play it.
function Scene.begin(cue: any, state: any, layer: ScreenGui): any
	local data = cue.Data or {}
	if data.boss ~= Rules.Boss or type(data.arrival) ~= "number" then return nil end
	local entity = state:Get(cue.Source)
	local model, root = entity and entity.Model, entity and entity.Root
	local humanoid = model and model:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid then return nil end
	local track = Anim.present(model, Rules.Action, data.arrival, "Action4")
	if not track then return nil end
	-- the cue took a moment to come: his roar falls at the server's time for it, the same instant on every screen
	local late = if type(data.roar) == "number" then math.clamp(workspace:GetServerTimeNow() - (data.roar - Rules.Times.Roar + data.arrival), 0, LATEST) else 0
	local dark = Instance.new("Frame")
	dark.Name, dark.Size, dark.BackgroundColor3, dark.BorderSizePixel, dark.ZIndex = "Dark", UDim2.fromScale(1, 1), Color3.new(), 0, -1
	dark.Parent = layer
	Audio.preload({ STING, "Skarn_Roar" })
	-- his court: the floor under his root, his right hand and his front
	local floor = root.Position - Vector3.yAxis * (humanoid.HipHeight + root.Size.Y * 0.5)
	local front = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z).Unit
	return setmetatable({ State = state, Model = model, Track = track, Dark = dark, From = data.arrival, Start = os.clock() - late, Stung = false,
		Court = CFrame.lookAt(floor, floor + front), Still = Effects.motion(1) < 1 }, Scene)
end

function Scene.time(self: any): number
	return self.From + os.clock() - self.Start
end

-- One frame of the picture (BossCinematics calls it while the shot is up).
function Scene.frame(self: any, camera: Camera)
	local t = self:time()
	local cut, at, look = Rules.view(t, self.Still)
	local court: CFrame = self.Court
	local eye: Vector3
	local own = self.State:Own()
	if cut.Player and own and own.Root then
		local feet = own.Root.Position - Vector3.yAxis * 3
		local away = Vector3.new(feet.X - court.X, 0, feet.Z - court.Z)
		local back = if away.Magnitude > 1 then away.Unit else court.LookVector
		eye = feet + back * at[3] + back:Cross(Vector3.yAxis) * at[1] + Vector3.yAxis * at[2]
	else
		eye = court:PointToWorldSpace(Vector3.new(at[1], at[2], -at[3]))
	end
	local since = t - Rules.Times.Land - 0.08 -- his hind feet are down
	if since > 0 and since < 0.6 then
		eye += Vector3.yAxis * Effects.motion(SHAKE) * math.sin(since * 48) * math.exp(-since * 9)
	end
	local target = court:PointToWorldSpace(Vector3.new(look[1], look[2], -look[3]))
	camera.CFrame = CFrame.lookAt(eye, target)
	camera.Focus = CFrame.new(target)
	camera.FieldOfView = cut.Fov
end

function Scene.sting(self: any)
	if self.Stung then return end
	self.Stung = true
	sting()
end

-- Each frame of the shot; `score` starts his music. False: his clip never came, so there is nothing to watch.
function Scene.update(self: any, score: () -> ()): boolean
	local t = self:time()
	local since = t - self.From
	local track = self.Track
	if track.Length <= 0 then
		self.Lit = nil
		return since < PATIENCE
	end
	self.Lit = self.Lit or math.max(since, Rules.Dark) -- the dark lifts once he lies there, never on a body without its clip
	if self.Dark.Parent then
		self.Dark.BackgroundTransparency = math.clamp((since - self.Lit) / 0.4, 0, 1)
		if since > self.Lit + 0.4 then self.Dark:Destroy() end
	end
	if track.IsPlaying and track.Length > 0 and math.abs(track.TimePosition - t) > DRIFT and t < track.Length - 0.1 then track.TimePosition = t end
	if not self.Stung and t >= Rules.Times.Roar - (Stings.Lead[STING] or 0) then
		self:sting()
		score()
	end
	return true
end

-- The shot is over. Cut short, he is simply awake: the rest of the clip is dropped and he stands in his idle.
function Scene.finish(self: any, cut: boolean)
	self.Dark:Destroy()
	local own = self.State:Own()
	if cut and own and own.Snapshot and own.Snapshot.State ~= "KO" then self:sting() end -- skipped: the ordinary entrance's sting, now
	if cut and self.Model.Parent and self.Track.IsPlaying then Anim.play(self.Model, "Idle") end
end

return Scene
