-- Usage: in Play on the client (execute_luau Client), after OpeningFlow DONE and WorldBuilt WORLD_BUILT, with the player standing at
--   the start (Gateway Glade spawn, about -2200, -1440). Read-only; returns one line: "CENSUS {json}". Same call before and after a
--   forest change gives the comparison. _G.QA_CensusCentre = Vector3 overrides the centre; distances are horizontal (XZ).
-- Counts what the client holds (what streamed in), by distance band and by kind (the two top folders under Workspace); per-view
-- triangles and draw calls come from SceneAnalysisService looking N/E/S/W from eye height (shadow pass listed apart).
local HttpService = game:GetService("HttpService")
local Stats = game:GetService("Stats")
local centre: Vector3 = _G.QA_CensusCentre or Vector3.new(-2200, 0, -1440)
local BANDS = { 128, 256, 512 }

local function band(p: Vector3): number?
	local d = Vector2.new(p.X - centre.X, p.Z - centre.Z).Magnitude
	for i, r in BANDS do
		if d <= r then return i end
	end
	return nil
end
local function kindOf(inst: Instance): string
	local a, b = inst, nil
	while a.Parent and a.Parent ~= workspace do b, a = a, a.Parent end
	return if b and b ~= inst then a.Name .. "/" .. b.Name else a.Name
end

local rows = {}
for i in BANDS do
	rows[i] = { parts = 0, meshParts = 0, unions = 0, shadow = 0, transparent = 0, surfaceAppearance = 0, decals = 0, particles = 0, lights = 0, beams = 0, instances = 0 }
end
local kinds: { [string]: { number } } = {} -- kind -> { parts within 512, shadow casters, transparent }
local total = 0
for _, d in workspace:GetDescendants() do
	total += 1
	local p: Vector3? = nil
	if d:IsA("BasePart") then
		p = d.Position
	elseif d.Parent and d.Parent:IsA("BasePart") then
		p = (d.Parent :: BasePart).Position
	elseif d.Parent and d.Parent:IsA("Attachment") and d.Parent.Parent and d.Parent.Parent:IsA("BasePart") then
		p = (d.Parent.Parent :: BasePart).Position
	end
	local i = p and band(p)
	if i then
		for j = i, #BANDS do -- bands are cumulative: band 3 holds everything within 512
			local r = rows[j]
			r.instances += 1
			if d:IsA("BasePart") then
				r.parts += 1
				if d:IsA("MeshPart") then r.meshParts += 1 elseif d:IsA("UnionOperation") then r.unions += 1 end
				if d.CastShadow and d.Transparency < 1 then r.shadow += 1 end
				if d.Transparency > 0 and d.Transparency < 1 then r.transparent += 1 end
			elseif d:IsA("SurfaceAppearance") then r.surfaceAppearance += 1
			elseif d:IsA("Decal") then r.decals += 1
			elseif d:IsA("ParticleEmitter") then r.particles += 1
			elseif d:IsA("Light") then r.lights += 1
			elseif d:IsA("Beam") then r.beams += 1 end
		end
		if d:IsA("BasePart") then
			local k = kindOf(d)
			local e = kinds[k] or { 0, 0, 0 }
			e[1] += 1
			if d.CastShadow and d.Transparency < 1 then e[2] += 1 end
			if d.Transparency > 0 and d.Transparency < 1 then e[3] += 1 end
			kinds[k] = e
		end
	end
end
local top = {}
for k, e in kinds do table.insert(top, { kind = k, parts = e[1], shadow = e[2], transparent = e[3] }) end
table.sort(top, function(a, b) return a.parts > b.parts end)
local kindRows = {}
for i = 1, math.min(15, #top) do kindRows[i] = top[i] end

-- Per-view triangles and draw calls from eye height at the centre (needs Studio drawn on screen; zeros mean it was not).
local views = {}
local ok, sas = pcall(function() return game:GetService("SceneAnalysisService") end)
local camera = workspace.CurrentCamera
if ok and sas and camera then
	local hit = workspace:Raycast(centre + Vector3.new(0, 2000, 0), Vector3.new(0, -4000, 0))
	local eye = (if hit then hit.Position else centre) + Vector3.new(0, 6, 0)
	local was = camera.CameraType
	camera.CameraType = Enum.CameraType.Scriptable
	for _, dir in { { "N", 0, -1 }, { "E", 1, 0 }, { "S", 0, 1 }, { "W", -1, 0 } } do
		camera.CFrame = CFrame.lookAt(eye, eye + Vector3.new(dir[2], 0, dir[3]))
		task.wait(1)
		local okT, tri = pcall(function() return sas:GetTriangleCompositionAsync() end)
		if okT and tri then
			local passes = {}
			for _, c in tri.Children or {} do passes[c.Name] = { c.Sizes.Triangles, c.Sizes.Drawcalls } end
			table.insert(views, { dir = dir[1], tris = tri.Sizes.Triangles, calls = tri.Sizes.Drawcalls, passes = passes })
		end
	end
	camera.CameraType = was
end

local mem = {}
for _, tag in { "GraphicsTexture", "GraphicsMeshParts", "GraphicsParts", "GraphicsTerrain", "GraphicsParticles", "PhysicsParts", "Instances" } do
	local okM, v = pcall(function() return Stats:GetMemoryUsageMbForTag(Enum.DeveloperMemoryTag[tag]) end)
	mem[tag] = if okM then math.floor(v) else nil
end
return "CENSUS " .. HttpService:JSONEncode({
	t = math.floor(workspace.DistributedGameTime), centre = { centre.X, centre.Z }, clientInstances = total,
	streaming = workspace.StreamingEnabled, bands = { ["128"] = rows[1], ["256"] = rows[2], ["512"] = rows[3] },
	kinds512 = kindRows, views = views, memMB = mem,
	scene = { tris = Stats.SceneTriangleCount, calls = Stats.SceneDrawcallCount },
})
