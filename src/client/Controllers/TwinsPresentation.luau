--!strict
-- ModuleScript: StarterPlayer/StarterPlayerScripts/AsurasPath/Controllers/TwinsPresentation
-- The Twin Sentinels' entrance and move sounds on the client (Expansion M4-05). Cosmetic only: the server
-- owns the hold, the shot's length, every impact and every hit.
--   Entrance: on the Twins' BossIntro (both members listed) the shot frames the pair, Zhao plays his Intro
--   from the shot's first frame and the Ox plays the back half of his oath clip so maul meets shield at
--   1.4 s (TwinsPresentationData.Entrance). A fighter that streams in late starts at the shot's time.
--   The shot ending on its own or a skip puts Zhao into IntroReady; a reset, victory or death drops it all.
--   Sounds: each Telegraph of a Twins move schedules its element's layers against the server's impact time.
--   A move cut short (stagger, guard break, KO), a hazard cancel or the fight ending drops what is pending.
--   Oath: when one falls, his light crosses to the other (TwinOath) and the shot frames both.
-- EncounterHandoffController owns one instance and forwards its cues.
local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("AsurasPath").Shared
local Data = require(Shared:WaitForChild("TwinsPresentationData")) :: any
local Audio = require(script.Parent:WaitForChild("SpatialAudio")) :: any
local Anim = require(script.Parent:WaitForChild("BossAnimations")) :: any
local Oath = require(script.Parent:WaitForChild("TwinOath")) :: any

local Twins = {}
Twins.__index = Twins

-- States in which a Twin's move has been cut short: its impact never comes.
local CUT = { StanceBroken = true, GuardBroken = true, Hitstun = true, DeathblowVictim = true, KO = true }
local ENDS = { BossReset = true, BossDefeated = true }
local PAIR = 60 -- studs: further apart than this the shot would hold two specks, so it frames the one who swears

type Member = { Id: number, Plan: any, Started: boolean, Track: any?, From: number, Seek: number }
type Entrance = { Start: number, Members: { Member } }

function Twins.new(state: any): any
	return setmetatable({ State = state, Entrance = nil :: Entrance?, Pending = {} :: { [number]: { thread } }, Sworn = nil :: { any }? }, Twins)
end

local function lookOf(entity: any): string?
	return entity and entity.Model and entity.Model:GetAttribute("AsuraLookKey") or nil
end

-- Whether this player is in the Twins' fight and the cue's source is one of them.
function Twins.ours(self: any, source: number?): any
	if Players.LocalPlayer:GetAttribute("AsuraEncounter") ~= Data.Boss then return nil end
	local entity = source and self.State:Get(source)
	if not entity or not entity.Model or entity.Model:GetAttribute("AsuraEncounter") ~= Data.Boss then return nil end
	return entity
end

-- The members the shot should frame, Zhao first, or nil when this is not the Twins' two-member entrance.
function Twins.frames(self: any, cue: any): { number }?
	local data = cue.Data or {}
	if data.boss ~= Data.Boss or type(data.members) ~= "table" or #data.members < 2 then return nil end
	local list = table.clone(data.members) -- the server lists Zhao first (BossDuo.register); a visible look confirms it
	if lookOf(self.State:Get(list[2])) == "GeneralZhao" then list[1], list[2] = list[2], list[1] end
	return list
end

-- Starts the entrance for a Twins BossIntro; returns the members to frame, or nil (Shen and every other boss).
function Twins.begin(self: any, cue: any): { number }?
	local members = self:frames(cue)
	if not members then return nil end
	self:clear()
	Oath.preload()
	local entrance: Entrance = { Start = os.clock(), Members = {} }
	for _, id in members do
		local entity = self.State:Get(id)
		local look = lookOf(entity)
		-- An entity not yet streamed in is matched by order: Zhao is listed first.
		local key = look or (if id == members[1] then "GeneralZhao" else "IronBull")
		local plan = Data.Entrance[key]
		if plan then table.insert(entrance.Members, { Id = id, Plan = plan, Started = false, Track = nil, From = 0, Seek = 0 }) end
	end
	self.Entrance = entrance
	self:update()
	return members
end

-- The two the oath's shot frames, the one who swears first; nil leaves the shot on him alone.
function Twins.pair(self: any, cue: any): { number }?
	local id = Oath.fallen(cue)
	local swears, fell = self.State:Get(cue.Source), id and self.State:Get(id)
	if not swears or not swears.Root or not fell or not fell.Root then return nil end
	local near = if cue.Data.oath then cue.Data.near else (swears.Root.Position - fell.Root.Position).Magnitude <= PAIR -- in the oath's scene BossDuo says so
	if not near then return nil end
	return { cue.Source, id }
end

-- Each frame of the shot: start any clip whose time has come and whose fighter is in the client's world.
function Twins.update(self: any)
	local entrance = self.Entrance
	if not entrance then return end
	local elapsed = os.clock() - entrance.Start
	for _, member in entrance.Members do
		local plan = member.Plan
		if member.Started then
			-- A clip that had not loaded when it started is moved to where it should be once it has.
			local track = member.Track
			if track and track.Length and track.Length > 0 and member.From > 0 and track.TimePosition < member.From - 0.05 then
				track.TimePosition = math.min(member.From + (elapsed - member.Seek), track.Length - 0.05)
				member.Track = nil
			end
			continue
		end
		if elapsed < plan.Start then continue end
		local entity = self.State:Get(member.Id)
		if not entity or not entity.Model then continue end
		member.Started = true
		local from = plan.From + (elapsed - plan.Start)
		if from >= plan.Length then continue end -- arrived after the clip would have ended
		member.From, member.Seek = from, elapsed
		local track = Anim.present(entity.Model, plan.Action, from, plan.Priority)
		member.Track = if track and (track.Length or 0) <= 0 then track else nil
		if track and plan.Contact and plan.Sound and from <= plan.Contact then
			local sound = plan.Sound
			self:schedule(member.Id, plan.Contact - from, function()
				local now = self.State:Get(member.Id)
				if now and now.Root then self:play(sound, now.Root) end
			end)
		end
	end
end

-- Control returns (the shot ended or was skipped): Zhao steps into guard; nothing more starts. A strike already under way
-- keeps its clang: the clip plays on to its end.
function Twins.ready(self: any)
	if self.Swears then -- an oath cut short: no maul on shield without his gesture, but the light still goes to him
		self:drop(self.Swears)
		self.Swears = nil
		if self.Unsworn then self.Unsworn() end
	end
	local entrance = self.Entrance
	if not entrance then return end
	self.Entrance = nil
	for _, member in entrance.Members do
		local entity = self.State:Get(member.Id)
		if member.Plan.Then and entity and entity.Model then Anim.present(entity.Model, member.Plan.Then, 0, "Action") end
	end
end

-- Reset, victory or death: the entrance ends where it is and every pending sound is dropped.
function Twins.clear(self: any)
	self.Entrance, self.Swears, self.Unsworn = nil, nil, nil
	for source in self.Pending do self:drop(source) end
	Oath.clear(self.Sworn)
	self.Sworn = nil
end

function Twins.play(_self: any, layer: any, parent: Instance)
	local sound = Audio.play(layer.Key, parent, layer.Volume, false, layer.Pitch)
	if sound then sound.RollOffMaxDistance = layer.Rolloff end
end

function Twins.schedule(self: any, source: number, delay: number, run: () -> ())
	local list = self.Pending[source] or {}
	self.Pending[source] = list
	local thread: thread
	thread = task.delay(math.max(0, delay), function()
		local at = table.find(list, thread)
		if at then table.remove(list, at) end
		run()
	end)
	table.insert(list, thread)
end

function Twins.drop(self: any, source: number)
	local list = self.Pending[source]
	if not list then return end
	self.Pending[source] = nil
	for _, thread in list do pcall(task.cancel, thread) end
end

-- Every cue the handoff controller sees.
function Twins.cue(self: any, cue: any)
	if ENDS[cue.Kind] then
		if self.Pending[cue.Source] or self.Entrance or self:ours(cue.Source) or (cue.Data and cue.Data.boss == Data.Boss) then self:clear() end
		return
	end
	if cue.Kind == "BossParticipantLeft" and cue.Source == self.State.LocalId then self:clear(); return end
	if cue.Kind == "BossHazardCancel" then self:drop(cue.Source); return end
	if cue.Kind == "BossEnrage" and cue.Data and cue.Data.boss == Data.Boss then
		Oath.clear(self.Sworn)
		self.Sworn = nil
		if not self:ours(cue.Source) then return end -- someone watching from the gate sees his clip no more than this
		local begins = tonumber(cue.Data.oath) or 0 -- he turns to his brother first; the light leaves as his clip begins
		local function light() self.Unsworn = nil; self.Sworn = Oath.begin(cue, self.State) end
		if cue.Data.oath then
			self.Swears, self.Unsworn = cue.Source, light
			self:schedule(cue.Source, begins, light)
			local id = Oath.fallen(cue)
			local fallen = id and self.State:Get(id)
			if fallen and lookOf(fallen) == "GeneralZhao" then self:schedule(id, Oath.LetsGo, function() Oath.letGo(id, self.State) end) end
		else light() end
		local plan = Data.Entrance[lookOf(self.State:Get(cue.Source)) or ""]
		if plan and plan.Contact and plan.Sound then -- the Bulwark's oath clip beats maul on shield here too
			self:schedule(cue.Source, begins + plan.Contact, function()
				local entity = self.State:Get(cue.Source)
				if entity and entity.Root then self:play(plan.Sound, entity.Root) end
			end)
		end
		return
	end
	if cue.Kind ~= "Telegraph" then return end
	local data = cue.Data or {}
	local element = Data.Element[data.move]
	local set = element and Data.Sfx[element]
	if not set or type(data.impact) ~= "number" or not self:ours(cue.Source) then return end
	local source = cue.Source
	local now = workspace:GetServerTimeNow()
	local layers = table.clone(set.Impact)
	if (tonumber(data.pulse) or 1) == 1 then -- the move's first warning
		for _, layer in set.Windup do table.insert(layers, layer) end
	end
	for _, layer in layers do
		local at = (if layer.Anchor == "Cue" then now else data.impact) + layer.Onset
		self:schedule(source, at - now, function()
			local entity = self.State:Get(source)
			if not entity or not entity.Root or (entity.Snapshot and CUT[entity.Snapshot.State]) then return end
			self:play(layer, entity.Root)
		end)
	end
end

function Twins.destroy(self: any)
	self:clear()
end

return Twins
