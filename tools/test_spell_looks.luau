--!nonstrict
-- The everyday spells' casts live side by side, the old/new switch works, and a boss blow is drawn once from its contact cue.
-- The real SkillShowcase, SkillKit and BossImpacts on stub drawing. Nothing is seen here; tools/qa/vfx_preview draws.
local fs = require("@lune/fs")
local Scene = require("./rig_scene")
local passed, failed = 0, 0
local function check(name: string, ok: any) if ok then passed += 1 else failed += 1; print("FAIL " .. name) end end

local attributes, jobs = { AsuraNewSpellLooks = true }, {}
local task = { delay = function(t, f) local j = { At = t, Run = f }; table.insert(jobs, j); return j end, cancel = function() end, wait = coroutine.yield,
	spawn = function(f) local c = coroutine.create(f); assert(coroutine.resume(c)); return c end }
local workspace = { GetAttribute = function(_, k) return attributes[k] end }
local shared = { AsurasPath = { Shared = { PresentationAssets = {} } } }
local game = { GetService = function(_, n) return if n == "ReplicatedStorage" then shared else {} end }
local base = { game = game, workspace = workspace, task = task }
local function load(path, parent)
	local env = table.clone(base); env.script = { Parent = parent }
	return Scene.load("src/client/Controllers/" .. path .. ".luau", env)
end
local Kit = table.clone(load("SkillKit", {}))
Kit.folder = function() return {} end

local ended = {}
local function look(id)
	return { startup = function(cast) Kit.add(cast.Trove, function() ended[id] = (ended[id] or 0) + 1 end) end,
		release = function(cast) cast.Bag.Released = true end, pulse = function(cast) cast.Bag.Pulsed = true end }
end
local cinema = { new = function() return {} end, release = function() end, destroy = function() end }
local heard, asked, said, hushed = {}, 0, {}, 0
local silent = { preload = function() end, stance = function(foe, stance) table.insert(heard, foe.Id .. stance) end,
	spell = function(spell, phase) table.insert(said, spell .. phase); return { Destroy = function() hushed += 1 end } end, quiet = function() end }
local Showcase = load("SkillShowcase", { SkillKit = Kit, SkillCinema = cinema, SupernovaShow = look("Nova"), BlazingSunShow = look("Sun"), SutraShow = look("Sutra"),
	SkyShows = { Looks = { CelestialSupernova = look("NewNova"), BlazingSunAwakening = look("NewSun") } },
	SpellShows = { Looks = { ThunderclapPalm = look("Palm"), EmberCataclysm = look("Ember") }, clear = function() end, wards = function() asked += 1 end }, SpellFx = silent, SkillAudio = silent })
local V3 = Scene.V3
local me = { Id = 1, Model = {}, Root = { Position = V3.new(0, 0, 0), CFrame = Scene.CF.new(0, 0, 0) } }
local state = { Entities = { me }, Get = function(_, id) return if id == 1 then me else nil end, Own = function() return me end, OnCue = function() return function() end end }
local show = Showcase.new(state, nil)
local function cue(kind, spell) return Showcase.cue(show, { Kind = kind, Source = 1, Time = 0, Data = { spell = spell, position = V3.new(0, 0, 0), release = 0.4 } }) end

check("a ward already standing is looked for", asked == 1)
check("a new look takes its cue", cue("SpellStartup", "EmberCataclysm"))
cue("SpellRelease", "EmberCataclysm")
cue("SpellStartup", "ThunderclapPalm")
check("a palm leaves Ember's coming pillars alone", ended.Ember == nil and show.Everyday["1/EmberCataclysm"] ~= nil)
cue("SpellPulse", "EmberCataclysm")
check("a late pillar reaches its own cast", show.Everyday["1/EmberCataclysm"].Bag.Pulsed and not show.Everyday["1/ThunderclapPalm"].Bag.Pulsed)
cue("SpellInterrupted", "ThunderclapPalm")
check("an interrupt ends that spell only", ended.Palm == 1 and ended.Ember == nil)
cue("SpellStartup", "ThunderclapPalm"); cue("SpellStartup", "EmberCataclysm")
check("a cast that never released ends when another begins", ended.Palm == 2)
check("the same spell again replaces itself", ended.Ember == 1)
Showcase.cue(show, { Kind = "FoeStance", Source = 1, Time = 0, Data = { stance = "Listening" } })
Showcase.cue(show, { Kind = "FoeStance", Source = 99, Time = 0, Data = { stance = "Reach" } })
check("a foe's stance is heard from the foe, and a gone foe is quiet", #heard == 1 and heard[1] == "1Listening")
check("a new look keeps its own sounds, with no second set under it", #said == 0)
cue("SpellStartup", "Thunderfall"); cue("SpellRelease", "Thunderfall")
check("a spell with no new look is still heard", table.concat(said, ",") == "ThunderfallStartup,ThunderfallRelease")
state.IsAlive = function() return false end -- he fell with a hair of health left, so his Humanoid never died (Player feel, 24 Dec)
local body, before = me.Root, ended.Ember
me.Root = nil
coroutine.resume(show.Watch)
check("a caster whose body has only streamed out keeps his art", ended.Ember == before and next(show.Everyday) ~= nil)
me.Root = body
coroutine.resume(show.Watch)
check("a caster who falls takes his art with him", ended.Ember == 2 and next(show.Everyday) == nil)
Showcase.destroy(show)
check("nothing outlives the showcase", next(show.Everyday) == nil and ended.Ember == 2)
attributes.AsuraNewSpellLooks = nil
check("with no switch set every spell stays with SpellVfx", not cue("SpellStartup", "EmberCataclysm"))
cue("SpellRelease", "EmberCataclysm")
check("the old looks are heard, at the cast and at the release", said[3] == "EmberCataclysmStartup" and said[4] == "EmberCataclysmRelease")
cue("SpellStartup", "WindSlash"); cue("SpellInterrupted", "WindSlash")
check("an interrupted cast falls silent", hushed == 1 and #said == 5)
check("the switch leaves the signature spells", Showcase.handles("CelestialSupernova"))
for spell, id in { CelestialSupernova = "Nova", BlazingSunAwakening = "Sun" } do
	for _, new in { false, true } do
		attributes.AsuraNewSkyLooks = new or nil
		cue("SpellStartup", spell)
		local cast = show.Casts[1]
		cue("SpellRelease", spell); cue("SpellPulse", spell)
		check(id .. " keeps the great spells' one slot", cast and cast.Bag.Released and cast.Bag.Pulsed and next(show.Everyday) == nil)
		cue("SpellInterrupted", spell)
		check(id .. " is drawn by the look the sky switch asks for", (ended[id] or 0) == 1 and (ended["New" .. id] or 0) == (if new then 1 else 0) and show.Casts[1] == nil)
	end
end
attributes.AsuraNewSkyLooks = nil
attributes.AsuraNewSpellLooks = true

-- Boss blows: which cues draw. SpellFx answers any call; the first thing every blow asks for is the floor.
local drawn = 0
local anything
anything = setmetatable({}, { __index = function() return anything end, __call = function() return anything end,
	__mul = function() return anything end, __add = function() return anything end })
local fx = setmetatable({ floor = function() drawn += 1; error("drawn", 0) end, flatUnit = function(_, fallback) return fallback end }, { __index = function() return anything end })
base.NumberRange, base.Color3, base.Vector3, base.Enum = { new = function() return 0 end }, Scene.V3 and require("@lune/roblox").Color3, V3, require("@lune/roblox").Enum
local Impacts = load("BossImpacts", { SkillKit = Kit, SpellFx = fx, SkillAudio = silent, SpellShows = { Parts = {} } })
local function blow(kind, move)
	drawn = 0
	local ok, err = pcall(Impacts.cue, { Kind = kind, Source = 1, Time = 0, Data = { move = move, x = 0, y = 0, z = 4, ox = 0, oz = 20, radius = 30 } }, state)
	if not ok and err ~= "drawn" then print("  blow: " .. tostring(err)) end
	return drawn
end
for _, move in { "LightningSpear", "ThunderQuickstep", "IronCharge", "FeralClaws", "RidgeMaw" } do
	check(move .. " draws on contact, not on its warning", blow("BossStrike", move) == 1 and blow("Telegraph", move) == 0)
end
check("MeteorPounce draws on landing", blow("BossHazard", "MeteorPounce") == 1)
check("the hammer waits for the creator", blow("BossHazard", "ColossalHammer") == 0)
attributes.AsuraHammerImpact = true
check("the hammer draws once switched on", blow("BossHazard", "ColossalHammer") == 1)
attributes.AsuraNewSpellLooks = nil
check("with no switch set no blow draws", blow("BossStrike", "IronCharge") == 0)

-- The two great spells for real: the preview's own job runs each from its cast to its last ember on the shim, undrawn.
local luau = require("@lune/luau")
local function sources(folder)
	return setmetatable({}, { __index = function(_, name) local ok, text = pcall(fs.readFile, folder .. "/" .. name .. ".luau"); return if ok then text else nil end })
end
for _, spell in { "CelestialSupernova", "BlazingSunAwakening", "SutraOfMending" } do
	local job = luau.load(fs.readFile("tools/qa/vfx_preview/" .. (if spell == "SutraOfMending" then "spells" else "sky") .. ".luau"), { debugName = "sky", environment = { SPELL = spell } })()
	local left, sounds = nil, 0
	local ok, err = pcall(luau.load(fs.readFile("tools/qa/vfx_preview/preview.luau"), { debugName = "preview", environment = { __JOB = job, __CAM = { 0, 6, 14, 0, 3, 0 }, require = function() return require("./roblox_shim") end,
		__SOURCES = { Shared = sources("src/shared"), Simulation = sources("src/simulation"), Controllers = sources("src/client/Controllers") },
		print = function(line) left = left or string.match(line, "^LEFT (%d+)$"); if string.sub(line, 1, 5) == "SOUND" then sounds += 1 end end } }))
	if not ok then print("  " .. spell .. ": " .. tostring(err)) end
	check(spell .. " casts, lands, pulses and leaves nothing behind", ok and left == "0" and sounds >= 8)
end

do -- a streak flies point first: the engine puts the picture's right edge in front, ours are drawn with the point on top
	local text = string.gsub(fs.readFile("src/client/Controllers/SpellFx.luau"), "\r\n", "\n")
	local from = assert(string.find(text, "function Fx.burst(", 1, true))
	local body = "local Fx, Comfort = { count = function(n) return n end }, { flash = function(x) return x end }\n" .. string.sub(text, from, assert(string.find(text, "\nend\n", from, true)) + 4) .. "return Fx.burst"
	local R = require("@lune/roblox")
	local burst = luau.load(body, { debugName = "burst", environment = { Instance = { new = function() return { Emit = function() end } end }, Enum = R.Enum, NumberRange = R.NumberRange } })()
	local along = burst({}, 1, { Orientation = R.Enum.ParticleOrientation.VelocityParallel, Rotation = R.NumberRange.new(-20, 20) })
	local facing = burst({}, 1, { Rotation = R.NumberRange.new(-20, 20) })
	check("a streak flies point first", along.Rotation.Min == -110 and along.Rotation.Max == -70)
	check("what faces the player is turned as it was asked", facing.Rotation.Min == -20 and facing.Rotation.Max == 20)
end

local project = fs.readFile("default.project.json")
for _, name in { "SpellFx", "SpellShows", "SkyShows", "BossImpacts" } do
	check(name .. " is mapped into the place", string.find(project, "src/client/Controllers/" .. name .. ".luau", 1, true))
end
print(string.format("spell looks: %d passed, %d failed", passed, failed))
if failed > 0 then error("spell looks regression failed") end
