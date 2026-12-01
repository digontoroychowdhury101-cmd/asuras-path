--!strict
local Shared=game:GetService("ReplicatedStorage").AsurasPath
local Rules=require(Shared.Shared.ProgressionRules)
local Armor: any=require(Shared.Shared.ArmorRules)
local Catalog=require(Shared.Shared.NarrativeCatalog)
local Persistence=require(script.Parent.PersistenceService) :: any
local Characters=require(script.Parent.CharacterService)
local Forge={}
local function near(id: number,point: Vector3): boolean
 local e=Characters.GetActor(id)
 return e~=nil and not e.Duel and (e.Fighter.State=="Idle" or e.Fighter.State=="RestingAtShrine") and (e.Root.Position-point).Magnitude<=18
end
-- The same spot and radius the conversation is validated against (DialogueService.nearby).
function Forge.smith(id: number): boolean
 local g=Catalog.NPCs.Gao;return near(id,Vector3.new(g.X,g.Y,g.Z))
end
-- "Missing SpiritIronOre" reads as the item's name.
local function reason(text: string?): string?
 local item=text and string.match(text,"^Missing (%w+)$")
 return if item and Catalog.Trades[item] then "Missing "..Catalog.Trades[item].Name else text
end
-- Refused before the store is touched, so a refusal answers at once rather than after UpdateAsync's retries;
-- the transaction checks everything again against the record it writes. One Rules.upgrade is the only debit.
function Forge.Upgrade(id: number,weapon: string,tier: number): (boolean,string?)
 if not Forge.smith(id) then return false,"Visit Master Smith Gao" end
 local profile=Persistence.Get(id);if not profile then return false,"Your record is unavailable" end
 local refused=Rules.upgradeRefusal(profile,weapon,tier);if refused then return false,reason(refused) end
 local reached=0
 local ok,err=Persistence.Transaction(id,function(p: any)
  assert(Forge.smith(id),"Visit Master Smith Gao");Rules.upgrade(p,weapon,tier);reached=p.inventory.Weapons[weapon].Level
 end)
 if not ok then return false,reason(err) end
 Characters.Cue("WeaponReinforced",id,{weapon=weapon,level=reached})
 return true,"Reinforced to +"..reached
end
function Forge.Infuse(id: number,weapon: string,affinity: string): (boolean,string?)
 if not Forge.smith(id) then return false,"Visit Master Smith Gao" end
 local profile=Persistence.Get(id);if not profile then return false,"Your record is unavailable" end
 local valid,refused=pcall(Rules.infuse,profile,weapon,affinity)
 if not valid then return false,reason((string.gsub(tostring(refused),"^.-:%d+: ",""))) end
 local ok,err=Persistence.Transaction(id,function(p: any)
  assert(Forge.smith(id),"Visit Master Smith Gao");Rules.infuse(p,weapon,affinity)
 end)
 if not ok then return false,reason(err) end
 return true,"Infused"
end
-- Deliberately taking up a forged weapon: the saved loadout first, then the fighter, as LootService does.
-- A weapon already held off-hand trades places, as a swap would.
function Forge.Equip(id: number,weapon: string): (boolean,string?)
 if not Forge.smith(id) then return false,"Visit Master Smith Gao" end
 local profile=Persistence.Get(id);if not profile then return false,"Your record is unavailable" end
 if not profile.inventory.Weapons[weapon] then return false,"Weapon is locked" end
 if profile.equippedLoadout.MainWeapon==weapon then return false,"Already in hand" end
 local ok,err=Persistence.Transaction(id,function(p: any)
  assert(Forge.smith(id),"Visit Master Smith Gao");assert(p.inventory.Weapons[weapon],"Weapon is locked")
  local l=p.equippedLoadout;assert(l.MainWeapon~=weapon,"Already in hand")
  if l.OffWeapon==weapon then l.OffWeapon=l.MainWeapon end
  l.MainWeapon=weapon
 end)
 if not ok then return false,err end
 local equipped,why=Characters.EquipWeapon(id,weapon)
 if not equipped then return false,why end
 return true,"Taken in hand"
end
-- Armour is bought, reinforced and changed only beside Gao, standing idle and outside a duel (Forge.smith), so a suit cannot change
-- under a fight; a contact already in flight keeps the protection frozen in its snapshot. Each action checks again inside the transaction.
function Forge.Armor(id: number,action: string,set: string,level: number?): (boolean,string?)
 if not Forge.smith(id) then return false,"Visit Master Smith Gao" end
 local profile=Persistence.Get(id);if not profile then return false,"Your record is unavailable" end
 if type(set)~="string" or (set~=Armor.None and not Armor.Sets[set]) then return false,"Unknown armour" end
 local refused=if action=="Acquire" then Armor.acquireRefusal(profile,set) elseif action=="Reinforce" then Armor.upgradeRefusal(profile,set,level)
  elseif action=="Wear" then Armor.wearRefusal(profile,set) else "Unknown request"
 if refused then return false,reason(refused) end
 local reached=0
 local ok,err=Persistence.Transaction(id,function(p: any)
  assert(Forge.smith(id),"Visit Master Smith Gao")
  if action=="Acquire" then Armor.acquire(p,set) elseif action=="Reinforce" then reached=Armor.upgrade(p,set,level) else Armor.wear(p,set) end
 end)
 if not ok then return false,reason(err) end
 Characters.ApplyArmor(id)
 local name=if set==Armor.None then "" else Armor.Sets[set].Name
 return true,if action=="Acquire" then name.." is yours" elseif action=="Reinforce" then name.." reinforced to +"..reached elseif set==Armor.None then "Armour set aside" else name.." worn"
end
function Forge.Trade(id: number,item: string): (boolean,string?)
 local trade=Catalog.Trades[item];if not trade then return false,"Unknown trade" end
 local h=Catalog.NPCs.Hermit;local position=Vector3.new(h.X,h.Y,h.Z)
 if not near(id,position) then return false,"Visit the Wandering Hermit" end
 local profile=Persistence.Get(id);if not profile then return false,"Your record is unavailable" end
 if profile.qiEssence<trade.Price then return false,"Not enough Essence" end
 return Persistence.Transaction(id,function(p: any)
  assert(near(id,position),"Visit the Wandering Hermit");assert(p.qiEssence>=trade.Price,"Not enough Essence")
  p.qiEssence-=trade.Price;p.inventory.Materials[item]=(p.inventory.Materials[item] or 0)+1
 end)
end
-- The Hermit buys back only his own wares, at the catalogue's Sell price, never a price the client names. The held count
-- is checked again in the one write that moves the items and the Essence, so a stale cache cannot sell what is gone.
function Forge.Sell(id: number,item: any,count: any): (boolean,string?)
 local trade=Catalog.Trades[item];if not trade then return false,"Unknown trade" end
 if type(count)~="number" or count~=count or count%1~=0 or count<1 or count>99 then return false,"Sell 1 to 99 at a time" end
 local h=Catalog.NPCs.Hermit;local position=Vector3.new(h.X,h.Y,h.Z)
 if not near(id,position) then return false,"Visit the Wandering Hermit" end
 local profile=Persistence.Get(id);if not profile then return false,"Your record is unavailable" end
 local name=string.match(trade.Name,"^(.-) · ") or trade.Name -- the talisman's catalogue name carries its effect after " · "
 if (profile.inventory.Materials[item] or 0)<count then return false,"Not enough "..name end
 local ok,err=Persistence.Transaction(id,function(p: any)
  assert(near(id,position),"Visit the Wandering Hermit")
  local m=p.inventory.Materials;assert((m[item] or 0)>=count,"Not enough "..name)
  m[item]-=count;p.qiEssence+=count*trade.Sell
 end)
 if not ok then return false,err end
 return true,"Sold "..count.." "..name.." for "..(count*trade.Sell).." Essence"
end
return table.freeze(Forge)
