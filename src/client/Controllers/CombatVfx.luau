--!strict
local Tween = game:GetService("TweenService")
local Debris = game:GetService("Debris")
local Assets = require(game:GetService("ReplicatedStorage").AsurasPath.Shared.PresentationAssets)
local Easing = require(game:GetService("ReplicatedStorage").AsurasPath.Shared.EffectEasing)
local Surfaces = require(script.Parent.CombatSurfaces)
local Comfort = require(game:GetService("ReplicatedStorage").AsurasPath.Shared.EffectsPreference) :: any
local Vfx = {}
Vfx.__index = Vfx
local rng = Random.new()
-- Effekseer speed easing gives embers a sharp attack and a lingering tapered tail.
local taper = Easing.new(10, -20)
local function tapered(size: number): NumberSequence
	local function at(t: number) return NumberSequenceKeypoint.new(t, size * (1 - taper(t))) end
	return NumberSequence.new({ NumberSequenceKeypoint.new(0, size), at(0.2), at(0.5), at(0.8), NumberSequenceKeypoint.new(1, 0) })
end
local emberSize, thrustSize, cinderSize = tapered(0.26), tapered(0.09), tapered(0.55)
function Vfx.new(folder: Folder): any return setmetatable({ Folder = folder, Bursts = {}, Shards = {} }, Vfx) end
local function part(parent: Instance, name: string): Part
	local p = Instance.new("Part")
	p.Name, p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = name, true, false, false, false, false
	p.Transparency, p.Size, p.Parent = 1, Vector3.one * 0.1, parent
	return p
end
-- Every impact carrier shares one budget: past it the oldest still alive is removed first.
local function carrier(self: any, name: string, point: Vector3, direction: Vector3): Part
	while #self.Bursts > 0 and self.Bursts[1].Parent == nil do table.remove(self.Bursts, 1) end
	if #self.Bursts >= Assets.Limits.Bursts then local oldest=table.remove(self.Bursts,1); if oldest then oldest:Destroy() end end
	local p = part(self.Folder, name)
	p.CFrame = CFrame.lookAt(point, point + (if direction.Magnitude > 0.1 then direction.Unit else Vector3.yAxis))
	table.insert(self.Bursts, p); return p
end
function Vfx.ring(self: any, point: Vector3, direction: Vector3, color: Color3, radius: number)
	local p = carrier(self, "DeflectShockwave", point, direction)
	if not Comfort.reduced() and Assets.Textures.GithubWind ~= "" then
		local gui = Instance.new("BillboardGui")
		gui.Name, gui.Adornee, gui.Size, gui.LightInfluence = "EffekseerParryWind", p, UDim2.fromScale(0.3, 0.3), 0
		gui.AlwaysOnTop, gui.Parent = false, p
		local icon = Instance.new("ImageLabel")
		icon.Image, icon.ImageColor3, icon.BackgroundTransparency = Assets.Textures.GithubWind, color, 1
		icon.ImageTransparency, icon.Size, icon.Parent = 0.4, UDim2.fromScale(1, 1), gui
		Tween:Create(gui, TweenInfo.new(0.2), { Size = UDim2.fromScale(radius * 2, radius * 2) }):Play()
		Tween:Create(icon, TweenInfo.new(0.2), { ImageTransparency = 1, Rotation = Comfort.motion(35) }):Play()
	end
	local nodes: {Attachment} = {}
	for i = 1, 20 do
		local angle = (i - 1) * math.pi / 10
		local a = Instance.new("Attachment"); a.Position, a.Parent = Vector3.new(math.cos(angle), math.sin(angle), 0) * 0.12, p
		table.insert(nodes, a)
		Tween:Create(a, TweenInfo.new(0.18), { Position = a.Position * radius / 0.12 }):Play()
	end
	for i, a in nodes do
		local b = Instance.new("Beam")
		b.Attachment0, b.Attachment1, b.FaceCamera = a, nodes[i % #nodes + 1], true
		b.Color, b.LightEmission, b.Width0, b.Width1 = ColorSequence.new(Color3.new(1,1,1), color), 1, 0.09, 0.09
		b.Texture, b.TextureMode, b.TextureSpeed = Assets.Textures.GithubShockwave, Enum.TextureMode.Stretch, 0
		b.Parent = p
		Tween:Create(b, TweenInfo.new(0.2), { Width0 = 0, Width1 = 0 }):Play()
	end
	Debris:AddItem(p, 0.23)
end
-- An attack's real reach (batch 09): a pale 90° arc at chest height around the attacker, drawn when a
-- swing closes without contact so a whiff reads as distance rather than a broken hit.
function Vfx.arc(self: any, center: Vector3, forward: Vector3, radius: number, color: Color3)
	local p = part(self.Folder, "ReachArc")
	local flat = Vector3.new(forward.X, 0, forward.Z)
	p.CFrame = CFrame.lookAt(center, center + (if flat.Magnitude > 0.1 then flat.Unit else Vector3.zAxis))
	local nodes: {Attachment} = {}
	for i = 0, 8 do
		local angle = math.rad(-45 + i * 11.25)
		local a = Instance.new("Attachment"); a.Position, a.Parent = Vector3.new(math.sin(angle), 0, -math.cos(angle)) * radius, p
		table.insert(nodes, a)
	end
	for i = 1, #nodes - 1 do
		local b = Instance.new("Beam")
		b.Attachment0, b.Attachment1, b.FaceCamera, b.Parent = nodes[i], nodes[i + 1], true, p
		b.Color, b.LightEmission, b.Transparency, b.Width0, b.Width1 = ColorSequence.new(color), 0.6, NumberSequence.new(0.35), 0.12, 0.12
		Tween:Create(b, TweenInfo.new(0.35), { Width0 = 0, Width1 = 0 }):Play()
	end
	Debris:AddItem(p, 0.4)
end
function Vfx.burst(self: any, point: Vector3, direction: Vector3, color: Color3, count: number, speed: number, blood: boolean?): Part
	local cinders = blood and Surfaces.bloodless() -- embers for drops: fewer show at once, so each is larger and the hit reads as strongly
	if cinders then blood, color = false, Color3.fromRGB(226, 104, 38) end
	local p = carrier(self, if blood then "FleshImpact" else "BladeEmbers", point, direction)
	local texture = if blood then Assets.Textures.Blood else Assets.Textures.Ember
	if texture ~= "" then
		local e = Instance.new("ParticleEmitter")
		e.Texture, e.Rate = texture, 0
		e.EmissionDirection, e.SpreadAngle = Enum.NormalId.Front, Vector2.new(32, 32)
		e.Lifetime, e.Speed, e.Drag = NumberRange.new(0.1, 0.3), NumberRange.new(speed * 0.6, speed), 3
		e.LightEmission, e.LightInfluence = if blood then 0 else 1, if blood then 1 else 0
		e.Color = ColorSequence.new(if blood then color else Color3.new(1,1,1), color)
		e.Acceleration = Vector3.new(0, -55, 0)
		e.Size = if blood then NumberSequence.new({NumberSequenceKeypoint.new(0, 0.26), NumberSequenceKeypoint.new(1, 0)}) elseif cinders then cinderSize else emberSize
		e.Parent = p; e:Emit(math.clamp(count, 1, 40))
	else
		-- Custom geometric streaks keep feedback available before the texture uploads.
		for _ = 1, math.min(count, 40, Assets.Limits.Shards - #self.Shards) do
			local shard = part(p, "RicochetStreak")
			shard.Transparency, shard.Material, shard.Color = 0, if blood then Enum.Material.SmoothPlastic else Enum.Material.Neon, color
			shard.Size = Vector3.new(0.035, 0.035, if blood then 0.18 else 0.4)
			local velocity = p.CFrame:VectorToWorldSpace(Vector3.new(rng:NextNumber(-0.6,0.6), rng:NextNumber(-0.4,0.8), -1).Unit) * rng:NextNumber(speed*0.6,speed)
			table.insert(self.Shards, { Part = shard, At = point, V = velocity, Life = rng:NextNumber(0.12,0.27), Bounced = false })
		end
	end
	-- No light: a 0.1 s point flash on every hit strobed the floor in combos (EffectsPreference: nothing
	-- changes quicker than MinRamp). The embers carry the impact, as the Jian heavy's contact does.
	Debris:AddItem(p, 0.65); return p
end
-- The Jian heavy's contact: a short unlit spray, never a light, flash or ring; skipped without the ember texture.
local thrustFade = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.72), NumberSequenceKeypoint.new(0.2, 0.54), NumberSequenceKeypoint.new(1, 1) })
local bodyTint = ColorSequence.new(Color3.fromRGB(150, 100, 80), Color3.fromRGB(91, 68, 60))
local metalTint = ColorSequence.new(Color3.fromRGB(170, 143, 99), Color3.fromRGB(105, 86, 59))
function Vfx.thrust(self: any, point: Vector3, direction: Vector3, metal: boolean): Part?
	if Assets.Textures.Ember == "" then return nil end
	local p = carrier(self, "ThrustEmbers", point, direction)
	local e = Instance.new("ParticleEmitter")
	e.Texture, e.Enabled, e.Rate, e.EmissionDirection, e.LockedToPart = Assets.Textures.Ember, false, 0, Enum.NormalId.Front, false
	e.SpreadAngle, e.Drag, e.Acceleration, e.RotSpeed = Vector2.new(15, 15), 4, Vector3.new(0, -18, 0), NumberRange.new(-20, 20)
	e.Speed, e.Lifetime, e.Rotation = (if metal then NumberRange.new(7, 11) else NumberRange.new(5, 8)), NumberRange.new(0.09, 0.16), NumberRange.new(0, 360)
	e.Size, e.Transparency, e.Color, e.LightEmission, e.LightInfluence = thrustSize, thrustFade, (if metal then metalTint else bodyTint), 0, 1
	e.Parent = p; e:Emit(if Comfort.reduced() then 3 elseif metal then 8 else 6)
	Debris:AddItem(p, 0.2); return p
end
function Vfx.Update(self: any, dt: number)
	local params = RaycastParams.new(); params.FilterDescendantsInstances = {self.Folder}; params.RespectCanCollide = true
	for i = #self.Shards, 1, -1 do
		local s = self.Shards[i]; s.Life -= dt
		if s.Life <= 0 or not s.Part.Parent then s.Part:Destroy(); table.remove(self.Shards,i); continue end
		s.V += Vector3.new(0,-55,0)*dt
		local delta = s.V * dt
		local hit = if not s.Bounced then workspace:Raycast(s.At, delta, params) else nil
		if hit then s.At = hit.Position + hit.Normal*0.04; s.V = (s.V-2*s.V:Dot(hit.Normal)*hit.Normal)*0.45; s.Bounced = true else s.At += delta end
		if s.V.Magnitude > 0.01 then s.Part.CFrame = CFrame.lookAt(s.At,s.At+s.V) end
		s.Part.Transparency = math.clamp(1-s.Life/0.13,0,1)
	end
end
function Vfx.blood(self: any, point: Vector3, direction: Vector3, excludes: {Instance})
	self:burst(point,direction,Color3.fromRGB(118,8,17),18,22,true)
	Surfaces.stain(self.Folder,point,direction,excludes)
end
function Vfx.rupture(self: any, point: Vector3, direction: Vector3, excludes: {Instance}?)
	Surfaces.rupture(self.Folder,point,direction,Color3.fromRGB(248,74,36),excludes)
end
function Vfx.Destroy(self: any) Surfaces.clear(); self.Folder:ClearAllChildren(); table.clear(self.Shards); table.clear(self.Bursts) end
return Vfx
