--!strict
local Players=game:GetService("Players")
local Run=game:GetService("RunService")
local Shared=game:GetService("ReplicatedStorage").AsurasPath
local Catalog=require(Shared.Shared.NarrativeCatalog)
local Rules=require(Shared.Shared.DialogueRules)
local Budget=require(Shared.Shared.IntentProtocol)
local Definitions=require(Shared.Shared.WorldDefinitions)
local Ending=require(Shared.Shared.EndingRules)
local Quest=require(Shared.Shared.QuestRules)
local AI=require(script.Parent.AIService)
local World=require(script.Parent.WorldService)
local Actions=require(script.Parent.DialogueActions)
local Build=require(script.Parent.NarrativeWorld)
local remote=Shared.Net:WaitForChild("DialogueIntent") :: RemoteEvent
local Service={}
local sessions: {[number]: any}={}
local buckets: {[number]: Budget.Bucket}={}
local busy: {[number]: boolean}={}
local links: {RBXScriptConnection}={}
local root: Folder?=nil
local serial=0
local PRESENT=24 -- studs: an NPC this close to the summoning altar answers in person
local PURCHASES={Upgrade=true,Infuse=true,Equip=true,Level=true,Trade=true,Sell=true,Armor=true}
local nearby=Actions.near
local function valid(player: Player,s: any): boolean
 return sessions[player.UserId]==s and os.clock()<s.Expires and nearby(player,s.Point)
end
local function send(player: Player,s: any,message: string?)
 serial+=1;s.Revision=serial
 remote:FireClient(player,{action="Dialogue",npc=s.NPC,node=s.Node,panel=s.Panel,revision=s.Revision,
  point=s.Subject or s.Point,projection=s.Projection,altar=s.Altar,view=Actions.view(player.UserId),message=message})
end
-- altarId: Lin summoned from the altar menu. Her spirit is projected to the altar (intentional),
-- unless her physical self already stands beside it (the Sanctuary bonfire), where she speaks in person.
-- Point is where the session is validated (the altar when summoned); Subject is who the camera frames.
function Service.Open(player: Player,npc: string,altarId: string?)
 local n=Catalog.NPCs[npc];if not n or n.Unplaced or busy[player.UserId] then return end
 local point=Vector3.new(n.X,n.Y,n.Z);local subject=point;local projection=false
 if altarId then
  local a=Definitions.Altars[altarId];if not a then return end
  point=Vector3.new(a.Placement.X,a.Placement.Y,a.Placement.Z)
  if (point-subject).Magnitude>PRESENT then subject=point;projection=true end
 end
 if AI.IsHunting(player.UserId) then remote:FireClient(player,{action="Refused",message=n.Name.." cannot answer while foes hunt you"});return end
 if not nearby(player,point) or not Actions.view(player.UserId) then return end
 World.Flush(player.UserId,3)
 if not nearby(player,point) then return end
 if Quest.matchesNpc("Digger",npc) and Actions.ledgerSpeaker(player,root)~=npc then return end;local node=n.Start
 local view=Actions.view(player.UserId)
 if npc=="Lin" and view then node=Ending.linNode(Ending.stage(view.bosses,view.story),projection) end
 if view then node=Actions.opening(npc,view,altarId~=nil) or node end -- Lady Lin's errand and the smith's part in it
 local s={NPC=npc,Node=node,Panel=nil,Point=point,Expires=os.clock()+120,Revision=0,Projection=projection,Altar=altarId,Subject=subject}
 sessions[player.UserId]=s;send(player,s)
end
local function lore(player: Player,id: string)
 local l=Catalog.Lore[id];if not l or busy[player.UserId] then return end
 local point=Vector3.new(l.X,l.Y,l.Z)
 if AI.IsHunting(player.UserId) then remote:FireClient(player,{action="Refused",message="You cannot read while foes hunt you"});return end
 if not nearby(player,point) then return end
 busy[player.UserId]=true
 local success,ok,err=pcall(Actions.lore,player,id,function() return nearby(player,point) end);busy[player.UserId]=nil
 if success and ok then Actions.refresh(player.UserId);remote:FireClient(player,{action="Lore",id=id,view=Actions.view(player.UserId)});Actions.share(player,"Lore",id)
 else remote:FireClient(player,{action="Result",message=if success then tostring(err) else "Try reading again."}) end
end
local function handle(player: Player,p: any)
 if not Rules.valid(p) then return end
 local id=player.UserId;local now=os.clock();local b=buckets[id] or {tokens=6,time=now};buckets[id]=b
 if not Budget.Take(b,now,1,3,6) or busy[id] then return end
 if p.action=="Close" then sessions[id]=nil;return end
 if p.action=="Codex" then remote:FireClient(player,{action="Codex",view=Actions.view(id)});return end
 if p.action=="Summon" then -- deliberate altar-menu choice; resting never opens her by itself
  local profile=Actions.view(id);local live=World.GetSession(id)
  local kindled=(live~=nil and live.Altars~=nil and live.Altars[p.id]==true) or (profile~=nil and profile.altars[p.id]==true)
  if not (Definitions.Altars[p.id] and kindled) then return end
  -- Resting respawns the region, so foes can be hunting at the altar: say so instead of doing nothing.
  if AI.IsHunting(id) then remote:FireClient(player,{action="Refused",message="Lady Lin cannot answer while foes hunt you"});return end
  Service.Open(player,"Lin",p.id)
  return
 end
 local s=sessions[id];if not s or not valid(player,s) then return end
 if p.revision~=s.Revision then
  -- A purchase against a panel that has moved on is never charged; answering gives a client whose reply was lost a live quote.
  if PURCHASES[p.action] then send(player,s,"The offer changed. Check it again.") end
  return
 end
 if p.action=="Choose" then
  local choice=Rules.choose(s.NPC,s.Node,p.index);if not choice then return end
  if choice.Close then sessions[id]=nil;remote:FireClient(player,{action="Close",reason="Farewell"});return end
  if choice.Action=="Cross" or choice.Action=="Remain" then -- batch 22: recorded first, then the scene
   busy[id]=true
   local success,ok,first=pcall(Actions.decide,player,s,choice.Action,function() return valid(player,s) end)
   busy[id]=nil
   if not (success and ok) then if valid(player,s) then send(player,s,string.gsub(tostring(if success then first else ok),"^.-:%d+: ","")) end;return end
   sessions[id]=nil;Actions.refresh(id)
   remote:FireClient(player,{action="Close",reason=choice.Action})
   remote:FireClient(player,{action="Ending",choice=choice.Action,first=first==true});return
  end
  local quest=(Quest.Actions :: any)[choice.Action or ""]
  if quest then -- the errand's step is recorded before the next line is spoken (QuestRules)
   busy[id]=true;local success,ok,why=pcall(Actions.step,player,s.NPC,quest,function() return valid(player,s) end);busy[id]=nil
   if not success then warn("[DialogueService] errand step failed: "..tostring(ok));why="Something went wrong. Speak to them again." end
   if not (success and ok) then if why and valid(player,s) then send(player,s,why) end;return end;Actions.share(player,"Step",quest.Step)
   local notice=Quest.Ledger.noticeFor(quest.Step);if notice then remote:FireClient(player,{action="Result",title="FROSTMERE",message=notice}) end;if not valid(player,s) then return end -- the step stands; a panel closed while it was saved is never reopened
  end
  s.Node=choice.Next;s.Panel=if quest then nil else choice.Action
  if s.NPC=="Lin" and s.Node=="Greeting" then local v=Actions.view(id);if v then s.Node=Ending.linNode(Ending.stage(v.bosses,v.story),s.Projection) end end
  if s.NPC=="Hermit" and s.Node=="Greeting" then local v=Actions.view(id);if v then s.Node=Quest.hermitNode(v.story) end end -- Return keeps the bell choice
  if s.NPC=="Lin" and s.Node=="Shen" then local v=Actions.view(id);if v then s.Node=Quest.shenNode(v.inventory.LoreEntries) end end -- reveal stage 5 (Q14)
  if s.Panel=="Arsenal" then
   sessions[id]=nil;remote:FireClient(player,{action="Close"});Actions.panel(player,s.Panel);return
  end
  send(player,s);return
 end
 -- The confirmation is spent before anything is charged: redelivering it can never buy again, even if
 -- the session is briefly invalid when the answer is due and no fresh panel goes out straight away.
 serial+=1;s.Revision=serial
 busy[id]=true
 local success,ok,err=pcall(Actions.run,player,s,p,function() return valid(player,s) end)
 busy[id]=nil
 if success and ok then Actions.refresh(id) end
 local message=if success and ok then (err or "The path remembers.") else string.gsub(tostring(if success then err else ok),"^.-:%d+: ","")
 if valid(player,s) then send(player,s,message) else s.Owed=message end
end
local function bell(player: Player) -- the tongueless bell's prompt (QuestRules): Actions.lift answers, or nothing out of reach
 local id=player.UserId;if busy[id] then return end
 busy[id]=true;local done,reply=pcall(Actions.lift,player);busy[id]=nil
 if done and reply then remote:FireClient(player,reply);if reply.action=="Result" then Actions.share(player,"Step","lift") end end
end
function Service.Start()
 assert(not root,"DialogueService already started")
 local folder,connections=Build.build(function(p: Player,id: string) Service.Open(p,id) end,lore,bell);root=folder;links=connections;
 table.insert(links,remote.OnServerEvent:Connect(handle))
 local elapsed=0
 table.insert(links,Run.Heartbeat:Connect(function(dt: number)
  elapsed+=dt;if elapsed<0.5 then return end;elapsed=0
  for id,s in sessions do
   local player=Players:GetPlayerByUserId(id)
   if not player or not valid(player,s) then sessions[id]=nil;if player then remote:FireClient(player,{action="Close"}) end
   elseif s.Owed and not busy[id] then local message=s.Owed;s.Owed=nil;send(player,s,message) end
  end
 end))
 table.insert(links,Players.PlayerRemoving:Connect(function(p: Player) sessions[p.UserId]=nil;buckets[p.UserId]=nil;busy[p.UserId]=nil end))
end
function Service.Destroy()
 for _,c in links do c:Disconnect() end;table.clear(links)
 if root then root:Destroy();root=nil end;table.clear(sessions);table.clear(buckets);table.clear(busy)
end
return Service
