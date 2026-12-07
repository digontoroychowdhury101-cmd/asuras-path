--!strict
export type PartRow = {
	read Name: string,
	read Size: { number },
	read At: { number },
	read Tilt: number,
	read Shape: string,
	read Tone: string,
}
export type Line = { read Text: string, read Seconds: number }
export type Scene = { read Lines: { Line }, read Parts: { PartRow } }

local Kit = {}
Kit.Attribute = "AsuraBowlMemory"
Kit.MaxWords = 12
Kit.MaxSeconds = 10
Kit.MaxParts = 20
Kit.MinClearance = 2.5
Kit.Leave = 60
Kit.Grace = 0.75
Kit.Lead = 0.30
Kit.Fade = 0.55
Kit.Transparency = 0.44
Kit.PlacementWait = 2
Kit.Side = 6.5
Kit.Behind = 1.5

local function part(name: string, size: { number }, at: { number }, tone: string, shape: string?, tilt: number?): PartRow
	return table.freeze({ Name = name, Size = table.freeze(size), At = table.freeze(at), Tone = tone,
		Shape = shape or "Block", Tilt = tilt or 0 })
end

-- Facing local -Z, with the shins on the ground and both palms turned over the knees.
local kneeling = {
	part("RobeHem", { 1.25, 0.73, 1.08 }, { 0, 0.56, 0.25 }, "Cloth", "Ball"),
	part("Torso", { 1.34, 1.62, 0.78 }, { 0, 1.41, 0.06 }, "Cloth", "Block", -11),
	part("Collar", { 0.85, 0.26, 0.67 }, { 0, 2.19, -0.09 }, "Trim", "Ball"),
	part("Head", { 0.79, 0.89, 0.79 }, { 0, 2.68, -0.19 }, "Skin", "Ball"),
}
for _, side in { -1, 1 } do
	local suffix = if side < 0 then "L" else "R"
	table.insert(kneeling, part("Knee" .. suffix, { 0.53, 0.53, 0.58 }, { side * 0.39, 0.30, -0.55 }, "Cloth", "Ball"))
	table.insert(kneeling, part("Shin" .. suffix, { 0.46, 0.38, 1.25 }, { side * 0.39, 0.18, 0.095 }, "Cloth"))
	table.insert(kneeling, part("Shoe" .. suffix, { 0.43, 0.27, 0.47 }, { side * 0.39, 0.135, 0.79 }, "Trim", "Ball"))
	table.insert(kneeling, part("Sleeve" .. suffix, { 0.41, 0.86, 0.46 }, { side * 0.64, 1.75, -0.17 }, "Cloth", "Ball", -18))
	table.insert(kneeling, part("Forearm" .. suffix, { 0.32, 0.41, 0.67 }, { side * 0.50, 1.45, -0.52 }, "Cloth", "Ball", -18))
	table.insert(kneeling, part("Palm" .. suffix, { 0.28, 0.24, 0.38 }, { side * 0.34, 1.51, -0.83 }, "Skin", "Ball"))
end

local function scene(texts: { string }, props: { PartRow }): Scene
	local lines: { Line } = {}
	local rows = table.clone(kneeling)
	for _, text in texts do table.insert(lines, table.freeze({ Text = text, Seconds = 2.95 })) end
	for _, row in props do table.insert(rows, row) end
	return table.freeze({ Lines = table.freeze(lines), Parts = table.freeze(rows) })
end

Kit.ById = table.freeze({
	BowlMemoryRen = scene({
		"I wind the spare cord around my palm.",
		"I tuck the loose end through the coil.",
		"I set it in the bowl within reach.",
	}, {
		part("CordCoil", { 0.64, 0.16, 0.44 }, { 0, 1.62, -0.87 }, "Keepsake", "Ball"),
		part("CordEnd", { 0.12, 0.11, 0.37 }, { 0.20, 1.64, -1.03 }, "Keepsake", "Ball", -12),
	}),
	BowlMemoryYun = scene({
		"I take one pebble from the earth I dug.",
		"I rub the dirt off with my thumb.",
		"I drop it in the bowl with the others.",
	}, {
		part("Pebble", { 0.25, 0.19, 0.22 }, { -0.26, 1.72, -0.89 }, "Keepsake", "Ball", 28),
	}),
	BowlMemoryDeng = scene({
		"I loosen the salt pouch at the top step.",
		"I pinch a few grains between finger and thumb.",
		"I leave the salt in the bowl.",
	}, {
		part("SaltPouch", { 0.41, 0.46, 0.36 }, { -0.33, 1.49, -0.98 }, "Trim", "Ball", 13),
		part("SaltPinch", { 0.12, 0.09, 0.12 }, { 0.26, 1.66, -0.91 }, "Keepsake", "Ball"),
	}),
}) :: { [string]: Scene }

local skipTypes = table.freeze({ Keyboard = true, Touch = true,
	MouseButton1 = true, MouseButton2 = true, MouseButton3 = true } :: { [string]: boolean })

function Kit.skips(inputType: string, elapsed: number): boolean
	return elapsed >= Kit.Grace and (skipTypes[inputType] == true or inputType:match("^Gamepad%d$") ~= nil)
end

-- A nil line is the lead or fade. A fade of 1 marks the end of playback.
function Kit.at(sceneData: Scene, elapsed: number): (string?, number)
	local remaining = elapsed - Kit.Lead
	if remaining < 0 then return nil, 0 end
	for _, line in sceneData.Lines do
		if remaining < line.Seconds then return line.Text, 0 end
		remaining -= line.Seconds
	end
	return nil, math.min(remaining / Kit.Fade, 1)
end

return table.freeze(Kit)
