--!strict
-- ModuleScript: StarterPlayer/StarterPlayerScripts/AsurasPath/Controllers/AnselmScene
-- Plays Anselm's long change (Shared.AnselmScenes) on this client: the camera's marks, his line, the hush before it, and his sting and
-- second music held back until the fight goes on. His body needs nothing from here: BossAnimations plays both Transform clips on the
-- server's clock. The reflections, the red lake and the beads are LakeLook's and Effects'. The server owns the hold and its length;
-- EncounterHandoffController owns the shot, the closed input and the skip.
local SoundService = game:GetService("SoundService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("AsurasPath").Shared
local Rules = require(Shared:WaitForChild("AnselmScenes")) :: any
local Overworld = require(Shared:WaitForChild("Overworld")) :: any
local Stings = require(Shared:WaitForChild("StingerCues")) :: any
local Audio = require(script.Parent:WaitForChild("SpatialAudio")) :: any
local BossMusic = require(script.Parent:WaitForChild("BossMusic")) :: any
local Effects = require(Shared:WaitForChild("EffectsPreference")) :: any

local Scene = {}
Scene.__index = Scene

local STING, VOICE = "Stinger_Phase_Shen", "Voice_Anselm_Phase"
local HUSH = 40 -- decibels his first music falls as he breaks
local READ = 3 -- seconds the line stands

local function sting()
	Audio.group(Audio.play(STING, SoundService, Stings.Volume, false, 1, "ClipLength"), "Music")
end
Scene.toll = sting -- for a player whose body of him is missing: the cue sounds no sting of its own on a scene

-- nil when this is not his change, or his body is not here.
function Scene.begin(cue: any, state: any, layer: ScreenGui, ui: any): any
	local data = cue.Data or {}
	if data.scene ~= Rules.Change.Id then return nil end
	local entity = state:Get(cue.Source)
	local model, root = entity and entity.Model, entity and entity.Root
	local humanoid = model and model:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid then return nil end
	Audio.preload({ STING, VOICE })
	BossMusic.duck(ui.BossScore, HUSH, Rules.Change.Fight, 0.3)
	local floor = root.Position - Vector3.yAxis * (humanoid.HipHeight + root.Size.Y * 0.5)
	local front = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z).Unit
	local middle = Overworld.shenLake().Arena.Center
	local lens = workspace.CurrentCamera
	local own = state:Own()
	local function behind(at: Vector3): boolean return (at - floor):Dot(front) < 0 end
	local shots = Rules.shots(behind(lens.CFrame.Position), own ~= nil and own.Root ~= nil and behind(own.Root.Position))
	return setmetatable({ Shots = shots, State = state, Source = cue.Source, Root = root, Ui = ui, Layer = layer, Start = tonumber(cue.Time) or workspace:GetServerTimeNow(),
		Court = CFrame.lookAt(floor, floor + front), Lake = CFrame.new(middle.X - floor.X, 0, middle.Z - floor.Z) * CFrame.lookAt(floor, floor + front), Eye = lens.CFrame, Fov = lens.FieldOfView, Still = Effects.motion(1) < 1,
		Said = false, Stung = false, Hidden = {} }, Scene)
end

function Scene.time(self: any): number
	return workspace:GetServerTimeNow() - self.Start
end

-- Where a mark lies in the world: the lens and the point it looks at.
local function place(self: any, mark: any): (Vector3, Vector3, number?)
	local court: CFrame = self.Court
	if mark.Own == "Start" then return self.Eye.Position, self.Eye.Position + self.Eye.LookVector * 20, self.Fov end
	local own = self.State:Own()
	if mark.Own and own and own.Root then
		local at = court.Position + Vector3.yAxis * 5
		local feet = own.Root.Position - Vector3.yAxis * 3
		local away = Vector3.new(feet.X - court.X, 0, feet.Z - court.Z)
		local back = if away.Magnitude > 1 then away.Unit else court.LookVector
		return feet + back * 10 + Vector3.yAxis:Cross(back) * 1.8 + Vector3.yAxis * 6.2, at
	end
	if mark.Lake then court = self.Lake end
	local from, to = mark.From or { 12, 0, 5 }, mark.To or { 0, 0, 5 }
	return court:PointToWorldSpace(Vector3.new(-from[2], from[3], -from[1])), court:PointToWorldSpace(Vector3.new(-to[2], to[3], -to[1]))
end

-- Everybody but Anselm, where the lens stands among them. Whoever was hidden already (PartySafety) stays so afterwards.
local function alone(self: any, on: boolean)
	if on == (#self.Hidden > 0) then return end
	for _, part in self.Hidden do part.LocalTransparencyModifier = 0 end
	self.Hidden = {}
	if not on then return end
	for id, entity in self.State.Entities do
		if id == self.Source or not entity.Model then continue end
		for _, part in entity.Model:GetDescendants() do
			if part:IsA("BasePart") and part.LocalTransparencyModifier < 1 then part.LocalTransparencyModifier = 1; table.insert(self.Hidden, part) end
		end
	end
end

-- One frame of the picture (BossCinematics calls it while the shot is up).
function Scene.frame(self: any, camera: Camera)
	local eye, look, fov, mark = Rules.view(self.Shots, self:time(), function(m)
		local a, b, degrees = place(self, m)
		return { a.X, a.Y, a.Z }, { b.X, b.Y, b.Z }, degrees
	end, self.Still)
	alone(self, mark.Alone == true)
	local at, target = Vector3.new(eye[1], eye[2], eye[3]), Vector3.new(look[1], look[2], look[3])
	camera.CFrame = CFrame.lookAt(at, target)
	camera.Focus = CFrame.new(target)
	camera.FieldOfView = fov
end

local function say(self: any)
	self.Said = true
	if self.Root.Parent then Audio.play(VOICE, self.Root, 1, false, 1, "ClipLength") end
end

local function unword(self: any)
	if self.Label then self.Label:Destroy(); self.Label = nil end
end

-- Each frame of the shot; `score` starts his second music.
function Scene.update(self: any, score: () -> ()): boolean
	local t, change = self:time(), Rules.Change
	if not self.Said and t >= change.Words then
		say(self)
		local label = self.Ui.BannerSub:Clone() -- the game's own letters, at the foot of the picture and large enough for a phone
		label.Name, label.Text, label.TextSize, label.TextColor3 = "AnselmLine", change.Line, 28, Color3.fromRGB(236, 228, 212)
		label.AnchorPoint, label.Position, label.Size = Vector2.new(0.5, 0), UDim2.fromScale(0.5, 0.79), UDim2.new(0.66, 0, 0, 72)
		label.TextWrapped, label.TextTransparency, label.TextStrokeTransparency = true, 0, 0.2
		label.Parent = self.Layer
		self.Label = label
	end
	if t >= change.Words + READ then unword(self) end
	if not self.Stung and t >= change.Fight - (Stings.Lead[STING] or 0) then
		self.Stung = true
		sting()
		score()
	end
	return true
end

-- The shot is over. Cut short, he is heard all the same: his line and the sting come at once.
function Scene.finish(self: any, cut: boolean)
	unword(self)
	alone(self, false)
	BossMusic.duck(self.Ui.BossScore, 0, 0)
	local own = self.State:Own()
	if not cut or not own or not own.Snapshot or own.Snapshot.State == "KO" or not self.Root:IsDescendantOf(workspace) then return end
	if not self.Said then say(self) end
	if not self.Stung then self.Stung = true; sting() end
end

return Scene
