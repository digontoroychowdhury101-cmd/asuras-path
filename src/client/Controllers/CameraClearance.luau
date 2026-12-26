--!strict
-- ModuleScript: StarterPlayer/StarterPlayerScripts/AsurasPath/Controllers/CameraClearance
-- Post-F26 Step 4. A hostile body that stands between the lens and the player (nearer the camera
-- than the player, and not the locked target) is drawn see-through on this client only. Studio: with
-- the Iron Bull locked, General Zhao flanked beside the lens and covered 35% of the frame (62% peak).
-- The camera spherecast ignores fighters by design, so this fade is the clearance for bodies. Purely
-- visual: hurtboxes, telegraphs and the server are untouched; the faded body keeps its silhouette.
local Clearance = {}

Clearance.Fade = 0.6 -- LocalTransparencyModifier for a body in the lens's near field
Clearance.Margin = 1.5 -- studs nearer the camera than the player before a body counts as in front
Clearance.Range = 30 -- only bodies this close to the player (the fight, not the far arena)
Clearance.Pad = 1.5 -- the player's half-width: a body hiding their shoulder counts, not only one on the line to the torso
Clearance.Ease = 0.15 -- seconds from solid to Fade and back: film 10 (20 Dec) showed a one-frame switch reading as a pop

-- Whether a body may fade (the cheap gate, line-of-sight style): nearer the lens than the player by Margin, near the
-- player, not locked. It fades only if its box also crosses the line from the lens to the player (Clearance.covers).
function Clearance.shouldFade(cameraToBody: number, cameraToPlayer: number, bodyToPlayer: number, locked: boolean): boolean
	return not locked and bodyToPlayer <= Clearance.Range and cameraToBody < cameraToPlayer - Clearance.Margin
end

-- Whether a body's box (Lo..Hi in its root's frame, measured from the model) crosses the line from the lens to the
-- player, grown by `pad` so it counts when it hides part of them (Combat 19 Dec): a 15-stud boss beside the player or
-- flying over stays solid, though its root is nearer the lens.
function Clearance.covers(root: CFrame, lo: Vector3, hi: Vector3, lens: Vector3, player: Vector3, pad: number): boolean
	return Clearance.crosses(root:PointToObjectSpace(lens), root:PointToObjectSpace(player), lo, hi, pad)
end

type Shape = { Capsules: { { A: { number }, B: { number }, Radius: number } }, Reach: number } -- BossBodies.Shape
export type Body = { Model: Model, Root: BasePart, Locked: boolean, Boss: boolean?, Shape: Shape?, Dead: boolean? }

-- A body that has faded and is still in the fight. Its BaseParts stay cached until one joins or leaves
-- the model. A fade covers the parts drawn (Transparency below 1) when it begins, and they are written
-- only then and when it ends.
type Record = {
	Parts: { BasePart },
	Lo: Vector3, Hi: Vector3, -- the drawn parts' box in the root's frame, measured with Parts
	Stale: boolean, -- a BasePart joined or left since Parts was gathered
	Faded: { BasePart }, -- the parts the current fade covers
	Fading: boolean,
	Skinned: boolean, -- one body bent by bones: its parts are cuts through it whose boxes never move, so it fades whole
	Pieces: { [BasePart]: number }, -- a boss fades piece by piece: how far each has gone, 0 to 1, only those not solid
	Amount: number, -- 0 solid .. 1 fully faded, eased toward Fading over Clearance.Ease
	Front: number, -- the last frame the body stood in the lens
	Seen: number, -- the last frame the body was in the fight
	Links: { RBXScriptConnection },
}

local records: { [Model]: Record } = {}
local frame = 0
local sights: { Vector3 } = {} -- this frame's hostile roots and heads within Range, for the player's own hat (Clearance.own)
local ownModel: Model?, ownValue = nil, 0 -- the player's own fade (Clearance.own), declared here for Clearance.clear
local ownHats: { BasePart } = {} -- the accessory handles among the player's parts
local hatAmount = 0 -- 0 solid .. 1 at Fade, eased over Clearance.Ease like a body's

local function gather(root: Instance, into: { BasePart })
	table.clear(into)
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") then table.insert(into, d) end
	end
end

-- Every covered part is written, including one that has left its model: streaming parents a limb (or a
-- whole foe) to nil and later brings the same instance back, so a skipped reset would return it see-through.
local function paint(parts: { BasePart }, value: number)
	for _, part in parts do part.LocalTransparencyModifier = value end
end

local function track(model: Model): Record
	local record: Record = { Parts = {}, Lo = Vector3.zero, Hi = Vector3.zero, Stale = true, Faded = {}, Fading = false, Skinned = false, Pieces = {}, Amount = 0, Front = 0, Seen = 0, Links = {} }
	local function changed(d: Instance)
		if d:IsA("BasePart") then record.Stale = true end
	end
	record.Links[1] = model.DescendantAdded:Connect(changed)
	record.Links[2] = model.DescendantRemoving:Connect(changed)
	records[model] = record
	return record
end

-- Solid at once, not over the ease: a body that left the fight, or the one the player just locked.
local function solid(record: Record)
	record.Fading, record.Amount = false, 0
	paint(record.Faded, 0)
	table.clear(record.Faded)
	for part in record.Pieces do part.LocalTransparencyModifier = 0 end
	table.clear(record.Pieces)
end

local function forget(model: Model, record: Record)
	solid(record)
	for _, link in record.Links do link:Disconnect() end
	records[model] = nil
end

-- Gathers the parts and measures the drawn ones' box in the root's frame (only when a part joined or left).
local function refresh(model: Model, root: BasePart, record: Record)
	record.Stale = false
	gather(model, record.Parts)
	for part in record.Pieces do
		if not part:IsDescendantOf(model) then part.LocalTransparencyModifier, record.Pieces[part] = 0, nil end
	end
	local frame0 = root.CFrame
	record.Skinned = false
	local lo, hi = -root.Size * 0.5, root.Size * 0.5
	local first = true
	for _, part in record.Parts do
		if part:GetAttribute("AsuraSkinned") == "true" then record.Skinned = true end
		if part.Transparency < 1 then
			local cf, h = frame0:ToObjectSpace(part.CFrame), part.Size * 0.5
			local a, b, c = cf.RightVector * h.X, cf.UpVector * h.Y, cf.LookVector * h.Z
			local ext = Vector3.new(math.abs(a.X) + math.abs(b.X) + math.abs(c.X), math.abs(a.Y) + math.abs(b.Y) + math.abs(c.Y), math.abs(a.Z) + math.abs(b.Z) + math.abs(c.Z))
			if first then lo, hi, first = cf.Position - ext, cf.Position + ext, false else lo, hi = lo:Min(cf.Position - ext), hi:Max(cf.Position + ext) end
		end
	end
	record.Lo, record.Hi = lo, hi
	if record.Skinned and next(record.Pieces) then -- the skin arrived while he was fading by pieces
		for part in record.Pieces do part.LocalTransparencyModifier = 0 end
		table.clear(record.Pieces)
	end
end

local function fadeIn(record: Record)
	local faded = record.Faded
	if #faded == 0 then -- else still easing out: the same parts ease back in
		for _, part in record.Parts do
			if part.Transparency < 1 then table.insert(faded, part) end
		end
	end
	record.Fading = true
end

local function fadeOut(record: Record)
	record.Fading = false
end

-- Moves a record's fade toward its target; writes only while it changes, so a steady view writes nothing.
local function ease(record: Record, dt: number)
	local target = if record.Fading then 1 else 0
	if record.Amount == target then return end
	local step = dt / Clearance.Ease
	record.Amount = if target > record.Amount then math.min(target, record.Amount + step) else math.max(target, record.Amount - step)
	local value = Clearance.Fade * record.Amount
	for _, part in record.Faded do
		-- a limb streamed out mid-ease is written only to reset it (it may come back as the same instance)
		if value == 0 or part:IsDescendantOf(workspace) then part.LocalTransparencyModifier = value end
	end
	if record.Amount == 0 then table.clear(record.Faded) end
end

-- A boss is too big to fade whole: only the pieces between the lens and the player do, each by its own box, so a raised
-- weapon stays solid and in its true place. `front` is false once the body no longer stands in the lens.
local function pieces(record: Record, front: boolean, lens: Vector3, player: Vector3, dt: number)
	local toPlayer = (player - lens).Magnitude
	for _, part in record.Parts do
		local was = record.Pieces[part] or 0
		local target = 0
		if front and part.Transparency < 1 then
			local cf, half = part.CFrame, part.Size * 0.5
			if Clearance.covers(cf, -half, half, lens, player, Clearance.Pad * math.min((cf.Position - lens).Magnitude / toPlayer, 1)) then target = 1 end
		end
		if was ~= target then
			local step = dt / Clearance.Ease
			local share = if target > was then math.min(target, was + step) else math.max(target, was - step)
			record.Pieces[part] = if share > 0 then share else nil
			part.LocalTransparencyModifier = Clearance.Fade * share
		end
	end
end

-- A man-shaped body in one skin counts by his trunk, not by the box round robe, hair and a glaive held out: nil without one.
local TRUNK = { "Head", "UpperTorso", "LowerTorso" }
local ROBE = 0.8 -- studs his clothes stand out round the trunk: close to the lens the player's half-width shrinks to nothing, and his robe filled the picture
local function trunkCovers(model: Model, lens: Vector3, player: Vector3, pad: number): boolean?
	local found: boolean? = nil
	for _, name in TRUNK do
		local part = model:FindFirstChild(name)
		if part and part:IsA("BasePart") then
			local half = part.Size * 0.5
			if Clearance.covers(part.CFrame, -half, half, lens, player, pad) then return true end
			found = false
		end
	end
	return found
end

-- Called once per camera frame with the hostile, living bodies the camera knows about; dt eases the fade (nil: at once).
function Clearance.step(bodies: { Body }, cameraPosition: Vector3, playerPosition: Vector3, dt: number?)
	frame += 1
	table.clear(sights)
	local toPlayer = (playerPosition - cameraPosition).Magnitude
	for _, body in bodies do
		if body.Dead then continue end
		local model, position = body.Model, body.Root.Position
		if (position - playerPosition).Magnitude <= Clearance.Range then
			table.insert(sights, position)
			local head = model:FindFirstChild("Head")
			if head and head:IsA("BasePart") then table.insert(sights, head.Position) end
		end
		local record = records[model]
		local toBody = (position - cameraPosition).Magnitude
		local front = Clearance.shouldFade(toBody, toPlayer, (position - playerPosition).Magnitude, body.Locked or body.Shape ~= nil and not Clearance.hides(cameraPosition, playerPosition))
		if front or (record and next(record.Pieces)) then
			record = record or track(model)
			if (record :: Record).Stale then refresh(model, body.Root, record :: Record) end
		end
		if record and body.Boss and not body.Locked and not record.Skinned and (front or next(record.Pieces)) then
			pieces(record, front, cameraPosition, playerPosition, dt or math.huge)
		elseif front then
			local entry = record :: Record
			-- the player's half-width as seen at the body's depth (perspective: it shrinks toward the lens)
			local pad = Clearance.Pad * toBody / toPlayer
			local hidden: boolean? = nil
			if entry.Skinned and not body.Shape then hidden = trunkCovers(model, cameraPosition, playerPosition, math.max(pad, ROBE)) end
			if hidden == nil then hidden = Clearance.covers(body.Root.CFrame, entry.Lo, entry.Hi, cameraPosition, playerPosition, pad) end
			if hidden then
				entry.Front = frame
				if not entry.Fading then fadeIn(entry) end
			end
		elseif body.Locked and record and (record.Amount > 0 or next(record.Pieces)) then
			solid(record)
		end
		if record then record.Seen = frame end
	end
	for model, record in records do
		if record.Fading and record.Front ~= frame then fadeOut(record) end
		if record.Seen ~= frame then forget(model, record) else ease(record, dt or math.huge) end
	end
end

-- The lens stays out of a boss bigger than the view (film 276: half a second among Skarn's loose horns and wing skin, his
-- neck being as high as the lens): it rises over him and steps back.
-- He is never drawn see-through for it; only while he hides the player from a lens that has not risen (`hides`).
Clearance.OverMax, Clearance.OverStep = math.rad(50), math.rad(10) -- how far it may rise, and how finely that is searched
Clearance.OverBacks = { 0, 4, 8 } -- studs it may step back: under his belly there is no way up alone
Clearance.OverRoom = 1.5 -- studs of air wanted between the lens and his body
Clearance.OverLead = 0.2 -- seconds ahead his own movement counts: he sweeps past faster than a calm lens can climb
local OVER_NEAR = 24 -- studs beyond his reach within which the lens could touch him
local OVER_RISEN = math.rad(12) -- from here on he is seen from above
local OVER_JUMP = 20 -- studs in one frame: he vanished and came back elsewhere, which is no speed
type Point = { Bone: Bone?, At: Vector3, Now: Vector3?, Speed: Vector3 }
type Flesh = { Shape: Shape, Skin: Instance?, Points: { Point }, Retry: number }
local flesh: { [Model]: Flesh } = setmetatable({}, { __mode = "k" }) :: any
local froms: { Vector3 }, tos: { Vector3 }, radii: { number } = {}, {}, {} -- this frame's capsules, now and ahead
local risen = false -- the lens looks down over him, or is about to

-- Each capsule end rides the joint nearest to it in the bind pose, read from the joints' own offsets whatever clip plays now.
-- Without joints (not streamed in yet, or a body of loose parts) it rides the root.
local function bind(body: Body, shape: Shape, skin: Instance?): Flesh
	local root, scale = body.Root.CFrame, body.Model:GetScale()
	local joints: { { Bone: Bone, Rest: CFrame } } = {}
	for _, bone in if skin then skin:GetDescendants() else {} do
		if bone:IsA("Bone") then
			local rest, node = CFrame.identity, bone :: Instance?
			while node and node:IsA("Bone") do
				rest = node.CFrame * rest
				node = node.Parent
			end
			if node and node:IsA("BasePart") then table.insert(joints, { Bone = bone, Rest = root:ToObjectSpace(node.CFrame) * rest }) end
		end
	end
	local points: { Point } = {}
	for _, capsule in shape.Capsules do
		for _, e in { capsule.A, capsule.B } do
			local at, best, least = Vector3.new(e[1], e[2], e[3]) * scale, nil, math.huge
			for _, joint in joints do
				local gap = (joint.Rest.Position - at).Magnitude
				if gap < least then best, least = joint, gap end
			end
			table.insert(points, { Bone = if best then best.Bone else nil, At = if best then best.Rest:PointToObjectSpace(at) else at, Speed = Vector3.zero })
		end
	end
	return { Shape = shape, Skin = skin, Points = points, Retry = if #joints > 0 then math.huge else 1 }
end

local function gap(lens: Vector3): number
	local least = math.huge
	for i, from in froms do
		local along, off = tos[i] - from, lens - from
		local t = math.clamp(off:Dot(along) / math.max(along:Dot(along), 1e-6), 0, 1)
		least = math.min(least, (off - along * t).Magnitude - radii[i])
	end
	return least
end

-- How far the lens should rise (radians) and step back (studs) to stand clear of the big bosses near the player, 0 and 0
-- for not at all. `place` gives the lens's spot for a rise and a step back; `rises` and `backs` are where it is now.
function Clearance.over(bodies: { Body }, player: Vector3, place: (rise: number, back: number) -> Vector3, rises: number, backs: number, dt: number): (number, number)
	table.clear(froms); table.clear(tos); table.clear(radii)
	for _, body in bodies do
		local model, shape = body.Model, body.Shape
		if not shape then continue end
		local scale = model:GetScale()
		if (body.Root.Position - player).Magnitude > shape.Reach * scale + OVER_NEAR then
			flesh[model] = nil
			continue
		end
		local skin, f = model:FindFirstChild("AsuraBossSkin"), flesh[model]
		if f then f.Retry -= dt end
		if not f or f.Shape ~= shape or f.Skin ~= skin or f.Retry <= 0 then
			f = bind(body, shape, skin)
			flesh[model] = f
		end
		local points = (f :: Flesh).Points
		for _, p in points do
			local at = if p.Bone then p.Bone.TransformedWorldCFrame:PointToWorldSpace(p.At) else body.Root.CFrame:PointToWorldSpace(p.At)
			local moved = if p.Now then at - p.Now else Vector3.zero
			-- smoothed: his body arrives in steps, about 25 a second
			p.Speed = if moved.Magnitude > OVER_JUMP then Vector3.zero else p.Speed:Lerp(moved / math.max(dt, 1e-3), 1 - math.exp(-dt / 0.06))
			p.Now = at
		end
		for i, capsule in shape.Capsules do
			local a, b = points[i * 2 - 1], points[i * 2]
			for ahead = 0, 2 do
				local t = Clearance.OverLead * ahead / 2
				table.insert(froms, (a.Now :: Vector3) + a.Speed * t)
				table.insert(tos, (b.Now :: Vector3) + b.Speed * t)
				table.insert(radii, capsule.Radius * scale)
			end
		end
	end
	risen = rises > OVER_RISEN
	if #froms == 0 then return 0, 0 end
	local start, now = place(0, 0), place(rises, backs)
	-- What a spot costs: the way there, against what it wins. Standing in him is worth any way out, but not one through him.
	local function cost(lens: Vector3, least: number): number
		local sum = (lens - start).Magnitude + (lens - now).Magnitude * 0.35
		if sum < least then sum += math.max(Clearance.OverRoom - gap(lens), 0) * 10 end
		for n = 1, 2 do
			if sum < least then sum += math.max(-gap(now:Lerp(lens, n / 3)), 0) * 10 end
		end
		return sum
	end
	local up, away, least = 0, 0, cost(start, math.huge)
	if least <= (start - now).Magnitude * 0.35 then return 0, 0 end
	for _, back in Clearance.OverBacks do
		for rise = 0, Clearance.OverMax + 1e-6, Clearance.OverStep do
			local sum = cost(place(rise, back), least)
			if sum < least then up, away, least = rise, back, sum end
		end
	end
	risen = risen or up > OVER_RISEN
	return up, away
end

-- Whether a big boss hides the player from a lens that has not risen over him.
function Clearance.hides(lens: Vector3, player: Vector3): boolean
	for n = 1, if risen then 0 else 7 do
		if gap(lens:Lerp(player, n / 8)) < 0 then return true end
	end
	return false
end

function Clearance.clear()
	table.clear(flesh)
	for model, record in records do
		forget(model, record)
	end
	if hatAmount > 0 then
		hatAmount = 0
		for _, part in ownHats do part.LocalTransparencyModifier = ownValue end
	end
end

-- Post-F26 step 6. Crane: the extra downward pitch (radians) for a boom squeezed to `ratio` of its
-- length by world geometry, so a wall behind the player lifts the lens instead of pressing it into
-- their back (Studio: the sealed Twins fog gate held it 4.5 studs off the head, ratio 0.43).
Clearance.CraneMax, Clearance.CraneFrom, Clearance.CraneFull = math.rad(35), 0.8, 0.35
function Clearance.crane(ratio: number): number
	return Clearance.CraneMax * math.clamp((Clearance.CraneFrom - ratio) / (Clearance.CraneFrom - Clearance.CraneFull), 0, 1)
end

-- Own body: see-through once the lens is within OwnNear studs of the pivot (a squeezed boom).
Clearance.OwnNear = 4
function Clearance.ownFade(lensToPivot: number): number
	return 0.7 * math.clamp((Clearance.OwnNear - lensToPivot) / 2.5, 0, 1)
end
-- The player's BaseParts are cached like a body's and written only when the quantised fade changes.
local ownParts: { BasePart } = {}
local ownStale = true
local ownLinks: { RBXScriptConnection } = {}
local function ownChanged(d: Instance)
	if d:IsA("BasePart") then ownStale = true end
end
-- Whether an accessory handle crosses the line from the lens to a hostile in Range (film 10, 20 Dec: the player's
-- straw hat hid Shen from behind through his whole warning).
local function hatCovers(lens: Vector3): boolean
	for _, part in ownHats do
		local cf, h = part.CFrame, part.Size * 0.5
		local a, b, c = cf.RightVector * h.X, cf.UpVector * h.Y, cf.LookVector * h.Z
		local ext = Vector3.new(math.abs(a.X) + math.abs(b.X) + math.abs(c.X), math.abs(a.Y) + math.abs(b.Y) + math.abs(c.Y), math.abs(a.Z) + math.abs(b.Z) + math.abs(c.Z))
		for _, sight in sights do
			if Clearance.crosses(lens, sight, cf.Position - ext, cf.Position + ext) then return true end
		end
	end
	return false
end
-- `lens` (the camera position) and dt drive the hat fade; Clearance.step must run first this frame for its sights.
function Clearance.own(model: Model, lensToPivot: number, lens: Vector3?, dt: number?)
	local value = math.floor(Clearance.ownFade(lensToPivot) * 20 + 0.5) / 20
	if model ~= ownModel then
		for _, link in ownLinks do link:Disconnect() end
		ownLinks[1] = model.DescendantAdded:Connect(ownChanged)
		ownLinks[2] = model.DescendantRemoving:Connect(ownChanged)
		ownStale, hatAmount = true, 0
	end
	local changed = model ~= ownModel or value ~= ownValue or ownStale
	ownModel, ownValue = model, value
	if ownStale then
		ownStale = false
		gather(model, ownParts)
		table.clear(ownHats)
		for _, part in ownParts do
			if part.Parent and part.Parent:IsA("Accessory") then table.insert(ownHats, part) end
		end
	end
	local target = if lens and #ownHats > 0 and hatCovers(lens) then 1 else 0
	if hatAmount ~= target then
		local step = (dt or math.huge) / Clearance.Ease
		hatAmount = if target > hatAmount then math.min(target, hatAmount + step) else math.max(target, hatAmount - step)
		changed = true
	end
	if not changed then return end
	local hat = math.max(value, Clearance.Fade * hatAmount) -- local only: other players still see the hat solid
	for _, part in ownParts do
		if part.Name ~= "HumanoidRootPart" then
			part.LocalTransparencyModifier = if part.Parent and part.Parent:IsA("Accessory") then hat else value
		end
	end
end

-- A roof the player can walk under carries AsuraCameraFade, on a folder of its parts or on the roof part
-- itself (RoofFades tags the overworld's). The camera probe passes through it (Clearance.roofFilter), and
-- it fades while the lens-to-head line crosses, or the lens sits inside, its box. A part tagged on its own must
-- also lie on that line itself, within SweepRadius: a timber frame's box spans its whole building, so the box alone
-- would fade a house's trim, or the deck underfoot, whenever the player stood near it.
Clearance.RoofFade, Clearance.RoofMargin, Clearance.SweepRadius = 0.8, 1.5, 0.6
type Box = {
	Min: Vector3,
	Max: Vector3,
	Parts: { BasePart },
	Stale: boolean, -- a BasePart joined or left since the box was measured (streaming loads a long roof piece by piece)
	Links: { RBXScriptConnection },
	Sweep: RaycastParams?, -- a lone tagged part's sweep, made once so the filter is not rebuilt every frame
}
local boxes: { [Instance]: Box } = {}
local roofs: { [Instance]: boolean } = {}
local tagged: { Instance }? = nil -- the tagged roofs, kept current by the tag's added and removed signals
local roofVersion = 0 -- moves whenever the tagged list does, so the probe re-reads it only then
-- Measures the roof's parts (the tagged part itself and any parts under it) and bounds. While the roof
-- is faded, a part that joined takes the fade and one that left is reset, ready for streaming to bring
-- the same instance back.
local function measure(folder: Instance, box: Box)
	box.Stale = false
	local lo, hi, parts = Vector3.one * math.huge, -Vector3.one * math.huge, {}
	local function add(d: Instance)
		if d:IsA("BasePart") then
			table.insert(parts, d)
			local cf, h = d.CFrame, d.Size * 0.5
			local a, b, c = cf.RightVector * h.X, cf.UpVector * h.Y, cf.LookVector * h.Z
			local ext = Vector3.new(math.abs(a.X) + math.abs(b.X) + math.abs(c.X), math.abs(a.Y) + math.abs(b.Y) + math.abs(c.Y), math.abs(a.Z) + math.abs(b.Z) + math.abs(c.Z))
			lo, hi = lo:Min(d.Position - ext), hi:Max(d.Position + ext)
		end
	end
	add(folder)
	for _, d in folder:GetDescendants() do add(d) end
	if roofs[folder] then
		local left: { [BasePart]: boolean } = {}
		for _, part in box.Parts do left[part] = true end
		for _, part in parts do
			if left[part] then left[part] = nil else part.LocalTransparencyModifier = Clearance.RoofFade end
		end
		for part in left do part.LocalTransparencyModifier = 0 end
	end
	box.Min, box.Max, box.Parts = lo, hi, parts
end
local function newBox(folder: Instance): Box
	local box: Box = { Min = Vector3.zero, Max = Vector3.zero, Parts = {}, Stale = true, Links = {} }
	local function changed(d: Instance)
		if d:IsA("BasePart") then box.Stale = true end
	end
	box.Links[1] = folder.DescendantAdded:Connect(changed)
	box.Links[2] = folder.DescendantRemoving:Connect(changed)
	boxes[folder] = box
	return box
end
local function boxOf(folder: Instance): Box
	local box = boxes[folder] or newBox(folder)
	if box.Stale then measure(folder, box) end
	return box
end
-- A folder that loses its tag, or leaves the game, is drawn solid and forgotten; its box is measured
-- afresh if it comes back.
local function release(folder: Instance)
	local box = boxes[folder]
	if box then
		if roofs[folder] then
			for _, part in box.Parts do part.LocalTransparencyModifier = 0 end
		end
		for _, link in box.Links do link:Disconnect() end
	end
	boxes[folder], roofs[folder] = nil, nil
end
-- One axis of the slab test: the part of [t0, t1] where the segment lies between l and h (empty if none).
local function slab(o: number, v: number, l: number, h: number, t0: number, t1: number): (number, number)
	if math.abs(v) < 1e-9 then
		if o < l or o > h then return 1, 0 end
		return t0, t1
	end
	local u0, u1 = (l - o) / v, (h - o) / v
	if u0 > u1 then u0, u1 = u1, u0 end
	return math.max(t0, u0), math.min(t1, u1)
end
-- Slab test: does the segment a->b cross the box, grown by `pad` studs on every side (or start inside it)?
function Clearance.crosses(a: Vector3, b: Vector3, lo: Vector3, hi: Vector3, pad: number?): boolean
	local d, p = b - a, pad or 0
	local t0, t1 = slab(a.X, d.X, lo.X - p, hi.X + p, 0, 1)
	if t0 > t1 then return false end
	t0, t1 = slab(a.Y, d.Y, lo.Y - p, hi.Y + p, t0, t1)
	if t0 > t1 then return false end
	t0, t1 = slab(a.Z, d.Z, lo.Z - p, hi.Z + p, t0, t1)
	return t0 <= t1
end
-- Engine services resolve on first use, so the pure clearance rules still load in offline regressions.
local function roofList(): { Instance }
	if tagged then return tagged end
	local list: { Instance } = {}
	local function add(folder: Instance)
		if not table.find(list, folder) then
			table.insert(list, folder)
			roofVersion += 1
		end
	end
	local CollectionService = game:GetService("CollectionService")
	CollectionService:GetInstanceAddedSignal("AsuraCameraFade"):Connect(add)
	CollectionService:GetInstanceRemovedSignal("AsuraCameraFade"):Connect(function(folder: Instance)
		local index = table.find(list, folder)
		if index then
			table.remove(list, index)
			roofVersion += 1
		end
		release(folder)
	end)
	for _, folder in CollectionService:GetTagged("AsuraCameraFade") do add(folder) end
	tagged = list
	return list
end
-- The tagged roofs for the camera probe to pass through, and a count that moves whenever they change.
function Clearance.roofFilter(): ({ Instance }, number)
	local list = roofList()
	return list, roofVersion
end
-- Whether a lone tagged part lies on the head-to-lens line: a sweep from the head, so a lens buried in the mesh counts.
local function onLine(part: BasePart, box: Box, lens: Vector3, head: Vector3): boolean
	local sweep = box.Sweep
	if not sweep then
		sweep = RaycastParams.new()
		sweep.FilterType = Enum.RaycastFilterType.Include
		sweep.FilterDescendantsInstances = { part }
		box.Sweep = sweep
	end
	return workspace:Spherecast(head, Clearance.SweepRadius, lens - head, sweep) ~= nil
end
function Clearance.roofs(lens: Vector3, head: Vector3)
	local pad = Vector3.one * Clearance.RoofMargin -- a lens tucked just under the eave counts too
	for _, folder in roofList() do
		local box = boxOf(folder)
		local hide = (box.Min + box.Max) * 0.5 - head
		local near = hide.Magnitude < 60 and Clearance.crosses(lens, head, box.Min - pad, box.Max + pad)
		if near and folder:IsA("BasePart") then near = onLine(folder :: BasePart, box, lens, head) end
		if near ~= (roofs[folder] == true) then
			roofs[folder] = near or nil
			for _, part in box.Parts do part.LocalTransparencyModifier = if near then Clearance.RoofFade else 0 end
		end
	end
end

return Clearance
