--!strict
-- Routes server spell cues to the showcase sorcery timelines. The server owns cooldowns, Qi, timing
-- and every hit; this module only renders. One live cinematic cast per source; an interrupt, KO or a newer
-- cast tears the old one down through its trove. Returns true when it handled the cue so the
-- generic SpellVfx ring/seal does not stack on top.
local SoundService = game:GetService("SoundService")
local Kit = require(script.Parent.SkillKit)
local Cinema = require(script.Parent.SkillCinema)
local Supernova = require(script.Parent.SupernovaShow)
local BlazingSun = require(script.Parent.BlazingSunShow)
local Sutra = require(script.Parent.SutraShow)
local SpellShows = require(script.Parent.SpellShows)
local SkyShows = require(script.Parent.SkyShows)
local Fx = require(script.Parent.SpellFx)
local Sfx = require(script.Parent.SkillAudio)
local Showcase = {}

export type Cast = { Trove: Kit.Trove, Entity: any, State: any, Own: boolean, Cinema: Cinema.Director, Windup: number, Pulses: number, Bag: { [string]: any } }
export type Showcase = { State: any, Cinema: Cinema.Director, Casts: { [number]: Cast }, Everyday: { [string]: Cast }, Voices: { [number]: Sound? }, Disconnect: (() -> ())?, Watch: thread? }

local SHOWS: { [string]: any } = { CelestialSupernova = Supernova, BlazingSunAwakening = BlazingSun, SutraOfMending = Sutra }
local RANGE = 220 -- the pillar reads from far away; past this nothing is built

-- The everyday spells' looks, only while Workspace.AsuraNewSpellLooks is true; otherwise SpellVfx keeps them.
local function fresh(): boolean return workspace:GetAttribute("AsuraNewSpellLooks") == true end
-- The two great spells' new looks, only while Workspace.AsuraNewSkyLooks is true. Asked for each cue, they take the old shows' slot.
local function sky(): boolean return workspace:GetAttribute("AsuraNewSkyLooks") == true end
local function find(id: any): any
	if type(id) ~= "string" then return nil end
	return (if sky() then SkyShows.Looks[id] else nil) or (if fresh() then SpellShows.Looks[id] else nil) or SHOWS[id] -- the Sutra has both
end

function Showcase.handles(id: any): boolean
	return find(id) ~= nil
end

local function stop(self: Showcase, source: number)
	local cast = self.Casts[source]
	if not cast then return end
	self.Casts[source] = nil
	if cast.Own then Cinema.release(self.Cinema, 0.3) end
	Kit.clean(cast.Trove)
end

-- The everyday spells overlap (a palm while pillars are still to come), so each caster holds one cast of each spell.
local function key(source: number, spell: string): string return source .. "/" .. spell end
local function stopEveryday(self: Showcase, source: number, spell: string?, held: boolean?)
	for name, cast in table.clone(self.Everyday) do
		if cast.Entity.Id ~= source or (spell and name ~= key(source, spell)) or (held and cast.Bag.Released) then continue end
		self.Everyday[name] = nil
		Kit.clean(cast.Trove)
	end
end

function Showcase.new(state: any, camera: any): Showcase
	local self: Showcase = { State = state, Cinema = Cinema.new(camera), Casts = {}, Everyday = {}, Voices = {}, Disconnect = nil, Watch = nil }
	task.spawn(Sfx.preload) -- under either look, a cold sound would come 0.8 s late
	-- twice a second: a ward raised out of sight is drawn, and the first look at the switch fetches the pictures
	local loaded, beat = false, 0
	self.Watch = task.spawn(function()
		while true do
			if beat % 5 == 0 then
				if not loaded and (fresh() or sky()) then loaded = true; Fx.preload() end
				if fresh() and state then SpellShows.wards(state, state:Own(), RANGE) end
			end
			beat += 1
			for _, held in { self.Casts, self.Everyday } :: { any } do -- a caster who falls takes his art with him
				for _, cast in table.clone(held) do if Kit.fallen(state, cast.Entity) then Kit.clean(cast.Trove) end end
			end
			task.wait(0.1)
		end
	end)
	if state and state.OnEntityRemoved then
		self.Disconnect = state:OnEntityRemoved(function(entity: any)
			if entity then stop(self, entity.Id); stopEveryday(self, entity.Id) end
		end)
	end
	return self
end

local function begin(self: Showcase, source: number, entity: any, windup: number, spell: string): Cast
	local everyday = SHOWS[spell] == nil
	if everyday then
		stopEveryday(self, source, spell)
		stopEveryday(self, source, nil, true) -- a cast that never released is over once another begins
	else
		stop(self, source)
	end
	local own = self.State:Own()
	local cast: Cast = { Trove = Kit.trove(), Entity = entity, State = self.State, Own = own ~= nil and own.Id == entity.Id, Cinema = self.Cinema,
		Windup = math.clamp(windup, 0.3, 8), Pulses = 0, Bag = {} }
	local held: { [any]: Cast } = if everyday then self.Everyday :: any else self.Casts :: any
	local slot: any = if everyday then key(source, spell) else source
	held[slot] = cast
	-- Forget the cast once its own trove is cleaned (end of timeline), unless a newer one replaced it.
	Kit.add(cast.Trove, function() if held[slot] == cast then held[slot] = nil end end)
	if entity.Humanoid then
		Kit.add(cast.Trove, entity.Humanoid.Died:Connect(function() Kit.clean(cast.Trove) end))
	end
	return cast
end

local function current(self: Showcase, source: number, spell: string): Cast?
	return if SHOWS[spell] then self.Casts[source] else self.Everyday[key(source, spell)]
end

local function finish(self: Showcase, source: number, spell: string)
	if SHOWS[spell] then stop(self, source) else stopEveryday(self, source, spell) end
end

-- A spell SpellVfx draws (every everyday spell under the old looks) still has its own
-- two sounds. The caster hears them flat, everyone else from the caster; an interrupted cast falls silent.
local function voice(self: Showcase, cue: any, d: any)
	local entity = self.State:Get(cue.Source)
	local own = self.State:Own()
	local parent = if own and own.Id == cue.Source then SoundService else entity and entity.Root
	if not parent or type(d.spell) ~= "string" then return end
	if cue.Kind == "SpellStartup" then
		self.Voices[cue.Source] = Sfx.spell(d.spell, "Startup", parent, (tonumber(d.release) or cue.Time) - cue.Time)
	elseif cue.Kind == "SpellRelease" then
		self.Voices[cue.Source] = nil
		Sfx.spell(d.spell, "Release", parent)
	elseif cue.Kind == "SpellInterrupted" then
		local cast = self.Voices[cue.Source]
		self.Voices[cue.Source] = nil
		if cast then cast:Destroy() end
		Sfx.quiet(parent)
	end
end

function Showcase.cue(self: Showcase, cue: any): boolean
	local d = cue.Data
	if type(d) ~= "table" then return false end
	if cue.Kind == "FoeStance" then
		local foe = self.State:Get(cue.Source)
		if foe and foe.Model then Sfx.stance(foe, d.stance) end
		return true
	end
	if cue.Kind == "SpellInterrupted" then
		if not Showcase.handles(d.spell) then voice(self, cue, d); return false end
		finish(self, cue.Source, d.spell)
		return true
	end
	if not Showcase.handles(d.spell) then voice(self, cue, d); return false end
	local show = find(d.spell)
	local entity = self.State:Get(cue.Source)
	local own = self.State:Own()
	local point = if typeof(d.position) == "Vector3" then d.position else nil
	local outOfRange = own ~= nil and own.Root ~= nil and point ~= nil and (own.Root.Position - point).Magnitude > RANGE
	if not entity or not entity.Model or not point or outOfRange then
		if cue.Kind == "SpellRelease" then
			finish(self, cue.Source, d.spell)
		end
		return true
	end
	if cue.Kind == "SpellStartup" then
		local windup = (tonumber(d.release) or cue.Time + 1) - cue.Time
		local cast = begin(self, cue.Source, entity, windup, d.spell)
		cast.Bag.Show = show -- a cast ends in the look it began with, whatever the switches do meanwhile
		show.startup(cast)
	elseif cue.Kind == "SpellRelease" then
		local cast = current(self, cue.Source, d.spell) or begin(self, cue.Source, entity, 0.3, d.spell)
		local ground = if typeof(d.destination) == "Vector3" and d.spell == "CelestialSupernova" then d.destination else point
		show = cast.Bag.Show or show
		show.release(cast, ground, d)
	elseif cue.Kind == "SpellPulse" then
		local cast = current(self, cue.Source, d.spell)
		if cast then
			cast.Pulses += 1
			show = cast.Bag.Show or show
			if show.pulse then show.pulse(cast, point, d, self.State) end
			if show.whiteout and cast.Pulses >= (show.FinalPulse or 2) then show.whiteout(cast) end
		end
	elseif cue.Kind == "SpellHit" then
		local cast = current(self, cue.Source, d.spell)
		show = cast and cast.Bag.Show or show
		if not (show.hit and cast) then return false end -- the shared hit ring still marks who was struck
		show.hit(cast, point, d, self.State)
	end
	return true
end

function Showcase.destroy(self: Showcase)
	if self.Watch then task.cancel(self.Watch); self.Watch = nil end
	if self.Disconnect then
		self.Disconnect()
		self.Disconnect = nil
	end
	for source in self.Casts do stop(self, source) end
	for _, cast in table.clone(self.Everyday) do Kit.clean(cast.Trove) end
	SpellShows.clear()
	Cinema.destroy(self.Cinema)
end

return table.freeze(Showcase)
