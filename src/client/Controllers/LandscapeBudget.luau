--!strict
-- Client-only landscape cost control. Geometry/physics, prompts and authority stay on the server.
-- Small dressing fades by projected size, while the goddess, sacred canopy, roof silhouettes,
-- cliffs, water and real Atmosphere remain. Only the Sanctuary and Map_* roots are watched, and each
-- frame revisits a slice of the tracked meshes and foliage shadows, so one full pass takes Limits.Period.
local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local Tags = game:GetService("CollectionService")
local Shared = game:GetService("ReplicatedStorage").AsurasPath.Shared
local Effects = require(Shared.EffectsPreference)
local WorldMap = require(Shared.WorldMap)
local Overworld = require(Shared.Overworld) :: any
local Budget = {}
Budget.__index = Budget

type Band = { number } -- { fade start, fade end }

-- Distances are studs from the camera. A band fades its meshes continuously from start to end, so nothing toggles at
-- an edge, and every band starts at 300 studs or more: nothing within 300 studs pops.
local Limits = {
	Period = 0.4, -- seconds for one pass over every tracked mesh and foliage shadow, spread across the frames
	Jump = 120, -- a camera move this long in one frame (portal, respawn, cut) settles every row in that frame
	MapCut = 900, -- meshes beyond this drop out; AsuraKeepFar silhouettes stay outside the lobby, the Sanctuary stays inside it
	-- Kit ornament subs span a whole spire or bay, but their detail is a few studs, so they fade by the role in their name
	-- ("Piece__Role"). Radius roles fade by projected size: Detailed drops crockets beyond ~185 studs and tracery beyond
	-- ~277, where the storm haze already hides both; Balanced (phones) halves those distances.
	Radius = { Crockets = 2, Tracery = 3 } :: { [string]: number },
	Band = {
		Dress = { 300, 360 }, -- gargoyles, a few studs each
		Frost = { 420, 480 }, -- ledge rime, under two pixels wide by then
		Pinnacles = { 600, 680 }, -- parapet spikes hold the skyline to 600 studs
	} :: { [string]: Band },
	LodDetail = { 300, 340 } :: Band, -- `*_Detail` canopy sub-meshes; the mass crown beside each keeps the tree's silhouette
	ArenaLight = { 380, 460 } :: Band, -- arena lights reach 60 studs, so every surface within 300 studs keeps its light
}
Budget.Limits = Limits

local protected = { "Lantern", "Frosted", "Sheltered", "Paper", "WarmLight", "Candle", "Column_", "Roof_", "Beam_" }
local KINDS = { "Parts", "Shadows", "Lights", "Emitters", "Arena" }
local ROOTED = { "Parts", "Lights", "Emitters" } -- rows registered from a watched root

local function position(item: Instance): Vector3?
	local parent = item.Parent
	if parent and parent:IsA("BasePart") then return parent.Position end
	if parent and parent:IsA("Attachment") then return parent.WorldPosition end
	return nil
end

local function keep(part: BasePart): boolean
	if part:GetAttribute("AsuraHeroFoliage") then return true end
	for _, word in protected do if part.Name:find(word, 1, true) then return true end end
	return part.Size.Magnitude > 38
end

local function across(distance: number, band: Band): number
	return math.clamp((distance - band[1]) / (band[2] - band[1]), 0, 1)
end

-- Far silhouette visibility with a 15-stud hysteresis band; the lobby never shows the overworld silhouettes.
function Budget.farShown(distance: number, beyond: number, wasShown: boolean?, lobby: boolean): boolean
	if lobby then return false end
	return distance > beyond + (if wasShown then 0 else 15)
end

local function push(self: any, kind: string, row: any)
	local list = self[kind]
	table.insert(list, row)
	row.Slot = #list
	self.Index[kind][row.Item] = row
end

-- Removes a row in constant time (the last row takes its slot) and gives the instance back its own values.
local function drop(self: any, kind: string, row: any)
	local list = self[kind]
	local last = list[#list]
	list[row.Slot], last.Slot = last, row.Slot
	list[#list] = nil
	self.Index[kind][row.Item] = nil
	local item = row.Item
	if kind == "Parts" then
		if row.Culled then self.Hidden -= 1 end
		if item.Parent then
			item.LocalTransparencyModifier = row.Original
			if row.Culled and item.Transparency == 1 then item.Transparency = row.Base end
		end
	elseif kind == "Shadows" then
		if row.On then self.Casting -= 1 end
		if item.Parent then item.CastShadow = true end
	elseif item.Parent then
		if kind == "Emitters" then item.Rate = row.Rate end
		if kind == "Arena" then item.Brightness = row.Brightness end
		item.Enabled = row.Enabled
	end
end

-- Camera position, quality tier and lobby state for the rows updated this frame.
local function look(self: any, camera: Camera)
	local at = camera.CFrame.Position
	local quality = UserSettings():GetService("UserGameSettings").SavedQualityLevel.Value
	self.Low = (quality > 0 and quality <= 4) or (quality == 0 and UIS.TouchEnabled)
	self.Threshold = if self.Low then 0.028 else 0.013
	self.At = at
	self.Lobby = WorldMap.isLobby(Players.LocalPlayer:GetAttribute("AsuraRegion"), at.X, at.Z)
	self.Away = Overworld.FarArenas == true and Overworld.awayAt(at.X, at.Y, at.Z) ~= nil -- in a far arena nothing of the world shows, its silhouettes included
end

local function updatePart(self: any, row: any)
	local part = row.Item
	local distance = (part.Position - self.At).Magnitude
	local fade = 0
	if not row.Keep then
		fade = math.clamp((distance * self.Threshold / math.max(row.Radius, 0.1) - 0.85) / 0.35, 0, 1)
		if row.Band then fade = math.max(fade, across(distance, row.Band)) end
	end
	-- Underground campaign meshes cannot contribute to a cloud-top vista, and outside the lobby the camera is over the
	-- overworld, 1,600+ studs from the sky island. The 900-stud radius preloads their visual state long before a portal
	-- arrival and follows the camera for shots.
	if distance > Limits.MapCut and (self.Away or if row.Sanctuary then not (self.Lobby or row.KeepFar) else self.Lobby or not row.KeepFar) then
		fade = 1
	end
	local value = math.max(row.Original, fade)
	if part.LocalTransparencyModifier ~= value then part.LocalTransparencyModifier = value end
	-- The modifier only hides: the renderer still draws the mesh. Transparency 1 drops it from the frame.
	-- shortcut: a server write of Transparency 1 while culled is undone on return; track writes if a hidden mesh reappears.
	local cull = fade >= 1
	if cull ~= (row.Culled == true) then
		if cull then
			row.Base, row.Culled = part.Transparency, true
			part.Transparency = 1
			self.Hidden += 1
		else
			if part.Transparency == 1 then part.Transparency = row.Base end
			row.Culled = false
			self.Hidden -= 1
		end
	end
end

local function updateShadow(self: any, row: any)
	local part = row.Item
	local on = false
	if part:IsDescendantOf(workspace) then
		local range = row.Range * (if self.Low then 0.6 else 1)
		-- Hysteresis prevents tiny wind movement or a hovering camera from toggling a boundary.
		on = (part.Position - self.At).Magnitude < range + (if part.CastShadow then 6 else -6)
		if part.CastShadow ~= on then part.CastShadow = on end
	end
	if on ~= (row.On == true) then self.Casting += if on then 1 else -1 end
	row.On = on
end

-- Revisits `count` rows from where the last frame stopped; a row whose instance has left the world is dropped.
local function sweep(self: any, kind: string, update: (any, any) -> (), count: number)
	local list = self[kind]
	local i = self.Cursor[kind]
	for _ = 1, count do
		if #list == 0 then break end
		if i > #list then i = 1 end
		local row = list[i]
		if row.Item.Parent then
			update(self, row)
			i += 1
		else
			drop(self, kind, row)
		end
	end
	self.Cursor[kind] = i
end

-- Far silhouettes, Sanctuary lights and emitters and arena lights are few: all of them each pass, then the counters.
local function settleFew(self: any)
	local at, lobby = self.At, self.Lobby
	for model, row in self.Far do
		if not model.Parent then self.Far[model] = nil; continue end
		local shown = Budget.farShown((row.Center - at).Magnitude, row.Beyond, row.Shown, lobby or self.Away == true)
		if row.Shown ~= shown then
			row.Shown = shown
			for _, p in row.Parts do
				if p.Part.Parent then p.Part.LocalTransparencyModifier = if shown then p.Original else math.max(p.Original, 1) end
			end
		end
	end
	local active, particles = 0, 0
	local range = if self.Low then 64 else 110
	for i = #self.Lights, 1, -1 do
		local row = self.Lights[i]; local light = row.Item
		if not light.Parent then drop(self, "Lights", row); continue end
		local pos = position(light)
		local enabled = row.Enabled and pos ~= nil and (pos - at).Magnitude < range
		if light.Enabled ~= enabled then light.Enabled = enabled end
		if enabled then active += 1 end
	end
	for i = #self.Emitters, 1, -1 do
		local row = self.Emitters[i]; local emitter = row.Item
		if not emitter.Parent then drop(self, "Emitters", row); continue end
		local pos = position(emitter)
		local rangeLimit = if row.Cloud then 2800 else 240
		local enabled = row.Enabled and pos ~= nil and (pos - at).Magnitude < rangeLimit
		local density = if row.Cloud then (if self.Low then 0.55 else 1) else Effects.decor(false) * (if self.Low then 0.5 else 1)
		local rate = row.Rate * density
		if emitter.Rate ~= rate then emitter.Rate = rate end
		if emitter.Enabled ~= enabled then emitter.Enabled = enabled end
		if enabled then particles += rate * emitter.Lifetime.Max end
	end
	-- Arena lights dim across their band and switch off past it.
	for i = #self.Arena, 1, -1 do
		local row = self.Arena[i]; local light = row.Item
		if not light.Parent then drop(self, "Arena", row); continue end
		local pos = position(light)
		local fade = if pos then across((pos - at).Magnitude, Limits.ArenaLight) else 1
		local brightness = row.Brightness * (1 - fade)
		-- A light a felled court has doused (CourtAftermath.DousedAttribute, set by that client) stays off.
		local enabled = row.Enabled and fade < 1 and light:GetAttribute("AsuraDoused") ~= true
		if math.abs(light.Brightness - brightness) > 1e-3 then light.Brightness = brightness end
		if light.Enabled ~= enabled then light.Enabled = enabled end
		if enabled then active += 1 end
	end
	local player = Players.LocalPlayer
	player:SetAttribute("LandscapeTier", if self.Low then "Balanced" else "Detailed")
	player:SetAttribute("LandscapeHiddenMeshes", self.Hidden)
	player:SetAttribute("LandscapeFoliageShadows", self.Casting)
	player:SetAttribute("LandscapeActiveLights", active)
	player:SetAttribute("LandscapeParticleCeiling", particles)
	-- Rows tracked, and the slowest frame of this budget's own work since the last publish (ms), for profiling it.
	player:SetAttribute("LandscapeTracked", #self.Parts + #self.Shadows)
	player:SetAttribute("LandscapePeakMs", math.floor(self.Peak * 100 + 0.5) / 100)
	self.Peak = 0
end

function Budget.new(): any
	local self = setmetatable({ Parts = {}, Shadows = {}, Lights = {}, Emitters = {}, Arena = {}, Far = {},
		Index = { Parts = {}, Shadows = {}, Lights = {}, Emitters = {}, Arena = {} }, Cursor = { Parts = 1, Shadows = 1 },
		Roots = {}, Links = {}, Hidden = 0, Casting = 0, Time = 0, Peak = 0, Alive = true }, Budget) :: any
	local function register(item: Instance, root: Instance)
		local sanctuary = root.Name == "Sanctuary"
		if item:IsA("BasePart") then
			-- Collision/query surfaces keep their visibility; decorative mesh siblings carry the art.
			if not item.Anchored or self.Index.Parts[item] or not (item:IsA("MeshPart") or item:GetAttribute("AsuraMicroDetail")) then return end
			local keepFar = false -- AsuraKeepFar on the part or an ancestor: a castle silhouette (spires, glass) read across the valley
			local node: Instance? = item
			while node and node ~= root do
				if node:GetAttribute("AsuraKeepFar") == true then keepFar = true; break end
				node = node.Parent
			end
			local role = string.match(item.Name, "__(%a+)") or ""
			local radius = Limits.Radius[role]
			local band = Limits.Band[role] or (if item:GetAttribute("LodDetail") == true then Limits.LodDetail else nil)
			local kept = keepFar
			if band then
				kept = kept or item:GetAttribute("AsuraHeroFoliage") == true
			elseif not radius then
				kept = kept or keep(item)
			end
			push(self, "Parts", { Item = item, Root = root, Original = item.LocalTransparencyModifier, Keep = kept, KeepFar = keepFar,
				Radius = radius or item.Size.Magnitude * 0.5, Band = band, Sanctuary = sanctuary })
		elseif sanctuary and item:IsA("PointLight") then
			if not self.Index.Lights[item] then push(self, "Lights", { Item = item, Root = root, Enabled = item.Enabled }) end
		elseif sanctuary and item:IsA("ParticleEmitter") then
			if not self.Index.Emitters[item] then
				push(self, "Emitters", { Item = item, Root = root, Rate = item.Rate, Enabled = item.Enabled,
					Cloud = item.Name:find("Cloud", 1, true) ~= nil })
			end
		end
	end
	local function release(item: Instance)
		for _, kind in ROOTED do
			local row = self.Index[kind][item]
			if row then drop(self, kind, row) end
		end
	end
	-- Characters, effects and projectiles land elsewhere in the workspace and never reach these handlers.
	local function watch(root: Instance)
		if self.Roots[root] or (root.Name ~= "Sanctuary" and not root.Name:match("^Map_")) then return end
		self.Roots[root] = {
			root.DescendantAdded:Connect(function(item) register(item, root) end),
			root.DescendantRemoving:Connect(release),
		}
		for _, item in root:GetDescendants() do register(item, root) end
	end
	local function unwatch(root: Instance)
		local links = self.Roots[root]
		if not links then return end
		self.Roots[root] = nil
		for _, link in links do link:Disconnect() end
		for _, kind in ROOTED do
			local list = self[kind]
			for i = #list, 1, -1 do
				if list[i].Root == root then drop(self, kind, list[i]) end
			end
		end
	end
	for _, child in workspace:GetChildren() do watch(child) end
	table.insert(self.Links, workspace.ChildAdded:Connect(watch))
	table.insert(self.Links, workspace.ChildRemoved:Connect(unwatch))
	if Tags then
		-- Tagged foliage that casts loses its shadow beyond AsuraShadowDistance. Slice and biome dressing arrives with the
		-- server's size rule applied (ground cover casts none) and stays as built; other tagged foliage is built casting.
		local function shadow(part: Instance)
			if not part:IsA("BasePart") or self.Index.Shadows[part] then return end
			local dressing = part:GetAttribute("SliceSub") ~= nil or part:GetAttribute("BiomeSub") ~= nil
			if dressing and not part.CastShadow then return end
			push(self, "Shadows", { Item = part, Range = part:GetAttribute("AsuraShadowDistance") or 80 })
		end
		for _, part in Tags:GetTagged("AsuraFoliageShadow") do shadow(part) end
		table.insert(self.Links, Tags:GetInstanceAddedSignal("AsuraFoliageShadow"):Connect(shadow))
		table.insert(self.Links, Tags:GetInstanceRemovedSignal("AsuraFoliageShadow"):Connect(function(part)
			local row = self.Index.Shadows[part]
			if row then drop(self, "Shadows", row) end
		end))
		-- Arena fill and brazier lights live in AsuraArenaLighting, outside the watched roots. The server sets their
		-- brightness once when it builds the arena.
		local function arena(light: Instance)
			if not light:IsA("Light") or self.Index.Arena[light] then return end
			push(self, "Arena", { Item = light, Brightness = light.Brightness, Enabled = light.Enabled })
		end
		for _, tag in { "AsuraArenaLight", "AsuraArenaFill" } do
			for _, light in Tags:GetTagged(tag) do arena(light) end
			table.insert(self.Links, Tags:GetInstanceAddedSignal(tag):Connect(arena))
			table.insert(self.Links, Tags:GetInstanceRemovedSignal(tag):Connect(function(light)
				local row = self.Index.Arena[light]
				if row then drop(self, "Arena", row) end
			end))
		end
	end
	if Tags then
		-- "<Id>_Far" silhouettes overlap the detailed landmark: shown only beyond FarBeyond studs.
		-- The model stays parented (Persistent streaming); only LocalTransparencyModifier changes.
		local function farAdd(model: Instance)
			if not model:IsA("Model") or self.Far[model] then return end
			local parts = {}
			for _, d in model:GetDescendants() do
				if d:IsA("BasePart") then table.insert(parts, { Part = d, Original = d.LocalTransparencyModifier }) end
			end
			self.Far[model] = { Parts = parts, Center = model:GetPivot().Position,
				Beyond = model:GetAttribute("FarBeyond") or 700, Shown = nil }
		end
		self.FarRestore = function(model: Instance)
			local row = self.Far[model]
			if not row then return end
			for _, p in row.Parts do if p.Part.Parent then p.Part.LocalTransparencyModifier = p.Original end end
			self.Far[model] = nil
		end
		for _, model in Tags:GetTagged("OverworldLandmarkFar") do farAdd(model) end
		table.insert(self.Links, Tags:GetInstanceAddedSignal("OverworldLandmarkFar"):Connect(farAdd))
		table.insert(self.Links, Tags:GetInstanceRemovedSignal("OverworldLandmarkFar"):Connect(self.FarRestore))
	end
	table.insert(self.Links, RunService.Heartbeat:Connect(function(dt) self:Step(dt) end))
	self:Refresh()
	return self
end

-- One frame: a slice of the meshes and foliage shadows, the short lists and counters once per Period, and every row
-- at once when the camera jumps or crosses into or out of the lobby.
function Budget.Step(self: any, dt: number)
	local camera = workspace.CurrentCamera
	if not camera or not self.Alive then return end
	local started = os.clock()
	local at = camera.CFrame.Position
	local lobby = WorldMap.isLobby(Players.LocalPlayer:GetAttribute("AsuraRegion"), at.X, at.Z)
	if self.At == nil or (at - self.At).Magnitude > Limits.Jump or lobby ~= self.Lobby then
		self:Refresh()
	else
		self.At = at
		local share = math.min(dt, Limits.Period) / Limits.Period
		sweep(self, "Parts", updatePart, math.ceil(#self.Parts * share))
		sweep(self, "Shadows", updateShadow, math.ceil(#self.Shadows * share))
		self.Time += dt
		if self.Time >= Limits.Period then
			self.Time = 0
			look(self, camera)
			settleFew(self)
		end
	end
	self.Peak = math.max(self.Peak, (os.clock() - started) * 1000)
end

-- Every row in one pass.
function Budget.Refresh(self: any)
	local camera = workspace.CurrentCamera
	if not camera or not self.Alive then return end
	look(self, camera)
	for i = #self.Shadows, 1, -1 do
		local row = self.Shadows[i]
		if row.Item.Parent then updateShadow(self, row) else drop(self, "Shadows", row) end
	end
	for i = #self.Parts, 1, -1 do
		local row = self.Parts[i]
		if row.Item.Parent then updatePart(self, row) else drop(self, "Parts", row) end
	end
	self.Cursor.Parts, self.Cursor.Shadows, self.Time = 1, 1, 0
	settleFew(self)
end

function Budget.Destroy(self: any)
	self.Alive = false
	for _, link in self.Links do link:Disconnect() end
	for _, links in self.Roots do for _, link in links do link:Disconnect() end end
	if self.FarRestore then for model in self.Far do self.FarRestore(model) end end
	for _, kind in KINDS do
		local list = self[kind]
		for i = #list, 1, -1 do drop(self, kind, list[i]) end
	end
	table.clear(self.Links); table.clear(self.Roots)
end
return Budget
