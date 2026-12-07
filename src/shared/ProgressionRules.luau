--!strict
-- Engine-free progression math shared by persistence, combat, menus and tests.
local Rules = {}
local INFUSIONS: {[string]: string}={CrimsonFire="CrimsonFireGem", CelestialLightning="CelestialLightningGem", AbyssalVoid="AbyssalVoidGem"}
Rules.Attributes = table.freeze({"Vigor", "Endurance", "Strength", "Dexterity", "ArcaneQi"})
Rules.Infusions = table.freeze(INFUSIONS)
Rules.MaxTier = 10
Rules.InfusionCost = 300
Rules.RegionEssence = table.freeze({
	Forest = 1,
	Snowfields = 1.5,
	GoldenRavine = 1.5,
	AridBasin = 2,
	MountainAscent = 2.5,
} :: { [string]: number })
Rules.PlaceEssence = 50

function Rules.regionEssence(base: number, regionId: string?): number
	local multiplier = if regionId then Rules.RegionEssence[regionId] or 1 else 1
	return math.round(base * multiplier)
end

function Rules.level(a: {[string]: number}): number
 local n=1;for _,key in Rules.Attributes do n+=a[key]-10 end;return n
end
function Rules.levelCost(n: number): number return math.floor(150*math.max(1,n)^1.4) end
local function cap(n: number,early: number,mid: number,late: number): number
 local p=math.max(0,n-10);return math.min(p,30)*early+math.clamp(p-30,0,20)*mid+math.max(0,p-50)*late
end
function Rules.stats(a: {[string]: number},tier: number): {[string]: number}
 local forge=1+0.1*tier
 return {HPBonus=cap(a.Vigor,6,3,1), StaminaBonus=cap(a.Endurance,2.5,1.2,0.4),
  PostureBonus=cap(a.Endurance,1.5,0.8,0.3), MaxQi=100+cap(a.ArcaneQi,3,1.5,0.5),
  RallyScale=1+cap(a.Vigor,0.015,0.0075,0.0025), SpellScale=1+cap(a.ArcaneQi,0.025,0.0125,0.004),
  StrengthScale=(1+cap(a.Strength,0.018,0.009,0.003))*forge,
  DexterityScale=(1+cap(a.Dexterity,0.018,0.009,0.003))*forge}
end
function Rules.upgradeCost(tier: number): (number,string,number)
 local material=if tier<4 then "SpiritIronOre" elseif tier<8 then "StarfallShard" else "DragoniteCore"
 return math.floor(250*(tier+1)^1.5),material,if tier<4 then tier+1 elseif tier<8 then tier-3 else tier-7
end
-- Why this profile cannot buy `weapon`'s next tier, or nil. `tier`, when given, is the level the quote was
-- shown for: a weapon that has moved since refuses instead of charging a price nobody saw.
function Rules.upgradeRefusal(p: any,weapon: string,tier: number?): string?
 local w=p.inventory.Weapons[weapon];if not w then return "Weapon is locked" end
 if tier~=nil and w.Level~=tier then return "The quote is out of date" end
 if w.Level>=Rules.MaxTier then return "Weapon is already +"..Rules.MaxTier end
 local cost,ore,count=Rules.upgradeCost(w.Level)
 if p.qiEssence<cost then return "Not enough Essence" end
 if (p.inventory.Materials[ore] or 0)<count then return "Missing "..ore end
 return nil
end
function Rules.upgrade(p: any,weapon: string,tier: number?): string
 local refused=Rules.upgradeRefusal(p,weapon,tier);assert(not refused,refused)
 local w=p.inventory.Weapons[weapon];local cost,ore,count=Rules.upgradeCost(w.Level)
 p.qiEssence-=cost;p.inventory.Materials[ore]-=count;w.Level+=1
 return "Reinforced "..weapon.." +"..w.Level
end
function Rules.infuse(p: any,weapon: string,affinity: string): string
 local gem=assert(Rules.Infusions[affinity],"Unknown infusion")
 local w=assert(p.inventory.Weapons[weapon],"Weapon is locked");assert(w.Infusion~=affinity,"Already infused")
 assert((p.inventory.Materials[gem] or 0)>=1,"Missing "..gem);assert(p.qiEssence>=Rules.InfusionCost,"Not enough Essence")
 p.inventory.Materials[gem]-=1;p.qiEssence-=Rules.InfusionCost;w.Infusion=affinity;return "Infused "..weapon
end
function Rules.affinity(id: string?,a: {[string]: number}): {[string]: number}
 return {Burn=if id=="CrimsonFire" then 2*(1+(a.Strength-10)*0.025) else 0,
  Stun=if id=="CelestialLightning" then 5*(1+(a.Dexterity-10)*0.025) else 0,
  GuardPierce=if id=="AbyssalVoid" then 0.3 else 0,
  VoidScale=if id=="AbyssalVoid" then 1+(a.ArcaneQi-10)*0.01 else 1}
end
function Rules.masteryRank(xp: number): number
 local rank=1;for index,threshold in {0,100,300,700,1500} do if xp>=threshold then rank=index end end;return rank
end
function Rules.discover(p: any,id: string,reward: number): boolean
 if p.inventory.LoreEntries[id] then return false end
 p.inventory.LoreEntries[id]=true;p.qiEssence+=reward;return true
end
-- Durable opening milestones, derived from what the save already holds (no new profile field): any mastery
-- earned means a foe was felled, any inscription read, any weapon above +0 forged.
function Rules.milestones(p: any): string
 local list={}
 if next(p.weaponMastery)~=nil then table.insert(list,"Fought") end
 if next(p.inventory.LoreEntries)~=nil then table.insert(list,"Read") end
 for _,w in p.inventory.Weapons do if w.Level>0 then table.insert(list,"Forged");break end end
 return table.concat(list,",")
end
function Rules.mastery(p: any,weapon: string,xp: number)
 if not p.inventory.Weapons[weapon] then return end
 p.weaponMastery[weapon]=math.min(9007199254740991,(p.weaponMastery[weapon] or 0)+xp)
end
-- Vow beads (expansion M1-09, creator's numbers of 3 Dec): one bead per guard's first defeat, read from the
-- world.minibosses flags. Every four beads give a step of health and posture, up to six steps.
Rules.VowBeads = table.freeze({ PerStep = 4, MaxSteps = 6, HealthPerStep = 6, PosturePerStep = 3 })
function Rules.vowSteps(beads: number): number
 local v = Rules.VowBeads
 return math.clamp(math.floor(math.max(beads, 0) / v.PerStep), 0, v.MaxSteps)
end
function Rules.vowBonus(beads: number): (number, number)
 local steps = Rules.vowSteps(beads)
 return steps * Rules.VowBeads.HealthPerStep, steps * Rules.VowBeads.PosturePerStep
end
return table.freeze(Rules)
