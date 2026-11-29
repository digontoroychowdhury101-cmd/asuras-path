--!strict
local Shared=game:GetService("ReplicatedStorage").AsurasPath
local Progress=require(Shared.Shared.ProgressionRules)
local Catalog=require(Shared.Shared.NarrativeCatalog)
local Ending=require(Shared.Shared.EndingRules)
local Persistence=require(script.Parent.PersistenceService) :: any
local Characters=require(script.Parent.CharacterService)
local World=require(script.Parent.WorldService)
local Shop=require(script.Parent.ShopService)
local Loot=require(script.Parent.LootService)
local Actions={}
function Actions.view(id: number): any
 local p=Persistence.Get(id);if not p then return nil end
 local rested=0;for _,boss in Catalog.Sovereigns do if p.defeatedBosses[boss] then rested+=1 end end
 return {sovereigns=rested,story=table.clone(p.souls.world.story or {}),qi=p.qiEssence,attributes=p.attributes,inventory=p.inventory,loadout=p.equippedLoadout,mastery=p.weaponMastery,
  colosseum=p.colosseum,cost=Progress.levelCost(Progress.level(p.attributes)),bosses=p.defeatedBosses,
  altars=p.unlockedAltars,tier=(p.inventory.Weapons[p.equippedLoadout.MainWeapon] or {Level=0}).Level}
end
function Actions.run(player: Player,s: any,packet: any,valid: ()->boolean): (boolean,string?)
 World.Flush(player.UserId,3)
 assert(valid(),"Conversation ended")
 if packet.action=="Upgrade" and s.Panel=="Forge" then return Shop.UpgradeWeapon(player.UserId,packet.id,packet.tier)
 elseif packet.action=="Infuse" and s.Panel=="Forge" then return Shop.InfuseWeapon(player.UserId,packet.weapon,packet.id)
 elseif packet.action=="Equip" and s.Panel=="Forge" then return Shop.EquipForged(player.UserId,packet.id)
 elseif packet.action=="Armor" and s.Panel=="Armor" then
  return Shop.Armor(player.UserId,packet.verb,packet.id,packet.tier)
 elseif packet.action=="Trade" and s.Panel=="Trade" then return Shop.Trade(player.UserId,packet.id)
 elseif packet.action=="Level" and s.Panel=="Level" then
  assert(table.find(Progress.Attributes,packet.id),"Unknown attribute")
  if s.NPC~="Lin" then return false,"Seek Lady Lin" end
  local profile=Persistence.Get(player.UserId);if not profile then return false,"Profile session unavailable" end
  if profile.qiEssence<Progress.levelCost(Progress.level(profile.attributes)) then return false,"Not enough Essence" end
  if profile.attributes[packet.id]>=99 then return false,"Attribute at maximum" end
  return Persistence.Transaction(player.UserId,function(p: any)
   assert(valid(),"Conversation ended");assert(s.NPC=="Lin","Seek Lady Lin")
   local cost=Progress.levelCost(Progress.level(p.attributes));assert(p.qiEssence>=cost,"Not enough Essence")
   assert(p.attributes[packet.id]<99,"Attribute at maximum")
   p.qiEssence-=cost;p.attributes[packet.id]+=1
  end)
 end
 return false,"Choice unavailable"
end
-- Cross / Remain (batch 22): recorded in the story flags before any scene plays, so an interrupted
-- scene, death or disconnect keeps the choice. Grants nothing; returns whether it was the first time.
function Actions.decide(player: Player,s: any,choice: string,valid: ()->boolean): (boolean,any)
 World.Flush(player.UserId,3)
 if not valid() then return false,"Conversation ended" end
 if s.NPC~="Lin" then return false,"Seek Lady Lin" end
 local profile=Persistence.Get(player.UserId);if not profile then return false,"Profile session unavailable" end
 local story=profile.souls.world.story or {}
 local allowed,why=Ending.decide(story,Ending.stage(profile.defeatedBosses,story),choice,s.Projection==true)
 if not allowed then return false,why end
 local first=false
 local ok,err=Persistence.Transaction(player.UserId,function(p: any)
  assert(valid(),"Conversation ended");assert(s.NPC=="Lin","Seek Lady Lin")
  local story=p.souls.world.story or {};p.souls.world.story=story
  local done,why,isFirst=Ending.decide(story,Ending.stage(p.defeatedBosses,story),choice,s.Projection==true)
  assert(done,why);first=isFirst
 end)
 if not ok then return false,err end
 return true,first
end
function Actions.panel(player: Player,action: string)
 if action=="Arsenal" then Loot.Sync(player,true) end
end
function Actions.lore(player: Player,id: string,valid: ()->boolean): (boolean,string?)
 local lore=Catalog.Lore[id];if not lore then return false,"Unknown inscription" end
 if not valid() then return false,"Too far from memorial" end
 local profile=Persistence.Get(player.UserId);if not profile then return false,"Profile session unavailable" end
 if profile.inventory.LoreEntries[id] then return true,nil end
 return Persistence.Transaction(player.UserId,function(p: any)
  assert(valid(),"Too far from memorial")
  return Progress.discover(p,id,lore.Qi)
 end)
end
function Actions.refresh(id: number)
 Characters.RefreshProgression(id);World.Refresh(id)
end
return table.freeze(Actions)
