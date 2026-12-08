--!strict
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local Biome = require("../src/shared/BiomeDressing")
local Slice = require("../src/shared/SliceDressing")

local CFrame, Instance, Vector3 = roblox.CFrame, roblox.Instance, roblox.Vector3
local CollectionService = {
	AddTag = function(_, instance, tag) instance:AddTag(tag) end,
}
local shared = { Shared = { BiomeDressing = "BiomeDressing", SliceDressing = "SliceDressing" } }
local services = {
	CollectionService = CollectionService,
	ReplicatedStorage = { WaitForChild = function() return shared end },
}
local modules = { BiomeDressing = Biome, SliceDressing = Slice }
local service = luau.load(fs.readFile("src/server/Services/BiomeDressingService.luau"), {
	environment = {
		game = { GetService = function(_, name) return services[name] end },
		Instance = Instance,
		CFrame = CFrame,
		Vector3 = Vector3,
		Color3 = roblox.Color3,
		Enum = roblox.Enum,
		script = { Parent = { WaitForChild = function(_, name) return name end } },
		require = function(name) return modules[name] or {} end,
	},
})()

local passed, failed = 0, 0
local function check(name: string, condition: boolean)
	if condition then
		passed += 1
	else
		failed += 1
		print("FAIL " .. name)
	end
end

local frame = CFrame.new(20, 80, -12) * CFrame.Angles(0, math.pi / 2, 0)
for _, fixture in {
	{ BellId = "GreatBell", SoundKey = "VesperBellGreat", ClassName = "Part" },
	{ BellId = "MourningBell", SoundKey = "Bell", ClassName = "MeshPart" },
} do
	local id = fixture.BellId
	local pieceId = "Frost_Ossuary" .. id
	local model = Instance.new("Model")
	model.WorldPivot = frame
	local fittings = Instance.new("Model", model)
	local crown = Instance.new(fixture.ClassName, fittings)
	crown.Name = "Bell"
	crown.Size = Vector3.new(2, 2, 2)
	crown.CFrame = frame * CFrame.new(0, 5, 0)
	crown.Anchored = true
	local body = Instance.new(fixture.ClassName, model)
	body.Name = "Bell"
	body.Size = Vector3.new(6, 8, 4)
	body.CFrame = frame
	body.Anchored = true
	local box, size = model:GetBoundingBox()
	local expectedHinge = box.Position + box.UpVector * (size.Y / 2)

	service.wireOssuaryBell(model, pieceId)

	check(id .. " tag", model:HasTag("OssuaryBell"))
	check(id .. " BellId", model:GetAttribute("BellId") == id)
	check(id .. " SoundKey", model:GetAttribute("SoundKey") == fixture.SoundKey)
	local prompt = model:GetAttribute("PromptPart")
	check(id .. " prompt names the largest part uniquely", prompt == "Bell_" .. id and crown.Name == "Bell")
	check(id .. " prompt resolves to a BasePart", model:FindFirstChild(prompt, true) == body and body:IsA("BasePart"))
	local swing = model:FindFirstChild("Swing")
	check(id .. " has a Swing Model", swing ~= nil and swing:IsA("Model"))
	if swing and swing:IsA("Model") then
		check(id .. " Swing contains all parts", crown.Parent == swing and body.Parent == swing)
		check(id .. " parts stay anchored and in place", crown.Anchored and body.Anchored
			and (crown.Position - (frame * CFrame.new(0, 5, 0)).Position).Magnitude < 0.01
			and (body.Position - frame.Position).Magnitude < 0.01)
		local hinge = swing:GetPivot()
		check(id .. " hinge is at the box top centre", (hinge.Position - expectedHinge).Magnitude < 0.01)
		check(id .. " hinge keeps the model orientation", (hinge.RightVector - frame.RightVector).Magnitude < 0.01
			and (hinge.UpVector - frame.UpVector).Magnitude < 0.01)
	end

	local anchor = model:FindFirstChild("BellPromptAnchor")
	if id == "MourningBell" then -- its prompt waits at chest height a stud past the porch mouth, still while the bell swings
		check(id .. " PromptAnchor names a part on the model", model:GetAttribute("PromptAnchor") == "BellPromptAnchor"
			and anchor ~= nil and anchor:IsA("BasePart") and anchor.Parent == model)
		if anchor and anchor:IsA("BasePart") then
			check(id .. " anchor sits 4.5 below the lip and 5 out of the porch", (anchor.Position - (frame * CFrame.new(0, -4.5, -5)).Position).Magnitude < 0.01)
			check(id .. " anchor neither collides nor shows", anchor.Anchored and not anchor.CanCollide and not anchor.CanQuery and anchor.Transparency == 1)
		end
	else
		check(id .. " keeps its prompt on the bell", anchor == nil and model:GetAttribute("PromptAnchor") == nil)
	end

	local built = service.Build.Piece({ Id = "Ossuary_" .. id, Piece = pieceId, X = 20, Z = -12,
		Sink = 0, Scale = 1, Yaw = 90, Class = "Landmark", Tier = "Hero" }, 80)
	local builtSwing = built:FindFirstChild("Swing")
	check(id .. " placeholder build returns a tagged model", built:IsA("Model") and built:HasTag("OssuaryBell"))
	check(id .. " placeholder part is under Swing", builtSwing ~= nil and builtSwing:IsA("Model")
		and builtSwing:FindFirstChildWhichIsA("BasePart") ~= nil)
	if id == "MourningBell" then -- yaw 90 faces the porch west, so the anchor stands 5 west of the bell at x 20
		local builtAnchor = built:FindFirstChild("BellPromptAnchor")
		check(id .. " placed anchor faces out of the porch", builtAnchor ~= nil and builtAnchor:IsA("BasePart")
			and math.abs(builtAnchor.Position.X - 15) < 0.01 and math.abs(builtAnchor.Position.Z + 12) < 0.01 and math.abs(builtAnchor.Position.Y - 75.5) < 0.01)
	end
end

print(string.format("test_ossuary_bell_wiring: %d passed, %d failed", passed, failed))
if failed > 0 then error("Ossuary bell wiring failed") end
