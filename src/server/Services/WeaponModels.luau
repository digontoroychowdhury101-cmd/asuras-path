--!strict
local Shared=game:GetService("ReplicatedStorage"):WaitForChild("AsurasPath")
local ServerStorage = game:GetService("ServerStorage")
local Weapons=require(Shared.Simulation.WeaponSchema)
local GuardRoster=require(Shared.Shared.GuardRoster)
local Models={}
local STEEL=Color3.fromRGB(164,176,178)
local JADE=Color3.fromRGB(81,221,205)
local STOCK: { [string]: { Size: Vector3, Color: Color3, Material: Enum.Material } } = {
 Jian = { Size = Vector3.new(0.12, 0.28, 4.2), Color = Color3.fromRGB(196, 202, 210), Material = Enum.Material.Metal },
 Dao = { Size = Vector3.new(0.16, 0.5, 3.6), Color = Color3.fromRGB(170, 160, 150), Material = Enum.Material.Metal },
 Guandao = { Size = Vector3.new(0.22, 0.22, 8.5), Color = Color3.fromRGB(92, 70, 52), Material = Enum.Material.Wood },
}
function Models.stockPart(id: string): Part?
 local visual = STOCK[id]
 if not visual then return nil end
 local part = Instance.new("Part")
 part.Name, part.Size, part.Color, part.Material = "AsuraWeapon", visual.Size, visual.Color, visual.Material
 part.CanCollide, part.CanQuery, part.CanTouch, part.Massless = false, false, false, true
 return part
end
local function piece(parent: Instance,hand: BasePart,name: string,size: Vector3,offset: CFrame,color: Color3,shape: Enum.PartType?): Part
 local p=Instance.new("Part");p.Name=name;p.Size=size;p.CFrame=hand.CFrame*offset;p.Color=color;p.Material=Enum.Material.Metal
 p.Massless=true;p.CanCollide=false;p.CanTouch=false;p.CanQuery=false
 if shape then p.Shape=shape end
 local weld=Instance.new("WeldConstraint");weld.Part0=hand;weld.Part1=p;weld.Parent=p;p.Parent=parent
 return p
end
function Models.attach(model: Model,id: string): boolean
 local old=model:FindFirstChild("ArsenalWeapon");if old then old:Destroy() end
 local w=Weapons.Weapons[id]
 if not w or table.find({"Unarmed","Jian","Dao","Guandao"},id) or Weapons.isBossOnly(id) then return false end -- boss arms: the look's own
 local hand=model:FindFirstChild("RightHand") or model:FindFirstChild("Right Arm")
 if not hand or not hand:IsA("BasePart") then return true end
 local folder=Instance.new("Folder");folder.Name="ArsenalWeapon";folder.Parent=model
 if id=="PrayerOfTheDefiled" then
  piece(folder,hand,"BronzeCenser",Vector3.new(1.8,1.8,1.8),CFrame.new(0,-3.3,-0.6),Color3.fromRGB(105,82,44),Enum.PartType.Ball)
  for n=1,6 do piece(folder,hand,"ChainLink",Vector3.new(0.15,0.35,0.15),CFrame.new(0,-n*0.45,-0.6),STEEL) end
 elseif w.Type=="TwinDaggers" then
  for _,name in {"RightHand","LeftHand"} do
   local limb=model:FindFirstChild(name);if limb and limb:IsA("BasePart") then
    piece(folder,limb,"ShadowSai",Vector3.new(0.12,0.2,2.3),CFrame.new(0,-0.1,-1.1),STEEL)
    piece(folder,limb,"SaiGuard",Vector3.new(1,0.15,0.15),CFrame.new(0,-0.1,-0.5),STEEL)
   end
  end
 elseif w.Type=="WarFan" then
  for n=-3,3 do piece(folder,hand,"FanRib",Vector3.new(0.16,0.14,2.4),CFrame.Angles(0,math.rad(n*14),0)*CFrame.new(0,0,-1.2),STEEL) end
 elseif w.Type=="Catalyst" then
  piece(folder,hand,"JadeStaff",Vector3.new(0.25,5,0.25),CFrame.new(0,-0.3,-0.5),Color3.fromRGB(75,63,47))
  local gem=piece(folder,hand,"FocusJade",Vector3.new(0.8,0.8,0.8),CFrame.new(0,2.4,-0.5),JADE,Enum.PartType.Ball);gem.Material=Enum.Material.Neon
 elseif w.Type=="ChainScythe" then
  piece(folder,hand,"SickleBlade",Vector3.new(2,0.18,0.4),CFrame.new(0.9,0,-1.8),STEEL)
  piece(folder,hand,"SickleGrip",Vector3.new(0.2,0.2,2),CFrame.new(0,0,-0.8),STEEL)
  for n=1,8 do piece(folder,hand,"WeightedChain",Vector3.new(0.14,0.35,0.14),CFrame.new(0,-n*0.4,0),STEEL) end
 else
  local bone=id=="CalamityBoneCleaver";local guandao=w.Type=="Guandao"
  piece(folder,hand,"GreatBlade",Vector3.new(0.25,if guandao then 0.6 else 1.2,if guandao then 7 else 6),CFrame.new(0,0,-3),if bone then Color3.fromRGB(194,175,138) else STEEL)
  piece(folder,hand,"CrossGuard",Vector3.new(0.3,2,0.2),CFrame.new(0,0,-0.7),Color3.fromRGB(125,98,45))
  if guandao then local edge=piece(folder,hand,"LightningEdge",Vector3.new(0.3,0.7,2),CFrame.new(0,0,-6),JADE);edge.Material=Enum.Material.Neon end
 end
 return true
end
local function dressAsset(blade: BasePart, assetName: string): boolean
 local assets = ServerStorage:FindFirstChild("AsuraAssets")
 local source = assets and assets:FindFirstChild(assetName)
 if not (source and source:IsA("Model")) then return false end

 local parts: {MeshPart} = {}
 for _, original in source:GetChildren() do
  if not original:IsA("MeshPart") then continue end
  if original.MeshId == "" then return false end
  table.insert(parts, original)
 end
 if #parts == 0 then return false end

 local reference = source:GetPivot()
 for _, original in parts do
  local fitting = original:Clone()
  fitting.CFrame = blade.CFrame * reference:ToObjectSpace(original.CFrame)
  fitting.Anchored, fitting.Massless = false, true
  fitting.CanCollide, fitting.CanTouch, fitting.CanQuery = false, false, false
  local weld = Instance.new("WeldConstraint")
  weld.Part0, weld.Part1, weld.Parent = blade, fitting, fitting
  fitting.Parent = blade
 end
 blade.Transparency, blade.CastShadow = 1, false
 return true
end

-- Batch 14: the stock jian, dao and guandao were single blocks. Their fittings (guard, wrapped
-- grip, pommel and tassel; the guandao's moon blade and dragon mouth) are welded to that blade part,
-- so its length (the trail anchor and reach read) is unchanged and they leave with it.
function Models.dress(blade: BasePart, id: string, inspectFinish: boolean?, definition: string?)
 local entry = definition and GuardRoster.WeaponMeshes[definition]
 if entry and entry.Kind == id and dressAsset(blade, entry.Asset) then return end
 if id == "Jian" and dressAsset(blade, "AsuraWeapon_Jian") then return end
 local z,y=blade.Size.Z*0.5,blade.Size.Y*0.5
 local GOLD,WRAP,TASSEL=Color3.fromRGB(176,140,64),Color3.fromRGB(40,30,26),Color3.fromRGB(150,30,34)
 local function fit(name: string,size: Vector3,offset: CFrame,color: Color3,shape: Enum.PartType?): Part
  local p=Instance.new("Part");p.Name=name;p.Size=size;p.CFrame=blade.CFrame*offset;p.Color=color;p.Material=Enum.Material.Metal
  p.Massless=true;p.CanCollide=false;p.CanTouch=false;p.CanQuery=false;if shape then p.Shape=shape end
  local weld=Instance.new("WeldConstraint");weld.Part0=blade;weld.Part1=p;weld.Parent=p;p.Parent=blade
  return p
 end
 if id=="Jian" or id=="Dao" then
  local width=blade.Size.Y
  local tip=-z
  local shoulder=z-0.78
  local taper=if id=="Dao" then 0.56 else 0.48
  local shoulderShift=if id=="Dao" then -width*0.09 else 0
  local steel=blade.Color
  if inspectFinish then
   blade.Transparency=1
   fit("ForgedBlade",Vector3.new(blade.Size.X*0.76,width*0.82,shoulder-tip-taper),
    CFrame.new(0,shoulderShift,(tip+taper+shoulder)/2),steel)
   for _, sign in {-1,1} do
    local height=width*0.41
    fit("PointFacet",Vector3.new(blade.Size.X*0.76,height,taper),
     CFrame.new(0,shoulderShift+sign*height/2,tip+taper/2)*CFrame.Angles(0,0,if sign==1 then 0 else math.pi),
     steel,Enum.PartType.Wedge)
    fit("HonedEdge",Vector3.new(blade.Size.X*0.54,width*0.13,shoulder-tip-taper-0.015),
     CFrame.new(0,shoulderShift+sign*width*0.38,(tip+taper+shoulder)/2),steel:Lerp(Color3.new(1,1,1),0.24))
   end
  end
  fit("Guard",Vector3.new(if id=="Dao" then 0.6 else 0.9,0.16,0.2),CFrame.new(0,0,z-0.8),GOLD,if id=="Dao" then Enum.PartType.Ball else nil)
  local grip=fit("GripWrap",Vector3.new(0.2,0.22,0.8),CFrame.new(0,0,z-0.35),WRAP);grip.Material=Enum.Material.Fabric
  if inspectFinish then
   for n=1,4 do
    local binding=fit("Binding",Vector3.new(0.21,0.23,0.06),CFrame.new(0,0,z-0.72+n*0.14),Color3.fromRGB(80,58,39))
    binding.Material=Enum.Material.Fabric
   end
  end
  fit("Pommel",Vector3.new(0.26,0.26,0.26),CFrame.new(0,0,z+0.08),GOLD,Enum.PartType.Ball)
  local cord=fit("Tassel",Vector3.new(0.1,0.7,0.1),CFrame.new(0,-0.35,z+0.12),TASSEL);cord.Material=Enum.Material.Fabric
  if id=="Dao" then
   if inspectFinish then
    fit("BackSpine",Vector3.new(blade.Size.X*0.58,0.045,shoulder-tip-taper-0.02),
     CFrame.new(0,y*0.61,(tip+taper+shoulder)/2),Color3.fromRGB(120,112,104))
   else
    fit("BackSpine",Vector3.new(blade.Size.X+0.06,0.1,blade.Size.Z-1.2),CFrame.new(0,y,-0.4),Color3.fromRGB(120,112,104))
   end
  end
 elseif id=="Guandao" then
  fit("MoonBlade",Vector3.new(0.18,1.1,2.2),CFrame.new(0,0.4,-z-0.8),Color3.fromRGB(176,182,188)).Shape=Enum.PartType.Wedge
  fit("DragonMouth",Vector3.new(0.4,0.42,0.6),CFrame.new(0,0,-z+0.2),GOLD)
  local tuft=fit("Tassel",Vector3.new(0.24,0.7,0.24),CFrame.new(0,-0.4,-z+0.6),TASSEL);tuft.Material=Enum.Material.Fabric
  fit("Counterweight",Vector3.new(0.32,0.32,0.5),CFrame.new(0,0,z),Color3.fromRGB(90,88,86))
 end
end

function Models.inspect(id: string): Model?
 if id == "Unarmed" or not Weapons.Weapons[id] or Weapons.isBossOnly(id) then return nil end
 local model = Instance.new("Model")
 model.Name = id
 local stock = Models.stockPart(id)
 if stock then
  stock.CFrame = CFrame.identity
  stock.Parent = model
  Models.dress(stock, id, true)
 else
  for index, name in { "RightHand", "LeftHand" } do
   local grip = Instance.new("Part")
   grip.Name, grip.CFrame = name, CFrame.new(if index == 1 then 0 else -1.1, 0, if index == 1 then 0 else 0.55)
   grip.Parent = model
  end
  Models.attach(model, id)
  model.RightHand:Destroy()
  model.LeftHand:Destroy()
 end
 for _, child in model:GetDescendants() do
  if child:IsA("WeldConstraint") then child:Destroy() end
  if child:IsA("BasePart") then child.Anchored = true end
 end
 return model
end

return table.freeze(Models)
