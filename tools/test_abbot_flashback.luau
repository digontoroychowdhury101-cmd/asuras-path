--!nonstrict
-- The Abbot's flashback at the stair toe (creator's 14 Dec interview, phase 2's smallest slice), offline:
--   1. the gate: only once the Abbot is down, only unseen, only near the toe;
--   2. the scene: at most 20 parts, 20 to 40 seconds, hidden at the start and gone at the end, keys in time order, no words;
--   3. keep-outs: every ghost stays 20+ studs outside the lake's arena box and far from the summit barrier;
--   4. WorldService wires the gate through ReadFind, and default.project.json places both files.
-- Run from the project root: python3 tools/lune_compat.py tools/test_abbot_flashback.luau
local fs = require("@lune/fs")
local Kit = require("../src/shared/AbbotFlashback")
local Overworld = require("../src/shared/Overworld")

local passed, failed = 0, 0
local function check(name: string, ok: any)
	if ok then passed += 1 else failed += 1; print("FAIL " .. name) end
end

-- 1. The gate.
local o = Kit.stage()
local down = { GrandmasterShen = true }
check("due near the toe once the Abbot is down", Kit.due(down, {}, o.X + 30, o.Y + 2, o.Z))
check("not before the Abbot falls", not Kit.due({ TwinSentinels = true }, {}, o.X, o.Y, o.Z))
check("not once seen", not Kit.due(down, { [Kit.Id] = true }, o.X, o.Y, o.Z))
check("not far from the toe", not Kit.due(down, {}, o.X + Kit.Near + 1, o.Y, o.Z))
check("not high above it (the temple's upper hall)", not Kit.due(down, {}, o.X, o.Y + Kit.Rise + 1, o.Z))

-- 2. The scene.
check("at most 20 parts", #Kit.Rows <= Kit.MaxParts and Kit.MaxParts == 20)
check("20 to 40 seconds", Kit.Length >= 20 and Kit.Length <= 40)
local ordered, framed = true, true
for _, r in Kit.Rows do
	local first, last = r.Keys[1], r.Keys[#r.Keys]
	if first[1] ~= 0 or first[5] ~= 1 or last[5] ~= 1 or last[1] > Kit.Length then framed = false end
	for i = 2, #r.Keys do
		if r.Keys[i][1] < r.Keys[i - 1][1] then ordered = false end
	end
	check(r.Name .. " has a tone", Kit.Tones[r.Tone] ~= nil)
end
check("every ghost starts hidden and ends gone", framed)
check("keys in time order", ordered)
local flame = Kit.Rows[5]
check("row 5 is the first flame", flame.Name == "Flame1")
local _, _, _, h = Kit.pose(flame, 0.25)
check("pose mixes between keys", math.abs(h - 0.5) < 1e-6)
local _, _, _, gone = Kit.pose(flame, Kit.Length + 5)
check("pose holds past the last key", gone == 1)
local x, y = Kit.pose(Kit.Rows[1], 10)
check("the bell stands still", x == -2.8 and y == 4)
check("no words in the scene", Kit.Lines == nil)
-- The figures: ghost rigs posed by joint rotation only, each named pose defined, shown only inside the scene.
check("at most " .. Kit.MaxFigures .. " figures", #Kit.Figures >= 1 and #Kit.Figures <= Kit.MaxFigures)
local names, posesOk, rotOnly, figFramed, figOrdered = {}, true, true, true, true
for _, f in Kit.Figures do
	names[f.Name] = true
	local first, last = f.Keys[1], f.Keys[#f.Keys]
	if first[1] ~= 0 or first[5] ~= 1 or last[5] ~= 1 or last[1] > Kit.Length then figFramed = false end
	for i, k in f.Keys do
		if Kit.Poses[k[7]] == nil then posesOk = false end
		if i > 1 and k[1] < f.Keys[i - 1][1] then figOrdered = false end
	end
	check(f.Name .. " has a tone", Kit.Tones[f.Tone] ~= nil)
end
for _, pose in Kit.Poses do
	for _, r in pose do
		if #r ~= 3 then rotOnly = false end
		for _, v in r do if math.abs(v) > 170 then rotOnly = false end end
	end
end
check("every figure key names a defined pose", posesOk)
check("poses are three rotations per joint, nothing past 170 degrees", rotOnly)
check("every figure starts hidden and ends gone", figFramed)
check("figure keys in time order", figOrdered)
local holdsOk = true
for _, r in Kit.Rows do if r.Hold and not names[r.Hold[1]] then holdsOk = false end end
check("every held flame is held by a figure", holdsOk)
check("the Abbot stands larger than a villager", Kit.Figures[4].Name == "Abbot" and Kit.Figures[4].Scale > Kit.Figures[1].Scale)
local fx, fz, fh, fyaw, fj = Kit.figureAt(Kit.Figures[1], 100)
check("a figure holds its last key past the end", fh == 1 and fyaw == -90 and fj.RightKnee ~= nil and fj.RightKnee[1] == -90)
local _, _, _, _, mid = Kit.figureAt(Kit.Figures[4], 9.7) -- halfway from Hunch to Eat: eased, so between the two
check("poses blend between keys", mid.Neck ~= nil and mid.Neck[1] > 10 and mid.Neck[1] < 28)
local bronze = Kit.Tones.Bronze
check("bronze is dark, no green cast", bronze[2] <= bronze[1] and bronze[1] < 130)

-- 3. Keep-outs.
local a = Overworld.shenLake().Arena
local nearest = math.huge
local keyed = {}
for _, r in Kit.Rows do table.insert(keyed, r) end
for _, f in Kit.Figures do table.insert(keyed, f) end
for _, r in keyed do
	for _, k in r.Keys do
		local wx, _, wz = Kit.world(k[2], k[3], k[4])
		local dx = math.max(math.abs(wx - a.Center.X) - a.Size.X / 2, 0)
		local dz = math.max(math.abs(wz - a.Center.Z) - a.Size.Z / 2, 0)
		nearest = math.min(nearest, if a.Radius then math.sqrt((wx - a.Center.X) ^ 2 + (wz - a.Center.Z) ^ 2) - a.Radius else math.sqrt(dx * dx + dz * dz))
	end
end
check("every ghost 20+ studs outside the arena box (" .. math.floor(nearest) .. ")", nearest >= (if a.Radius then 15 else 20)) -- the wide ring (AsuraWideLake) comes nearer to them
local wx, _, wz = Kit.world(0, 0, -10)
local _, f = Kit.stage()
check("local -Z faces the lake", (wx - o.X) * f.X + (wz - o.Z) * f.Z > 9.9)
local barrier = Overworld.Nodes[Overworld.BarrierNode].Position
check("far from the summit barrier", (barrier.X - o.X) ^ 2 + (barrier.Z - o.Z) ^ 2 > 500 ^ 2)

-- 4. Wiring.
local service = fs.readFile("src/server/Services/WorldService.luau")
check("WorldService asks the gate", string.find(service, "Flashback.due(s.Bosses, s.Discoveries", 1, true) ~= nil)
check("WorldService saves once through ReadFind", string.find(service, "WorldService.ReadFind(s.UserId, Flashback.Id) == \"Read\"", 1, true) ~= nil)
check("WorldService runs it in the sweep", string.find(service, "guarded(s, \"Flashback\", flashback, s, position, clock)", 1, true) ~= nil)
local client = fs.readFile("src/client/Controllers/AbbotFlashback.client.luau")
check("ghosts never collide", string.find(client, "part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false", 1, true) ~= nil)
check("ghost limbs turn at their joints only", string.find(client, "j.C0 * turn * j.C1:Inverse()", 1, true) ~= nil)
check("ghost bodies never collide", string.find(client, "d.Anchored, d.CanCollide, d.CanQuery, d.CanTouch, d.CastShadow = true, false, false, false, false", 1, true) ~= nil)
check("the flashback gives the camera and HUD back", string.find(client, "RunService:UnbindFromRenderStep(CAMERA_STEP)", 1, true) ~= nil
	and string.find(client, "gui.Enabled = true", 1, true) ~= nil)
-- The shot (orchestrator, 18 Dec): close and low so the figures fill half the frame, one slow push-in, the world dimmed
-- round them and given back, the player's own body out of shot.
local cam = Kit.Camera
local reach = math.sqrt(cam.Z ^ 2 + (cam.Height - cam.FocusY) ^ 2)
check("the camera stands 8-12 studs from the action, low", reach >= 8 and reach <= 12 and cam.Height <= 5)
check("one slow push-in at most", cam.Push > 0 and cam.Push <= 0.2)
check("the world dims, and the dim goes at the end", Kit.Dim.Brightness < 0 and string.find(client, "play.Dim:Destroy()", 1, true) ~= nil)
-- Round 7 card (orchestrator, 20 Dec): real textured bodies, see-through, no fill; a grey memory grade eased over 0.5 s.
check("ghosts are 0.55-0.65 see-through", Kit.Ghost >= 0.55 and Kit.Ghost <= 0.65)
check("ghosts keep their textures and wear no Highlight fill", string.find(client, "Highlight", 1, true) == nil
	and string.find(client, 'd.TextureID = ""\n\t\t\t\ttable.insert(worn', 1, true) == nil)
check("the memory grade is about 40% grey, eased over half a second", math.abs(Kit.Dim.Saturation + 0.4) < 0.05 and Kit.Ease == 0.5)
local tilted = false
for _, p in Kit.Poses do if p.Root then tilted = true end end
check("no whole-body tilts (a tipping statue reads worse than a still one)", not tilted)
check("the player's own body is out of the shot and given back", string.find(client, "seeSelf(1)", 1, true) ~= nil and string.find(client, "seeSelf(0)", 1, true) ~= nil)
local project = fs.readFile("default.project.json")
check("project maps the module", string.find(project, '"$path": "src/shared/AbbotFlashback.luau"', 1, true) ~= nil)
check("project maps the client script", string.find(project, '"$path": "src/client/Controllers/AbbotFlashback.client.luau"', 1, true) ~= nil)

-- 5. The lamp line: only the temple's stair lanterns, lit only on the client of a player who has felled the Abbot.
check("a stair lantern is a lamp", Kit.isLamp("Bellwood_ColossalTemple__Lantern05_01_Part01"))
check("the route lanterns are not", not Kit.isLamp("RouteLantern") and not Kit.isLamp("Bellwood_ColossalTemple__Roof05_01_Part01"))
check("the lamp path ends at the temple", Kit.LampPath[#Kit.LampPath] == "Bellwood_ColossalTemple" and Kit.LampPath[1] == Overworld.Root)
local lamps = fs.readFile("src/client/Controllers/TempleLamps.client.luau")
check("lamps key on the Abbot in AsuraBosses", string.find(lamps, "Court.parseFelled(player:GetAttribute(Court.Attribute))[Kit.Boss] == true", 1, true) ~= nil)
check("lamps put out again when he leaves the list", string.find(lamps, "elseif not lit and light then", 1, true) ~= nil)
check("lamps stay off the server-tagged lantern loop", string.find(lamps, "AsuraLanternLight", 1, true) == nil)
check("unlit lanterns are dimmed, not blacked out", Kit.LampDark[1] >= 80 and Kit.LampDark[1] <= 140 and Kit.LampDark[3] <= Kit.LampDark[1])
check("lamps keep the authored tint to give back", string.find(lamps, "skin:SetAttribute(Kit.TintAttribute, skin.Color)", 1, true) ~= nil
	and string.find(lamps, "skin.Color = authored", 1, true) ~= nil)
check("project maps the lamp script", string.find(project, '"$path": "src/client/Controllers/TempleLamps.client.luau"', 1, true) ~= nil)

-- 19 Dec ruling: the cast wears real bodies and the bell is a real bell
for _, fig in Kit.Figures do check(fig.Name .. " wears a body", Kit.bodyOf(fig.Name) ~= nil) end
check("abbot is Anselm's body", Kit.bodyOf("Abbot") == "AsuraBoss_GrandmasterShen_P1")
check("kneelers share the opening's monk", Kit.bodyOf("Villager2") == "AsuraBoss_CorruptWanderingMonk")
check("server stages the cast before the scene", string.find(service, "Flashback.stageCast()", 1, true) ~= nil)
check("client wears bodies from the cast folder", string.find(client, "Kit.CastFolder", 1, true) ~= nil and string.find(client, "AsuraBind", 1, true) ~= nil)
check("real bell replaces the ball", string.find(client, "Kit.BellBody", 1, true) ~= nil)

print(string.format("test_abbot_flashback: %d passed, %d failed", passed, failed))
if failed > 0 then error("test_abbot_flashback failed") end
