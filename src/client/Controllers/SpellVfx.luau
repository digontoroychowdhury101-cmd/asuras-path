--!strict
local Debris=game:GetService("Debris")
local TweenService=game:GetService("TweenService")
local Workspace=game:GetService("Workspace")
local Shared=game:GetService("ReplicatedStorage"):WaitForChild("AsurasPath")
local simFolder=Shared:WaitForChild("Simulation")
local Spells=require(simFolder:WaitForChild("SpellSchema") :: ModuleScript)
local sharedFolder=Shared:WaitForChild("Shared")
local Assets=require(sharedFolder:WaitForChild("PresentationAssets") :: ModuleScript)
local Comfort=require(sharedFolder:WaitForChild("EffectsPreference") :: ModuleScript)
local Qi=require(script.Parent.QiVfx)
local Vfx={}
local colors: {[string]: Color3}={CelestialThunder=Color3.fromRGB(112,210,255),CrimsonFlame=Color3.fromRGB(255,91,42),AbyssalVoid=Color3.fromRGB(113,66,172),SpiritTalismans=Color3.fromRGB(91,236,194)}
type Ward={Part: Part,Follower: thread?}
local casting: {[number]: {[Instance]: boolean}}={}
local glows: {[number]: () -> ()}={} -- each caster's hand light, by entity: the call that fades it out
local wards: {[number]: Ward}={}
local live: {[Instance]: boolean}={}
local function part(name: string,position: Vector3,color: Color3,lifetime: number): Part
 local p=Instance.new("Part");p.Name=name;p.Size=Vector3.one*0.2;p.Position=position;p.Color=color;p.Material=Enum.Material.Neon
 p.Anchored=true;p.CanCollide=false;p.CanTouch=false;p.CanQuery=false;p.CastShadow=false;p.Parent=Workspace
 live[p]=true;p.Destroying:Once(function() live[p]=nil end);Debris:AddItem(p,lifetime);return p
end
local function ring(position: Vector3,color: Color3,radius: number,duration: number): Part
 local p=part("QiCastRing",position,color,duration+0.1);p.Shape=Enum.PartType.Cylinder
 p.Size=Vector3.new(0.08,1,1);p.CFrame=CFrame.new(position)*CFrame.Angles(0,0,math.pi/2);p.Transparency=0.35
 TweenService:Create(p,TweenInfo.new(duration),{Size=Vector3.new(0.04,radius*2,radius*2),Transparency=1}):Play()
 return p
end
-- The caster's hand light eases in and out over MinRamp, even on a short or interrupted cast, so it never
-- snaps on or off (EffectsPreference). Returns the call that fades it out.
local function handLight(hand: BasePart,color: Color3): () -> ()
 local light=Instance.new("PointLight");light.Color=color;light.Range=10;light.Brightness=0;light.Parent=hand
 live[light]=true;light.Destroying:Once(function() live[light]=nil end)
 local ease=TweenInfo.new(Comfort.MinRamp,Enum.EasingStyle.Sine,Enum.EasingDirection.InOut)
 TweenService:Create(light,ease,{Brightness=Comfort.flash(2)}):Play()
 local faded=false
 return function()
  if faded then return end
  faded=true
  TweenService:Create(light,ease,{Brightness=0}):Play()
  Debris:AddItem(light,Comfort.MinRamp+0.05)
 end
end
local function beam(a: Vector3,b: Vector3,color: Color3,duration: number,thunder: boolean)
 local first=part("QiBeamOrigin",a,color,duration+0.3);first.Transparency=1
 local last=part("QiBeamHead",a,color,duration+0.3)
 Qi.tail(last,color)
 local aa=Instance.new("Attachment");aa.Parent=first;local ab=Instance.new("Attachment");ab.Parent=last
 local v=Instance.new("Beam");v.Attachment0=aa;v.Attachment1=ab;v.Color=ColorSequence.new(color);v.Width0=0.35;v.Width1=0.65
 v.FaceCamera=true;v.LightEmission=1;v.Parent=first
 if thunder then v.Texture=Assets.Textures.GithubThunderHorizontal;v.TextureMode=Enum.TextureMode.Stretch;v.TextureSpeed=0 end
 TweenService:Create(last,TweenInfo.new(math.max(0.05,duration),Enum.EasingStyle.Linear),{Position=b}):Play()
end
function Vfx.cancel(id: number)
 local fade=glows[id]
 if fade then glows[id]=nil;fade() end
 local items=casting[id]
 if not items then return end
 casting[id]=nil
 for p in items do p:Destroy() end
end
local function clearWard(id: number)
 local ward=wards[id]
 if not ward then return end
 wards[id]=nil
 local follower=ward.Follower
 if follower then task.cancel(follower) end
 ward.Part:Destroy()
end
function Vfx.cue(cue: any,state: any)
 local own=state:Own()
 local d=cue.Data
 if own and own.Root and typeof(d.position)=="Vector3" and (own.Root.Position-d.position).Magnitude>100 then return end
 local s=if type(d.spell)=="string" then Spells.get(d.spell) else nil
 local color=if s then colors[s.Discipline] else colors.SpiritTalismans
 if cue.Kind=="SpellInterrupted" then Vfx.cancel(cue.Source);return end
 if typeof(d.position)~="Vector3" then return end
 if d.spell=="Pull" or d.spell=="Launch" then return end -- a weapon's heavy, not a spell: no ring at the feet (Player feel's HeavyFx draws both)
 if cue.Kind=="SpellStartup" then
  local source: number=cue.Source
  Vfx.cancel(source)
  local duration=math.max(0.1,(d.release or cue.Time+0.3)-cue.Time)
  local p=ring(d.position-Vector3.new(0,2.6,0),color,4,duration)
  local items: {[Instance]: boolean}={[p]=true}
  local e=state:Get(source);local hand=if e then e.Model:FindFirstChild("RightHand") else nil
  if hand and hand:IsA("BasePart") then
   local seal=Qi.seal(hand,color,duration);if seal then items[seal]=true end
   local glow=Instance.new("Highlight");glow.Adornee=hand;glow.FillColor=color;glow.FillTransparency=0.2;glow.OutlineTransparency=1;glow.Parent=p
   local fade=handLight(hand,color);glows[source]=fade
   task.delay(duration,function() if glows[source]==fade then glows[source]=nil;fade() end end)
  end
  casting[source]=items
  for item in items do
   item.Destroying:Once(function()
    if casting[source]~=items then return end
    items[item]=nil
    if next(items)==nil then casting[source]=nil end
   end)
  end
 elseif cue.Kind=="SpellRelease" then
  Vfx.cancel(cue.Source);ring(d.position,color,5,0.45)
  if s and (s.Shape=="Line" or s.Shape=="Impact") and typeof(d.destination)=="Vector3" then beam(d.position,d.destination,color,d.travel or 0.2,s.Discipline=="CelestialThunder") end
  if s and s.Status.Decoy then
   local e=state:Get(cue.Source)
   if e then
    local clone=Instance.new("Model");clone.Name="GalePhantom";clone.Parent=Workspace;live[clone]=true
    clone.Destroying:Once(function() live[clone]=nil end);Debris:AddItem(clone,2)
    local root=e.Root
    for _,limb in e.Model:GetChildren() do
     if limb:IsA("BasePart") and limb.Name~="HumanoidRootPart" and root then
      local ghost=part("Phantom",limb.Position,color,2);ghost.Size=limb.Size;ghost.CFrame=CFrame.new(d.position)*root.CFrame:ToObjectSpace(limb.CFrame)
      ghost.Transparency=0.65;ghost.Parent=clone;TweenService:Create(ghost,TweenInfo.new(2),{Transparency=1}):Play()
     end
    end
   end
  end
  if s and s.Status.Ward then
   local source: number=cue.Source
   clearWard(source)
   local e=state:Get(source)
   if e then
    local ward=part("JadeAegisTalisman",d.position,color,30);ward.Size=Vector3.new(1,1.6,0.15)
    local root: BasePart?=e.Root
    local offset=CFrame.new(1.7,1.2,0)*CFrame.Angles(0,0,math.rad(15))
    local active: Ward={Part=ward}
    wards[source]=active
    active.Follower=task.spawn(function()
     while ward.Parent and root and root.Parent and (e.Model:GetAttribute("JadeAegisUntil") or 0)>Workspace:GetServerTimeNow() do
      ward.CFrame=root.CFrame*offset;task.wait(0.05)
     end
     wards[source]=nil
     ward:Destroy()
    end)
   end
  end
 elseif cue.Kind=="SpellPulse" then
  if d.spell=="FissureSlam" then
   local e=state:Get(cue.Source);local p=part("FissureAnchor",d.position,color,1.6);p.Transparency=1
   Qi.rupture(p,d.position,if e and e.Root then e.Root.CFrame.LookVector else Vector3.zAxis,color,if e then e.Model else nil)
  end
  ring(d.position-Vector3.new(0,2.4,0),color,math.min(d.range or 5,20),0.65)
  if s and s.Id=="GraveTendrils" then
   for n=1,5 do
    local angle=n*math.pi*2/5;local spike=part("GraveClaw",d.position+Vector3.new(math.cos(angle)*2,-1,math.sin(angle)*2),color,2)
    spike.Size=Vector3.new(0.35,5,0.35);spike.CFrame=CFrame.new(spike.Position)*CFrame.Angles(math.sin(angle)*0.3,0,-math.cos(angle)*0.3)
    TweenService:Create(spike,TweenInfo.new(0.25),{Position=spike.Position+Vector3.new(0,2,0)}):Play()
   end
  elseif s and s.Shape=="Pillars" then
   local column=part("SorceryPillar",d.position,color,0.6);column.Size=Vector3.new(s.Radius,12,s.Radius)
   TweenService:Create(column,TweenInfo.new(0.55),{Transparency=1}):Play()
  end
 elseif cue.Kind=="SpellHit" or cue.Kind=="ProjectileParry" then ring(d.position,color,3,0.3) end
end
function Vfx.destroy()
 for id in casting do Vfx.cancel(id) end
 table.clear(glows) -- their lights are in live, destroyed below
 for id in wards do clearWard(id) end
 for p in live do p:Destroy() end;table.clear(live)
end
return table.freeze(Vfx)
