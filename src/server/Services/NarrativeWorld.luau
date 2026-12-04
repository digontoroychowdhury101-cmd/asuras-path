--!strict
local World=game:GetService("Workspace")
local Shared=game:GetService("ReplicatedStorage").AsurasPath.Shared
local Catalog=require(Shared.NarrativeCatalog)
local InputMap=require(Shared.InputMap)
local Figures=require(script.Parent.CastFigures)
local Quest=require(Shared.QuestRules)
local Kit={}
local function part(parent: Instance,name: string,size: Vector3,cf: CFrame,color: Color3): Part
 local p=Instance.new("Part");p.Name=name;p.Size=size;p.CFrame=cf;p.Anchored=true;p.Color=color;p.Material=Enum.Material.Slate;p.Parent=parent;return p
end
local function prompt(parent: BasePart,label: string,name: string,run: (Player)->(),links: {RBXScriptConnection})
 local p=Instance.new("ProximityPrompt");p.Name="NarrativePrompt";p.ActionText=label;p.ObjectText=name;p.HoldDuration=0.25
 InputMap.applyPrompt(p);p.MaxActivationDistance=12;p.RequiresLineOfSight=true;p.Parent=parent
 table.insert(links,p.Triggered:Connect(run))
end
-- The tongueless bell on the Bell Terrace road (QuestRules, R&D slice): the foundry's bell hung low in a timber frame,
-- with the iron heaped under its rim, still warm. The glow is one steady light; nothing here flickers.
-- The beam runs with the road (terrainData Roads, MonasteryGate>BellTerrace, heading west here) and the bell's open
-- face and its iron look onto it, so a walker sees the bell between the posts instead of a post across the bell.
local BELL_YAW=math.rad(172.6)
local TIMBER,IRON=Color3.fromRGB(74,55,40),Color3.fromRGB(46,40,36)
local function questBell(root: Instance,take: (Player)->(),links: {RBXScriptConnection})
 local model=Instance.new("Model");model.Name="QuestBell";model.ModelStreamingMode=Enum.ModelStreamingMode.Atomic
 model:SetAttribute("AsuraQuest","Bell")
 local base=CFrame.new(Quest.Bell)*CFrame.Angles(0,BELL_YAW,0)
 for _,side in {-1,1} do -- posts sunk a stud, so neither floats where the shoulder falls 0.7 studs across the frame
  part(model,"Post",Vector3.new(0.9,8.6,0.9),base*CFrame.new(side*3.2,3.3,0),TIMBER).Material=Enum.Material.Wood
  part(model,"Brace",Vector3.new(0.5,2.6,0.5),base*CFrame.new(side*2.45,6.5,0)*CFrame.Angles(0,0,side*math.rad(45)),TIMBER).Material=Enum.Material.Wood
 end
 part(model,"Beam",Vector3.new(8.2,0.9,1),base*CFrame.new(0,7.9,0),TIMBER).Material=Enum.Material.Wood
 local rope=part(model,"Rope",Vector3.new(0.3,1.1,0.3),base*CFrame.new(0,6.95,0),Color3.fromRGB(96,84,64));rope.Material=Enum.Material.Fabric;rope.CanCollide=false
 -- The foundry kit's own bell, rim 0.9 studs off the ground; a plain bronze stand-in where the kit is absent.
 local found,storage=pcall(function() return game:GetService("ServerStorage") end)
 local library=if found and storage then storage:FindFirstChild("AsuraFoundryKit") else nil
 local template=if library then library:FindFirstChild("Foundry_Bell") else nil
 if template and template:IsA("Model") then
  local bell=template:Clone();bell:ScaleTo(0.6)
  local box,size=bell:GetBoundingBox()
  bell:PivotTo(base*CFrame.new(0,0.9+size.Y/2,0)*box:ToObjectSpace(bell:GetPivot()))
  for _,d in bell:GetDescendants() do if d:IsA("BasePart") then d.Anchored=true end end
  bell.Parent=model
 else
  part(model,"Bell",Vector3.new(3.6,4.6,3.6),base*CFrame.new(0,3.2,0),Color3.fromRGB(122,92,52)).Material=Enum.Material.Metal
 end
 local iron=part(model,"Iron",Vector3.new(1.7,0.8,1.3),base*CFrame.new(0.2,0.4,-0.7)*CFrame.Angles(0,0.4,0.15),Color3.fromRGB(78,46,34))
 iron.Material=Enum.Material.CrackedLava
 part(model,"IronShard",Vector3.new(1.2,0.6,1),base*CFrame.new(-0.9,0.3,0.2)*CFrame.Angles(0.2,-0.6,0),IRON)
 part(model,"IronShard",Vector3.new(0.9,0.5,0.8),base*CFrame.new(0.9,0.25,0.6)*CFrame.Angles(0,1.1,-0.2),IRON).Material=Enum.Material.Basalt
 local light=Instance.new("PointLight");light.Color=Color3.fromRGB(255,138,72);light.Range=10;light.Brightness=1;light.Shadows=false;light.Parent=iron
 -- The bell hangs over the iron, so the prompt does not ask for line of sight to it.
 local p=Instance.new("ProximityPrompt");p.Name="NarrativePrompt";p.ActionText="Take the iron";p.ObjectText="Tongueless bell";p.HoldDuration=0.8
 InputMap.applyPrompt(p);p.MaxActivationDistance=10;p.RequiresLineOfSight=false;p.Parent=iron
 table.insert(links,p.Triggered:Connect(take))
 model.Parent=root
end
function Kit.build(open: (Player,string)->(),lore: (Player,string)->(),bell: ((Player)->())?): (Folder,{RBXScriptConnection})
 local root=Instance.new("Folder");root.Name="JadeCataclysm";root.Parent=World
 local links: {RBXScriptConnection}={}
 for id,n in Catalog.NPCs do
  if id=="Gao" or n.Unplaced then continue end -- the smith is a live rig dressed by SanctuaryService; unplaced NPCs wait for their site
  -- Authored figure (LooksCast) where the robe block stood: feet at its hem, head at portrait height.
  local model,torso,head=Figures.statue(root,id,Vector3.new(n.X,n.Y-1.8,n.Z));model:SetAttribute("DialogueNPC",id)
  local label=Instance.new("BillboardGui");label.Size=UDim2.fromOffset(220,36);label.StudsOffset=Vector3.new(0,4,0);label.MaxDistance=36;label.Parent=head
  local text=Instance.new("TextLabel");text.Size=UDim2.fromScale(1,1);text.BackgroundTransparency=1;text.Font=Enum.Font.Antique;text.Text=n.Name
  text.TextColor3=Color3.fromRGB(224,202,153);text.TextSize=15;text.Parent=label
  prompt(torso,"Speak",n.Name,function(player: Player) open(player,id) end,links)
 end
 for id,l in Catalog.Lore do
  local cf=CFrame.new(l.X,l.Y,l.Z)
  part(root,id.."Pedestal",Vector3.new(4.5,1,3),cf*CFrame.new(0,-2.5,0),Color3.fromRGB(43,45,41))
  local stone=part(root,id,Vector3.new(2.6,5,0.8),cf,Color3.fromRGB(38,49,47));stone:SetAttribute("LoreId",id)
  -- Jade script on both faces so a memorial reads from the path whichever way it is walked (#44).
  local rune=part(stone,"JadeInscription",Vector3.new(0.12,3,0.08),cf*CFrame.new(0,0,-0.45),Color3.fromRGB(113,207,172));rune.Material=Enum.Material.Neon;rune.CanCollide=false
  local back=part(stone,"JadeInscription",Vector3.new(0.12,3,0.08),cf*CFrame.new(0,0,0.45),rune.Color);back.Material=Enum.Material.Neon;back.CanCollide=false
  local light=Instance.new("PointLight");light.Color=rune.Color;light.Range=if id==Catalog.LoreOrder[1] then 16 else 9;light.Brightness=if id==Catalog.LoreOrder[1] then 1.2 else 0.6;light.Parent=rune
  prompt(stone,"Read Memorial",l.Title,function(player: Player) lore(player,id) end,links)
 end
 if bell then questBell(root,bell,links) end
 return root,links
end
return table.freeze(Kit)
