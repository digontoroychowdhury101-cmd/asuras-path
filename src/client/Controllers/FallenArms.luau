--!strict
-- ModuleScript: StarterPlayer/StarterPlayerScripts/AsurasPath/Controllers/FallenArms
-- What a fallen player held. His hands catch him, and with the weapon still in them its blade went 2 to 6 studs into the
-- ground: he lets go as they come down, and it settles flat beside him. Looks only, on each client; the body that wakes
-- is a new one with its weapon in hand.
local Workspace = game:GetService("Workspace")

local Arms = {}
Arms.From = 0.5 -- of the fall clip: the hands are on their way to the ground (0.86 of 1.7 s)
Arms.Seconds = 0.3
local UNDER = 6 -- studs below his root that still count as the ground he falls on
local BESIDE, AHEAD, OUT = 1.6, 1.3, math.rad(24) -- where the grip comes to rest from his root, and how far the point turns away from him
local AXES = { Vector3.xAxis, Vector3.yAxis, Vector3.zAxis }

type Piece = { Part: BasePart, At: CFrame }
type Group = { Pieces: { Piece }, Start: CFrame, Rest: CFrame }
export type Drop = { Began: number, Groups: { Group } }

-- Pure: the hand's frame that lays a weapon, boxed low..high in that frame, flat on ground at `floor`: its thinnest side up, its
-- length away from the grip pointing ahead of the body and `side` (1 right, -1 left) of it.
function Arms.rest(body: CFrame, side: number, low: Vector3, high: Vector3, floor: number): CFrame
	local size, middle = high - low, (low + high) / 2
	local long, thin = AXES[1], AXES[1]
	for _, axis in AXES do
		if size:Dot(axis) > size:Dot(long) then long = axis end
		if size:Dot(axis) < size:Dot(thin) then thin = axis end
	end
	if long == thin then thin = if long == AXES[1] then AXES[2] else AXES[1] end
	local depth = size:Dot(thin)
	if middle:Dot(long) < 0 then long = -long end
	local look = body.LookVector
	local flat = CFrame.lookAt(Vector3.zero, if math.abs(look.Y) > 0.99 then body.UpVector * Vector3.new(1, 0, 1) else Vector3.new(look.X, 0, look.Z))
	local ahead = (flat * CFrame.Angles(0, -side * OUT, 0)).LookVector
	local turn = CFrame.fromMatrix(Vector3.zero, ahead, Vector3.yAxis, ahead:Cross(Vector3.yAxis))
		* CFrame.fromMatrix(Vector3.zero, long, thin, long:Cross(thin)):Inverse()
	local grip = body.Position + flat.RightVector * side * BESIDE + flat.LookVector * AHEAD
	local centre = grip + ahead * middle:Dot(long)
	return CFrame.new(centre.X, floor + depth / 2 + 0.03, centre.Z) * turn * CFrame.new(-middle)
end

-- Lets go of everything welded to the model's hands. False when his hands are empty; nil while there is no ground close under
-- him (a fall into the deep), so that nothing is left hanging in the air: ask again.
function Arms.drop(model: Model, root: BasePart, now: number): (Drop | boolean)?
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = { model }
	params.RespectCanCollide = true
	local under = Workspace:Raycast(root.Position, Vector3.new(0, -UNDER, 0), params)
	if not under then return nil end
	local held: { [BasePart]: { Pieces: { Piece }, Welds: { WeldConstraint }, Low: Vector3, High: Vector3 } } = {}
	local function measure(hand: BasePart, part: BasePart)
		if part.Transparency >= 1 or part.LocalTransparencyModifier >= 1 then return end
		local of, half, at = held[hand], part.Size / 2, hand.CFrame:ToObjectSpace(part.CFrame)
		for x = -1, 1, 2 do for y = -1, 1, 2 do for z = -1, 1, 2 do
			local p = at * Vector3.new(half.X * x, half.Y * y, half.Z * z)
			of.Low, of.High = of.Low:Min(p), of.High:Max(p)
		end end end
	end
	for _, name in { "AsuraWeapon", "ArsenalWeapon" } do
		local arms = model:FindFirstChild(name)
		if not arms then continue end
		local parts = arms:GetDescendants()
		table.insert(parts, arms)
		for _, item in parts do
			if not item:IsA("BasePart") then continue end
			local weld = item:FindFirstChildOfClass("WeldConstraint")
			local hand = weld and weld.Part0
			-- A blade's own fittings are welded to the blade: they go where it goes.
			if weld and hand and hand ~= arms and hand.Parent == model then
				held[hand] = held[hand] or { Pieces = {}, Welds = {}, Low = Vector3.one * math.huge, High = Vector3.one * -math.huge }
				table.insert(held[hand].Pieces, { Part = item, At = hand.CFrame:ToObjectSpace(item.CFrame) })
				table.insert(held[hand].Welds, weld)
				measure(hand, item)
				for _, fitting in item:GetDescendants() do if fitting:IsA("BasePart") then measure(hand, fitting) end end
			end
		end
	end
	local groups: { Group } = {}
	for hand, of in held do
		if of.High.X < of.Low.X then continue end -- nothing of it is seen
		for _, weld in of.Welds do weld.Enabled = false end
		for _, piece in of.Pieces do piece.Part.Anchored = true end
		local side = if string.sub(hand.Name, 1, 4) == "Left" then -1 else 1
		table.insert(groups, { Pieces = of.Pieces, Start = hand.CFrame, Rest = Arms.rest(root.CFrame, side, of.Low, of.High, under.Position.Y) })
	end
	return if #groups > 0 then { Began = now, Groups = groups } else false
end

-- Moves what he let go of toward its rest: as one piece, slowly at first, as a thing that falls. True once it lies still.
function Arms.step(drop: Drop, now: number): boolean
	local share = math.clamp((now - drop.Began) / Arms.Seconds, 0, 1)
	for _, group in drop.Groups do
		local at = group.Start:Lerp(group.Rest, share * share)
		for _, piece in group.Pieces do piece.Part.CFrame = at * piece.At end
	end
	return share >= 1
end

return table.freeze(Arms)
