--!nonstrict
local Shared=game:GetService("ReplicatedStorage").AsurasPath
local Schema=require(Shared.ProfileSchema)
local Engine=require(script.Parent.ProfileStore)
local RunService=game:GetService("RunService")
local Http=game:GetService("HttpService")
local Config=require(Shared.Config)
local mock={}
-- Studio's throwaway records only: with Workspace.AsuraStudioAltar set before Play, whoever joins last rested at that altar.
local function firstRecord(key)
 local altar=workspace:GetAttribute("AsuraStudioAltar")
 if not altar then return nil end
 local profile=Engine.WithSouls(Schema).Migrate(nil,tonumber(string.match(key,"%-?%d+$")))
 profile.souls.world.altars[altar]=true;profile.souls.world.activeAltar=altar
 return profile
end
local dataStore
if RunService:IsStudio() and not Config.Backend.StudioLiveData then
 dataStore={UpdateAsync=function(_,key,callback)
  local value=callback(Engine.Copy(mock[key] or firstRecord(key)))
  if value~=nil then mock[key]=Engine.Copy(value) end
  return Engine.Copy(value)
 end}
else
 dataStore=game:GetService("DataStoreService"):GetDataStore("AsuraProfiles_v1")
end
local engine=Engine.new(dataStore,Schema,{owner=game.JobId..":"..Http:GenerateGUID(false),now=os.time,wait=task.wait,
 attempts=4,leaseSeconds=Config.Backend.LeaseSeconds})
local Service={Engine=engine,IsMock=RunService:IsStudio() and not Config.Backend.StudioLiveData}
function Service.Load(id)
 local deadline=os.clock()+20
 local ownershipAttempts=0
 repeat
  local p,err=engine:Load(id)
  if p then return p end
  if os.clock()>=deadline then error(err,0) end
  if err=="Profile is active on another server" then
   -- Teleport/rejoin can arrive before PlayerRemoving finishes its release.
   -- Wait for that normal release; never force an active owner's lease.
   ownershipAttempts+=1
   if ownershipAttempts>=8 then error(err,0) end
   task.wait(math.min(ownershipAttempts,3,math.max(0,deadline-os.clock())))
  elseif err=="Profile is busy" then task.wait(0.05)
  else error(err,0) end
 until false
end
-- One record is loaded or given back by one piece of work at a time, in the order asked for. Whoever rejoins while their old leave still runs
-- waits for it: that leave would otherwise take away the record the new visit had just been handed, and nothing after it would be saved.
-- False: the turn did not come within `seconds`, or the server is closing, and `work` has not run.
local lines={}
function Service.InTurn(id,seconds,work)
 local line=lines[id] or {}
 lines[id]=line
 local me={}
 table.insert(line,me)
 local deadline=os.clock()+seconds
 while line[1]~=me and os.clock()<deadline and not engine.closed do task.wait(0.05) end
 local mine=line[1]==me
 local ok,problem=true,nil
 if mine then ok,problem=xpcall(work,debug.traceback) end
 table.remove(line,table.find(line,me))
 if #line==0 then lines[id]=nil end
 if not ok then warn("[Persistence] "..id..": "..tostring(problem)) end
 return mine
end
function Service.Get(id) return engine:Get(id) end
function Service.Transaction(id,fn) return engine:Transaction(id,fn) end
function Service.Save(id) return engine:Save(id) end
function Service.Unload(id,deadline)
 deadline=deadline or os.clock()+20
 repeat
  local ok,err=engine:Release(id)
  if ok or err~="Profile is busy" then return ok,err end
  task.wait(0.05)
 until os.clock()>deadline
 return false,"Release timed out"
end
function Service.ProcessReceipt(id,purchaseId,productId,grant) return engine:Receipt(id,purchaseId,productId,grant) end
function Service.ApplyResult(id,matchId,result) return engine:ApplyResult(id,matchId,result) end
function Service.PublicProfile(id)
 local p=Service.Get(id)
 if p then p.receipts=nil;p.appliedMatches=nil;p.pendingMatches=nil end
 return p
end
function Service.Start()
 task.spawn(function()
  while not engine.closed do
   task.wait(Config.Backend.AutosaveSeconds)
   if engine.closed then break end
   for id in engine.profiles do task.spawn(function()
    if lines[id] then return end -- being loaded or given back: either writes it, and a failed save here would put out whoever waits to come back
    local player=game:GetService("Players"):GetPlayerByUserId(id) -- asked before the save: only who was here then loses their session with it
    if not player then -- a leave that could not give it back: saving would keep it taken for ever
     Service.InTurn(id,0,function() Service.Unload(id) end)
     return
    end
    local ok,err=Service.Save(id)
    if not ok then
     warn("[Persistence] Autosave "..id..": "..tostring(err))
     if not Service.Get(id) then
      player:Kick("Your fighter session expired. Please rejoin safely.")
     end
    end
   end) end
  end
 end)
end
function Service.StopLoading() engine.closed=true end
function Service.Close(deadline)
 Service.StopLoading()
 deadline=deadline or os.clock()+25
 local pending=0
 for id in engine.profiles do
  if engine.loading[id] then continue end -- Load owns the release when it finishes after shutdown.
  pending+=1
  task.spawn(function() Service.Unload(id,deadline);pending-=1 end)
 end
 while (pending>0 or next(engine.loading)~=nil) and os.clock()<deadline do task.wait(0.05) end
 if pending>0 or next(engine.loading)~=nil then warn("[Persistence] Shutdown deadline; remaining leases expire safely") end
end
return Service
