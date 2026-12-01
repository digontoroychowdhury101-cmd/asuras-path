--!strict
local Schema=require("../src/shared/ProfileSchema")
local Progress=require("../src/shared/ProgressionRules")
local checks=0
local function check(ok: boolean,message: string)
 assert(ok,message);checks+=1
end

local expectedCosts={
 {Qi=250,Material="SpiritIronOre",Count=1},
 {Qi=707,Material="SpiritIronOre",Count=2},
 {Qi=1299,Material="SpiritIronOre",Count=3},
 {Qi=2000,Material="SpiritIronOre",Count=4},
 {Qi=2795,Material="StarfallShard",Count=1},
 {Qi=3674,Material="StarfallShard",Count=2},
 {Qi=4630,Material="StarfallShard",Count=3},
 {Qi=5656,Material="StarfallShard",Count=4},
 {Qi=6750,Material="DragoniteCore",Count=1},
 {Qi=7905,Material="DragoniteCore",Count=2},
}
check(Progress.MaxTier==#expectedCosts,"forge caps at +10")
local totalQi=0
for index,expected in expectedCosts do
 local tier=index-1
 local qi,material,count=Progress.upgradeCost(tier)
 check(qi==expected.Qi and material==expected.Material and count==expected.Count,
  string.format("tier %d expected %d Qi, %s x%d, got %s Qi, %s x%s",
   tier,expected.Qi,expected.Material,expected.Count,tostring(qi),tostring(material),tostring(count)))
 totalQi+=qi
end
check(totalQi==35666,"total Qi for +10 is 35666, got "..totalQi)

local profile=Schema.Default(8)
check(profile.qiEssence==500,"fresh profile has 500 Qi")
check(next(profile.inventory.Materials)==nil,"fresh profile has no materials")
check(profile.inventory.Weapons.Jian.Level==0,"fresh Jian is level 0")

local startingQi=profile.qiEssence
local monkQi,monkOre=45,1
local questPurseQi,questOre=205,1
profile.qiEssence+=monkQi+questPurseQi
profile.inventory.Materials.SpiritIronOre=monkOre+questOre
local qiBeforeForge=profile.qiEssence
Progress.upgrade(profile,"Jian",0)
check(profile.qiEssence==500,"first forge leaves 500 Qi")
check(profile.inventory.Materials.SpiritIronOre==1,"first forge leaves one SpiritIronOre")
check(profile.inventory.Weapons.Jian.Level==1,"first forge raises Jian to level 1")
local qiEarned=qiBeforeForge-startingQi
local qiSpent=qiBeforeForge-profile.qiEssence
check(qiEarned==250 and qiSpent==qiEarned,"first forge spends exactly the 250 Qi earned")

local qiAfterForge=profile.qiEssence
local oreAfterForge=profile.inventory.Materials.SpiritIronOre
check(Progress.upgradeRefusal(profile,"Jian",1)=="Not enough Essence","second forge quote refuses for insufficient Essence")
check(not pcall(Progress.upgrade,profile,"Jian",1),"second forge is refused")
check(profile.qiEssence==qiAfterForge,"refused forge leaves Qi unchanged")
check(profile.inventory.Materials.SpiritIronOre==oreAfterForge,"refused forge leaves SpiritIronOre unchanged")
check(profile.inventory.Weapons.Jian.Level==1,"refused forge leaves Jian at level 1")
check(Schema.Validate(profile),"forged profile validates")

print("PASS economy slice: "..checks.." checks, 0 failed")
