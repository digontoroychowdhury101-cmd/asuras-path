#!/usr/bin/env python3
"""Exercise the actual narrative, forge, wagering and presentation modules with engine fakes."""
from pathlib import Path
import re
import subprocess

ROOT = Path(__file__).resolve().parents[1]
HEADER = r'''--!nonstrict
local Schema=require("../src/shared/ProfileSchema")
local Store=require("../src/server/ProfileStore")
local Progress=require("../src/shared/ProgressionRules")
local CombatSettings=require("../src/shared/CombatSettings")
local Catalog=require("../src/shared/NarrativeCatalog")
local ForgeQuote=require("../src/shared/ForgeQuote")
local ArmorRules=require("../src/shared/ArmorRules")
local DialogueRules=require("../src/shared/DialogueRules")
local ArenaRules=require("../src/shared/ArenaRules")
local Definitions=require("../src/shared/WorldDefinitions")
local Budget=require("../src/infrastructure/IntentProtocol")
local Journal=require("../src/server/MatchJournal")
local checks=0
local function check(value,label) assert(value,label);checks+=1 end
local clock=0
local os={clock=function() return clock end,time=function() return 1000 end}
local function signal()
 local s={Links={}}
 function s:Connect(fn) local c={Connected=true};function c:Disconnect() self.Connected=false end;table.insert(self.Links,{C=c,Fn=fn});return c end
 function s:Fire(...) for _,v in self.Links do if v.C.Connected then v.Fn(...) end end end
 return s
end
local spawned={}
local task={}
function task.spawn(fn,...) local co=coroutine.create(fn);local ok,err=coroutine.resume(co,...);assert(ok,err);table.insert(spawned,co);return co end
task.defer=task.spawn
function task.wait() coroutine.yield() end
function task.delay(_,fn) table.insert(spawned,coroutine.create(fn)) end
local V={};V.__index=function(v,k)
 if k=="Magnitude" then return math.sqrt(v.X*v.X+v.Y*v.Y+v.Z*v.Z) end
 if k=="Unit" then return v/v.Magnitude end
 return V[k]
end
local function vec(x,y,z) return setmetatable({X=x or 0,Y=y or 0,Z=z or 0},V) end
V.__add=function(a,b) return vec(a.X+b.X,a.Y+b.Y,a.Z+b.Z) end
V.__sub=function(a,b) return vec(a.X-b.X,a.Y-b.Y,a.Z-b.Z) end
V.__mul=function(a,b) if type(a)=="number" then a,b=b,a end;return vec(a.X*b,a.Y*b,a.Z*b) end
V.__div=function(a,b) return vec(a.X/b,a.Y/b,a.Z/b) end
function V:Cross(b) return vec(self.Y*b.Z-self.Z*b.Y,self.Z*b.X-self.X*b.Z,self.X*b.Y-self.Y*b.X) end
local Vector3={new=vec,zero=vec(),yAxis=vec(0,1,0),zAxis=vec(0,0,1)}
local Vector2={new=function(x,y) return {X=x,Y=y} end}
local CF={};CF.__index=CF;CF.__mul=function(a,b) return setmetatable({Position=a.Position+b.Position},CF) end
local CFrame={new=function(x,y,z) return setmetatable({Position=if type(x)=="table" then x else vec(x,y,z)},CF) end}
function CFrame.lookAt(p) return CFrame.new(p) end
function CFrame.Angles() return CFrame.new(0,0,0) end -- position-only fake: rotations are identity
local function dim(...) return {...} end
local UDim2={new=dim,fromOffset=dim,fromScale=dim};local UDim={new=dim}
local Enum=setmetatable({}, {__index=function(t,k) local v=setmetatable({}, {__index=function(_,key) return key end});rawset(t,k,v);return v end})
local Color3={fromRGB=dim}
local Instance={}
local Methods={}
local MT={__index=function(t,k)
 if k=="ContentText" then return string.gsub(t.Text or "","<[^>]*>","") end
 return Methods[k]
end,__newindex=function(t,k,v)
 rawset(t,k,v);if k=="Parent" and v and v.Children then table.insert(v.Children,t) end
end}
function Instance.new(kind) return setmetatable({ClassName=kind,Children={},Activated=signal(),Triggered=signal(),Destroying=signal(),Attributes={},AbsoluteSize=Vector2.new(760,440)},MT) end
function Methods:IsA(kind) return self.ClassName==kind or (kind=="GuiObject" and self.ClassName~="UIListLayout") or (kind=="BasePart" and (self.ClassName=="Part" or self.ClassName=="MeshPart")) end
function Methods:GetChildren() return self.Children end
function Methods:GetDescendants()
 local result={};for _,child in self.Children do table.insert(result,child);for _,v in child:GetDescendants() do table.insert(result,v) end end;return result
end
function Methods:Clone()
 local copy=Instance.new(self.ClassName)
 for k,v in self do if k~="Parent" and k~="Children" and k~="Activated" and k~="Triggered" then copy[k]=v end end
 for _,c in self.Children do local child=c:Clone();child.Parent=copy end;return copy
end
function Methods:PivotTo(cf) self.Pivot=cf end
function Methods:FindFirstChildOfClass(kind) for _,c in self.Children do if c.ClassName==kind then return c end end end
function Methods:FindFirstChild(name) for _,c in self.Children do if c.Name==name and not c.Destroyed then return c end end end
function Methods:WaitForChild(name) return assert(self:FindFirstChild(name),name) end
function Methods:GetPropertyChangedSignal(_key) return signal() end
function Methods:Destroy() if not self.Destroyed then self.Destroyed=true;self.Destroying:Fire() end end
function Methods:SetAttribute(k,v) self.Attributes[k]=v end
local remotes={}
local function remote(name)
 local r={OnServerEvent=signal(),OnClientEvent=signal(),Packets={},Sent={}}
 function r:FireClient(player,p) table.insert(self.Packets,{Player=player,Packet=p}) end
 function r:FireServer(p) table.insert(self.Sent,p) end
 remotes[name]=r;return r
end
remote("DialogueIntent");remote("WagerIntent")
local net=setmetatable({WaitForChild=function(self,key) return self[key] end},{__index=remotes})
local actors={};local player={UserId=7,Parent=true,CharacterRemoving=signal(),CharacterAdded=signal()}
player.Gui=Instance.new("PlayerGui")
function player:WaitForChild() return self.Gui end
player.Character=Instance.new("Model");player.Character.ChildAdded=signal();local root=Instance.new("Part");root.Name="HumanoidRootPart";root.Position=vec();root.LocalTransparencyModifier=0;root.Parent=player.Character
local Players={LocalPlayer=player,PlayerRemoving=signal()}
function Players:GetPlayerByUserId(id) return if id==7 and player.Parent then player else nil end
function Players:GetPlayers() return if player.Parent then {player} else {} end
local workspace={Children={},GetServerTimeNow=function() return clock end}
workspace.FindFirstChild=Methods.FindFirstChild
workspace.CurrentCamera=Instance.new("Camera")
workspace.CurrentCamera.ViewportSize=vec(1221,503,0) -- the short desktop view where the panel hid Lin's face (F04)
function workspace:Raycast() return nil end
local RaycastParams={new=function() return {} end}
local Run={Heartbeat=signal()}
local inputService={InputBegan=signal(),GamepadEnabled=false}
local services={ReplicatedStorage={AsurasPath={Shared={},Net=net}},Players=Players,RunService=Run,UserInputService=inputService,GuiService={GetGuiInset=function() return vec(0,58,0),vec() end},Workspace=workspace,ProximityPromptService={Enabled=true},CollectionService={AddTag=function() end,GetTagged=function() return {} end}}
local game={GetService=function(_,key) return assert(services[key],key) end}
local db={};local database={UpdateAsync=function(_,key,fn)
 -- Invoke the callback twice and discard the speculative result, like an UpdateAsync retry.
 fn(Store.Copy(db[key]));local result=fn(Store.Copy(db[key]));if result then db[key]=Store.Copy(result) end;return Store.Copy(result)
end}
local engine=Store.new(database,Schema,{owner="Runtime",now=function() return 1000 end,wait=function() end,attempts=2,leaseSeconds=180})
assert(engine:Load(7))
local Persistence={Get=function(id) return engine:Get(id) end,Transaction=function(id,fn) return engine:Transaction(id,fn) end}
local refreshes=0;local cues={}
local warned={};warn=function(message) table.insert(warned,tostring(message)) end -- luau.exe has no warn; servers log through it
local armorApplied=0
local Characters={GetActor=function(id) return actors[id] end,Now=function() return clock end,RefreshProgression=function() refreshes+=1 end,ApplyArmor=function() armorApplied+=1 end,GetFighter=function(id) return actors[id] and actors[id].Fighter end,IsInDuel=function() return false end,Cue=function(kind) table.insert(cues,kind) end}
actors[7]={Root=root,Fighter={State="Idle"},Duel=nil}
local kindled={Altar_SanctuaryBonfire=true,Altar_MonasteryGate=true}
local World={Flush=function() end,Refresh=function() end,IsInBossFight=function() return false end,GetSession=function() return {Altars=kindled} end}
local hunting=false
local AI={IsHunting=function() return hunting end}
local Loot={Sync=function() end}
local Ledger=Journal.new(database,function(fn) return pcall(fn) end,function() return 1000 end)
local Kit={Palette={Ink=1,Gold=2,Ivory=3},BodyFont="Body",TitleFont="Title",Sounds={Tick="Tick"},cue=function() end,onViewport=function(place) place(Vector2.new(1600,900));return function() end end}
function Kit.make(kind,parent,props) local v=Instance.new(kind);for k,val in props do v[k]=val end;v.Parent=parent;return v end
function Kit.label(parent,text,_,_,_,props) props.Text=text;return Kit.make("TextLabel",parent,props) end
function Kit.panel(parent,name,props) props.Name=name;return Kit.make("Frame",parent,props) end
local HudForge={plate=function(parent,name) local b=Kit.make("TextButton",parent,{Name=name});Kit.make("TextLabel",Kit.make("Frame",b,{Name="KeyTab"}),{Name="Key"});return b end}
local HudLayout={Regions={Codex={At={0,0.55},Offset={14,0},Size={120,30}}},columnDrop=function() return 0 end}
local ui={Gui=Instance.new("ScreenGui"),Altar={Visible=false},Input={MenuOpen=false}}
function ui.Input:SetMenu(open) self.MenuOpen=open end
function ui.Input:Label(command) return if command=="Codex" then "J" else "?" end
function ui:CloseAltar() self.Altar.Visible=false;self.Input:SetMenu(false) end
function ui:OpenAltar(id) self.Altar.Visible=true;self.ReopenedAltar=id;self.Input:SetMenu(true) end
local UiKit={Theme={Ink=1,Gold=2,Ivory=3,Muted=4,Ember=5,Edge=6,Surface=7,TitleFont="Title",BodyFont="Body"}}
function UiKit.button(parent,text,_,fn) local b=Kit.make("TextButton",parent,{Text=text});b.Activated:Connect(function() if not b.Disabled then fn() end end);return b end
function UiKit.setEnabled(b,on) b.Disabled=not on end
local shownArmor
local ItemInspection={new=function()
 local view={}
 function view:Show(kind,id) self.Kind,self.Id=kind,id;shownArmor=self end
 function view:Destroy() self.Destroyed=true end
 return view
end}
function ui:ShowBanner() end
function ui:ShowToast() end
local camera={}
'''


def module(name, path, imports):
    source = (ROOT / path).read_text()
    for pattern, replacement in imports.items():
        source, count = re.subn(rf"require\({re.escape(pattern)}\)", replacement, source)
        assert count, (name, pattern)
    assert "require(" not in source, f"Unmapped require in {name}"
    source = re.sub(r"^export type", "type", source, flags=re.M)
    return f"local {name}=(function()\n{source}\nend)()\n"


source = HEADER
source += module("Forge", "src/server/ForgeService.luau", {
    "Shared.Shared.ProgressionRules": "Progress", "Shared.Shared.NarrativeCatalog": "Catalog", "Shared.Shared.ArmorRules": "ArmorRules",
    "script.Parent.PersistenceService": "Persistence", "script.Parent.CharacterService": "Characters"})
source += "local Shop={UpgradeWeapon=Forge.Upgrade,InfuseWeapon=Forge.Infuse,EquipForged=Forge.Equip,Trade=Forge.Trade,Sell=Forge.Sell,Armor=Forge.Armor}\n"
# EndingRules reads WorldDefinitions only inside Roblox (hasScript); here no script exists, so all six count.
source += module("EndingRules", "src/shared/EndingRules.luau", {"script.Parent.WorldDefinitions": "(nil :: any)"})
source += module("EndingCredits", "src/shared/EndingCredits.luau", {})
source += module("Effects", "src/shared/EffectsPreference.luau", {})
source += module("QuestRules", "src/shared/QuestRules.luau", {})
source += module("Actions", "src/server/Services/DialogueActions.luau", {
    "Shared.Shared.ProgressionRules": "Progress", "Shared.Shared.NarrativeCatalog": "Catalog",
    "script.Parent.PersistenceService": "Persistence", "script.Parent.CharacterService": "Characters",
    "script.Parent.AIService": "AI", "script.Parent.WorldService": "World", "script.Parent.ShopService": "Shop",
    "script.Parent.LootService": "Loot", "Shared.Shared.EndingRules": "EndingRules", "Shared.Shared.QuestRules": "QuestRules"})
source += module("InputMap", "src/shared/InputMap.luau", {})
# CastFigures builds real rig geometry (covered by test_cast_visuals.luau); here a figure is a model with torso and head.
source += """local CastFigures={statue=function(parent,key,_ground)
 local model=Instance.new("Model");model.Name=key;model.Parent=parent
 local torso=Instance.new("Part");torso.Name="UpperTorso";torso.Parent=model
 local head=Instance.new("Part");head.Name="Head";head.Parent=model
 return model,torso,head
end}
"""
source += module("NarrativeWorld", "src/server/Services/NarrativeWorld.luau", {"Shared.NarrativeCatalog": "Catalog", "Shared.InputMap": "InputMap", "script.Parent.CastFigures": "CastFigures", "Shared.QuestRules": "QuestRules"})
source += module("DialogueService", "src/server/Services/DialogueService.luau", {
    "Shared.Shared.NarrativeCatalog": "Catalog", "Shared.Shared.DialogueRules": "DialogueRules",
    "Shared.Shared.IntentProtocol": "Budget", "Shared.Shared.WorldDefinitions": "Definitions",
    "script.Parent.AIService": "AI",
    "script.Parent.WorldService": "World", "script.Parent.DialogueActions": "Actions", "script.Parent.NarrativeWorld": "NarrativeWorld",
    "Shared.Shared.EndingRules": "EndingRules", "Shared.Shared.QuestRules": "QuestRules"})
# The balcony's optional imported kit is Studio evidence; exercise its primitive visual fallback here.
source += module("WagerWorld", "src/server/Services/WagerWorld.luau", {"game:GetService(\"ReplicatedStorage\").AsurasPath.Shared.WorldDefinitions": "Definitions", "game:GetService(\"ReplicatedStorage\").AsurasPath.Shared.InputMap": "InputMap", "game:GetService(\"ReplicatedStorage\").AsurasPath.Shared.ArenaRules": "ArenaRules", "script.Parent:WaitForChild(\"SanctuaryKit\") :: ModuleScript": "error(\"visual mesh kit unavailable in detached fixture\")"})
source += module("WagerService", "src/server/Services/WagerService.luau", {
    "Shared.Shared.ArenaRules": "ArenaRules", "Shared.Shared.IntentProtocol": "Budget",
    "script.Parent.PersistenceService": "Persistence", "script.Parent.CharacterService": "Characters",
    "script.Parent.WagerLedger": "Ledger", "script.Parent.WagerWorld": "WagerWorld"})
source += module("LevelPreview", "src/shared/LevelPreview.luau", {
    "(script :: any).Parent.ProgressionRules": "Progress", "\"./ProgressionRules\"": "Progress",
    "(script :: any).Parent.CombatSettings": "CombatSettings", "\"./CombatSettings\"": "CombatSettings"})
source += module("CodexView", "src/client/Controllers/CodexView.luau", {"Shared.NarrativeCatalog": "Catalog", "Shared.WorldDefinitions": "Definitions", "Shared.InputMap": "InputMap", "Shared.EndingRules": "EndingRules"})
source += module("ArmorView", "src/client/Controllers/ArmorView.luau", {
    "script.Parent.UiKit": "UiKit", "script.Parent.HudKit": "Kit", "script.Parent.ItemInspection": "ItemInspection",
    "Shared.NarrativeCatalog": "Catalog", "Shared.ArmorRules": "ArmorRules"})
source += module("View", "src/client/Controllers/DialogueView.luau", {
    "script.Parent.CodexView": "CodexView",
    "script.Parent.HudKit": "Kit", "script.Parent.UiKit": "UiKit", "Shared.NarrativeCatalog": "Catalog", "Shared.DialogueRules": "DialogueRules",
    "Shared.ProgressionRules": "Progress", "Shared.LevelPreview": "LevelPreview", "Shared.EffectsPreference": "Effects", "Shared.ForgeQuote": "ForgeQuote", "script.Parent.ArmorView": "ArmorView"})
source += module("Portrait", "src/client/Controllers/PortraitCamera.luau", {})
source += module("Visibility", "src/client/Controllers/HudVisibility.luau", {})
# Voiced lines are covered by test_dialogue_voice.luau. Here no clip is registered, so the typewriter keeps its old pace.
source += "local SpatialAudio={stop=function() end,playDialogue=function() return nil end,characterDelay=function() return 0.022 end}\n"
source += module("DialogueClient", "src/client/Controllers/DialogueController.luau", {"script.Parent.DialogueView": "View", "script.Parent.HudKit": "Kit", "Shared.Shared.InputMap": "InputMap", "script.Parent.HudVisibility": "Visibility", "script.Parent.PortraitCamera": "Portrait", "script.Parent.SpatialAudio": "SpatialAudio", "script.Parent.HudForge": "HudForge", "script.Parent.HudLayout": "HudLayout"})
source += module("EndingClient", "src/client/Controllers/EndingController.luau", {
    "Shared.Shared.EndingRules": "EndingRules", "Shared.Shared.EndingCredits": "EndingCredits",
    "Shared.Shared.EffectsPreference": "Effects", "script.Parent.HudKit": "Kit"})
source += module("WagerClient", "src/client/Controllers/WagerController.luau", {
    "script.Parent.DialogueView": "View", "game:GetService(\"ReplicatedStorage\").AsurasPath.Shared.WorldDefinitions": "Definitions"})
world_source=(ROOT / "src/server/Services/WorldService.luau").read_text()
kill_handler=world_source[world_source.index("local function onEvent("):world_source.index("\nlocal function onBossDefeated(")]
# Kills bank mastery and ore on the session; the 20 s flush writes them with the unbanked Qi in one transaction (win-121).
flush_handler=world_source[world_source.index("local function flush(s: Session)"):world_source.index("\n-- Blocking flush used")]
source += "local Progression=Progress\nlocal MAX_SAFE_INTEGER=9007199254740991\nlocal sessions={}\nlocal function enqueue(_,_,fn) assert(fn(engine)) end\nlocal function onPlayerDeath() end\n"+kill_handler+"\n"+flush_handler+"\n"
source += r'''
local function latest() return remotes.DialogueIntent.Packets[#remotes.DialogueIntent.Packets].Packet end
local function send(p) clock+=1;remotes.DialogueIntent.OnServerEvent:Fire(player,p) end
local function move(x,y,z) root.Position=vec(x,y,z) end
DialogueService.Start()
move(Catalog.NPCs.Gao.X,Catalog.NPCs.Gao.Y,Catalog.NPCs.Gao.Z)
DialogueService.Open(player,"Gao")
check(latest().action=="Dialogue" and latest().node=="Greeting","NPC prompt opens real dialogue session")
local revision=latest().revision
send({action="Choose",index=1,revision=revision})
check(latest().panel=="Forge","choice advances into forge")
local packets=#remotes.DialogueIntent.Packets
send({action="Choose",index=1,revision=revision})
check(#remotes.DialogueIntent.Packets==packets,"stale choice ignored")
local bank=engine:Get(7).qiEssence
send({action="Upgrade",id="Jian",tier=0,revision=latest().revision})
check(engine:Get(7).qiEssence==bank and engine:Get(7).inventory.Weapons.Jian.Level==0,"unfunded forge leaves profile unchanged")
check(string.find(latest().message,"Spirit Iron Ore",1,true)~=nil,"refusal names the missing material, not its id")
assert(engine:Transaction(7,function(p) p.qiEssence=10000;p.inventory.Materials.SpiritIronOre=10;p.inventory.Materials.CrimsonFireGem=1 end))
send({action="Upgrade",id="Jian",tier=0,revision=latest().revision})
check(engine:Get(7).inventory.Weapons.Jian.Level==1 and engine:Get(7).qiEssence==9750,"real dialogue action reinforces")
send({action="Infuse",id="CrimsonFire",weapon="Jian",revision=latest().revision})
check(engine:Get(7).inventory.Weapons.Jian.Infusion=="CrimsonFire","real dialogue action infuses")
move(1000,600,1000);bank=engine:Get(7).qiEssence
send({action="Upgrade",id="Jian",tier=1,revision=latest().revision})
check(engine:Get(7).qiEssence==bank,"remote forge fails distance check")
-- Post-combat batch 1: Gao's transaction. Every case reads the saved record, not the panel.
do
 local function saved() return engine:Get(7) end
 local function level(id) return saved().inventory.Weapons[id].Level end
 local function up(id,tier,revision) send({action="Upgrade",id=id,tier=tier,revision=revision or latest().revision}) end
 move(Catalog.NPCs.Gao.X,Catalog.NPCs.Gao.Y,Catalog.NPCs.Gao.Z)
 assert(engine:Transaction(7,function(p) p.qiEssence=50000;p.inventory.Materials.SpiritIronOre=30;p.inventory.Materials.StarfallShard=1;p.inventory.Weapons.Dao={Level=0} end))
 DialogueService.Open(player,"Gao");send({action="Choose",index=1,revision=latest().revision})
 check(latest().panel=="Forge" and latest().view.inventory.Weapons.Dao~=nil,"forge panel carries every owned weapon")
 -- Duplicate delivery of one confirmation buys one tier; a second deliberate confirmation buys the next.
 local before,qi,ore=level("Jian"),saved().qiEssence,saved().inventory.Materials.SpiritIronOre
 local cost,_,count=Progress.upgradeCost(before)
 local confirmation={action="Upgrade",id="Jian",tier=before,revision=latest().revision}
 send(confirmation);send(table.clone(confirmation));send(table.clone(confirmation))
 check(level("Jian")==before+1 and saved().qiEssence==qi-cost and saved().inventory.Materials.SpiritIronOre==ore-count,"one confirmation delivered three times buys one tier and charges once")
 up("Jian",before+1)
 check(level("Jian")==before+2,"a second deliberate confirmation buys the next tier")
 -- A quote for a tier the weapon has left is refused whole, even on a live revision.
 local tier,purse=level("Jian"),saved().qiEssence
 up("Jian",tier-1)
 check(level("Jian")==tier and saved().qiEssence==purse and string.find(latest().message,"out of date",1,true)~=nil,"a stale quote charges nothing and says why")
 -- A confirmation whose answer could not go out: the session was briefly invalid, then valid again.
 local refresh=Characters.RefreshProgression
 Characters.RefreshProgression=function() actors[7].Fighter.State="Attacking";Characters.RefreshProgression=refresh end
 tier,purse=level("Jian"),saved().qiEssence
 local spent={action="Upgrade",id="Jian",tier=tier,revision=latest().revision}
 local sent=#remotes.DialogueIntent.Packets
 send(spent)
 check(level("Jian")==tier+1 and #remotes.DialogueIntent.Packets==sent,"bought while the fighter left Idle: no answer can go out yet")
 actors[7].Fighter.State="Idle"
 local afterFirst=saved().qiEssence
 send({action="Upgrade",id="Jian",tier=tier+1,revision=spent.revision})
 check(level("Jian")==tier+1 and saved().qiEssence==afterFirst,"the spent revision cannot buy again while no fresh panel has gone out")
 Run.Heartbeat:Fire(1)
 check(latest().view.inventory.Weapons.Jian.Level==tier+1,"the owed answer arrives with the live quote once the session is valid")
 -- Forged, unowned and malformed selections.
 purse=saved().qiEssence
 up("Guandao",0)
 check(saved().inventory.Weapons.Guandao==nil and saved().qiEssence==purse and string.find(latest().message,"locked",1,true)~=nil,"an unowned weapon is refused")
 up("NotAWeapon",0)
 check(saved().qiEssence==purse and saved().inventory.Weapons.NotAWeapon==nil,"an unknown weapon is refused")
 sent=#remotes.DialogueIntent.Packets
 send({action="Upgrade",revision=latest().revision})
 send({action="Upgrade",id="Jian",tier=1.5,revision=latest().revision})
 send({action="Upgrade",id="Jian",tier=level("Jian"),revision=latest().revision,qi=99})
 check(#remotes.DialogueIntent.Packets==sent and saved().qiEssence==purse,"malformed confirmations are dropped by shape")
 -- A weapon not in hand is forged by name; its level stays its own and the one in hand is untouched.
 local jian=level("Jian")
 up("Dao",0)
 check(level("Dao")==1 and level("Jian")==jian and saved().equippedLoadout.MainWeapon=="Jian","forging the selected weapon leaves the one in hand alone")
 check(Store.DeriveStats(saved().souls).DexterityScale==Progress.stats(saved().attributes,jian).DexterityScale,"stats still follow the weapon in hand")
 -- Deliberate equip: saved loadout, compatibility view, fighter and stats all follow.
 local equips={};local realEquip=Characters.EquipWeapon
 Characters.EquipWeapon=function(_,id) table.insert(equips,id);return true,"ok" end
 local refreshes0=refreshes
 send({action="Equip",id="Dao",revision=latest().revision})
 check(saved().equippedLoadout.MainWeapon=="Dao" and saved().souls.inventory.mainhand=="Dao" and equips[1]=="Dao","equipping the result moves the save and the fighter")
 check(refreshes>refreshes0 and Store.DeriveStats(saved().souls).DexterityScale==Progress.stats(saved().attributes,1).DexterityScale,"combat stats refresh to the forged weapon")
 check(level("Jian")==jian and level("Dao")==1,"switching keeps each weapon's own level")
 send({action="Equip",id="Guandao",revision=latest().revision})
 check(saved().equippedLoadout.MainWeapon=="Dao" and #equips==1,"an unowned weapon cannot be equipped")
 send({action="Equip",id="Jian",revision=latest().revision})
 check(saved().equippedLoadout.MainWeapon=="Jian",#equips==2 and "back to the first weapon" or "equip back")
 Characters.EquipWeapon=realEquip
 -- Exhausted resources and the cap: nothing moves.
 assert(engine:Transaction(7,function(p) p.inventory.Weapons.Dao.Level=4;p.inventory.Materials.StarfallShard=0 end))
 purse=saved().qiEssence;send({action="Choose",index=1,revision=latest().revision});send({action="Choose",index=1,revision=latest().revision})
 up("Dao",4)
 check(level("Dao")==4 and saved().qiEssence==purse and string.find(latest().message,"Starfall Shard",1,true)~=nil,"a missing tier material refuses without touching Essence")
 assert(engine:Transaction(7,function(p) p.inventory.Weapons.Dao.Level=Progress.MaxTier;p.qiEssence=0;p.inventory.Materials.SpiritIronOre=9 end))
 up("Dao",Progress.MaxTier)
 check(level("Dao")==Progress.MaxTier and saved().inventory.Materials.SpiritIronOre==9,"the cap refuses")
 up("Jian",level("Jian"))
 check(saved().qiEssence==0 and saved().inventory.Materials.SpiritIronOre==9,"no Essence: the ore stays")
 -- Wrong place or state, on a live revision.
 assert(engine:Transaction(7,function(p) p.qiEssence=5000 end))
 tier,purse=level("Jian"),saved().qiEssence
 local live=latest().revision
 actors[7].Fighter.State="Attacking";up("Jian",tier,live)
 check(level("Jian")==tier and saved().qiEssence==purse,"a fighter mid-attack cannot buy")
 actors[7].Fighter.State="Idle";actors[7].Duel={};up("Jian",tier,live)
 check(level("Jian")==tier and saved().qiEssence==purse,"a duellist cannot buy")
 actors[7].Duel=nil;actors[7].Fighter.State="KO";up("Jian",tier,live)
 check(level("Jian")==tier and saved().qiEssence==purse,"the dead cannot buy")
 actors[7].Fighter.State="Idle"
 -- Reload through the store: levels, loadout and materials survive a real release and load of the record.
 Run.Heartbeat:Fire(1)
 assert(engine:Release(7));local reloaded=assert(engine:Load(7))
 check(reloaded.inventory.Weapons.Dao.Level==Progress.MaxTier and reloaded.inventory.Weapons.Jian.Level==tier and reloaded.souls.inventory.reinforcement.Dao==Progress.MaxTier and reloaded.equippedLoadout.MainWeapon=="Jian","release and reload keep every weapon's level (in-memory store, not live DataStore)")
 assert(engine:Transaction(7,function(p) p.inventory.Weapons.Dao=nil;p.qiEssence=10000;p.inventory.Materials.SpiritIronOre=10;p.inventory.Weapons.Jian.Level=1;p.inventory.Weapons.Jian.Infusion="CrimsonFire" end))
end
move(1000,600,1000)
local altar=Definitions.Altars.Altar_SanctuaryBonfire.Placement
move(altar.X,altar.Y+3,altar.Z)
packets=#remotes.DialogueIntent.Packets
send({action="Summon",id="Altar_SanctuaryBonfire"})
check(#remotes.DialogueIntent.Packets==packets+1 and latest().npc=="Lin","altar menu summon opens shrine maiden session")
check(latest().projection==false and latest().altar=="Altar_SanctuaryBonfire" and latest().point.X==Catalog.NPCs.Lin.X,"Lin beside the bonfire speaks in person, framed on her own position")
send({action="Choose",index=1,revision=latest().revision})
check(latest().panel=="Level" and latest().view.cost==Progress.levelCost(Progress.level(engine:Get(7).attributes)),"ascension panel carries the real level cost")
local cost=latest().view.cost
assert(engine:Transaction(7,function(p) p.qiEssence=cost-1 end))
send({action="Choose",index=1,revision=latest().revision});send({action="Choose",index=1,revision=latest().revision})
send({action="Level",id="Vigor",revision=latest().revision})
check(engine:Get(7).attributes.Vigor==10 and engine:Get(7).qiEssence==cost-1 and string.find(latest().message,"Not enough Essence",1,true),"insufficient Essence refused with currency wording")
assert(engine:Transaction(7,function(p) p.qiEssence=10000 end))
local stale=latest().revision
send({action="Level",id="Vigor",revision=stale});send({action="Level",id="Vigor",revision=stale})
check(engine:Get(7).attributes.Vigor==11 and engine:Get(7).qiEssence==10000-cost,"real shrine levels canonical attributes exactly once per revision")
hunting=true;bank=engine:Get(7).qiEssence
send({action="Level",id="Vigor",revision=latest().revision})
check(engine:Get(7).qiEssence==bank,"hunted player cannot level")
hunting=false
move(Catalog.NPCs.Hermit.X,Catalog.NPCs.Hermit.Y,Catalog.NPCs.Hermit.Z)
DialogueService.Open(player,"Hermit")
check(latest().node=="Greeting","the Hermit has no bell choice before the iron is lifted")
check((function() for _,c in Catalog.NPCs.Hermit.Nodes.Greeting.Choices do if c.Next=="SevenPoured" then return false end end return Catalog.NPCs.Hermit.Nodes.GreetingBells.Choices[3].Next=="SevenPoured" end)(),"only the greeting after the lift carries the bell choice")
send({action="Choose",index=1,revision=latest().revision})
send({action="Trade",id="LastBreathTalisman",revision=latest().revision})
check(engine:Get(7).inventory.Materials.LastBreathTalisman==1,"hermit sells a real inventory item")
local beforeSale=engine:Get(7).qiEssence
send({action="Sell",id="LastBreathTalisman",count=1,revision=latest().revision})
check(engine:Get(7).inventory.Materials.LastBreathTalisman==0 and engine:Get(7).qiEssence==beforeSale+Catalog.Trades.LastBreathTalisman.Sell,"the hermit buys a ware back at his sell price through the real packet path")
send({action="Sell",id="LastBreathTalisman",count=1,revision=latest().revision})
check(engine:Get(7).qiEssence==beforeSale+Catalog.Trades.LastBreathTalisman.Sell and string.find(latest().message or "","Not enough",1,true)~=nil,"a ware no longer held is refused and pays nothing")
send({action="Sell",id="SpiritIronOre",count=1,revision=latest().revision-1})
check(string.find(latest().message or "","offer changed",1,true)~=nil,"a sale against a stale panel gets a fresh quote")
hunting=true
DialogueService.Open(player,"Hermit")
check(latest().action=="Refused" and string.find(latest().message,"hunt",1,true)~=nil,"an NPC prompt while hunted says why instead of doing nothing")
hunting=false
local folder
for _,c in workspace.Children or {} do if c.Name=="JadeCataclysm" then folder=c end end
check(folder~=nil,"lore world is built")
local stone=folder:FindFirstChild("Pillars");move(Catalog.Lore.Pillars.X,Catalog.Lore.Pillars.Y or 3,Catalog.Lore.Pillars.Z)
bank=engine:Get(7).qiEssence
hunting=true;stone:FindFirstChild("NarrativePrompt").Triggered:Fire(player)
check(latest().action=="Refused" and not engine:Get(7).inventory.LoreEntries.Pillars,"a memorial read while hunted says why and pays nothing")
hunting=false
stone:FindFirstChild("NarrativePrompt").Triggered:Fire(player)
stone:FindFirstChild("NarrativePrompt").Triggered:Fire(player)
check(engine:Get(7).qiEssence==bank+Catalog.Lore.Pillars.Qi and engine:Get(7).inventory.LoreEntries.Pillars,"real memorial awards only once")
local client=DialogueClient.new(camera,ui.Input,ui)
move(Catalog.NPCs.Gao.X,Catalog.NPCs.Gao.Y,Catalog.NPCs.Gao.Z)
DialogueService.Open(player,"Gao");client:Receive(latest())
check(client.Open and ui.Input.MenuOpen and camera.DialogueFrame~=nil,"portrait camera and gameplay input are owned during dialogue")
check(root.LocalTransparencyModifier==1,"the player's own avatar is hidden from the portrait shot (F04: hat over Lin's face)")
client.View.Buttons[1].Activated:Fire()
check(remotes.DialogueIntent.Sent[#remotes.DialogueIntent.Sent].revision==latest().revision,"client choices carry current revision")
check(client.View.Subtitle.RichText and client.View.Subtitle.MaxVisibleGraphemes>=1,"rich subtitle typewriter starts")
-- Post-combat batch 1: the panel itself, from the real server view through the real client.
do
 local function shown() local all="";for _,c in client.View.List.Children do if not c.Destroyed then all..="\n"..tostring(c.Text) end end;return all end
 local function button(text) for _,b in client.View.Buttons do if string.find(b.Text,text,1,true) then return b end end end
 local function answer() client:Receive(latest()) end
 assert(engine:Transaction(7,function(p) p.qiEssence=5000;p.inventory.Materials.SpiritIronOre=5;p.inventory.Weapons.Jian.Level=1;p.inventory.Weapons.Dao={Level=2} end))
 send({action="Choose",index=1,revision=latest().revision});answer()
 local view=latest().view;local q=ForgeQuote.of(view,"Jian")
 check(latest().panel=="Forge" and string.find(shown(),"Jian Sword +1",1,true) and string.find(shown(),"in hand",1,true) and string.find(shown(),"scales with Dexterity",1,true),"panel names the weapon, tier, equip state and scaling attribute")
 check(string.find(shown(),string.format("Light hit %.1f → %.1f",q.Light,q.Next.Light),1,true)~=nil and q.Next.Light>q.Light,"panel shows the real before and after blow")
 local ctx={Attributes=view.attributes,Reinforcement={Jian=2},Mainhand="Jian"}
 check(math.abs(q.Next.Light-require("../src/shared/ArsenalFacts").hit("Jian",require("../src/simulation/WeaponSchema").get("Jian").Light[1],ctx))<1e-6,"the preview is ArsenalFacts' damage at the next tier")
 local buy=button("Reinforce to +2")
 check(buy and not buy.Disabled and string.find(buy.Text,q.Next.Cost.." Essence",1,true) and string.find(buy.Text,"Spirit Iron Ore (5 owned)",1,true),"price, material and count are on the button")
 local sent=#remotes.DialogueIntent.Sent
 button("Dao Sabre +2").Activated:Fire()
 check(#remotes.DialogueIntent.Sent==sent and string.find(shown(),"Dao Sabre +2",1,true) and string.find(shown(),"not in hand",1,true) and button("Take Dao Sabre in hand")~=nil,"selecting a weapon quotes it locally and offers a deliberate equip")
 button("Reinforce to +3").Activated:Fire()
 local out=remotes.DialogueIntent.Sent[#remotes.DialogueIntent.Sent]
 check(out.action=="Upgrade" and out.id=="Dao" and out.tier==2 and out.revision==latest().revision,"the confirmation names the shown weapon and tier")
 local again=#remotes.DialogueIntent.Sent
 button("Reinforce to +3").Activated:Fire()
 check(#remotes.DialogueIntent.Sent==again and client.View.Locked,"a second click before the answer sends nothing")
 send(out);answer()
 check(not client.View.Locked and string.find(shown(),"Dao Sabre +3",1,true) and string.find(client.View.Subtitle.Text,"Reinforced to +3",1,true),"the answer unlocks and the selection stays on the forged weapon")
 assert(engine:Transaction(7,function(p) p.qiEssence=0 end))
 send({action="Choose",index=1,revision=latest().revision});send({action="Choose",index=1,revision=latest().revision});answer()
 local refused=button("Reinforce to +4")
 check(refused and refused.Disabled and string.find(shown(),"more Essence",1,true),"an unaffordable tier is disabled and says what is short")
 client:Close(true);client:Close()
 check(client.View.ForgeWeapon==nil,"closing forgets the selection: reopening starts on the weapon in hand")
 assert(engine:Transaction(7,function(p) p.qiEssence=10000;p.inventory.Weapons.Dao=nil end))
 DialogueService.Open(player,"Gao");client:Receive(latest())
end
-- Armour through Gao: ordinary panel, real record. Every refusal leaves the saved record alone.
do
 local function shown() local all="";for _,c in client.View.List.Children do if not c.Destroyed then all..="\n"..tostring(c.Text) end end;return all end
 local function button(text) for _,b in client.View.Buttons do if string.find(b.Text,text,1,true) then return b end end end
 local function answer() client:Receive(latest()) end
 local function record() local p=engine:Get(7);return p.qiEssence.."/"..(p.inventory.Materials.SpiritIronOre or 0).."/"..(p.inventory.Materials.StarfallShard or 0).."/"..p.equippedLoadout.ArmorSet end
 local function say(x) send(x);answer() end
 local function act(verb,id,tier) say({action="Armor",verb=verb,id=id,tier=tier,revision=latest().revision}) end
 assert(engine:Transaction(7,function(p) p.qiEssence=5000;p.inventory.Materials.SpiritIronOre=6;p.inventory.Materials.StarfallShard=0;p.unlockedAltars.Altar_DesecratedCloister=nil end))
 local choice;for i,c in Catalog.NPCs.Gao.Nodes.Greeting.Choices do if c.Action=="Armor" then choice=i end end
 say({action="Choose",index=choice,revision=latest().revision})
 check(latest().panel=="Armor" and string.find(shown(),"Ashen Pilgrim",1,true) and string.find(shown(),"worn",1,true),"the panel opens on the worn starter and says so")
 check(shownArmor.Kind=="Armor" and shownArmor.Id=="AshenPilgrim","the worn suit appears in the inspection stage")
 -- A forged request outside the panel does nothing.
 local before=record()
 act("Acquire","Forged",0);check(record()==before and string.find(latest().message or "","Unknown",1,true)~=nil,"an unknown suit is refused by name")
 act("Wear","IronOath",0);check(record()==before,"an unowned suit cannot be put on")
 act("Sell","AshenPilgrim",0);check(record()==before,"an unknown verb moves nothing")
 say({action="Armor",verb="Acquire",id=7,tier=0,revision=latest().revision});check(record()==before,"a malformed id moves nothing")
 -- Locked, then earned.
 local previousStage=shownArmor
 button("Cinnabar Guard").Activated:Fire()
 check(previousStage.Destroyed and shownArmor.Id=="CinnabarGuard","browsing replaces the stage with the selected suit")
 local locked=button("Have Gao forge it")
 check(locked and locked.Disabled and string.find(shown(),"first.",1,true)~=nil,"the locked suit is disabled and says what opens it")
 check(string.find(shown(),"Against what you wear",1,true)~=nil and string.find(shown(),"10.0%",1,true)~=nil,"the panel compares it with what is worn")
 act("Acquire","CinnabarGuard",0);check(record()==before and not engine:Get(7).inventory.Armor.CinnabarGuard,"the server refuses what the panel refused")
 assert(engine:Transaction(7,function(p) p.unlockedAltars.Altar_DesecratedCloister=true end))
 send({action="Choose",index=1,revision=latest().revision});send({action="Choose",index=choice,revision=latest().revision});answer()
 button("Cinnabar Guard").Activated:Fire()
 local forge=button("Have Gao forge it")
 check(forge and not forge.Disabled and string.find(forge.Text,"1200 Essence",1,true) and string.find(forge.Text,"Spirit Iron Ore (6 owned)",1,true),"the price, material and count are on the button")
 local applied=armorApplied
 forge.Activated:Fire()
 local out=remotes.DialogueIntent.Sent[#remotes.DialogueIntent.Sent]
 check(out.action=="Armor" and out.verb=="Acquire" and out.id=="CinnabarGuard" and client.View.Locked,"the confirmation names the shown suit and locks the panel")
 local sent=#remotes.DialogueIntent.Sent
 forge.Activated:Fire();check(#remotes.DialogueIntent.Sent==sent,"a second click before the answer sends nothing")
 send(out);answer()
 local p=engine:Get(7)
 check(p.qiEssence==3800 and p.inventory.Materials.SpiritIronOre==3 and p.inventory.Armor.CinnabarGuard.Level==0 and armorApplied==applied+1,"the suit is bought once and the body is told")
 check(p.equippedLoadout.ArmorSet=="AshenPilgrim" and button("Wear Cinnabar Guard")~=nil,"buying does not put it on; the panel offers that")
 send(out);check(engine:Get(7).qiEssence==3800,"the same packet delivered twice buys nothing")
 -- Wear, reinforce, stale, far away.
 local derived=Store.DeriveStats(engine:Get(7).souls)
 act("Wear","CinnabarGuard",0)
 check(engine:Get(7).equippedLoadout.ArmorSet=="CinnabarGuard","wearing saves to the loadout")
 local worn=Store.DeriveStats(engine:Get(7).souls)
 check(math.abs(worn.Protection-derived.Protection-0.10)<1e-6 and worn.PostureCapacity==derived.PostureCapacity+15 and math.abs(worn.ArmorSpeed-0.97)<1e-6,"the worn suit reaches the stats combat reads")
 local cost=ArmorRules.upgradeCost("CinnabarGuard",0)
 local up=button("Reinforce to +1")
 check(up and string.find(up.Text,cost.." Essence",1,true)~=nil,"reinforcement shows the server's price")
 act("Reinforce","CinnabarGuard",0);check(engine:Get(7).inventory.Armor.CinnabarGuard.Level==1,"reinforcing raises the suit")
 local bank=engine:Get(7).qiEssence
 act("Reinforce","CinnabarGuard",0);check(engine:Get(7).qiEssence==bank and engine:Get(7).inventory.Armor.CinnabarGuard.Level==1,"a stale reinforcement charges nothing")
 move(1000,600,1000);before=record()
 send({action="Armor",verb="Wear",id="None",tier=0,revision=latest().revision})
 check(record()==before,"armour cannot be changed away from the smith")
 move(Catalog.NPCs.Gao.X,Catalog.NPCs.Gao.Y,Catalog.NPCs.Gao.Z)
 actors[7].Fighter.State="Attacking";before=record()
 send({action="Armor",verb="Wear",id="None",tier=0,revision=latest().revision})
 check(record()==before,"armour cannot be changed mid-attack")
 actors[7].Fighter.State="Idle"
 client:Close(true);client:Close()
 check(client.View.ArmorSet==nil,"closing forgets the selection")
 -- Leave the record as the rest of this suite expects it.
 assert(engine:Transaction(7,function(p) p.qiEssence=10000;p.inventory.Armor.CinnabarGuard=nil;p.equippedLoadout.ArmorSet="AshenPilgrim";p.unlockedAltars.Altar_DesecratedCloister=nil end))
 DialogueService.Open(player,"Gao");client:Receive(latest())
end
client:Close();check(not ui.Input.MenuOpen and camera.DialogueFrame==nil,"dialogue close restores camera and input")
check(root.LocalTransparencyModifier~=1,"closing restores the player's avatar")
send({action="Codex"});check(latest().action=="Codex","codex request answered with server discovery flags");client:Receive(latest())
local function texts() local all=client.View.Subtitle.Text.." "..client.View.Status.Text;for _,c in client.View.List.Children do if not c.Destroyed then all..=" "..tostring(c.Text) end end;return all end
local shown=texts()
check(string.find(shown,"1 / 9 Inscriptions",1,true) and string.find(shown,"Sovereigns at rest",1,true),"codex shows discovered totals")
check(string.find(shown,Catalog.Lore.Pillars.Title,1,true)~=nil,"discovered inscription listed")
local leaked=false
for _,id in Catalog.LoreOrder do if id~="Pillars" and (string.find(shown,Catalog.Lore[id].Title,1,true) or string.find(shown,string.sub(Catalog.Lore[id].Text,1,40),1,true)) then leaked=true end end
check(not leaked,"undiscovered inscriptions never show title or text")
check(ui.Input.MenuOpen and camera.DialogueFrame==nil,"codex owns input without a portrait camera")
client:Receive({action="Codex",view=latest().view,id="Feast"})
check(not string.find(client.View.Subtitle.Text,string.sub(Catalog.Lore.Feast.Text,1,40),1,true),"a forged selection of locked lore stays hidden")
client:Close(true);check(not ui.Input.MenuOpen and not client.View.Gui.Enabled and not ui.Altar.Visible,"closing the codex restores movement and opens nothing")
local gate=Definitions.Altars.Altar_MonasteryGate.Placement
move(gate.X+4,gate.Y+3,gate.Z+4);ui.Altar.Visible=true;ui.Input:SetMenu(true)
send({action="Summon",id="Altar_MonasteryGate"});client:Receive(latest())
check(latest().projection and client.Portrait~=nil and client.Portrait.Pivot~=nil,"distant altar summons Lin's spirit projection, placed beside the altar")
check(not ui.Altar.Visible and ui.Input.MenuOpen and camera.DialogueFrame~=nil,"summon hands the altar menu over to the conversation")
client.View.Close.Activated:Fire()
check(client.Portrait==nil and camera.DialogueFrame==nil and ui.Altar.Visible and ui.ReopenedAltar=="Altar_MonasteryGate","leaving Lin returns to the altar menu (travel stays reachable)")
ui:CloseAltar();send({action="Summon",id="Altar_MonasteryGate"});client:Receive(latest())
remotes.DialogueIntent.OnClientEvent:Fire({action="Close",reason="Farewell"})
check(ui.Altar.Visible and not client.Open,"farewell choice also returns to the altar")
-- F04: at the Cloister the rest respawned monks that engaged at once, and Summon did nothing and said nothing.
ui:CloseAltar();ui.Altar.Visible=true;hunting=true
send({action="Summon",id="Altar_MonasteryGate"});client:Receive(latest())
check(latest().action=="Refused" and string.find(latest().message,"hunt",1,true)~=nil and not client.Open and ui.Altar.Visible,"a summon refused while foes hunt says why and keeps the altar menu")
hunting=false;ui:CloseAltar()
ui:CloseAltar();ui.ReopenedAltar=nil;send({action="Summon",id="Altar_MonasteryGate"});client:Receive(latest())
player.CharacterAdded:Fire(player.Character)
check(not client.Open and not ui.Input.MenuOpen and camera.DialogueFrame==nil and client.Portrait==nil and ui.ReopenedAltar==nil,"respawn closes the conversation and restores camera and input without reopening menus")
check(root.LocalTransparencyModifier~=1,"respawn mid-conversation leaves no hidden avatar")
send({action="Summon",id="Altar_MonasteryGate"});client:Receive(latest());ui.DeathShown=true
remotes.DialogueIntent.OnClientEvent:Fire({action="Close"})
check(not client.Open and not ui.Input.MenuOpen and not ui.Altar.Visible,"closing during death restores input and opens nothing")
packets=#remotes.DialogueIntent.Packets
client:Receive({action="Dialogue",npc="Lin",node="Greeting",view=latest().view,point=gate,revision=1})
check(not client.Open and not ui.Input.MenuOpen,"no conversation opens over the death screen");ui.DeathShown=false
send({action="Summon",id="Altar_DesecratedCloister"})
check(#remotes.DialogueIntent.Packets==packets,"unkindled altar cannot summon Lin")
move(1000,600,1000);send({action="Summon",id="Altar_MonasteryGate"})
check(#remotes.DialogueIntent.Packets==packets,"summon refused away from the altar")
move(gate.X+4,gate.Y+3,gate.Z+4)
-- Batch 22: the six-sovereign ending on the real dialogue server, profile store and client scene.
-- Defeated-boss flags are seeded here: this validates logic, not an earned six-boss run (batch 23).
local banners={};function ui:ShowBanner(title,sub) table.insert(banners,{title,sub}) end
function inputService:GetFocusedTextBox() return nil end
local function packets(n) local list=remotes.DialogueIntent.Packets;return list[#list-n].Packet end
local function deliver(n) for i=n,0,-1 do remotes.DialogueIntent.OnClientEvent:Fire(packets(i)) end end
local function index(action) for i,c in Catalog.NPCs.Lin.Nodes[latest().node].Choices do if c.Action==action then return i end end;return nil end
local bonfire=Definitions.Altars.Altar_SanctuaryBonfire.Placement
check(EndingRules.Lin.X==Catalog.NPCs.Lin.X and EndingRules.Lin.Y==Catalog.NPCs.Lin.Y and EndingRules.Lin.Z==Catalog.NPCs.Lin.Z,"ending objective points at Lin's real position")
check(table.concat(EndingRules.Sovereigns,",")==table.concat(Catalog.Sovereigns,","),"ending counts exactly the catalog's six sovereigns")
assert(engine:Transaction(7,function(p) for _,id in Catalog.Sovereigns do if id~="AzureWyrm" then p.defeatedBosses[id]=true end end end))
move(bonfire.X,bonfire.Y+3,bonfire.Z);send({action="Summon",id="Altar_SanctuaryBonfire"})
check(latest().node=="Greeting" and index("Cross")==nil,"five of six: Lin greets and offers no crossing")
local early=Actions.decide(player,{NPC="Lin",Projection=false},"Cross",function() return true end)
check(not early and next(engine:Get(7).souls.world.story)==nil,"five of six: the server refuses a forged crossing")
assert(engine:Transaction(7,function(p) p.defeatedBosses.AzureWyrm=true end))
move(gate.X+4,gate.Y+3,gate.Z+4);send({action="Summon",id="Altar_MonasteryGate"})
check(latest().node=="Summons" and latest().projection and index("Cross")==nil and index("Remain")==nil,"six at a distant altar: her projection calls the Emissary home, no choice through incense")
send({action="Choose",index=1,revision=latest().revision})
check(next(engine:Get(7).souls.world.story)==nil,"a projection cannot record a choice")
local projected,why=Actions.decide(player,{NPC="Lin",Projection=true},"Cross",function() return true end)
check(not projected and string.find(tostring(why),"Primal Bonfire",1,true),"server refuses a projected crossing with a travel instruction")
move(bonfire.X,bonfire.Y+3,bonfire.Z);send({action="Summon",id="Altar_SanctuaryBonfire"})
check(latest().node=="Release" and not latest().projection and index("Cross") and index("Remain"),"six in person: Release offers Cross and Remain")
local before=Store.Copy(engine:Get(7))
local scene=EndingClient.new(camera,ui.Input,ui)
client:Receive(latest())
send({action="Choose",index=index("Remain"),revision=latest().revision})
check(packets(0).action=="Ending" and packets(0).choice=="Remain" and packets(0).first==true and packets(1).action=="Close","remain is recorded, then announced")
deliver(1)
check(not client.Open and not scene.Active and not ui.Input.MenuOpen and banners[#banners][1]=="YOU REMAIN","remain closes Lin and returns to play with a banner")
local story=engine:Get(7).souls.world.story
check(story.Remained and story.Released and not story.Crossed,"remain persisted")
send({action="Summon",id="Altar_SanctuaryBonfire"})
check(latest().node=="Release","after remaining Lin still offers the crossing")
send({action="Choose",index=index("Remain"),revision=latest().revision})
check(packets(0).first==false,"repeating remain is not a first time");deliver(1)
send({action="Summon",id="Altar_SanctuaryBonfire"});client:Receive(latest())
send({action="Choose",index=index("Cross"),revision=latest().revision})
check(packets(0).choice=="Cross" and packets(0).first==true and engine:Get(7).souls.world.story.Crossed,"crossing recorded before the scene")
deliver(1)
check(scene.Active and ui.EndingActive and ui.Input.MenuOpen and camera.DialogueFrame~=nil and not client.Open,"the crossing owns camera and input")
local layers=Visibility.of(ui);check(not layers.Combat and not layers.Prompts and not layers.Guidance,"HUD, prompts and guidance hidden during the crossing")
scene:Update(0.3);inputService.InputBegan:Fire({UserInputType="Keyboard"})
check(scene.Index==1,"the choosing input cannot skip the scene")
scene:Update(0.6);inputService.InputBegan:Fire({UserInputType="Keyboard"})
check(scene.Index==EndingRules.CardBeat and scene.Line.Text=="THE ASURA'S PATH","first skip lands on the completion card")
scene:Update(EndingRules.Scene[EndingRules.CardBeat].Duration+0.01)
check(scene.Roll.Visible and string.find(scene.Roll.Text,"Kenney",1,true) and string.find(scene.Roll.Text,"Ron Kapaun",1,true),"credits roll from the project record")
inputService.InputBegan:Fire({UserInputType="Keyboard"})
check(not scene.Active and camera.DialogueFrame==nil and not ui.Input.MenuOpen and not ui.EndingActive and scene.Gui==nil,"second skip ends the scene and restores camera, input and HUD")
check(banners[#banners][1]=="THE EMISSARY RETURNS","completion acknowledged with the return line")
local after=engine:Get(7)
local kept=after.qiEssence==before.qiEssence
for _,key in {"attributes","defeatedBosses","unlockedAltars"} do for k,v in before[key] do if after[key][k]~=v then kept=false end end end
for id in before.inventory.Weapons do if not after.inventory.Weapons[id] then kept=false end end
for id in before.inventory.LoreEntries do if not after.inventory.LoreEntries[id] then kept=false end end
check(kept,"the ending grants nothing and keeps every weapon, discovery, flag and Essence")
send({action="Summon",id="Altar_SanctuaryBonfire"})
check(latest().node=="Postgame" and index("Cross") and index("Remain")==nil,"after crossing Lin welcomes the returned Emissary and offers the crossing again")
client:Receive(latest());send({action="Choose",index=index("Cross"),revision=latest().revision})
check(packets(0).first==false,"walking the crossing again is a replay, not a second completion");deliver(1)
scene:Update(1);player.CharacterAdded:Fire(player.Character)
check(not scene.Active and camera.DialogueFrame==nil and not ui.Input.MenuOpen and banners[#banners][1]=="THE CROSSING IS RECORDED","respawn interrupts cleanly and says the crossing is kept")
scene:Play();player.CharacterRemoving:Fire()
check(not scene.Active and not ui.EndingActive,"leaving the character interrupts cleanly")
-- Studio F21: the Humanoid replicates after the character, so the Died link must wait for it.
local body=Instance.new("Model");body.ChildAdded=signal();player.Character=body;player.CharacterAdded:Fire(body)
local humanoid=Instance.new("Humanoid");humanoid.Died=signal();humanoid.Parent=body;body.ChildAdded:Fire(humanoid)
scene:Play();scene:Update(1);humanoid.Died:Fire()
check(not scene.Active and camera.DialogueFrame==nil and not ui.Input.MenuOpen and banners[#banners][1]=="THE CROSSING IS RECORDED","a death mid-scene stops the crossing even when the Humanoid arrived after the character")
ui.DeathShown=true;scene:Play();check(not scene.Active,"no crossing over the death screen");ui.DeathShown=false
scene:Play();local steps=0;while scene.Active and steps<400 do scene:Update(0.25);steps+=1 end
check(not scene.Active and steps*0.25>=40 and camera.DialogueFrame==nil and not ui.Input.MenuOpen,"unskipped scene plays every beat and cleans up")
local remain=Actions.decide(player,{NPC="Lin",Projection=false},"Remain",function() return true end)
check(remain and engine:Get(7).souls.world.story.Crossed,"remain after crossing never undoes the crossing")
assert(engine:Release(7));assert(engine:Load(7))
local rejoined=engine:Get(7).souls.world.story
check(rejoined.Crossed and rejoined.Remained and rejoined.Released,"story flags survive release and rejoin")
send({action="Summon",id="Altar_SanctuaryBonfire"})
check(latest().node=="Postgame","rejoined Emissary returns to the postgame Lin")
send({action="Codex"});check(string.find(CodexView.summary(latest().view).Crossing,"crossing is made",1,true)~=nil,"Codex records the completed crossing")
local raw=Store.Copy(engine:Get(7));raw.souls.world.story={Crossed="yes"}
check(not Store.ValidateSouls(raw.souls),"corrupt story flags are rejected")
check(Store.MigrateSouls(raw.souls).world.story.Crossed==nil,"migration drops corrupt story flags rather than inventing a completion")
local legacy=Store.Copy(engine:Get(7).souls);legacy.world.story=nil
check(Store.ValidateSouls(legacy) and next(Store.MigrateSouls(legacy).world.story)==nil,"profiles from before batch 22 load with no choice made")
scene:Destroy()
client:Destroy()
local arena={};WagerService.Start(arena)
do
 local balcony=workspace:FindFirstChild("SpectatorBalcony");local prompts=0
 for _,d in balcony:GetDescendants() do if d.ClassName=="ProximityPrompt" then prompts+=1 end end
 check(prompts==0 and balcony:FindFirstChild("Balcony")~=nil and balcony:FindFirstChild("OuterRail")~=nil and balcony:FindFirstChild("Stair12")~=nil,"while wagering is closed the balcony and its stair stand without a prompt")
end
local c=Definitions.Sanctuary.Promenade;move(c.X+30,c.Y+15,c.Z)
local function wager(p)
 local packets=remotes.WagerIntent.Packets;local before=#packets
 clock+=1;remotes.WagerIntent.OnServerEvent:Fire(player,p)
 return if #packets==before+1 then packets[#packets].Packet else nil
end
local function seedWager(match,fighter,amount)
 assert(engine:Transaction(7,function(p)
  p.qiEssence-=amount;p.arenaWagers[match]={Fighter=fighter,Amount=amount,State="Pending"}
 end))
end
arena.SpectatorBegin("duel",8,9,"Ash","Jade",clock+12,"Ring_SanctuaryPromenade")
bank=engine:Get(7).qiEssence
local response=wager({action="Wager",match="duel",fighter=8,amount=100})
check(engine:Get(7).qiEssence==bank and engine:Get(7).arenaWagers.duel==nil and response and response.message=="Wagers are closed.","spectator wager is refused before the bell")
response=wager({action="Wager",match="duel",fighter=8,amount=100})
check(engine:Get(7).qiEssence==bank and engine:Get(7).arenaWagers.duel==nil and response and response.message=="Wagers are closed.","repeat wager is refused without escrow")
seedWager("duel",8,100)
arena.SpectatorResult("duel",8,false)
check(engine:Get(7).qiEssence==bank and engine:Get(7).arenaWagers.duel.State=="Settled","a pending winning wager refunds exactly its stake")
WagerService.Recover(7);check(engine:Get(7).qiEssence==bank and engine:Get(7).arenaWagers.duel.Amount==100,"recovery leaves a settled wager untouched")
local spectator=WagerClient.new(ui)
local panel=wager({action="Refresh"})
remotes.WagerIntent.OnClientEvent:Fire(panel)
check(spectator.Open and ui.Input.MenuOpen and spectator.View.Subtitle.Text=="Wagers are closed.","closed wager panel shows the server message and owns input")
spectator.View.Buttons[1].Activated:Fire()
check(remotes.WagerIntent.Sent[#remotes.WagerIntent.Sent].action=="Refresh","spectator panel refresh is connected")
move(0,0,0);spectator:Update()
check(not spectator.Open and not ui.Input.MenuOpen,"leaving balcony closes wager input")
spectator:Destroy();move(c.X+30,c.Y+15,c.Z)
arena.SpectatorBegin("late",8,9,"Ash","Jade",clock+1,"Ring_SanctuaryPromenade")
bank=engine:Get(7).qiEssence;clock+=2
response=wager({action="Wager",match="late",fighter=8,amount=100})
check(engine:Get(7).qiEssence==bank and engine:Get(7).arenaWagers.late==nil and response and response.message=="Wagers are closed.","wagers are also refused after the bell")
arena.SpectatorBegin("self",7,9,"Ash","Jade",clock+12,"Ring_SanctuaryPromenade")
wager({action="Wager",match="self",fighter=7,amount=100})
check(engine:Get(7).qiEssence==bank and engine:Get(7).arenaWagers.self==nil,"combatants cannot wager")
arena.SpectatorBegin("offline",8,9,"Ash","Jade",clock+12,"Ring_SanctuaryPromenade")
seedWager("offline",8,100);assert(engine:Release(7));player.Parent=false
arena.SpectatorResult("offline",9,false)
player.Parent=true;assert(engine:Load(7));WagerService.Recover(7)
check(engine:Get(7).qiEssence==bank and engine:Get(7).arenaWagers.offline.State=="Settled","rejoin refunds a pending stake even when its fighter lost")
arena.SpectatorBegin("shutdown",8,9,"Ash","Jade",clock+12,"Ring_SanctuaryPromenade")
bank=engine:Get(7).qiEssence;seedWager("shutdown",8,100)
WagerService.Close(clock+5)
check(engine:Get(7).qiEssence==bank and engine:Get(7).arenaWagers.shutdown.State=="Settled","shutdown refunds the pending stake for an unfinished duel")
-- Opening errand ("The Bell With No Tongue", QuestRules): Lin in person, the tongueless bell, Gao and stale replays.
do
 local snap=Store.Copy(engine:Get(7))
 local savedPos=root.Position
 assert(engine:Transaction(7,function(p)
  p.defeatedBosses={};p.souls.world.bosses={};p.souls.world.story={}
 end))
 local function ore() return engine:Get(7).inventory.Materials.SpiritIronOre or 0 end
 local function story() return engine:Get(7).souls.world.story end
 local bellModel=folder:FindFirstChild("QuestBell")
 local bellIron=bellModel and bellModel:FindFirstChild("Iron")
 local bellPrompt=bellIron and bellIron:FindFirstChild("NarrativePrompt")
 check(bellModel~=nil and bellModel.Attributes.AsuraQuest=="Bell" and bellPrompt~=nil,"NarrativeWorld builds QuestBell with AsuraQuest=Bell and Iron NarrativePrompt")
 -- 1. No story flags: Lin in person opens at BellOffer; altar Summon still opens her usual node.
 check(QuestRules.stage(story())=="Offer","no story flags starts errand at Offer stage")
 move(Catalog.NPCs.Lin.X,Catalog.NPCs.Lin.Y,Catalog.NPCs.Lin.Z)
 DialogueService.Open(player,"Lin")
 check(latest().action=="Dialogue" and latest().npc=="Lin" and latest().node=="BellOffer" and latest().panel==nil,"Lin in person with no story flags opens at BellOffer")
 move(bonfire.X,bonfire.Y+3,bonfire.Z)
 send({action="Summon",id="Altar_SanctuaryBonfire"})
 check(latest().action=="Dialogue" and latest().npc=="Lin" and latest().node=="Greeting","altar Summon path still opens Lin's usual node")
 -- 2. Choose 1 (QuestAccept): BellQuest set, node BellAccepted, no panel, nothing paid; re-opening gives BellReminder.
 move(Catalog.NPCs.Lin.X,Catalog.NPCs.Lin.Y,Catalog.NPCs.Lin.Z)
 DialogueService.Open(player,"Lin")
 local revAccept=latest().revision
 local qi0,ore0=engine:Get(7).qiEssence,ore()
 send({action="Choose",index=1,revision=revAccept})
 check(story().BellQuest==true and QuestRules.stage(story())=="Seek","QuestAccept sets BellQuest and advances stage to Seek")
 check(latest().action=="Dialogue" and latest().node=="BellAccepted" and latest().panel==nil,"QuestAccept advances to BellAccepted with no panel")
 check(engine:Get(7).qiEssence==qi0 and ore()==ore0,"QuestAccept pays nothing")
 -- 8a. Replayed stale-revision Choose on QuestAccept never records twice; Qi and ore stay put.
 local pktCount,refBefore=#remotes.DialogueIntent.Packets,refreshes
 send({action="Choose",index=1,revision=revAccept})
 check(#remotes.DialogueIntent.Packets==pktCount and refreshes==refBefore and engine:Get(7).qiEssence==qi0 and ore()==ore0,"stale-revision Choose on QuestAccept is ignored and changes nothing")
 DialogueService.Open(player,"Lin")
 check(latest().action=="Dialogue" and latest().npc=="Lin" and latest().node=="BellReminder","re-opening Lin in person after accepting gives BellReminder")
 -- 3. Bell prompt: hunting=true -> Refused and nothing paid; 30 studs away -> nothing sent, no pay, no flag.
 move(QuestRules.Bell.X,QuestRules.Bell.Y,QuestRules.Bell.Z)
 pktCount=#remotes.DialogueIntent.Packets
 hunting=true;bellPrompt.Triggered:Fire(player);hunting=false
 check(#remotes.DialogueIntent.Packets==pktCount+1 and latest().action=="Refused" and engine:Get(7).qiEssence==qi0 and ore()==ore0 and not story().BellQuestOre,"bell prompt while hunted refuses and pays nothing")
 move(QuestRules.Bell.X+30,QuestRules.Bell.Y,QuestRules.Bell.Z)
 pktCount=#remotes.DialogueIntent.Packets
 bellPrompt.Triggered:Fire(player)
 check(#remotes.DialogueIntent.Packets==pktCount and engine:Get(7).qiEssence==qi0 and ore()==ore0 and not story().BellQuestOre,"bell prompt 30 studs away sends nothing, pays nothing and sets no flag")
 -- 4. At the bell, not hunting: Result with title THE BELL and Quest.LiftText; +205 Qi, +1 SpiritIronOre, BellQuestOre set.
 move(QuestRules.Bell.X,QuestRules.Bell.Y,QuestRules.Bell.Z)
 pktCount=#remotes.DialogueIntent.Packets
 bellPrompt.Triggered:Fire(player)
 check(#remotes.DialogueIntent.Packets==pktCount+1 and latest().action=="Result" and latest().title=="THE BELL" and latest().message==QuestRules.LiftText,"lifting at the bell sends Result titled THE BELL with Quest.LiftText")
 check(engine:Get(7).qiEssence==qi0+205 and ore()==ore0+1,"lifting at the bell awards 205 Qi and 1 SpiritIronOre")
 check(story().BellQuestOre==true and QuestRules.stage(story())=="Show","lifting at the bell sets BellQuestOre and advances stage to Show")
 -- 5. Second trigger: Refused with 'The iron is already yours'; Qi and ore unchanged.
 local qi1,ore1=engine:Get(7).qiEssence,ore()
 pktCount=#remotes.DialogueIntent.Packets
 bellPrompt.Triggered:Fire(player)
 check(#remotes.DialogueIntent.Packets==pktCount+1 and latest().action=="Refused" and string.find(latest().message or "","The iron is already yours",1,true)~=nil,"second bell trigger is Refused with already-yours message")
 check(engine:Get(7).qiEssence==qi1 and ore()==ore1,"second bell trigger leaves Qi and ore unchanged")
 -- 5b. Story stage 3: once the iron is lifted the Hermit adds one choice about the bells, and Return keeps it.
 move(Catalog.NPCs.Hermit.X,Catalog.NPCs.Hermit.Y,Catalog.NPCs.Hermit.Z)
 DialogueService.Open(player,"Hermit")
 check(latest().action=="Dialogue" and latest().node=="GreetingBells","the Hermit greets with the bell choice once the iron is lifted")
 send({action="Choose",index=3,revision=latest().revision})
 check(latest().node=="SevenPoured","the bell choice opens SevenPoured")
 send({action="Choose",index=2,revision=latest().revision})
 check(latest().node=="GreetingBells","Return from the bells keeps the bell choice")
 send({action="Choose",index=4,revision=latest().revision})
 check(latest().action=="Close","Farewell is still the last choice")
 -- 6. Gao: BellOre -> choose 1 sets BellQuestDone & BellRing (no panel) -> Go on -> BellForge -> choose 1 opens Forge panel.
 move(Catalog.NPCs.Gao.X,Catalog.NPCs.Gao.Y,Catalog.NPCs.Gao.Z)
 DialogueService.Open(player,"Gao")
 check(latest().action=="Dialogue" and latest().npc=="Gao" and latest().node=="BellOre","Gao opens at BellOre while carrying the iron")
 send({action="Choose",index=1,revision=latest().revision})
 check(story().BellQuestDone==true and QuestRules.stage(story())=="Done","showing iron to Gao sets BellQuestDone and advances stage to Done")
 check(latest().action=="Dialogue" and latest().node=="BellRing" and latest().panel==nil,"QuestShow moves Gao to BellRing with no panel")
 send({action="Choose",index=1,revision=latest().revision})
 check(latest().action=="Dialogue" and latest().node=="BellForge" and latest().panel==nil,"Go on moves Gao to BellForge")
 send({action="Choose",index=1,revision=latest().revision})
 check(latest().action=="Dialogue" and latest().node=="Forge" and latest().panel=="Forge","choose 1 on BellForge opens the Forge panel")
 -- 7. Lin in person: opens at BellDone; choose 1 sets BellQuestClosed and moves to Greeting; re-opening gives normal node.
 move(Catalog.NPCs.Lin.X,Catalog.NPCs.Lin.Y,Catalog.NPCs.Lin.Z)
 DialogueService.Open(player,"Lin")
 check(latest().action=="Dialogue" and latest().npc=="Lin" and latest().node=="BellDone","Lin in person opens at BellDone after Gao sees the iron")
 -- 7a. precommit-review-server.md: a step whose refresh throws must free the dialogue lock, and a step saved after the
 -- Emissary walks off must not reopen the panel. Both cases record the close, so the flag is cleared after each.
 local refresh,lin,warns0=Characters.RefreshProgression,Catalog.NPCs.Lin,#warned
 Characters.RefreshProgression=function() Characters.RefreshProgression=refresh;error("refresh failed") end
 send({action="Choose",index=1,revision=latest().revision})
 check(latest().action=="Dialogue" and latest().node=="BellDone" and latest().message=="Something went wrong. Speak to them again." and #warned==warns0+1,"a refresh that throws after the step is logged and keeps Lin on her line")
 assert(engine:Transaction(7,function(p) p.souls.world.story.BellQuestClosed=nil end))
 Characters.RefreshProgression=function() Characters.RefreshProgression=refresh;move(lin.X+40,lin.Y,lin.Z) end
 local pkt7a=#remotes.DialogueIntent.Packets
 send({action="Choose",index=1,revision=latest().revision})
 check(story().BellQuestClosed==true and #remotes.DialogueIntent.Packets==pkt7a,"the lock was freed, and a step saved after walking off sends no new line")
 assert(engine:Transaction(7,function(p) p.souls.world.story.BellQuestClosed=nil end))
 move(lin.X,lin.Y,lin.Z);DialogueService.Open(player,"Lin")
 check(latest().node=="BellDone","with the flag cleared Lin opens at BellDone again")
 local revClose=latest().revision
 send({action="Choose",index=1,revision=revClose})
 check(story().BellQuestClosed==true and latest().action=="Dialogue" and latest().node=="Greeting" and latest().panel==nil,"QuestClose sets BellQuestClosed and moves Lin to her Greeting node with no panel")
 -- 8b. Replayed stale-revision Choose on QuestClose never records twice; Qi and ore stay put.
 pktCount,refBefore=#remotes.DialogueIntent.Packets,refreshes
 send({action="Choose",index=1,revision=revClose})
 check(#remotes.DialogueIntent.Packets==pktCount and refreshes==refBefore and engine:Get(7).qiEssence==qi1 and ore()==ore1,"stale-revision Choose on QuestClose is ignored and keeps Qi and ore put")
 DialogueService.Open(player,"Lin")
 check(latest().action=="Dialogue" and latest().npc=="Lin" and latest().node=="Greeting","re-opening Lin in person after closing gives her normal Greeting node")
 -- 9. Reveal stage 5 (Q14): "Tell me of Anselm" keeps the Shen node until both the Feast and Founder tablets are read.
 local function labelIndex(label) for i,c in Catalog.NPCs.Lin.Nodes[latest().node].Choices do if c.Label==label then return i end end;return nil end
 check(QuestRules.shenNode(nil)=="Shen" and QuestRules.shenNode({Feast=true})=="Shen" and QuestRules.shenNode({Feast=true,Founder=true})=="ShenLate","shenNode needs both the Feast and Founder tablets")
 assert(engine:Transaction(7,function(p) p.inventory.LoreEntries.Feast=nil;p.inventory.LoreEntries.Founder=true end))
 send({action="Choose",index=labelIndex("Tell me of Anselm"),revision=latest().revision})
 check(latest().node=="Shen" and latest().panel==nil,"with only the Founders' Ledger read, Lin still tells the order's story")
 send({action="Choose",index=1,revision=latest().revision})
 assert(engine:Transaction(7,function(p) p.inventory.LoreEntries.Feast=true end))
 send({action="Choose",index=labelIndex("Tell me of Anselm"),revision=latest().revision})
 check(latest().node=="ShenLate" and latest().panel==nil,"with Feast and Founder read, Lin answers with ShenLate (Q14)")
 send({action="Choose",index=1,revision=latest().revision})
 check(latest().node=="Greeting","Return from ShenLate goes back to Lin's Greeting")
 -- Restore profile, flags and position before teardown.
 hunting=false
 move(savedPos.X,savedPos.Y,savedPos.Z)
 assert(engine:Transaction(7,function(p)
  p.defeatedBosses=Store.Copy(snap.defeatedBosses)
  p.souls.world.bosses=Store.Copy(snap.souls.world.bosses)
  p.souls.world.story=Store.Copy(snap.souls.world.story)
  p.qiEssence=snap.qiEssence
  p.inventory.Materials.SpiritIronOre=snap.inventory.Materials.SpiritIronOre
  p.inventory.LoreEntries=Store.Copy(snap.inventory.LoreEntries)
 end))
end
WagerService.Destroy();DialogueService.Destroy()
assert(engine:Transaction(7,function(p) p.weaponMastery.Jian=1490 end))
actors[7].Fighter.Weapon="Jian"
player.SetAttribute=function() end
sessions[7]={UserId=7,Player=player,Unbanked=0,PendingMastery={},PendingOre=0,ElixirsDirty=false,Elixirs=0,Leaving=false,LastFlush=0}
AI.GetAgent=function(id) return if id==99 then {Kind="Mob",Essence=25} else nil end
local beforeRefresh,beforeOre=refreshes,engine:Get(7).inventory.Materials.SpiritIronOre or 0
onEvent({Kind="KO",Source=7,Target=99})
check(engine:Get(7).weaponMastery.Jian==1490 and sessions[7].PendingMastery.Jian==30 and sessions[7].PendingOre==1 and sessions[7].Unbanked==25,"a kill banks mastery, ore and Qi on the session, no DataStore write")
onEvent({Kind="KO",Source=7,Target=99})
flush(sessions[7])
local after=engine:Get(7)
check(after.weaponMastery.Jian==1550 and (after.inventory.Materials.SpiritIronOre or 0)==beforeOre+2 and refreshes>beforeRefresh,"one flush writes both kills' mastery and ore")
check(cues[#cues]=="SignatureUnlocked" and sessions[7].Unbanked==0 and sessions[7].PendingOre==0 and next(sessions[7].PendingMastery)==nil,"rank-five cue fires on the flush and the session's pending rewards clear")
check(World.OnAltarRest==nil,"resting never installs a dialogue callback")
print("PASS progression runtime: "..checks.." checks")
'''


def check_credits():
    """Batch 22: the crossing's credits match assets/CREDITS.md both ways (no invented or missing rows)."""
    record = (ROOT / "assets/CREDITS.md").read_text()
    flat = " ".join(record.split())
    credits = (ROOT / "src/shared/EndingCredits.luau").read_text()
    listed = set(re.findall(r'Source = "([^"]+)"', credits))
    rows = set()
    for line in record.splitlines():
        if line.startswith("|") and "http" in line and not line.startswith("|---"):
            rows.update(re.findall(r"https?://[^\s)|]+", line.split("|")[2]))
    assert rows, "no credit rows parsed"
    assert listed == rows, (sorted(rows - listed), sorted(listed - rows))
    for work, by, licence, source in re.findall(r'Work = "([^"]+)", By = "([^"]+)", License = "([^"]+)", Source = "([^"]+)"', credits):
        row = next(l for l in record.splitlines() if source in l)
        assert licence in row, (work, licence)
        assert by.split(" / ")[0] in row or by in record, (work, by)
    project = re.search(r"Credits.Project = table.freeze\(\{(.*?)\}\)", credits, re.S).group(1)
    for phrase in re.findall(r'"([^"]+)"', project):
        assert phrase.split(": ", 1)[-1] in flat, phrase
    print(f"PASS ending credits: {len(rows)} sourced rows and project lines match assets/CREDITS.md")


check_credits()
output = ROOT / "work/test_progression_runtime.generated.luau"
output.parent.mkdir(exist_ok=True)
output.write_text(source)
subprocess.run([str(ROOT / "work/bin/luau/luau"), str(output)], cwd=ROOT, check=True)
