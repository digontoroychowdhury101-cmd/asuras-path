--!strict
local Shared=game:GetService("ReplicatedStorage").AsurasPath
local Catalog: any=require(Shared.ShopCatalog)
local Schema=require(Shared.ProfileSchema)
local Config: any=require(Shared.Config)
local Persistence: any=require(script.Parent.PersistenceService)
local Shop={}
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
