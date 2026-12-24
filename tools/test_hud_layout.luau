--!nonstrict
-- Lune regression for playtest findings #12, #17, #18, #33, #34, #35, #36 (batch 04).
-- Run from the project root: lune run tools/test_hud_layout.luau
-- Layout geometry at small/wide viewports, HUD visibility transitions, crowd plate rules, health
-- layer wording, duo identification, CoreGui policy and source wiring. Rules, fakes and source
-- checks only: no rendered pixels — Studio captures remain the visual acceptance.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox") :: any

local passed, failed = 0, 0
local function check(name: string, condition: any)
	if condition then passed += 1 else failed += 1; print("FAIL " .. name) end
end
local function load(path: string, env: { [string]: any }?): any
	local e = table.clone(env or {})
	e.Color3, e.Vector3, e.Vector2 = roblox.Color3, roblox.Vector3, roblox.Vector2
	return luau.load(fs.readFile(path), { debugName = path, environment = e })()
end
local function src(path: string): string return fs.readFile(path) end
local function has(path: string, text: string): boolean return string.find(src(path), text, 1, true) ~= nil end
local C = "src/client/Controllers/"
local stubScript = { Parent = { WaitForChild = function(_, name) return name end } }

-- 1. Reserved regions at small and wide desktop viewports (#33).
local Layout = load(C .. "HudLayout.luau")
local viewports = { { 1024, 576 }, { 1280, 720 }, { 1366, 768 }, { 1920, 1080 }, { 2560, 1080 }, { 3440, 1440 } }
local cardW, cardH = 2 * 300 + 28, 46 + 10 * 26 -- ControlsCard: two columns of 20 InputMap rows
for _, v in viewports do
	local w, h = v[1], v[2]
	local tag = w .. "x" .. h
	local scale, modal = Layout.modal(w, h, cardW, cardH)
	for _, other in { "ActionBar", "Vitals", "Spells", "Minimap", "Objective", "Compass", "Codex", "ControlsPill" } do
		check(tag .. " controls card clear of " .. other, not Layout.overlaps(modal, Layout.rect(other, w, h)))
	end
	check(tag .. " controls text stays readable (" .. string.format("%.2f", scale) .. ")", 17 * scale >= 11)
	check(tag .. " card on screen", modal.X >= 0 and modal.Y >= 0 and modal.X + modal.W <= w and modal.Y + modal.H <= h)
	local pill = Layout.rect("ControlsPill", w, h)
	for _, other in { "ActionBar", "Vitals", "Minimap", "Codex", "Spells" } do
		check(tag .. " pill clear of " .. other, not Layout.overlaps(pill, Layout.rect(other, w, h)))
	end
	check(tag .. " vitals clear of action bar", not Layout.overlaps(Layout.rect("Vitals", w, h), Layout.rect("ActionBar", w, h)))
	local vitals, actions = Layout.rect("Vitals", w, h), Layout.rect("ActionBar", w, h)
	check(tag .. " vitals centred just above actions", math.abs(vitals.X + vitals.W / 2 - w / 2) < 1e-6 and math.abs(actions.Y - vitals.Y - vitals.H - 10) < 1e-6)
	check(tag .. " boss strip clear of objective", not Layout.overlaps(Layout.rect("Boss", w, h), Layout.rect("Objective", w, h)) or w < 1300)
	-- Film 10 (20 Dec 2026): the desktop boss block moved off the player's legs to top centre, under the compass.
	local bossRect, compass = Layout.rect("Boss", w, h), Layout.rect("Compass", w, h)
	check(tag .. " boss block a clear gap under the compass", math.abs(bossRect.Y - compass.Y - compass.H - Layout.BossGap) < 1e-6
		and Layout.BossGap >= 12 and not Layout.overlaps(bossRect, compass))
	check(tag .. " boss block within the hotbar", bossRect.W <= actions.W + 1e-6 and bossRect.W >= 300 and math.abs(bossRect.X + bossRect.W / 2 - w / 2) < 1e-6)
	check(tag .. " boss block (Twins rows too) in the top quarter", bossRect.Y + 110 < h * 0.4)
	for _, other in { "Minimap", "Vitals", "ActionBar", "Codex", "ControlsPill", "Training" } do
		check(tag .. " boss block clear of " .. other, not Layout.overlaps(bossRect, Layout.rect(other, w, h)))
	end
	check(tag .. " toast clear of the vitals", not Layout.overlaps(Layout.toastRect(w, h), vitals))
	-- The report's case: the old dock (bottom-centre, 16 px up, 0.75 scale) sat on the action bar.
	local f = Layout.factor(h)
	local old = { X = (w - cardW * 0.75 * f) / 2, Y = h - 16 - cardH * 0.75 * f, W = cardW * 0.75 * f, H = cardH * 0.75 * f }
	check(tag .. " legacy dock overlapped the action bar", Layout.overlaps(old, Layout.rect("ActionBar", w, h)))
end
-- F08 (Studio 1221x503): the training card sat in the left column over the Codex button and pill.
for _, v in { { 1221, 503 }, { 1096, 604 }, table.unpack(viewports) } do
	local w, h = v[1], v[2]
	local training = Layout.rect("Training", w, h)
	for _, other in { "ActionBar", "Vitals", "Spells", "Minimap", "Objective", "Compass", "Codex", "ControlsPill" } do
		check(w .. "x" .. h .. " training card clear of " .. other, not Layout.overlaps(training, Layout.rect(other, w, h)))
	end
	-- F08 (Studio 1221x503): "At your lowered ceiling · gourd kept · rest restores…" ran under the card.
	local toast = Layout.toastRect(w, h)
	check(w .. "x" .. h .. " toast clear of the training card", not Layout.overlaps(toast, training))
	check(w .. "x" .. h .. " toast clear of the vitals", not Layout.overlaps(toast, Layout.rect("Vitals", w, h)))
	check(w .. "x" .. h .. " toast keeps a readable width", toast.W >= 220)
end
local narrowToast = Layout.toastRect(740, 320)
check("short safe viewports keep a readable toast band", narrowToast.W >= 240 and narrowToast.X > 0)
check("toast built from its reserved band and wraps", has(C .. "InterfaceController.luau", "HudLayout.toastRect(gui.AbsoluteSize.X, gui.AbsoluteSize.Y)")
	and has(C .. "InterfaceController.luau", "TextWrapped = true,"))
check("training card placed from its reserved region", has(C .. "TutorialController.luau", "Layout.Regions.Training") and not has(C .. "TutorialController.luau", "UDim2.new(0, 24, 0.46, 0)"))
-- Mirrored constants must match the components they describe.
local kit = src(C .. "HudKit.luau")
check("factor mirrors HudKit", string.find(kit, "REFERENCE_HEIGHT = 900", 1, true) and string.find(kit, "MIN_FACTOR = 0.7", 1, true) and string.find(kit, "MAX_FACTOR = 1.35", 1, true))
check("action bar bottom from layout", has(C .. "ActionBar.luau", "HudLayout") and has(C .. "ActionBar.luau", "ActionBarBottom"))
check("vitals plate uses centred stack geometry", has(C .. "InterfaceController.luau", "-HudLayout.vitalsBottom(gui.AbsoluteSize.Y)")
	and has(C .. "InterfaceController.luau", "local size = HudLayout.Regions.Vitals.Size"))
check("minimap geometry", has(C .. "SakuraMinimap.luau", "Position = UDim2.fromOffset(20, 66)") and has(C .. "SakuraMinimap.luau", "bindScale(root, 0.82)"))
check("objective geometry", has(C .. "ObjectiveController.luau", "Position = UDim2.new(1, -20, 0, 64), Size = UDim2.fromOffset(360, 98)"))
check("spell cluster geometry", has(C .. "SpellHud.luau", "Position = UDim2.new(1, -24, 1, -24)")
	and has(C .. "SpellHud.luau", "bindScale(root, Layout.SpellBase)") and has(C .. "SpellHud.luau", "Layout.SpellSize[1], Layout.SpellSize[2]"))
check("spell cluster: off touch only Arsenal, the bar's 1 and E carry the spells (15 Dec)", has(C .. "SpellHud.luau", "(c.Button.Parent :: Frame).Visible, c.Name.Visible = touchLayout, touchLayout")
	and has(C .. "SpellHud.luau", "if s and cooling and touchLayout then"))
check("codex button geometry (its HudLayout region)", has(C .. "DialogueController.luau", "local slot=Layout.Regions.Codex")
	and has(C .. "DialogueController.luau", "codex.Position=UDim2.new(slot.At[1],slot.Offset[1],slot.At[2],slot.Offset[2])"))
check("controls plate shares the Codex plate's column, width and scale", Layout.Regions.ControlsPill.Offset[1] == Layout.Regions.Codex.Offset[1]
	and Layout.Regions.ControlsPill.Size[1] == Layout.Regions.Codex.Size[1]
	and Layout.Regions.ControlsPill.Base == Layout.Regions.Codex.Base and Layout.Regions.ControlsPill.At[2] == Layout.Regions.Codex.At[2])
for _, h in { 390, 420, 450, 503, 720, 1080, 1440 } do -- film 367: at 390 the map lay over the word Controls. In the space below the top bar
	local drop, map = Layout.columnDrop(h), Layout.rect("Minimap", h * 16 / 9, h)
	local top = (h - 58) * 0.55 - 40 + drop
	check("the map leaves the Controls plate free at " .. h, map.Y + map.H <= top)
	check("the Codex plate stays on screen at " .. h, top + 70 <= h - 58)
	check("ordinary windows keep the plates' place at " .. h, h < 480 or drop == 0)
end
check("both plates step down together", has(C .. "ControlsCard.luau", "slot.Offset[2] + Layout.columnDrop(v.Y)") and has(C .. "DialogueController.luau", "slot.Offset[2]+Layout.columnDrop(v.Y)"))
check("card uses the reserved band", has(C .. "ControlsCard.luau", "Layout.modal") and not has(C .. "ControlsCard.luau", "UDim2.new(0.5, 0, 1, -16)"))
check("vitals bound once (no competing scales)", not has(C .. "InterfaceController.luau", "frame.Destroying:Once(HudKit.bindScale(frame, 0.78))"))

-- 2. Visibility transitions restore exactly (#18).
local Visibility = load(C .. "HudVisibility.luau", { game = { GetService = function() return { Enabled = true } end } })
local function flags(o) return { Death = o.Death == true, Prologue = o.Prologue == true, Dialogue = o.Dialogue == true, Altar = o.Altar == true, Boss = o.Boss == true } end
local function same(a, b) for k, v in a do if b[k] ~= v then return false end end return true end
local base = Visibility.resolve(flags({}))
check("exploring shows every layer but the boss bar", base.Combat and base.Vitals and base.Decor and base.Guidance and base.Prompts and base.Notices and not base.Boss)
local dead = Visibility.resolve(flags({ Death = true, Boss = true }))
check("death hides combat, vitals, boss, decor, prompts, guidance, notices",
	not (dead.Combat or dead.Vitals or dead.Boss or dead.Decor or dead.Prompts or dead.Guidance or dead.Notices))
local prologue = Visibility.resolve(flags({ Prologue = true }))
check("prologue hides combat, decor and prompts", not (prologue.Combat or prologue.Decor or prologue.Prompts or prologue.Guidance))
local talk = Visibility.resolve(flags({ Dialogue = true }))
check("dialogue hides combat labels, petals and prompts but keeps notices", not (talk.Combat or talk.Decor or talk.Prompts) and talk.Notices)
local altar = Visibility.resolve(flags({ Altar = true }))
check("altar menu only hides guidance", altar.Combat and altar.Decor and not altar.Guidance)
local duel = Visibility.resolve({ Death = false, Prologue = false, Dialogue = false, Altar = false, Boss = true, Duel = true })
check("opening duel keeps combat, vitals and the foe bar, hides decor, guidance, pointer and prompts",
	duel.Combat and duel.Vitals and duel.Boss and not (duel.Decor or duel.Guidance or duel.Pointer or duel.Prompts))
local boss = Visibility.resolve(flags({ Boss = true }))
local sequence = { {}, { Boss = true }, { Boss = true, Death = true }, { Death = true }, {}, { Dialogue = true }, {}, { Prologue = true }, {} }
local ok = true
for _, step in sequence do
	local layers = Visibility.resolve(flags(step))
	if step.Death == nil and step.Dialogue == nil and step.Prologue == nil and not same(layers, if step.Boss then boss else base) then ok = false end
end
check("prologue/death/dialogue round trips leave no stale layer", ok)

-- 3. Crowded and focused nameplates (#34).
local Plates = load(C .. "PlateLayout.luau")
local two = Plates.arrange({ { Id = 1, X = 600, Y = 300, Distance = 10, Focus = false, Warning = false }, { Id = 2, X = 640, Y = 310, Distance = 12, Focus = false, Warning = false } })
check("two nearby enemies: both named", two[1].Mode == "Full" and two[2].Mode == "Full")
check("two nearby enemies: second plate lifted clear", two[1].Lift == 0 and 310 - two[2].Lift <= 300 - Plates.Gap.Y)
local focus = Plates.arrange({ { Id = 1, X = 600, Y = 300, Distance = 10, Focus = true, Warning = true }, { Id = 2, X = 900, Y = 300, Distance = 5, Focus = false, Warning = false } })
check("target plate foe keeps only its warning overhead", focus[1].Mode == "Focus" and focus[2].Mode == "Full")
local crowd = {}
for i = 1, 9 do table.insert(crowd, { Id = i, X = 500 + i * 10, Y = 300, Distance = i, Focus = false, Warning = i == 9 }) end
local placed = Plates.arrange(crowd)
local count = { Full = 0, Compact = 0, Hidden = 0 }
for _, p in placed do count[p.Mode] += 1 end
check("crowd: three named plates", count.Full == Plates.MaxFull)
check("crowd: budget hides far foes", count.Hidden == 2 and placed[8].Mode == "Hidden")
check("crowd: a winding-up foe always shows", placed[9].Mode == "Compact")
check("crowd: lift is bounded", placed[3].Lift <= Plates.MaxLift)
local tie = Plates.arrange({ { Id = 7, X = 0, Y = 0, Distance = 5, Focus = false, Warning = false }, { Id = 3, X = 0, Y = 0, Distance = 5, Focus = false, Warning = false } })
check("equal range ordering is stable by id", tie[3].Lift == 0 and tie[7].Lift == Plates.Gap.Y)
-- Review 2b: -59.2344504591238 - 46 rounds so that |otherY - y| stays just under 46; the old loop lifted onto the same y forever.
local rounding = Plates.arrange({ { Id = 1, X = 0, Y = -59.2344504591238, Distance = 1, Focus = false, Warning = false },
	{ Id = 2, X = 0, Y = -60, Distance = 2, Focus = false, Warning = false } })
check("a lift that rounds back onto the same height still ends, one gap above", rounding[1].Lift == 0
	and math.abs(rounding[2].Lift - (-60 - (-59.2344504591238 - Plates.Gap.Y))) < 1e-9)

-- 4. Health layers, flask and currency wording (#12, #35).
local Tags = load(C .. "VitalsTags.luau", { script = stubScript, require = function() return { Colors = {} } end })
local function snap(o) return { MaxHP = 106, ActiveHP = o.Active or 80, RecoverableHP = o.Rec or 0, PermanentDeficit = o.Lost or 0, RallyActive = o.Rally == true, RallyRemaining = o.Left or 0 } end
local rally, ceiling = Tags.texts(snap({ Rec = 12, Rally = true, Left = 2.36 }))
check("rally window: countdown and action", rally == "RALLY 2.4s · strike back" and ceiling == "")
rally = Tags.texts(snap({ Rec = 12 }))
check("after the window: flask restores recoverable", rally == "+12 recoverable · flask")
rally, ceiling = Tags.texts(snap({ Lost = 11.6 }))
check("reduced ceiling: lasting loss and rest", rally == "" and ceiling == "▼ max −12 · rest restores")
check("full health: no tags", select(1, Tags.texts(snap({ Active = 106 }))) == "" and select(2, Tags.texts(snap({ Active = 106 }))) == "")
check("flask pips are shapes", Tags.flask(1, 3) == "FLASK ◆◇◇" and Tags.flask(0, 3) == "FLASK ◇◇◇" and Tags.flask(0, 0) == "FLASK —")
local ic = src(C .. "InterfaceController.luau")
check("the Discovery stinger plays on the Music bus at its own pitch, so a voice line ducks it",
	string.find(ic, 'Audio.group(Audio.play("Discovery", SoundService, 0.40, false, 1), "Music")', 1, true) ~= nil)
check("currency labelled as essence, Qi stays spell energy", string.find(ic, 'string.format("%d ESSENCE", saved + unsaved)', 1, true)
	and string.find(ic, 'Name = "QiValue"', 1, true) and string.find(ic, 'self.QiText.Text = string.format("%d / %d", math.floor(snapshot.Qi), maxQi)', 1, true))
check("boss reward no longer calls currency Qi", not string.find(ic, "Qi essence", 1, true))
check("low flask pulses", string.find(ic, "elixirs <= 1", 1, true) ~= nil)

-- 5. Twins: separate, stable identification (#17).
local InputMap = load("src/shared/InputMap.luau")
local chain = setmetatable({}, { __index = function(t) return function() return t end end })
local Duo = load(C .. "DuoBars.luau", { script = stubScript, game = { GetService = function() return chain end },
	require = function(name) if name == "HudKit" or name == "SakuraKit" then return { Colors = {}, Palette = {} } end return InputMap end })
check("duo sigils are distinct shapes", #Duo.Sigils >= 2 and Duo.Sigils[1] ~= Duo.Sigils[2])
check("duo switching hint uses the lock binding", Duo.lockKey("Keyboard") == "X" and Duo.lockKey("Gamepad") == "R3")
for _, part in Duo.Replaced do
	check("merged boss part " .. part .. " exists to be replaced", string.find(ic, '"' .. part .. '"', 1, true) or has(C .. "BossHud.luau", '"' .. part .. '"'))
end
check("intro binds the duo strip", string.find(ic, "DuoBars.bind(self.Duo, self.BossMembers", 1, true) ~= nil)
local _, clears = string.gsub(ic, "DuoBars.clear%(self.Duo%)", "")
check("defeat and reset clear the duo strip", clears >= 2)

-- 6. One source per value: CoreGui policy (#34).
local calls = {}
local starter = { SetCoreGuiEnabled = function(_, kind, on) table.insert(calls, kind .. "=" .. tostring(on)) end }
local Enum = { CoreGuiType = { Health = "Health", PlayerList = "PlayerList", Chat = "Chat" },
	HumanoidHealthDisplayType = { AlwaysOff = "AlwaysOff" }, HumanoidDisplayDistanceType = { None = "None" } }
local Policy = load(C .. "CoreGuiPolicy.luau", { game = { GetService = function() return starter end }, Enum = Enum })
local enemy = { Kind = "Enemy", Boss = false, Humanoid = { HealthDisplayType = "DisplayWhenDamaged", DisplayDistanceType = "Viewer" } }
local npc = { Kind = "Npc", Boss = false, Humanoid = { HealthDisplayType = "DisplayWhenDamaged", DisplayDistanceType = "Viewer" } }
local added
local stop = Policy.start({ Entities = { enemy }, OnEntityAdded = function(_, fn) added = fn; return function() added = nil end end })
added(npc)
check("default health bar and player list off", table.find(calls, "Health=false") and table.find(calls, "PlayerList=false"))
check("chat and other core UI untouched", table.find(Policy.Disabled, "Chat") == nil and #Policy.Disabled == 2)
check("enemy overhead default name/health hidden", enemy.Humanoid.HealthDisplayType == "AlwaysOff" and enemy.Humanoid.DisplayDistanceType == "None")
check("friendly NPC keeps its name", npc.Humanoid.DisplayDistanceType == "Viewer" and npc.Humanoid.HealthDisplayType == "AlwaysOff")
stop()
check("teardown restores CoreGui", table.find(calls, "Health=true") and added == nil)
-- A humanoid that streams in after its entity is tracked (10 Dec Studio: every enemy showed the engine name).
local onChild
local late = { Kind = "Enemy", Boss = false, Model = { ChildAdded = { Connect = function(_, fn) onChild = fn end } } }
local stop2 = Policy.start({ Entities = { late }, OnEntityAdded = function() return function() end end })
local lateHumanoid = { HealthDisplayType = "DisplayWhenDamaged", DisplayDistanceType = "Viewer", IsA = function(_, c) return c == "Humanoid" end }
onChild(lateHumanoid)
check("a late-arriving enemy humanoid loses the engine name and health", lateHumanoid.HealthDisplayType == "AlwaysOff" and lateHumanoid.DisplayDistanceType == "None")
stop2()
local afterStop = { HealthDisplayType = "DisplayWhenDamaged", DisplayDistanceType = "Viewer", IsA = function(_, c) return c == "Humanoid" end }
onChild(afterStop)
check("after teardown a late humanoid is left alone", afterStop.DisplayDistanceType == "Viewer")

-- 7. Grimdark motif and effect priority (#36 + aesthetic request).
local navHudKit = load(C .. "HudKit.luau", { game = { GetService = function() return {} end }, Enum = roblox.Enum })
local Sakura = load(C .. "SakuraKit.luau", { script = stubScript, require = function() return navHudKit end })
for _, key in { "BloodPetal", "EmberPetal" } do
	local c = Sakura.Colors[key]
	check(key .. " is blood red, not pink", c.R > 0.4 and c.G < c.R * 0.25 and c.B < c.R * 0.3)
end
check("radar stays off inside the overworld frame even with no region (position passed to isLobby)", has(C .. "SakuraHud.luau", "WorldMap.isLobby(Players.LocalPlayer:GetAttribute(\"AsuraRegion\"), root and root.Position.X, root and root.Position.Z)"))
check("petals use the blood palette", has(C .. "SakuraHud.luau", "C.BloodPetal") and not has(C .. "SakuraHud.luau", "C.Sakura else C.Blossom"))
local flowers = 0
for _, name in fs.readDir(C) do
	local _, n = string.gsub(src(C .. name), "%.flower%(", "")
	flowers += n
end
check("no five-petal blossom motif remains", flowers == 0 and not string.find(src(C .. "SakuraKit.luau"), "function Kit.flower", 1, true))
check("compass and medallions draw the seal crest", has(C .. "SakuraCompass.luau", "Sakura.crest") and has(C .. "SakuraKit.luau", "Kit.crest(disc"))
local callouts = src(C .. "CombatCallouts.luau")
check("perilous warning outranks other callouts", string.find(callouts, "WARNING, CRITICAL, INFO = 3, 2, 1", 1, true) and string.find(callouts, "rank < view.Priority", 1, true))
check("damage numbers yield while a warning is up", string.find(callouts, "view.WarnUntil then size", 1, true) ~= nil)
check("perilous counter is a callout, not a toast", has(C .. "CombatHud.luau", "Callouts.warn") and not string.find(ic, 'ShowToast("Perilous!', 1, true))

-- 8. Runtime wiring.
check("bootstrap applies the CoreGui policy", has("src/client/Bootstrap.client.luau", "CoreGuiPolicy.start(state)"))
for _, file in { "CombatHud", "SakuraHud", "ControlsCard", "ObjectiveController", "SpellController", "InterfaceController", "DialogueController" } do
	check(file .. " follows HudVisibility", has(C .. file .. ".luau", "Visibility"))
end
check("dialogue publishes its open state", has(C .. "DialogueController.luau", "self.UI.DialogueOpen=true") and has(C .. "DialogueController.luau", "self.UI.DialogueOpen=false"))
check("death screen names loss, wake point and goal", string.find(ic, "You will wake at", 1, true) and string.find(ic, "reclaim it from your bloodstain", 1, true))
local project = src("default.project.json")
for _, name in { "HudVisibility", "HudLayout", "PlateLayout", "DuoBars", "VitalsTags", "CoreGuiPolicy" } do
	check(name .. " registered and strict", string.find(project, "Controllers/" .. name .. ".luau", 1, true) and string.sub(src(C .. name .. ".luau"), 1, 9) == "--!strict")
end

-- 10 Dec: an open reading page (the M1-03 ledger) gives the screen to the page; the hint waits for it to close.
local reading = Visibility.resolve({ Death = false, Prologue = false, Dialogue = false, Altar = false, Boss = true, Reading = true })
check("a reading page hides plates, the target bar, guidance and prompts but keeps vitals, boss and notices",
	not (reading.Combat or reading.Guidance or reading.Prompts or reading.Pointer) and reading.Vitals and reading.Boss and reading.Notices)
check("the ledger panel sets and clears the reading flag", has(C .. "LedgerPanel.luau", "Visibility.setReading(true)") and has(C .. "LedgerPanel.luau", "Visibility.setReading(false)"))
check("the tutorial holds its hint while a page is open", has(C .. "TutorialController.luau", "or Visibility.reading()"))

print(string.format("hud layout: %d passed, %d failed", passed, failed))
if failed > 0 then error("hud layout regression failed") end
