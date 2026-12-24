--!strict
local Players=game:GetService("Players")
local Shared=game:GetService("ReplicatedStorage").AsurasPath
local Rules=require(Shared.Shared.ArenaRules)
local Budget=require(Shared.Shared.IntentProtocol)
local Persistence=require(script.Parent.PersistenceService) :: any
local Characters=require(script.Parent.CharacterService)
local Ledger=require(script.Parent.WagerLedger) :: any
local Build=require(script.Parent.WagerWorld)
local remote=Shared.Net:WaitForChild("WagerIntent") :: RemoteEvent
local Service={}
local CLOSED_MESSAGE="Wagers are closed."
local matches: {[string]: any}={}
local links: {RBXScriptConnection}={}
local budgets: {[number]: Budget.Bucket}={}
local recovering: {[number]: boolean}={}
local placing: {[number]: boolean}={}
local root: Folder?=nil
local arena: any=nil
local running=false
local function near(id: number): boolean
 local e=Characters.GetActor(id);return e~=nil and not e.Duel and e.Fighter.State=="Idle" and Build.near(e.Root.Position)
end
local function notifySettlement(id: number,payout: number,refund: boolean)
 local player=Players:GetPlayerByUserId(id)
 if player and player.Parent then remote:FireClient(player,{action="Settlement",payout=payout,refund=refund}) end
end
local function settle(id: number,matchId: string,result: any)
 local payout=0;local changed=false
 local ok=Persistence.Transaction(id,function(p: any)
  local bet=p.arenaWagers[matchId];changed=bet~=nil and bet.State=="Pending"
  payout=Rules.settle(p,matchId,result.Winner,result.Refund==true)
 end)
 if ok and changed then notifySettlement(id,payout,result.Refund==true) end
end
local function refundPending(id: number): boolean
 local profile=Persistence.Get(id)
 if not profile then return true end
 for _,bet in profile.arenaWagers do
  if bet.State~="Pending" then continue end
  local payout=0
  local ok=Persistence.Transaction(id,function(p: any)
   payout=0
   for matchId in p.arenaWagers do
    payout+=Rules.settle(p,matchId,nil,true)
   end
   return payout>0
  end)
  if ok and payout>0 then notifySettlement(id,payout,true) end
  return ok
 end
 return true
end
function Service.Recover(id: number)
 if recovering[id] then return end
 recovering[id]=true
 local recovered,err=pcall(function()
  if not Rules.WagersEnabled then refundPending(id);return end
  local p=Persistence.Get(id)
  if not p then return end
  for matchId,bet in p.arenaWagers do
   if bet.State~="Pending" or (matches[matchId] and matches[matchId].Phase~="Resolved") then continue end
   local ok,record=Ledger:Read(matchId)
   if ok and record and record.state~="Active" then
    settle(id,matchId,record.results or {Refund=true})
   end
  end
 end)
 recovering[id]=nil
 if not recovered then warn("[WagerService] recovery failed for "..id..": "..tostring(err)) end
end
function Service.Begin(id: string,a: number,b: number,an: string,bn: string,starts: number,ring: string)
 if not running or ring~="Ring_SanctuaryPromenade" then return end
 local m: any={Id=id,A=a,B=b,AN=an,BN=bn,Starts=starts,Phase="Countdown",Ready=not Rules.WagersEnabled};matches[id]=m
 if not Rules.WagersEnabled then return end
 local ok=Ledger:Create(id,{a,b},game.JobId)
 if not ok then matches[id]=nil;return end
 local pending=m.PendingResult
 m.PendingResult=nil
 m.Ready=true
 if pending then Service.Resolve(id,pending.Winner,pending.Refund)
 elseif not running or m.Phase=="Resolved" then Service.Resolve(id,nil,true) end
end
function Service.Resolve(id: string,winner: number?,refund: boolean)
 if not Rules.WagersEnabled then
  matches[id]=nil
  for _,player in Players:GetPlayers() do task.spawn(Service.Recover,player.UserId) end
  return
 end
 local m=matches[id];if not m or m.Finishing then return end
 local result=m.Result or {Winner=winner,Refund=refund}
 if not m.Ready then
  if m.Phase~="Resolved" then m.PendingResult=result;m.Phase="Resolved" end
  return
 end
 m.Result=result
 m.Phase="Resolved"
 m.Finishing=true
 local ok=Ledger:Finish(id,result)
 m.Finishing=false
 if not ok then
  if running then task.delay(3,function() Service.Resolve(id,winner,refund) end) end;return
 end
 matches[id]=nil
 for _,player in Players:GetPlayers() do task.spawn(Service.Recover,player.UserId) end
end
local function panel(player: Player,message: string?)
 if not player.Parent then return end
 local list={};for _,m in matches do
  if m.Ready and m.Phase~="Resolved" then table.insert(list,{id=m.Id,a=m.A,b=m.B,an=m.AN,bn=m.BN,starts=m.Starts,open=Rules.WagersEnabled and workspace:GetServerTimeNow()<m.Starts}) end
 end
 local p=Persistence.Get(player.UserId)
 remote:FireClient(player,{action="Panel",matches=list,qi=if p then p.qiEssence else 0,message=if Rules.WagersEnabled then message else CLOSED_MESSAGE})
end
local function handle(player: Player,p: any)
 if not running or type(p)~="table" or (p.action~="Refresh" and p.action~="Wager") then return end
 local fields=if p.action=="Refresh" then {action=true} else {action=true,match=true,fighter=true,amount=true}
 local count=0;for key in p do if not fields[key] then return end;count+=1 end
 if count~=(if p.action=="Refresh" then 1 else 4) then return end
 local id=player.UserId;local now=os.clock();local b=budgets[id] or {tokens=4,time=now};budgets[id]=b
 if not Budget.Take(b,now,1,2,4) or not near(id) then return end
 if not Rules.WagersEnabled then panel(player);return end
 if p.action=="Refresh" then panel(player);return end
 if type(p.match)~="string" or #p.match>64 or type(p.fighter)~="number" or not Rules.validWager(p.amount) then return end
 if placing[id] then panel(player,"One moment...");return end
 local m=matches[p.match]
 if not m or not m.Ready or m.Phase=="Resolved" or workspace:GetServerTimeNow()>=m.Starts or (p.fighter~=m.A and p.fighter~=m.B) or id==m.A or id==m.B then return end
 local profile=Persistence.Get(id)
 if not profile then panel(player,"Profile session unavailable");return end
 if profile.arenaWagers[m.Id] then panel(player,"One wager per duel");return end
 if profile.qiEssence<p.amount then panel(player,"Not enough Qi");return end
 placing[id]=true
 local called,ok,err=pcall(Persistence.Transaction,id,function(profile: any)
  assert(near(id) and m.Phase~="Resolved" and workspace:GetServerTimeNow()<m.Starts,"Wagering has closed")
  assert(not profile.arenaWagers[m.Id],"One wager per duel")
  local n=0;for _ in profile.arenaWagers do n+=1 end
  assert(n<512,"Wager history is full")
  Rules.place(profile,m.Id,p.fighter,p.amount)
 end)
 placing[id]=nil
 if not called then warn("[WagerService] placement failed for "..id..": "..tostring(ok));err="Try placing the wager again." end
 if near(id) then panel(player,if called and ok then "Wager sealed · winners receive 1.8× the stake." else tostring(err)) end
end
function Service.Start(colosseum: any)
 assert(not running,"WagerService already started");running=true;arena=colosseum
 arena.SpectatorBegin=function(...: any) task.spawn(Service.Begin,...) end
 arena.SpectatorResult=function(...: any) task.spawn(Service.Resolve,...) end
 local folder,connection=Build.make(function(p: Player) if near(p.UserId) then panel(p) end end);root=folder;if connection then table.insert(links,connection) end
 table.insert(links,remote.OnServerEvent:Connect(handle))
 table.insert(links,Players.PlayerRemoving:Connect(function(p: Player)
  local id=p.UserId;budgets[id]=nil
  for _,m in matches do
   if not m.Ready and (m.A==id or m.B==id) then
    m.PendingResult=nil
    m.Phase="Resolved"
   end
  end
 end))
 task.spawn(function()
  while running do
   task.wait(5);if not running then break end
   for _,p in Players:GetPlayers() do task.spawn(Service.Recover,p.UserId) end
  end
 end)
end
function Service.Close(deadline: number?)
 running=false
 local endsAt=deadline or os.clock()+5
 if not Rules.WagersEnabled then
  table.clear(matches)
  local pending=0
  for _,player in Players:GetPlayers() do
   pending+=1
   task.spawn(function()
    while os.clock()<endsAt and not refundPending(player.UserId) do task.wait(0.15) end
    pending-=1
   end)
  end
  while pending>0 and os.clock()<endsAt do task.wait(0.15) end
  return
 end
 while next(matches)~=nil and os.clock()<endsAt do
  for id,m in matches do
   if not m.Finishing then task.spawn(Service.Resolve,id,nil,true) end
  end
  if next(matches)==nil then break end
  task.wait(0.15)
 end
end
function Service.Destroy()
 Service.Close();if arena then arena.SpectatorBegin=nil;arena.SpectatorResult=nil end
 for _,c in links do c:Disconnect() end;table.clear(links)
 if root then root:Destroy();root=nil end;table.clear(budgets)
end
return Service
