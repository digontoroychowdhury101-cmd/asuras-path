--!strict
local Players=game:GetService("Players")
local Shared=game:GetService("ReplicatedStorage"):WaitForChild("AsurasPath")
local Catalog=require(Shared.Shared.ArsenalCatalog)
local World=require(Shared.Shared.WorldDefinitions)
local Protocol=require(Shared.Shared.ArsenalProtocol)
local Budget=require(Shared.Shared.IntentProtocol)
local Inventory=require(Shared.Simulation.ArsenalInventory)
local Weapons=require(Shared.Simulation.WeaponSchema)
local Characters=require(script.Parent.CharacterService)
local Persistence=require(script.Parent.PersistenceService) :: any
local Magic=require(script.Parent.MagicService)
local LootWorld=require(script.Parent.LootWorld)
local remote=Shared.Net:WaitForChild("ArsenalIntent") :: RemoteEvent
local Loot={}
local connections: {RBXScriptConnection}={}
local buckets: {[number]: Budget.Bucket}={}
local busy: {[number]: Player}={}
local root: Folder?=nil
local function available(id: number): any
 local e=Characters.GetActor(id)
 return if e and e.Fighter.State=="Idle" and not e.Duel then e else nil
end
local function nearSmith(e: any): boolean
 local l=World.Sanctuary.Loggia
 return (e.Root.Position-Vector3.new(l.X+5,l.Y+3,l.Z)).Magnitude<=16
end
function Loot.Sync(player: Player,open: boolean?)
 if not player.Parent then return end
 local p=Persistence.Get(player.UserId);if not p then return end
 local inventory=table.clone(p.souls.inventory);inventory.materials=table.clone(p.inventory.Materials)
 inventory.armor=table.clone(p.inventory.Armor);inventory.armorSet=p.equippedLoadout.ArmorSet
 remote:FireClient(player,{action="State",inventory=inventory,cooldowns=Magic.Cooldowns(player.UserId),open=open or false})
end
-- Assert messages carry "Script:line: "; players see only the reason (F06: the toast showed the script path).
local function reason(err: any): string return (string.gsub(tostring(err),"^.-:%d+: ","")) end
local function result(player: Player,ok: boolean,message: string)
 if player.Parent then remote:FireClient(player,{action="Result",ok=ok,message=message}) end
end
local function transact(player: Player,mutate: (any,any)->()): boolean
 local id=player.UserId;if not player.Parent or busy[id] then return false end
 local profile=Persistence.Get(id)
 if not profile then result(player,false,"Profile session unavailable");return false end
 local ok,err=pcall(mutate,profile.souls.inventory,profile)
 if not ok then result(player,false,reason(err));return false end
 busy[id]=player
 ok,err=Persistence.Transaction(id,function(p: any) mutate(p.souls.inventory,p) end)
 if busy[id]==player then busy[id]=nil end
 if ok then Characters.RefreshProgression(id);Loot.Sync(player) end
 result(player,ok,if ok then "Arsenal updated" else reason(err))
 return ok
end
-- Opening a cache only needs a living, unduelled body in reach, the same rule as lifting a gate bar: hit-stun used to refuse it silently.
local function canClaim(id: number): any
 local e=Characters.GetActor(id)
 return if e and e.Fighter.State~="KO" and not e.Respawning and not e.Duel then e else nil
end
function Loot.Claim(player: Player,id: string)
 local c=Catalog.Caches[id];local e=canClaim(player.UserId)
 if not c or not e or (e.Root.Position-Vector3.new(c.X,c.Y,c.Z)).Magnitude>10 then return end
 local had: {string}={} -- what the player owned before: the card must not call it new
 local before=Persistence.Get(player.UserId);local i=before and before.souls.inventory
 if i then
  for _,s in c.Spells do if i.spells[s] then table.insert(had,s) end end
  for _,w in {c.Weapon,table.unpack(c.Extras or {})} do if i.weapons and i.weapons[w] then table.insert(had,w) end end
 end
 local claimed=transact(player,function(i: any,profile: any)
  local live=canClaim(player.UserId);assert(live and (live.Root.Position-Vector3.new(c.X,c.Y,c.Z)).Magnitude<=10,"Too far from cache")
  local ok,reason=Inventory.claim(i,id);assert(ok,reason) -- refuses a second claim, so the materials below are paid once
  local m=profile.inventory.Materials
  for material,count in c.Materials or {} do m[material]=math.min(9007199254740991,(m[material] or 0)+count) end
 end)
 if claimed and player.Parent then Characters.Cue("MaterialFound",player.UserId,{message=Catalog.FoundLines[id],cache=id,had=had}) end
end
function Loot.Forge(player: Player,id: string)
 local e=available(player.UserId);if not e or not nearSmith(e) then result(player,false,"Visit Master Smith Gao in the Loggia");return end
 local forged=transact(player,function(i: any)
  local live=available(player.UserId);assert(live and nearSmith(live),"Visit Master Smith Gao")
  local ok,reason=Inventory.forge(i,id);assert(ok,reason)
 end)
 if forged and player.Parent then Characters.Cue("MaterialFound",player.UserId,{message=Catalog.Recipes[id].Name.." is yours. Ready it in the Arsenal.",recipe=id}) end
end
local function useTalisman(player: Player)
 local id=player.UserId;local e=available(id)
 if not player.Parent or not e or e.Respawning or busy[id] then return end
 local profile=Persistence.Get(id)
 if not profile then result(player,false,"Profile session unavailable");return end
 if (profile.inventory.Materials.LastBreathTalisman or 0)<=0 then result(player,false,"No Last Breath Talisman");return end
 local fighter=e.Fighter
 local character=player.Character
 local function canWard(): boolean
  return player.Parent~=nil and player.Character==character and busy[id]==player
   and available(id)==e and not e.Respawning and e.Fighter==fighter
 end
 busy[id]=player
 local ok,err=Persistence.Transaction(id,function(p: any)
  assert(canWard(),"Cannot use a talisman now")
  local m=p.inventory.Materials;assert((m.LastBreathTalisman or 0)>0,"No Last Breath Talisman")
  m.LastBreathTalisman-=1
 end)
 if ok then
  if canWard() then
   fighter.WardUntil=Characters.Now()+30
  else
   local refunded,why=Persistence.Transaction(id,function(p: any)
    local m=p.inventory.Materials
    m.LastBreathTalisman=(m.LastBreathTalisman or 0)+1
   end)
   ok=false
   err=if refunded then "Cannot use a talisman now" else "Last Breath refund could not be saved"
   if not refunded then warn("[LootService] Last Breath refund for "..id..": "..tostring(why)) end
  end
 end
 if busy[id]==player then busy[id]=nil end
 Loot.Sync(player)
 result(player,ok,if ok then "Last Breath · one fatal blow warded for 30s" else reason(err))
end
local function handle(player: Player,packet: any)
 if not Protocol.valid(packet) or packet.action=="Cast" then return end
 local id=player.UserId;local now=Characters.Now();local bucket=buckets[id] or {tokens=5,time=now};buckets[id]=bucket
 if not Budget.Take(bucket,now,1,2,5) then return end
 if packet.action=="State" then Loot.Sync(player);return end
 if packet.action=="UseTalisman" then useTalisman(player);return end
 if packet.action=="Forge" then Loot.Forge(player,packet.id);return end
 if not available(id) then return end
 if packet.action=="EquipSpell" then
  transact(player,function(i: any)
   assert(available(id),"Cannot equip now");assert(i.spells[packet.id],"Spell is locked");i.spellSlots[packet.slot]=packet.id
  end)
 elseif packet.action=="EquipWeapon" then
  transact(player,function(i: any)
   assert(available(id),"Cannot equip now");assert(i.weapons[packet.id] and Weapons.Weapons[packet.id],"Weapon is locked")
   if packet.offhand then assert(packet.id=="Catalyst","Only catalysts may focus spells off-hand");i.offhand=packet.id else i.mainhand=packet.id end
  end)
  local p=Persistence.Get(id)
  if p and available(id) then Characters.EquipWeapon(id,p.souls.inventory.mainhand) end
 end
end
function Loot.Start()
 assert(not root,"LootService already started")
 local folder,links=LootWorld.build(Loot.Claim,function(player: Player) if available(player.UserId) then Loot.Sync(player,true) end end)
 root=folder;for _,c in links do table.insert(connections,c) end
 table.insert(connections,remote.OnServerEvent:Connect(handle))
 table.insert(connections,Players.PlayerRemoving:Connect(function(player: Player) buckets[player.UserId]=nil;busy[player.UserId]=nil end))
end
function Loot.Destroy()
 for _,c in connections do c:Disconnect() end
 table.clear(connections);table.clear(buckets);table.clear(busy)
 if root then root:Destroy();root=nil end
end
return Loot
