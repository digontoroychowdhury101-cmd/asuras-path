--!strict
-- Server events/cues enter here; no input listeners, remotes or alternate combat simulation.
local Combat = require(script.Parent.SanguineCombat)
local ParryClash = require(script.Parent.ParryClash)
local Ghost = require(script.Parent.SanguineGhost)
local Magic = require(script.Parent.SanguineMagic)
local Spells = require(game:GetService("ReplicatedStorage").AsurasPath.Simulation.SpellSchema) :: any
local Strike = require(game:GetService("ReplicatedStorage").AsurasPath.Simulation.StrikeGeometry) :: any
local Weapons = require(game:GetService("ReplicatedStorage").AsurasPath.Simulation.WeaponSchema) :: any
-- Hester's change is violet with her new warnings, not red (GroundWarning.on); absent in the offline suites
local groundModule = if script and script.Parent and script.Parent.FindFirstChild then script.Parent:FindFirstChild("GroundWarning") else nil
local Dispatch = {}
local function moveOf(source: any): any? -- the move he is in, from the strike the server published
	local strike = if source and source.Model then Strike.decode(source.Model:GetAttribute("AsuraStrike")) else nil
	local weapon = if strike and strike.Move then Weapons.Weapons[strike.Weapon] else nil
	return if weapon then Weapons.findMove(weapon, strike.Move) else nil
end
function Dispatch.event(self: any, event: any)
	local source, target = self.State:Get(event.Source), self.State:Get(event.Target)
	local own = self.State:Own()
	if event.Kind == "Rest" then
		if own and event.Source == own.Id then self:Clear() end
		return
	end
	if event.Kind == "KO" and own and event.Target == own.Id then self:Clear(); return end
	if self:Blocked() then return end
	local point = event.Point or (if target and target.Root then target.Root.Position else nil)
	if not self:Near(point) then return end
	local direction = if source and source.Root and target and target.Root then target.Root.Position - source.Root.Position else Vector3.zAxis
	local kind = event.Kind
	if kind == "DeflectSpark" and target and ParryClash.meets(target.Model) then return -- the blades have met: that is the effect
	elseif kind == "DeflectSpark" then Combat.parry(self.Context, point, direction, target and target.Model)
	elseif kind == "Deathblow" then Combat.deathblow(self.Context, point, direction, moveOf(source))
	elseif kind == "Hit" or kind == "CounterHit" or kind == "Armored" then
		Combat.hit(self.Context, point, kind == "CounterHit", kind == "Armored", direction, moveOf(source), source and source.Model)
	elseif kind == "Block" or kind == "GuardBreak" or kind == "StanceBreak" then
		Combat.hit(self.Context, point, kind ~= "Block", true, direction, nil, source and source.Model)
	elseif kind == "Dash" and source then Ghost.dodge(self.Context, source.Model) end
end
function Dispatch.cue(self: any, cue: any)
	local kind, d = cue.Kind, cue.Data
	if kind == "AltarTravel" or kind == "BossReset" or kind == "BossParticipantLeft" then
		local own = self.State:Own()
		if own and (cue.Source == own.Id or (type(d.participants) == "table" and table.find(d.participants, own.Id))) then self:Clear() end
		return
	end
	if self:Blocked() then return end
	local entity = self.State:Get(cue.Source)
	local point = if typeof(d.position) == "Vector3" then d.position
		elseif type(d.x) == "number" and type(d.z) == "number" then Vector3.new(d.x, tonumber(d.y) or 0.3, d.z)
		elseif entity and entity.Root then entity.Root.Position else nil
	if not self:Near(point) then return end
	if kind == "BossPhase" or kind == "BossEnrage" then
		if d.scene then return end -- a long change has its own picture (AnselmScene)
		local hers = groundModule and entity and entity.Model and entity.Model:GetAttribute("AsuraEncounter") == "SovereignWu" and (require(groundModule) :: any).on("SovereignWu")
		Magic.phase(self.Context, point, if entity and entity.Model then entity.Model:GetExtentsSize().Y else 8, if hers then (require(script.Parent.SpellFx) :: any).ECLIPSE.Violet else nil)
	elseif kind == "BossDefeated" then Magic.death(self.Context, point)
	elseif kind == "Shockwave" and d.kind == "Thrust" then return
	elseif kind == "Shockwave" and d.kind ~= "Salt" then Magic.impact(self.Context, point, tonumber(d.radius) or 4, entity) -- thrown salt gets only the GameFeel puff
	elseif kind == "SpellStartup" or kind == "SpellRelease" or kind == "SpellPulse" or kind == "ProjectileParry" then
		local spell = if type(d.spell) == "string" then Spells.get(d.spell) else nil
		Magic.spell(self.Context, point, if typeof(d.destination) == "Vector3" then d.destination else nil,
			if spell then spell.Discipline else nil, kind ~= "SpellStartup", kind == "ProjectileParry")
	end
	-- Demo GroundTelegraph/MeteorFall are not replayed: real BossEffects owns the danger footprint/timing.
end
return table.freeze(Dispatch)
