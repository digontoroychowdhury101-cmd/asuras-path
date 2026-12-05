--!strict
local Shared=game:GetService("ReplicatedStorage").AsurasPath
local Progress=require(Shared.Shared.ProgressionRules)
local Catalog=require(Shared.Shared.NarrativeCatalog)
local Ending=require(Shared.Shared.EndingRules)
local Quest=require(Shared.Shared.QuestRules)
local Persistence=require(script.Parent.PersistenceService) :: any
local Characters=require(script.Parent.CharacterService)
local AI=require(script.Parent.AIService)
local World=require(script.Parent.WorldService)
local Shop=require(script.Parent.ShopService)
local Loot=require(script.Parent.LootService)
local Actions={}
type SharedListener = (player: Player, kind: "Lore" | "Step", id: string) -> ()
local shared: {SharedListener}={}
function Actions.OnShared(fn: SharedListener): () -> ()
 table.insert(shared,fn)
 return function()
  local index=table.find(shared,fn);if index then table.remove(shared,index) end
 end
end
function Actions.share(player: Player,kind: "Lore" | "Step",id: string)
 for _,fn in table.clone(shared) do pcall(fn,player,kind,id) end
end
function Actions.clearShared()
 table.clear(shared)
end
-- Who may act at a point: an idle or resting Emissary, outside duels and boss fights, hunted by no foe, within reach.
function Actions.near(player: Player,point: Vector3,reach: number?): boolean
 local e=Characters.GetActor(player.UserId)
 return e~=nil and not e.Duel and (e.Fighter.State=="Idle" or e.Fighter.State=="RestingAtShrine")
  and not World.IsInBossFight(player.UserId) and not AI.IsHunting(player.UserId) and (e.Root.Position-point).Magnitude<=(reach or 18)
end
local function reason(success: boolean,ok: any,err: any): string -- a refusal without the script prefix an assert adds
 return (string.gsub(tostring(if success then err else ok),"^.-:%d+: ",""))
end
function Actions.view(id: number): any
 local p=Persistence.Get(id);if not p then return nil end
 local rested=0;for _,boss in Catalog.Sovereigns do if p.defeatedBosses[boss] then rested+=1 end end
 return {sovereigns=rested,story=table.clone(p.souls.world.story or {}),qi=p.qiEssence,attributes=p.attributes,inventory=p.inventory,loadout=p.equippedLoadout,mastery=p.weaponMastery,
  colosseum=p.colosseum,cost=Progress.levelCost(Progress.level(p.attributes)),bosses=p.defeatedBosses,unpaidBosses=table.clone(p.souls.world.unpaidBosses or {}),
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
 elseif packet.action=="Sell" and s.Panel=="Trade" then return Shop.Sell(player.UserId,packet.id,packet.count)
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
-- Lady Lin's errand (QuestRules): every step is a set-only story flag, written in one transaction with any pay,
-- so a repeated packet, a death or a rejoin never pays twice. Only "lift" pays: 205 Essence and one Spirit Iron Ore.
function Actions.quest(player: Player,step: string,valid: ()->boolean): (boolean,string?)
 World.Flush(player.UserId,3)
 if not valid() then return false,"Too far away" end
 if not Persistence.Get(player.UserId) then return false,"Profile session unavailable" end
 return Persistence.Transaction(player.UserId,function(p: any)
  assert(valid(),"Too far away")
  local done,why=Quest.apply(step,p);assert(done,why)
 end)
end
export type RumourQuote={Charge: (any)->(),Confirm: ()->(boolean,string?),Refund: (any)->()}
type RumourHandler=(Player)->(RumourQuote?,string?)
local rumourHandler: RumourHandler?=nil
local buyingRumour: {[number]: boolean}={}
function Actions.setRumour(handler: RumourHandler?)
 rumourHandler=handler
end
function Actions.rumour(player: Player,npc: string,valid: ()->boolean): (boolean,string?)
 if npc~="Hermit" then return false,"Speak to the Hermit." end
 local handler=rumourHandler
 if not handler then return false,"The Hermit has no rumour today." end
 local id=player.UserId
 if buyingRumour[id] then return false,"The Hermit is waiting for your payment." end
 World.Flush(id,3)
 if not valid() then return false,"Too far away" end
 if buyingRumour[id] or handler~=rumourHandler then return false,"Ask the Hermit again." end
 local quote,why=handler(player);if not quote then return false,why end
 if not Persistence.Get(id) then return false,"Profile session unavailable" end
 buyingRumour[id]=true
 local success,ok,answer=pcall(function()
  local saved,err=Persistence.Transaction(id,function(p: any)
   assert(valid(),"Too far away")
   quote.Charge(p)
  end)
  if not saved then return false,err end
  local confirmed,message=quote.Confirm()
  if confirmed then return true,message end
  local refunded,problem=Persistence.Transaction(id,quote.Refund)
  if not refunded then
   warn("[DialogueActions] Crew rumour refund failed for "..id..": "..tostring(problem))
   return false,"The crew is gone and the Essence refund failed."
  end
  return false,message
 end)
 buyingRumour[id]=nil
 if not success then error(ok,0) end
 if ok then Actions.refresh(id) end
 return ok,answer
end
-- Where the errand's NPCs open: Lady Lin leads with it in person while the six still bind the Emissary. Summoned from an
-- altar menu she keeps to the ascension, so a player who never took the errand is not held up on the way to level.
function Actions.opening(npc: string,view: any,summoned: boolean): string?
 if npc=="Gao" then return Quest.gaoNode(view.story) end
 if npc=="Hermit" then return Quest.hermitNode(view.story) end
 if npc=="Lin" and not summoned and Ending.stage(view.bosses,view.story)=="Bound" then return Quest.linNode(view.story) end
 if Quest.matchesNpc("Digger",npc) then return Quest.Ledger.ledgerNode(view.story) end
 if npc=="FrightenedDigger" and (view.story or {})[Quest.Ledger.Flags.Handover] then return "LedgerHandover" end
 return nil
end
function Actions.followup(id: number,npc: string,node: string,projection: boolean): string
 if node=="Greeting" and (npc=="Hermit" or npc=="Lin") then
  local view=Actions.view(id)
  if view then
   if npc=="Hermit" then return Quest.hermitNode(view.story) end
   return Ending.linNode(Ending.stage(view.bosses,view.story),projection)
  end
 elseif npc=="Lin" and node=="Shen" then
  local view=Actions.view(id)
  if view then return Quest.shenNode(view.inventory.LoreEntries) end
 end
 return node
end
function Actions.ledgerSpeaker(player: Player,root: Folder?): string
 return Quest.Ledger.diggerFor(function(id: string)
  local figure=if root then root:FindFirstChild(id) else nil
  local torso=if figure and figure:IsA("Model") then figure.PrimaryPart else nil
  local prompt=if torso then torso:FindFirstChildOfClass("ProximityPrompt") else nil
  return torso~=nil and prompt~=nil and prompt.Enabled and Actions.near(player,torso.Position,prompt.MaxActivationDistance)
 end)
end
-- A dialogue choice that is an errand step (QuestRules.Actions), recorded before the next line is spoken and only by the
-- NPC whose step it is. Returns whether it was recorded and, when refused, why.
function Actions.step(player: Player,npc: string,quest: any,valid: ()->boolean): (boolean,string?)
 if not Quest.matchesNpc(quest.Npc,npc) then return false,nil end
 local success,ok,err=pcall(Actions.quest,player,quest.Step,valid)
 if not (success and ok) then return false,reason(success,ok,err) end
 Actions.refresh(player.UserId);return true,nil
end
function Actions.choose(player: Player,npc: string,action: string,quest: any,valid: ()->boolean): (boolean,string?)
 if action=="CrewRumour" then
  local ok,message=Actions.rumour(player,npc,valid)
  return ok,if not ok and message then reason(true,ok,message) else message
 end
 return Actions.step(player,npc,quest,valid)
end
-- The tongueless bell on the Bell Terrace road: the iron is lifted only at the bell with no foe hunting the Emissary, so
-- the monk who keeps it falls first. Returns the answer for the client, or nil out of reach.
function Actions.lift(player: Player): {[string]: any}?
 if AI.IsHunting(player.UserId) then return {action="Refused",message="You cannot reach the bell while foes hunt you"} end
 local function near(): boolean return Actions.near(player,Quest.Bell,Quest.Reach) end
 if not near() then return nil end
 local success,ok,err=pcall(Actions.quest,player,"lift",near)
 if not (success and ok) then return {action="Refused",message=reason(success,ok,err)} end
 Actions.refresh(player.UserId);return {action="Result",title=Quest.LiftTitle,message=Quest.LiftText}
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
