--!strict
-- Quest rules (R&D slice, Dec 2026): "The Bell With No Tongue" in src/shared/QuestRules against the real
-- ProgressionRules, WorldDefinitions and Overworld. Imports @lune/, so lune_compat.py --all already runs it.
local fs=require("@lune/fs")
local luau=require("@lune/luau")
local Progress=require("../src/shared/ProgressionRules")
local World=require("../src/shared/WorldDefinitions")
local Overworld=require("../src/shared/Overworld")
-- QuestRules builds one Vector3 for the bell and uses no other engine API. Load it with a stand-in that has X, Y, Z.
local env={Vector3={new=function(x: number,y: number,z: number) return {X=x,Y=y,Z=z} end}}
setmetatable(env,{__index=getfenv()})
local Quest=luau.load(fs.readFile("src/shared/QuestRules.luau"),{debugName="QuestRules",environment=env})() :: any
local checks=0
local function check(ok: boolean,message: string)
 assert(ok,message);checks+=1
end
local F=Quest.Flags
local MAX=9007199254740991

local function fresh(): any
 return {qiEssence=0,inventory={Materials={}},souls={world={}}}
end

-- stage: Shown beats Lifted beats Accepted.
check(Quest.stage(nil)=="Offer","nil story is Offer")
check(Quest.stage({})=="Offer","empty story is Offer")
check(Quest.stage({[F.Accepted]=true})=="Seek","Accepted alone is Seek")
check(Quest.stage({[F.Accepted]=true,[F.Lifted]=true})=="Show","Lifted is Show")
check(Quest.stage({[F.Lifted]=true})=="Show","Lifted without Accepted is Show")
check(Quest.stage({[F.Shown]=true})=="Done","Shown alone is Done")
check(Quest.stage({[F.Accepted]=true,[F.Lifted]=true,[F.Shown]=true})=="Done","Shown wins over the rest")

-- Lin's and Gao's opening nodes.
check(Quest.linNode(nil)=="BellOffer","Lin offers at Offer")
check(Quest.linNode({[F.Accepted]=true})=="BellReminder","Lin reminds at Seek")
check(Quest.linNode({[F.Lifted]=true})==nil,"Lin keeps her greeting at Show")
check(Quest.linNode({[F.Shown]=true})=="BellDone","Lin closes the errand at Done")
check(Quest.linNode({[F.Shown]=true,[F.Closed]=true})==nil,"Lin keeps her greeting once Closed")
check(Quest.gaoNode(nil)==nil and Quest.gaoNode({[F.Accepted]=true})==nil,"Gao is silent before Show")
check(Quest.gaoNode({[F.Lifted]=true})=="BellOre","Gao asks for the iron at Show")
check(Quest.gaoNode({[F.Shown]=true})==nil,"Gao is silent at Done")
check(Quest.hermitNode(nil)=="Greeting" and Quest.hermitNode({[F.Accepted]=true})=="Greeting","the Hermit keeps his greeting before the lift")
check(Quest.hermitNode({[F.Accepted]=true,[F.Lifted]=true})=="GreetingBells","the Hermit asks about the bells once the iron is lifted")
check(Quest.hermitNode({[F.Accepted]=true,[F.Lifted]=true,[F.Shown]=true,[F.Closed]=true})=="GreetingBells","the bell choice stays after the errand closes")

-- apply: the whole errand in order.
local p=fresh()
check(p.souls.world.story==nil,"fresh record has no story")
local ok,why=Quest.apply("show",p)
check(not ok and why=="Bring the iron from under the bell","show before the lift is refused")
check(p.souls.world.story~=nil,"apply creates world.story when missing")
ok,why=Quest.apply("close",p)
check(not ok and why=="Gao has not seen the iron yet","close before Done is refused")
ok,why=Quest.apply("accept",p)
check(ok and why==nil,"accept from Offer")
ok,why=Quest.apply("accept",p)
check(not ok and why=="You already carry Lady Lin's errand","second accept is refused")
ok,why=Quest.apply("lift",p)
check(ok,"lift from Seek")
check(p.souls.world.story[F.Accepted]==true and p.souls.world.story[F.Lifted]==true,"lift sets Accepted and Lifted")
check(p.qiEssence==205,"lift pays 205 Essence")
check(p.inventory.Materials.SpiritIronOre==1,"lift pays one Spirit Iron Ore")
ok,why=Quest.apply("lift",p)
check(not ok and why=="The iron is already yours","second lift is refused")
check(p.qiEssence==205 and p.inventory.Materials.SpiritIronOre==1,"second lift pays nothing")
check(Quest.stage(p.souls.world.story)=="Show","stage is Show after the lift")
ok,why=Quest.apply("show",p)
check(ok,"show at Show")
ok,why=Quest.apply("show",p)
check(not ok and why=="Gao already knows the iron's weight","show after Done is refused")
ok,why=Quest.apply("lift",p)
check(not ok and why=="The iron is already yours","lift at Done is refused")
check(p.qiEssence==205 and p.inventory.Materials.SpiritIronOre==1,"refusals leave the purse alone")
ok,why=Quest.apply("close",p)
check(ok,"close at Done")
check(p.souls.world.story[F.Closed]==true,"close sets Closed")
check(Quest.linNode(p.souls.world.story)==nil,"Lin's node ends after close")
ok,why=Quest.apply("dance",p)
check(not ok and why=="Choice unavailable","unknown step is unavailable")

-- lift straight from Offer (bell found before Lin).
local q=fresh()
ok=Quest.apply("lift",q)
check(ok,"lift from Offer")
check(q.souls.world.story[F.Accepted]==true and q.souls.world.story[F.Lifted]==true,"lift from Offer sets both flags")
check(q.qiEssence==205 and q.inventory.Materials.SpiritIronOre==1,"lift from Offer pays the same")
check(Quest.stage(q.souls.world.story)=="Show","lift from Offer reaches Show")

-- an existing story table is kept, not replaced.
local kept=fresh()
local story={Other=true}
kept.souls.world.story=story
Quest.apply("accept",kept)
check(kept.souls.world.story==story and story.Other==true and story[F.Accepted]==true,"apply keeps an existing story table")

-- clamps.
local rich=fresh()
rich.qiEssence=MAX-10
rich.inventory.Materials.SpiritIronOre=MAX
Quest.apply("lift",rich)
check(rich.qiEssence==MAX,"Essence clamps at 2^53-1")
check(rich.inventory.Materials.SpiritIronOre==MAX,"ore clamps at 2^53-1")

-- tables are frozen.
check(not pcall(function() (Quest.Flags :: any).Accepted="x" end),"Flags is frozen")
check(not pcall(function() (Quest.Reward :: any).Qi=1 end),"Reward is frozen")
check(not pcall(function() (Quest.Actions :: any).QuestNew={} end),"Actions is frozen")
check(not pcall(function() (Quest.Actions.QuestAccept :: any).Step="lift" end),"an Actions entry is frozen")

-- dialogue actions.
check(Quest.Actions.QuestAccept.Npc=="Lin" and Quest.Actions.QuestAccept.Step=="accept","QuestAccept is Lin's accept")
check(Quest.Actions.QuestShow.Npc=="Gao" and Quest.Actions.QuestShow.Step=="show","QuestShow is Gao's show")
check(Quest.Actions.QuestClose.Npc=="Lin" and Quest.Actions.QuestClose.Step=="close","QuestClose is Lin's close")

-- economy: monk + lift pay the first Jian reinforcement.
-- The monk's Essence is World.Mobs.CorruptWanderingMonk.Essence. Its ore is one per felled foe
-- (DialogueView: "Each felled foe leaves one"); WorldService banks it from PendingOre, so it is not readable here.
local monkQi,monkOre=World.Mobs.CorruptWanderingMonk.Essence,1
check(monkQi==45,"monk pays 45 Essence")
local cost,material,count=Progress.upgradeCost(0)
check(cost==250 and material=="SpiritIronOre" and count==1,"first Jian reinforcement is 250 Essence and one ore")
check(monkQi+Quest.Reward.Qi==cost,"monk plus lift pays exactly the first reinforcement")
check(Quest.Reward.Material==material,"lift pays the reinforcement's material")
check(monkOre+Quest.Reward.Count>=count,"monk plus lift covers the ore cost")

-- placement: the bell stands near the Fo01 guard.
local guard
for _,g in Overworld.Encounters.Groups do
 if g.Id==Quest.Encounter then
  for _,s in g.Spawns do
   if s.Id==Quest.Guard then guard=s end
  end
 end
end
check(guard~=nil,"Overworld has spawn "..Quest.Guard.." in encounter "..Quest.Encounter)
if guard then
 local dx,dz=Quest.Bell.X-guard.X,Quest.Bell.Z-guard.Z
 check(math.sqrt(dx*dx+dz*dz)<=30,"bell is within 30 studs of "..Quest.Guard)
end

-- Rojo syncs only the shared modules default.project.json names; without this entry the require fails in Studio.
check(string.find(fs.readFile("default.project.json"),'"$path": "src/shared/QuestRules.luau"',1,true)~=nil,"QuestRules is registered in default.project.json")

print("PASS quest rules: "..checks.." checks, 0 failed")
