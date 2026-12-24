--!strict
local Workspace=game:GetService("Workspace")
local Shared=game:GetService("ReplicatedStorage"):WaitForChild("AsurasPath")
local World=require(Shared.Shared.WorldDefinitions)
local Characters=require(script.Parent.CharacterService)
local Lag=require(script.Parent.LagCompensation)
local Geometry={}
function Geometry.params(): RaycastParams
 local excluded: {Instance}={}
 for _,e in Characters.Entities() do table.insert(excluded,e.Model) end
 local params=RaycastParams.new();params.FilterType=Enum.RaycastFilterType.Exclude;params.FilterDescendantsInstances=excluded
 params.RespectCanCollide=true
 return params
end
function Geometry.endpoint(origin: Vector3,direction: Vector3,range: number): Vector3
 local hit=Workspace:Raycast(origin,direction*range,Geometry.params())
 return origin+direction*(if hit then math.max(0,(hit.Position-origin).Magnitude-2) else range)
end
function Geometry.ground(origin: Vector3): Vector3
 local hit=Workspace:Raycast(origin,Vector3.new(0,-40,0),Geometry.params())
 return if hit then hit.Position+Vector3.new(0,3,0) else origin
end
-- The furthest spot up to `range` studs along `direction` that no wall stops and that still has a floor under it.
function Geometry.footing(e: any,direction: Vector3,range: number): Vector3
 local at,params=e.Root.Position,Geometry.params()
 for step=1,range do
  local spot=Geometry.endpoint(e.Root.Position,direction,step)
  if not Workspace:Raycast(spot,Vector3.new(0,-6*e.Model:GetScale(),0),params) then break end
  at=spot
 end
 return at
end
function Geometry.clear(a: Vector3,b: Vector3): boolean
 return (a-b).Magnitude<0.01 or Workspace:Raycast(a,b-a,Geometry.params())==nil
end
-- A body with a shape of its own (a beast, a colossus: CharacterService.ScaleEnemy). Anyone else is one point, his root: a man's width is in the spells' numbers.
function Geometry.shaped(e: any): boolean
 return e.History~=nil and e.History.Profile~=nil and e.History.Profile.Shaped==true
end
-- Where a spell that runs from `a` to `b` (the same point for a blast) touches a foe, no further than `range` from that line; nil when it does not. A
-- shaped body is touched on the skin of its nearest part that `allows` takes and no wall hides from `from`: sight runs to the inside of the part.
function Geometry.touch(e: any,from: Vector3,a: Vector3,b: Vector3,range: number,allows: ((Vector3) -> boolean)?): Vector3?
 if not Geometry.shaped(e) then
  local root=e.Root.Position
  return if Geometry.segment(root,a,b)<=range and (not allows or allows(root)) and Geometry.clear(from,root) then root else nil
 end
 local parts={}
 for _,c in e.History.Profile.Capsules do
  local _,_,_,on,into=Lag.segmentSegment(a,b,e.Root.CFrame:PointToWorldSpace(c.A),e.Root.CFrame:PointToWorldSpace(c.B))
  local away=on-into
  local skin=if away.Magnitude>c.Radius then into+away.Unit*c.Radius else on
  if away.Magnitude-c.Radius<=range and (not allows or allows(skin)) then table.insert(parts,{Skin=skin,Into=into,Gap=away.Magnitude-c.Radius}) end
 end
 table.sort(parts,function(x: any,y: any): boolean return x.Gap<y.Gap end)
 for _,part in parts do if Geometry.clear(from,part.Into) then return part.Skin end end
 return nil
end
-- Whom a blast at `origin` touches, nearest first, and where. With a direction only what lies in the cone of `arc` degrees round it.
function Geometry.targets(source: any,origin: Vector3,range: number,direction: Vector3?,arc: number?): ({any},{[any]: Vector3})
 local targets,at={},{}
 local allows=if direction then function(p: Vector3): boolean
  local delta=p-origin
  return delta.Magnitude<0.1 or (delta.Magnitude<=range and delta.Unit:Dot(direction)>=math.cos(math.rad((arc or 360)/2)))
 end else nil
 for _,e in Characters.Entities() do
  if e.Fighter.State~="KO" and e.Root.Parent and Characters.IsHostile(source.Id,e.Id) then
   -- The nearest part of a large body can lie beside the cone while another stands in the middle of it: then the part nearest to the aim counts.
   local p=Geometry.touch(e,origin,origin,origin,range,allows)
    or (if direction and Geometry.shaped(e) then Geometry.touch(e,origin,origin,origin+direction*range,range,allows) else nil)
   if p then at[e]=p;table.insert(targets,e) end
  end
 end
 table.sort(targets,function(a: any,b: any): boolean return (at[a]-origin).Magnitude<(at[b]-origin).Magnitude end)
 return targets,at
end
-- Locked on a colossus one faces the middle of him, and between his legs is air. A spell that would touch nobody the way its caster faces turns to the
-- nearest part of a great body it can reach, 60 degrees at most: a spell that flies straight flies level, so a hand high above his feet is no aim for it.
-- Everybody else is aimed at, as before.
Geometry.Turn=0.5
function Geometry.aim(source: any,s: any,direction: Vector3): Vector3
 if s.Shape~="Cone" and s.Shape~="Line" and s.Shape~="Impact" then return direction end
 local origin=source.Root.Position
 if s.Shape=="Cone" and #Geometry.targets(source,origin,s.Range,direction,s.Arc)>0 then return direction end
 local turned,nearest=direction,math.huge
 for _,e in Characters.Entities() do
  if e.Fighter.State=="KO" or not e.Root.Parent or not Characters.IsHostile(source.Id,e.Id) then continue end
  local great=Geometry.shaped(e)
  local function meets(way: Vector3): boolean
   return Geometry.touch(e,origin,origin,origin+way*s.Range,s.Radius+(if great then 0 else 1.5),
    function(p: Vector3): boolean return (p-origin):Dot(way)>=-0.1 end)~=nil
  end
  if s.Shape~="Cone" and meets(direction) then return direction end
  if not great then continue end
  local function level(p: Vector3): Vector3 return Vector3.new(p.X-origin.X,0,p.Z-origin.Z) end
  local p=Geometry.touch(e,origin,origin,origin,s.Range,function(q: Vector3): boolean
   local way=level(q)
   return way.Magnitude>0.1 and way.Unit:Dot(direction)>=Geometry.Turn and (s.Shape=="Cone" or meets(way.Unit))
  end)
  if p and (p-origin).Magnitude<nearest then nearest=(p-origin).Magnitude;turned=level(p).Unit end
 end
 return turned
end
function Geometry.segment(point: Vector3,a: Vector3,b: Vector3): number
 local delta=b-a
 local t=if delta:Dot(delta)>0 then math.clamp((point-a):Dot(delta)/delta:Dot(delta),0,1) else 0
 return (point-(a+delta*t)).Magnitude
end
function Geometry.teleport(e: any,destination: Vector3): boolean
 local origin=e.Root.Position
 local clipped=Geometry.endpoint(origin,if (destination-origin).Magnitude>0.01 then (destination-origin).Unit else e.Root.CFrame.LookVector,(destination-origin).Magnitude)
 local params=Geometry.params()
 local floor=Workspace:Raycast(clipped+Vector3.new(0,5,0),Vector3.new(0,-15,0),params)
 if not floor or floor.Normal.Y<0.6 then return false end
 local point=floor.Position+Vector3.new(0,3,0)
 if World.regionAt(origin.X,origin.Y,origin.Z)~=World.regionAt(point.X,point.Y,point.Z) then return false end
 -- The full body must fit; narrow gaps and ceilings cannot be bypassed by a point ray.
 for _,offset in {Vector3.new(1.5,0,0),Vector3.new(-1.5,0,0),Vector3.new(0,2,0),Vector3.new(0,0,1.5),Vector3.new(0,0,-1.5)} do
  if Workspace:Raycast(point,offset,params) then return false end
 end
 Characters.Teleport(e.Id,CFrame.lookAt(point,point+e.Root.CFrame.LookVector))
 return true
end
return table.freeze(Geometry)
