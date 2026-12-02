--!strict
local Players=game:GetService("Players")
local Shared=game:GetService("ReplicatedStorage").AsurasPath
local Catalog: any=require(Shared.ShopCatalog)
local Schema=require(Shared.ProfileSchema)
local Config: any=require(Shared.Config)
local Persistence: any=require(script.Parent.PersistenceService)
local Shop={}
local rng=Random.new()
local policyCache: {[number]: {expires: number,allowed: boolean}}={}
Players.PlayerRemoving:Connect(function(player: Player) policyCache[player.UserId]=nil end)
local function canRoll(id: number): boolean
 if not Config.Release.PurchasesIntegrationPassed then return true end
 -- No product sells Essence or spins (GEN-27), so rolls are not paid random items; this policy check stays
 -- as a fail-closed guard for when purchases open.
 local cached=policyCache[id]
 if cached and cached.expires>os.clock() then return cached.allowed end
 local player=Players:GetPlayerByUserId(id)
 if not player then return false end
 local request={allowed=false,expires=0}
 policyCache[id]=request
 local ok,info=pcall(function() return game:GetService("PolicyService"):GetPolicyInfoForPlayerAsync(player) end)
 if policyCache[id]~=request or Players:GetPlayerByUserId(id)~=player or not player.Parent then return false end
 request.allowed=ok and type(info)=="table" and info.ArePaidRandomItemsRestricted==false
 request.expires=os.clock()+60
 return request.allowed
end
function Shop.RollStyle(id: number,useToken: boolean)
 if not canRoll(id) then return false,"Random purchases are unavailable for this account" end
 local profile=Persistence.Get(id);if not profile then return false,"Profile session unavailable" end
 if useToken then
  if profile.styleSpins<=0 then return false,"No style spins remaining" end
 elseif profile.qiEssence<Catalog.SpinCostCash then return false,"Insufficient Qi essence" end
 local selected: any=nil
 local isDuplicate: boolean?=nil
 local seed=rng:NextNumber() -- Stable across UpdateAsync callback retries.
 local ok,err=Persistence.Transaction(id,function(p: any)
  if useToken then assert(p.styleSpins>0,"No style spins remaining");p.styleSpins-=1
  else assert(p.qiEssence>=Catalog.SpinCostCash,"Insufficient Qi essence");p.qiEssence-=Catalog.SpinCostCash end
  p.pityCounter+=1
  local pool,total={},0
  for _,s in Catalog.Styles do
   if p.pityCounter<Catalog.PityThreshold or s.rarity=="Epic" or s.rarity=="Legendary" then
    table.insert(pool,s);total+=s.weight
   end
  end
  local roll=math.floor(seed*total)+1
  for _,s in pool do roll-=s.weight;if roll<=0 then selected=s;break end end
  if selected.rarity=="Epic" or selected.rarity=="Legendary" then p.pityCounter=0 end
  local entry=assert(p.styles[selected.name]);isDuplicate=entry.unlocked
  if isDuplicate then
   entry.xp+=Catalog.DuplicateXpBonus
   entry.level=Schema.Level(entry.xp)
  else entry.unlocked=true end
 end)
 return ok,err,if ok then selected else nil,if ok then isDuplicate else nil
end
function Shop.RollCrate(id: number,crateId: string)
 if not canRoll(id) then return false,"Random purchases are unavailable for this account" end
 local crate=Catalog.Crates[crateId]
 if not crate then return false,"Unknown crate" end
 local profile=Persistence.Get(id);if not profile then return false,"Profile session unavailable" end
 if profile.qiEssence<crate.cost then return false,"Insufficient Qi essence" end
 local seed=rng:NextNumber()
 local selected: any=nil
 local duplicate: boolean?=nil
 local ok,err=Persistence.Transaction(id,function(p: any)
  assert(p.qiEssence>=crate.cost,"Insufficient Qi essence")
  local roll=math.floor(seed*100)+1
  for _,drop in crate.drops do roll-=drop.weight;if roll<=0 then selected=drop.id;break end end
  assert(selected,"Invalid crate odds")
  duplicate=p.ownedCosmetics[selected]==true
  p.qiEssence-=crate.cost
  if duplicate then p.qiEssence+=crate.refund else p.ownedCosmetics[selected]=true end
 end)
 return ok,err,if ok then selected else nil,if ok then duplicate else nil
end
function Shop.BuyCosmetic(id: number,itemId: string)
 local item=Catalog.Cosmetics[itemId];if not item then return false,"Unknown cosmetic" end
 local profile=Persistence.Get(id);if not profile then return false,"Profile session unavailable" end
 if profile.ownedCosmetics[itemId] then return false,"Already owned" end
 if profile.qiEssence<item.cashPrice then return false,"Insufficient Qi essence" end
 return Persistence.Transaction(id,function(p: any)
  assert(not p.ownedCosmetics[itemId],"Already owned");assert(p.qiEssence>=item.cashPrice,"Insufficient Qi essence")
  p.qiEssence-=item.cashPrice;p.ownedCosmetics[itemId]=true
 end)
end
function Shop.EquipCosmetic(id: number,itemId: string)
 local item=Catalog.Cosmetics[itemId];if not item then return false,"Unknown cosmetic" end
 local profile=Persistence.Get(id);if not profile then return false,"Profile session unavailable" end
 if not profile.ownedCosmetics[itemId] then return false,"Item is locked" end
 return Persistence.Transaction(id,function(p: any) assert(p.ownedCosmetics[itemId],"Item is locked");p.equippedCosmetics[item.slot]=itemId end)
end
function Shop.EquipStyle(id: number,name: string)
 local profile=Persistence.Get(id);if not profile then return false,"Profile session unavailable" end
 if not (profile.styles[name] and profile.styles[name].unlocked) then return false,"Style is locked" end
 return Persistence.Transaction(id,function(p: any) assert(p.styles[name] and p.styles[name].unlocked,"Style is locked");p.activeStyle=name end)
end
function Shop.SaveSettings(id: number,settings: any)
 if settings.keybinds~=nil and not Schema.ValidKeybinds(settings.keybinds) then return false,"Invalid or conflicting keybinds" end
 if settings.comfort and not Schema.ValidComfort(settings.comfort) then return false,"Invalid comfort settings" end
 return Persistence.Transaction(id,function(p: any)
  p.settings.fov=settings.fov;p.settings.sensitivity=settings.sensitivity;p.settings.leftHanded=settings.leftHanded
  if settings.keybinds then p.settings.keybinds=table.clone(settings.keybinds) end
  if settings.comfort then p.settings.comfort=table.clone(settings.comfort) end
 end)
end
function Shop.BuyBundle() return false,"Developer products require a durable receipt" end
-- Shared server-side grant body for real delivery and the isolated synthetic adapter. A product grants the
-- cosmetics it lists and nothing else: no Essence, spins or boosts are ever sold (GEN-27).
function Shop.GrantBundle(p: any,bundle: any)
 assert(bundle.bundleType=="Cosmetic","Unsupported product")
 for _,item in bundle.items do
  assert(Catalog.Cosmetics[item],"Unknown cosmetic")
  p.ownedCosmetics[item]=true
 end
end
function Shop.ProcessReceipt(receipt: any)
 local decision=Enum.ProductPurchaseDecision
 -- Delivery of outstanding receipts is independent of whether new purchase prompts are enabled.
 if not Config.Release.PurchasesIntegrationPassed then return decision.NotProcessedYet end
 if not Persistence.Get(receipt.PlayerId) then return decision.NotProcessedYet end
 local bundle
 for _,b in Catalog.Bundles do if b.productId==receipt.ProductId then bundle=b;break end end
 if not bundle then return decision.NotProcessedYet end
 local ok=Persistence.ProcessReceipt(receipt.PlayerId,receipt.PurchaseId,receipt.ProductId,function(p: any)
  Shop.GrantBundle(p,bundle)
 end)
 return if ok then decision.PurchaseGranted else decision.NotProcessedYet
end
local Forge=require(script.Parent.ForgeService)
Shop.UpgradeWeapon=Forge.Upgrade
Shop.InfuseWeapon=Forge.Infuse
Shop.EquipForged=Forge.Equip
Shop.Armor=Forge.Armor
Shop.Trade=Forge.Trade
Shop.Sell=Forge.Sell
return Shop
