-- Client. _G.ID_Mode = "collect": asset ids of the Snowfields dressing within 400 studs of the refuge, one line "IDS a,b,c".
-- "preload": ContentProvider:PreloadAsync(_G.ID_List) and report the count and time.
local CP = game:GetService("ContentProvider")
if _G.ID_Mode == "preload" then
	-- bare id strings all failed in snc2 (111/111); preload through instances: SpecialMesh for meshes, Decal for images
	local inst = {}
	for _, id in _G.ID_List do
		local kind, v = id:match("^(%a):(.+)$")
		local o = Instance.new(if kind == "m" then "SpecialMesh" else "Decal")
		if kind == "m" then (o :: any).MeshId = v else (o :: any).Texture = v end
		table.insert(inst, o)
	end
	local t0 = os.clock()
	local bad = 0
	CP:PreloadAsync(inst, function(_, status) if status ~= Enum.AssetFetchStatus.Success then bad += 1 end end)
	return string.format("PRELOAD %d ids in %.1f s, %d not Success", #_G.ID_List, os.clock() - t0, bad)
end
local bd = workspace:FindFirstChild("BiomeDressing", true)
local set, n = {}, 0
local function put(v, kind) if type(v) == "string" and v:find("%d") and not set[kind .. ":" .. v] then set[kind .. ":" .. v] = true; n += 1 end end
for _, d in (bd and bd:GetDescendants() or {}) do
	if d:IsA("MeshPart") then
		if (d.Position - Vector3.new(-3454, d.Position.Y, -6461)).Magnitude < 400 then put(d.MeshId, "m"); put(d.TextureID, "t") end
	elseif d:IsA("SurfaceAppearance") and d.Parent:IsA("BasePart") and (d.Parent.Position - Vector3.new(-3454, d.Parent.Position.Y, -6461)).Magnitude < 400 then
		for _, k in { "ColorMap", "NormalMap", "RoughnessMap", "MetalnessMap" } do pcall(function() put(d[k], "t") end) end
	end
end
local o = {}
for k in set do table.insert(o, k) end
return "IDS " .. table.concat(o, ",")
