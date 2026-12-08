--!strict
-- Server-owned pulses and swept projectiles; no client can select a victim or damage amount.
local Shared=game:GetService("ReplicatedStorage"):WaitForChild("AsurasPath")
local Spells=require(Shared.Simulation.SpellSchema)
local Rules=require(Shared.Simulation.SpellRules)
local Combat=require(Shared.Simulation.CombatRules)
local Characters=require(script.Parent.CharacterService)
local Geometry=require(script.Parent.SpellGeometry)
local Effects={}
type Job={Source: any,Fighter: any,Duel: string?,Spell: any,Potency: number,Origin: Vector3,Direction: Vector3,Point: Vector3,At: number,Travel: number,Hits: {[number]: boolean}}
type Burn={Source: any,SourceFighter: any,Target: any,Fighter: any,Duel: string?,Stacks: number,At: number,Until: number}
-- A chant (Status.Heal): pulses while the caster is still in the cast that released it (same StateStart). A stagger,
-- a KO or any new action ends that state, and the pulses left go with it.
type Mend={Source: any,Fighter: any,Duel: string?,Spell: any,Potency: number,Start: number,At: number,Left: number}
local jobs: {Job}={}
local mends: {Mend}={}
local burns: {[string]: Burn}={}
local function valid(j: Job): boolean
 return Characters.GetActor(j.Source.Id)==j.Source and j.Source.Fighter==j.Fighter and j.Fighter.State~="KO" and j.Source.Duel==j.Duel and j.Source.Root.Parent~=nil
end
local function strike(j: Job,target: any,now: number)
 local s=j.Spell
 if not Characters.IsHostile(j.Source.Id,target.Id) or target.Duel~=j.Duel then return end
 if s.Speed>0 and Rules.projectileParry(target.Fighter,now) then
  local held=target.Fighter.State=="Blocking"
  Characters.ApplyArea(j.Source.Id,target.Id,0,0,false)
  Characters.Cue("ProjectileParry",target.Id,{position=target.Root.Position})
  if held then target.Fighter.Qi=math.min(target.Fighter.MaxQi,target.Fighter.Qi+15) end
  return
 end
 local outcome=Characters.ApplyArea(j.Source.Id,target.Id,s.Damage*j.Potency,s.Posture*j.Potency,s.Status.IgnoreGuard)
 if outcome~="Hit" and outcome~="KO" and outcome~="GuardBroken" then return end
 Rules.status(target.Fighter,s.Id,now)
 target.Model:SetAttribute("RootUntil",target.Fighter.RootUntil)
 if s.Status.Burn>0 and outcome~="KO" then
  local key=j.Source.Id..":"..target.Id;local old=burns[key]
  burns[key]={Source=j.Source,SourceFighter=j.Fighter,Target=target,Fighter=target.Fighter,Duel=j.Duel,Stacks=math.min(5,(if old then old.Stacks else 0)+s.Status.Burn),At=now+1,Until=now+4}
 end
 Characters.Cue("SpellHit",j.Source.Id,{spell=s.Id,position=target.Root.Position,root=s.Status.Root})
end
local function chanting(m: Mend): boolean
 local f=m.Fighter
 return Characters.GetActor(m.Source.Id)==m.Source and m.Source.Fighter==f and f.State=="Recovery" and f.StateStart==m.Start
  and m.Source.Duel==m.Duel and m.Source.Root.Parent~=nil
end
-- The caster and every unhostile player in reach, in the same duel space (never an opponent).
local function mend(m: Mend)
 local s=m.Spell;local origin=m.Source.Root.Position;local healed={}
 for _,e in Characters.Entities() do
  local ally=e==m.Source or (e.Player~=nil and e.Duel==m.Duel and not Characters.IsHostile(m.Source.Id,e.Id))
  if ally and e.Fighter.State~="KO" and e.Root.Parent and (e.Root.Position-origin).Magnitude<=s.Radius then
   Combat.heal(e.Fighter,s.Status.Heal*m.Potency*Combat.effectiveMaxHP(e.Fighter))
   table.insert(healed,e.Id)
  end
 end
 Characters.Cue("SpellPulse",m.Source.Id,{spell=s.Id,position=origin,range=s.Radius,healed=healed})
end
local function pulse(j: Job,now: number)
 local s=j.Spell
 local pointed=s.Shape=="Pillars" or s.Shape=="Impact" or s.Shape=="Column"
 local origin=if pointed then j.Point else j.Origin
 local range=if pointed then s.Radius else s.Range
 for _,e in Geometry.targets(j.Source,origin,range) do
  local delta=e.Root.Position-origin
  local inside=s.Shape~="Cone" or delta.Magnitude<0.1 or delta.Unit:Dot(j.Direction)>=math.cos(math.rad(s.Arc/2))
  if inside then strike(j,e,now) end
 end
 Characters.Cue("SpellPulse",j.Source.Id,{spell=s.Id,position=origin,direction=j.Direction,range=range})
end
function Effects.release(source: any,id: string,potency: number,now: number)
 local s=Spells.get(id);if not s or not source.Root.Parent then return end
 local origin=source.Root.Position;local direction=source.Root.CFrame.LookVector
 -- A Column stands on the ground under the caster, so a levitating channel still reaches the floor.
 local point=if s.Shape=="Column" then Geometry.ground(origin) else Geometry.endpoint(origin,direction,s.Range)
 if s.Shape=="Self" then
  if s.Status.Ward then Rules.ward(source.Fighter,now);source.Model:SetAttribute("JadeAegisUntil",now+30) end
  if s.Status.Heal>0 then
   table.insert(mends,{Source=source,Fighter=source.Fighter,Duel=source.Duel,Spell=s,Potency=potency,Start=source.Fighter.StateStart,
    At=now,Left=s.Pulses})
  end
  if s.Status.Teleport then
   Geometry.teleport(source,point)
   if s.Status.Decoy then source.Model:SetAttribute("PhantomPosition",origin);source.Model:SetAttribute("PhantomUntil",now+2) end
  end
 end
 local targets=if s.Shape=="Pillars" then Geometry.targets(source,origin,s.Range) else {}
 local points={}
 for n=1,s.Pulses do
  local target=targets[((n-1)%math.max(1,#targets))+1]
  local impact=if target then target.Root.Position else point
  -- The floor warning for each pillar needs where and when it erupts, in the order the jobs below run.
  if s.Shape=="Pillars" then table.insert(points,{x=impact.X,y=impact.Y,z=impact.Z,at=now+n*s.Delay}) end
  if s.Shape~="Self" then
   table.insert(jobs,{Source=source,Fighter=source.Fighter,Duel=source.Duel,Spell=s,Potency=potency,Origin=origin,Direction=direction,
    Point=if s.Shape=="Pillars" then impact else point,At=now+(if s.Shape=="Pillars" then n else n-1)*s.Delay,Travel=0,Hits={}})
  end
 end
 local release: {[string]: any}={spell=id,position=origin,destination=point,direction=direction,travel=if s.Speed>0 then (point-origin).Magnitude/s.Speed else 0}
 if s.Shape=="Pillars" then release.points=points end
 Characters.Cue("SpellRelease",source.Id,release)
end
-- What each burning model shows (BurnUntil, BurnStacks); weak keys, so a removed model drops out.
local shownBurn: {[any]: {number}}=setmetatable({},{__mode="k"}) :: any
function Effects.step(now: number,dt: number)
 for index=#jobs,1,-1 do
  local j=jobs[index];local s=j.Spell;local remove=not valid(j)
  if not remove and now>=j.At then
   if s.Speed>0 or s.Shape=="Line" then
    local distance=(j.Point-j.Origin).Magnitude
    local previous=j.Origin+j.Direction*j.Travel
    j.Travel=math.min(distance,j.Travel+(if s.Speed>0 then s.Speed*dt else distance))
    local current=j.Origin+j.Direction*j.Travel
    do
     local hitTargets=Geometry.targets(j.Source,(previous+current)/2,(current-previous).Magnitude/2+s.Radius+3)
     table.sort(hitTargets,function(a: any,b: any): boolean return (a.Root.Position-previous).Magnitude<(b.Root.Position-previous).Magnitude end)
     for _,e in hitTargets do
      if not j.Hits[e.Id] and Geometry.segment(e.Root.Position,previous,current)<=s.Radius+1.5 then
       j.Hits[e.Id]=true
       if s.Shape=="Impact" then
        j.Point=e.Root.Position;Geometry.teleport(j.Source,j.Point);pulse(j,now);remove=true;break
       else strike(j,e,now) end
       if not s.Pierces then remove=true;break end
      end
     end
    end
    if not remove and j.Travel>=distance then
     if s.Shape=="Impact" then Geometry.teleport(j.Source,j.Point);pulse(j,now) end
     remove=true
    end
   else pulse(j,now);remove=true end
  end
  if remove then table.remove(jobs,index) end
 end
 for index=#mends,1,-1 do
  local m=mends[index]
  if not chanting(m) then
   table.remove(mends,index)
   if Characters.GetActor(m.Source.Id)==m.Source then Characters.Cue("SpellInterrupted",m.Source.Id,{spell=m.Spell.Id}) end
  elseif now>=m.At then
   mend(m);m.Left-=1;m.At+=m.Spell.Delay
   if m.Left<=0 then table.remove(mends,index) end
  end
 end
 for key,b in burns do
  if now>b.Until or Characters.GetActor(b.Source.Id)~=b.Source or Characters.GetActor(b.Target.Id)~=b.Target or b.Target.Fighter~=b.Fighter
   or b.Source.Fighter~=b.SourceFighter or b.Source.Fighter.State=="KO" or b.Fighter.State=="KO" or b.Source.Duel~=b.Duel or b.Target.Duel~=b.Duel then burns[key]=nil
  elseif now>=b.At then b.At=now+1;Characters.ApplyArea(b.Source.Id,b.Target.Id,b.Stacks*2,0,true) end
 end
 -- Show each body's burn to clients: the latest end and the most stacks among its spell burns. A weapon infusion burn
 -- (the rules' BurnUntil) has no stacks, so it counts as one. A body with none has both attributes removed.
 local lit: {[any]: {number}}={}
 for _,b in burns do
  local entry=lit[b.Target]
  if entry then entry[1]=math.max(entry[1],b.Until);entry[2]=math.max(entry[2],b.Stacks) else lit[b.Target]={b.Until,b.Stacks} end
 end
 for _,e in Characters.Entities() do
  local model=e.Model;if not model then continue end
  local entry=lit[e];local f=e.Fighter
  if f.BurnRate>0 and f.BurnUntil>now and f.State~="KO" then
   if entry then entry[1]=math.max(entry[1],f.BurnUntil);entry[2]=math.max(entry[2],1) else entry={f.BurnUntil,1} end
  end
  -- shownBurn remembers what each model already shows, so a body whose burn has not changed costs no attribute call.
  local shown=shownBurn[model]
  if entry then
   if not shown then shown={0,0};shownBurn[model]=shown end
   if shown[1]~=entry[1] then shown[1]=entry[1];model:SetAttribute("BurnUntil",entry[1]) end
   if shown[2]~=entry[2] then shown[2]=entry[2];model:SetAttribute("BurnStacks",entry[2]) end
  elseif shown then
   shownBurn[model]=nil
   model:SetAttribute("BurnUntil",nil);model:SetAttribute("BurnStacks",nil)
  end
 end
end
function Effects.clear()
 table.clear(jobs);table.clear(burns);table.clear(mends)
end
return Effects
