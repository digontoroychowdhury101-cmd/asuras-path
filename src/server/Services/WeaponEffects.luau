--!strict
local Debris=game:GetService("Debris")
local Shared=game:GetService("ReplicatedStorage"):WaitForChild("AsurasPath")
local Settings=require(Shared.Shared.CombatSettings)
local Combat=require(Shared.Simulation.CombatRules)
local World=require(Shared.Shared.WorldDefinitions)
local Characters=require(script.Parent.CharacterService)
local Magic=require(script.Parent.MagicService)
local Geometry=require(script.Parent.SpellGeometry)
local Effects={}
local seen: {[number]: number}={}
local telegraphs: {[number]: number}={}
local waiting: {[number]: string}={} -- an effect telegraphed and not yet released
local disconnect: (() -> ())?=nil
local landed: {[number]: number}={} -- the swing whose pull or launch has taken hold: one foe a swing
local side: {[number]: number}={} -- which way a foe was thrown last
local unheard: (() -> ())?=nil
local removed: (() -> ())?=nil
local function pull(e: any,point: Vector3)
 local delta=point-e.Root.Position;if delta.Magnitude<0.1 then return end
 local endpoint=Geometry.endpoint(e.Root.Position,delta.Unit,delta.Magnitude)
 local attachment=Instance.new("Attachment");attachment.Parent=e.Root
 local velocity=Instance.new("LinearVelocity");velocity.Attachment0=attachment;velocity.RelativeTo=Enum.ActuatorRelativeTo.World
 velocity.VectorVelocity=(endpoint-e.Root.Position)/0.18;velocity.MaxForce=math.max(50000,e.Root.AssemblyMass*6000);velocity.Parent=e.Root
 Debris:AddItem(velocity,0.18);Debris:AddItem(attachment,0.2)
 local root=e.Root
 task.delay(0.18,function()
  if root.Parent and e.Root==root then local v=root.AssemblyLinearVelocity;root.AssemblyLinearVelocity=Vector3.new(0,v.Y,0) end
 end)
end
local function throws(move: any): boolean return move.Effect=="Pull" or move.Effect=="Launch" end
-- The chain's pull and the daggers' launch, on a foe their blow has hurt.
local function throw(e: any,target: any,move: any)
 local delta=target.Root.Position-e.Root.Position
 if landed[e.Id]==e.Fighter.MoveStart or target.Fighter.State=="KO" or delta.Magnitude<=0.1 then return end
 landed[e.Id]=e.Fighter.MoveStart
 -- Read before the pull moves anyone; pulledSelf is true when the attacker travels to the target (the boss branch).
 local from=target.Root.Position
 Characters.Cue("WeaponEffect",e.Id,{effect=move.Effect,move=move.Id,target=target.Id,x=from.X,y=from.Y,z=from.Z,
  pulledSelf=move.Effect=="Pull" and (target.Boss and true or false),at=Characters.Now()})
 if move.Effect=="Launch" then target.Root.AssemblyLinearVelocity+=Vector3.new(0,40,0)
 elseif target.Boss then pull(e,from-delta.Unit*4)
 else pull(target,e.Root.Position+e.Root.CFrame.LookVector*4) end
end
-- A deflected foe that has room to give (FoeTactics Room) is thrown back off its line, to either side in turn. Not when that deflect broke
-- its stance: it stays where the finish can reach it.
local function turnedAside(event: any)
 local by,foe=Characters.GetEntity(event.Source),Characters.GetEntity(event.Target)
 if not by or not foe or foe.Kind~="Enemy" or foe.Boss or foe.Fighter.State=="StanceBroken" or not foe.Model:GetAttribute("AsuraFoeTactics") then return end
 local mob: any=World.Mobs[foe.Model:GetAttribute("AsuraDefinition")]
 local room=if mob and mob.Tactics then mob.Tactics.Room else nil
 local away=(foe.Root.Position-by.Root.Position)*Vector3.new(1,0,1)
 if not room or away.Magnitude<=0.1 then return end
 side[foe.Id]=-(side[foe.Id] or 1)
 local d,a=away.Unit,math.rad(room.Off)*side[foe.Id]
 pull(foe,Geometry.footing(foe,Vector3.new(d.X*math.cos(a)-d.Z*math.sin(a),0,d.X*math.sin(a)+d.Z*math.cos(a)),room.Given))
end
-- A heavy shoves the ordinary foe it hurt (CombatSettings.Flow), never through a wall and never off an edge. Asked of the blow
-- itself: a burn that ticks while a heavy is only winding up shoves nobody. Up close the blade lands before the step below
-- looks for a foe, so a pull or a launch follows from that blow too.
local function struck(event: any)
 if event.Kind=="DeflectSpark" then turnedAside(event) return end
 if event.Kind~="Hit" and event.Kind~="CounterHit" and event.Kind~="Armored" then return end
 local e,foe,move=Characters.GetEntity(event.Source),Characters.GetEntity(event.Target),event.Move
 if not e or not foe or not move then return end
 if throws(move) then -- as the step below: only what stands before the attacker, within the blow's own reach (a colossus is neither)
  local to=foe.Root.Position-e.Root.Position
  if to.Magnitude<=move.Reach+e.Fighter.ReachBonus and to.Magnitude>0.1 and to.Unit:Dot(e.Root.CFrame.LookVector)>0.5 then throw(e,foe,move) end
  return
 end
 if event.Kind=="Armored" or not e.Fighter.Flow or move.Kind~="Heavy" or move.Effect or foe.Kind~="Enemy" or not foe.Ordinary then return end
 local away=(foe.Root.Position-e.Root.Position)*Vector3.new(1,0,1)
 if away.Magnitude>0.1 then pull(foe,Geometry.footing(foe,away.Unit,Settings.Flow.Shove)) end
end
function Effects.Start()
 assert(not disconnect,"WeaponEffects already started")
 removed=Characters.OnEntityRemoved(function(id: number) seen[id]=nil;telegraphs[id]=nil;waiting[id]=nil;landed[id]=nil;side[id]=nil end)
 unheard=Characters.Subscribe(struck)
 disconnect=Characters.OnStep(function(now: number,_dt: number)
  for id,e in Characters.Entities() do
   local f=e.Fighter;local move=f.Move
   if waiting[id] and (not move or f.MoveStart~=telegraphs[id] or (f.State~="Startup" and f.State~="Active")) then -- struck out of it
    Characters.Cue("SpellInterrupted",id,{spell=waiting[id]});waiting[id]=nil
   end
   if move and move.Effect and f.State=="Startup" and telegraphs[id]~=f.MoveStart then
    telegraphs[id]=f.MoveStart;waiting[id]=move.Effect
    Characters.Cue("SpellStartup",id,{spell=move.Effect,release=f.MoveStart+move.Timing.StartupSeconds,finish=f.MoveStart+move.Timing.TotalSeconds,position=e.Root.Position})
    if move.Effect=="FissureSlam" then e.Root.AssemblyLinearVelocity+=Vector3.new(0,24,0) end
   end
   if not move or f.State~="Active" or not move.Effect or seen[id]==f.MoveStart then continue end
   seen[id]=f.MoveStart;waiting[id]=nil
   if throws(move) then
    if landed[id]==f.MoveStart then continue end
    for _,target in Geometry.targets(e,e.Root.Position,move.Reach+f.ReachBonus) do
     local delta=target.Root.Position-e.Root.Position
     if delta.Magnitude>0.1 and delta.Magnitude<=move.Reach+f.ReachBonus and delta.Unit:Dot(e.Root.CFrame.LookVector)>0.5 and not Combat.isInvulnerable(target.Fighter,now) then
      local outcome=Characters.ResolveWeaponHit(e.Id,target.Id)
      if outcome=="Hit" or outcome=="CounterHit" or outcome=="Armored" then throw(e,target,move) end
      break
     end
    end
   else
    Magic.ReleaseArt(e,move.Effect,now)
   end
  end
 end)
end
function Effects.Destroy()
 if disconnect then disconnect();disconnect=nil end
 if unheard then unheard();unheard=nil end
 if removed then removed();removed=nil end
 table.clear(seen);table.clear(telegraphs);table.clear(waiting);table.clear(landed);table.clear(side)
end
return Effects
