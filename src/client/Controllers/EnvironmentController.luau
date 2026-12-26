--!strict
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local CollectionService = game:GetService("CollectionService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("AsurasPath")
local Profiles = require(Shared.Shared.EnvironmentProfiles)
local Assets = require(Shared.Shared.PresentationAssets)
local World = require(Shared.Shared.WorldDefinitions)
local Layout = require(Shared.Shared.LandmarkLayout) :: any
local Ash = require(script.Parent.ArenaAsh)
local LakeLook = require(Shared.Shared.LakeLook) :: any
local LakeLight = require(script.Parent.LakeLight) :: any
local Controller = {}
Controller.__index = Controller
-- The sun moves in whole steps, never by tween. A ClockTime change re-renders the shadow maps, and the composed clock had
-- written it on every frame: at the Vesperhold gate render CPU p95 fell from 30.8 ms to 9.7 ms once it stepped
-- (R&D pass, Dec 2026, outputs/research/asuras-path-development/perf-baseline.md).
-- A step is 30 game seconds, an eighth of a degree of sun: 19 writes in 12 s at the overworld's clock rate.
local SUN_STEP = 1 / 120 -- hours

-- The clock value to write now, or nil while the sun is still within half a step of `target`. Shortest way round the dial.
function Controller.sunStep(target: number, current: number): number?
	local snapped = (math.floor(target / SUN_STEP + 0.5) * SUN_STEP) % 24
	local gap = math.abs(snapped - current)
	gap = math.min(gap, 24 - gap)
	return if gap >= SUN_STEP * 0.5 then snapped else nil
end

-- Preloads `ids` FETCH_BATCH at a time and asks again, at most twice, for any that report Failure. One PreloadAsync of all
-- 865 Hollow maps left 753 Failed for the session, drawn white; 64 at a time, 839 loaded (perf-lag, 10 Dec 2026,
-- outputs/perf/2026-12/runs/1p-studio-2026-12-10-bellwood-textures.md). Returns the ids still failing.
local FETCH_BATCH = 64
function Controller.fetchMaps(provider: any, ids: { string }): { string }
	local todo = ids
	for _ = 1, 3 do
		local failed = {}
		for i = 1, #todo, FETCH_BATCH do
			local batch, loaded = table.move(todo, i, math.min(i + FETCH_BATCH - 1, #todo), 1, {}), {}
			-- Keyed by the asset number, so the callback's spelling of the id does not matter.
			pcall(provider.PreloadAsync, provider, batch, function(id: string, status)
				if status == Enum.AssetFetchStatus.Success then loaded[string.match(id, "(%d+)$") or id] = true end
			end)
			-- Anything not reported Success (Failure, TimedOut, no callback before an error) is asked again.
			for _, id in batch do
				if not loaded[string.match(id, "(%d+)$") or id] then table.insert(failed, id) end
			end
		end
		todo = failed
		if #todo == 0 then break end
	end
	return todo
end

-- A composed-clock jump wider than SWEEP_GAP hours (a night fight lighting its arena at 14:24, the way in from the lobby)
-- would carry the sun across the sky in one frame. It walks round the dial instead, the short way, over the light's own
-- tween time, never quicker than EffectsPreference's 0.35 s ramp. Ordinary drift (about 0.003 h an update) still snaps.
local SWEEP_GAP = 0.1 -- hours
local SWEEP_SECONDS = 1.2
local function aimClock(self: any, target: number, duration: number): number
	local sweep = self.Sweep
	if not sweep then
		if math.abs((target - Lighting.ClockTime + 12) % 24 - 12) <= SWEEP_GAP then return target end
		sweep = { From = Lighting.ClockTime, Start = self.Now, Duration = duration }
		self.Sweep = sweep
	end
	local t = (self.Now - sweep.Start) / sweep.Duration
	if t >= 1 then self.Sweep = nil end
	return (sweep.From + ((target - sweep.From + 12) % 24 - 12) * math.min(t, 1)) % 24
end

function Controller.new(state: any, weather: any?): any
	local self = setmetatable({ State = state, Weather = weather, Key = "", Elapsed = 1, Now = 0, Phase = 1, Boss = "", Tweens = {} }, Controller)
	self.Ash = Ash.new()
	self.Sky = {}
	local sky = Lighting:FindFirstChildOfClass("Sky")
	if sky then for _, face in {"Bk","Dn","Ft","Lf","Rt","Up"} do self.Sky[face] = (sky :: any)["Skybox"..face] end end
	self.Disconnect = state:OnCue(function(cue: any)
		if cue.Kind == "BossPhase" and Players.LocalPlayer:GetAttribute("AsuraEncounter") == cue.Data.boss then
			self.Phase = math.max(self.Phase, tonumber(cue.Data.phase) or 1)
		end
	end)
	return self
end
local function applySky(self: any, key: string)
	local sky = Lighting:FindFirstChildOfClass("Sky")
	if sky then
		local kind = Profiles.skyFor(key)
		local night = kind == "Night"
		sky.CelestialBodiesShown = not night
		sky.StarCount = if sky.CelestialBodiesShown then 500 else 0
		local set = if night then Assets.Sky elseif kind == "Sunset" then Assets.SunsetSky else nil
		for face, suffix in {Back="Bk",Down="Dn",Front="Ft",Left="Lf",Right="Rt",Up="Up"} do
			local id = if set then set[face] else nil
			local value=if id and id~="" then id else self.Sky[suffix]
			if value then (sky :: any)["Skybox"..suffix]=value end
		end
	end
end
-- Inside the Hollow's vault: no sky at all, and no global shadows, since the vault would shadow every surface even where the
-- engine culls it from view (mac-97). The sky still lights PBR stone: pure black left the temple a dark mass, so all six faces take one
-- flat dark-teal image with soft mottling (win-83, uploaded 2026-11-23, decal 111215040387593), the colour of the vault's glow.
local CAVE_SKY = "rbxassetid://83866687618973"
-- `lake`: the vault in its new look (LakeLook). Its lamps can only cast shadows with the global ones on; its profiles have no sun to block.
local function setCave(self: any, cave: boolean, lake: boolean)
	if cave == (self.Cave == true) and lake == (self.Lake == true) then return end
	if cave and not self.Cave then self.Shadows = Lighting.GlobalShadows end
	self.Cave, self.Lake = cave, lake
	if cave then
		Lighting.GlobalShadows = false
		if lake then Lighting.GlobalShadows = true end
		local sky = Lighting:FindFirstChildOfClass("Sky")
		if sky then
			sky.CelestialBodiesShown, sky.StarCount = false, 0
			for _, suffix in {"Bk","Dn","Ft","Lf","Rt","Up"} do (sky :: any)["Skybox"..suffix] = if lake and LakeLook.Faces then LakeLook.Faces[suffix] else CAVE_SKY end
		end
	else
		Lighting.GlobalShadows = if self.Shadows == nil then true else self.Shadows
	end
	local air = Lighting:FindFirstChild("CB_Atmosphere") :: any
	if air and not lake then air.StartDistance = 0 end -- only the lake's profiles name it, so no other one would set it back
end
function Controller.Update(self: any, dt: number)
	local actor = self.State:Own()
	self.Ash:Update(dt,if actor and actor.Root then actor.Root.Position else nil,self.Key)
	self.Elapsed += dt
	self.Now += dt
	if self.Elapsed < 0.2 then return end
	self.Elapsed = 0
	local own = self.State:Own()
	if not own or not own.Root then return end
	local boss = Players.LocalPlayer:GetAttribute("AsuraEncounter") or ""
	local foe: BasePart? = nil
	if boss ~= self.Boss then self.Boss, self.Phase = boss, 1 end
	for _, e in self.State.Entities do
		if boss ~= "" and e.Model:GetAttribute("AsuraEncounter") == boss then
			self.Phase = math.max(self.Phase, tonumber(e.Model:GetAttribute("AsuraBossPhase")) or 1)
			foe = e.Root
		end
	end
	local p = own.Root.Position
	if not self.HollowFetch then
		-- Fetched only on sight, the Hollow temple's ~600 maps rendered white for ~30 s (win-85): start the download on the approach.
		local bw = Layout.Landmarks.Bellwood
		local c = Layout.basinCentre(bw)
		if (p.X - c.X) ^ 2 + (p.Z - c.Z) ^ 2 < bw.Basin.Cavern.Preload ^ 2 then
			self.HollowFetch = true
			task.spawn(function()
				Controller.fetchMaps(game:GetService("ContentProvider"), Layout.hollowMaps(require(Shared.Shared.LandmarkKitRegistry) :: any))
			end)
		end
	end
	local reported = Players.LocalPlayer:GetAttribute("AsuraRegion")
	local region = World.regionAt(p.X, p.Y, p.Z) or (if type(reported)=="string" then reported else nil)
	local alive = own.Snapshot == nil or own.Snapshot.State ~= "KO"
	-- The fight takes its look from the boss arena's biome, never one shared night profile.
	local definition = if boss ~= "" then World.Bosses[boss] else nil
	local arena = if definition then definition.Region else nil
	local key = Profiles.resolve(region, boss ~= "" and alive, self.Phase, arena)
	local far = World.awayAt and World.awayAt(p.X, p.Y, p.Z) -- a place off the map has its own light, whatever the weather and the hour at home
	if far then key = Profiles.far(far.Look, boss ~= "" and alive, self.Phase) end
	-- Open overworld: the composed biome/time/weather profile (nil in the lobby, the domain and fights, which keep the keyed path below).
	local composed = if self.Weather and not far then self.Weather:Profile(if boss ~= "" and alive then { Phase = self.Phase, Arena = arena } else nil) else nil
	local cave = (if self.Weather then self.Weather.Cavern or 0 else 0) >= 0.5
	local leavingCave = self.Cave == true and not cave
	local lake = cave and LakeLook.on()
	if lake then composed, key = nil, LakeLook.key(boss ~= "", self.Phase) end
	setCave(self, cave, lake)
	LakeLight.step(if lake then key else nil, own.Root, foe)
	LakeLight.edge(own.Root)
	if composed then
		local entering = self.Key ~= "Weather"
		self.Key = "Weather"
		for _, tween in self.Tweens do tween:Cancel() end
		table.clear(self.Tweens)
		for name, values in composed do
			local target = if name == "Lighting" then Lighting else Lighting:FindFirstChild(name)
			if not target then continue end
			if name == "Lighting" and values.ClockTime ~= nil then
				-- The clock is written in whole sun steps (SUN_STEP above), so the cascades are reused between steps. This also
				-- covers the midnight wrap, which must never tween the long way round through the day.
				-- While Hester's sky folds the day down the weight is already eased: a sweep on top of it ran in pulses.
				local folding = (self.Weather.Stars or 0) > 0 and self.Weather.Stars < 1 and not entering
				if folding then self.Sweep = nil end
				local clock = Controller.sunStep(if folding then values.ClockTime else aimClock(self, values.ClockTime, if entering then 2.4 else SWEEP_SECONDS), Lighting.ClockTime)
				if clock then Lighting.ClockTime = clock end
				values = table.clone(values); values.ClockTime = nil
			end
			local tween = TweenService:Create(target, TweenInfo.new(if entering then 2.4 else 0.4, Enum.EasingStyle.Sine), values)
			table.insert(self.Tweens, tween); tween:Play()
		end
		if (entering or leavingCave) and not cave then applySky(self, "Weather") end
		local sky = if cave then nil else Lighting:FindFirstChildOfClass("Sky")
		local count = if (self.Weather.Stars or 0) > 0.5 then 4000 else 500 -- Hester's stars, back over her court (WeatherController)
		if sky and sky.CelestialBodiesShown and sky.StarCount ~= count then sky.StarCount = count end
		return
	end
	if key == self.Key then
		if leavingCave then applySky(self, key) end
		return
	end
	self.Key = key
	self.Sweep = nil -- the keyed profile tweens its own clock; a sweep left over would snap the sun on the way back
	for _, tween in self.Tweens do tween:Cancel() end
	table.clear(self.Tweens)
	for _, light in CollectionService:GetTagged("AsuraArenaLight") do
		local tween=TweenService:Create(light,TweenInfo.new(1.8),{Color=if Profiles.isUnbound(key) then Profiles.UnboundBrazier else Profiles.arena(arena).Brazier})
		table.insert(self.Tweens,tween);tween:Play()
	end
	for name, values in Profiles.get(key) do
		local target = if name == "Lighting" then Lighting else Lighting:FindFirstChild(name)
		if target then
			if lake then values = LakeLight.room(name, target, values) end
			local tween = TweenService:Create(target, TweenInfo.new(2.4, Enum.EasingStyle.Sine), values)
			table.insert(self.Tweens, tween); tween:Play()
		end
	end
	if not cave then applySky(self, key) end
end
function Controller.Destroy(self: any)
	self.Disconnect()
	self.Ash:Destroy()
	LakeLight.clear()
	LakeLight.edge(nil)
	for _, tween in self.Tweens do tween:Cancel() end
end
return Controller
