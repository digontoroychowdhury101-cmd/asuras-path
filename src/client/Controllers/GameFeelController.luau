--!strict
-- Authoritative events drive presentation; damage and timing stay on the server.
local Players = game:GetService("Players")
local SoundService = game:GetService("SoundService")
local ContentProvider = game:GetService("ContentProvider")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("AsurasPath")
local Strike = require(Shared.Simulation.StrikeGeometry)
local Weapons = require(Shared.Simulation.WeaponSchema)
local Audio = require(script.Parent.SpatialAudio)
local Vfx = require(script.Parent.CombatVfx)
local Hits = require(script.Parent.HitLooks)
local Feedback = require(script.Parent.CombatFeedback)
local ParryClash = require(script.Parent.ParryClash)
local Trails = require(script.Parent.WeaponTrails)
local SkinFx = require(script.Parent.SkinWeaponFx)
local Dissolve = require(script.Parent.EnemyDissolve)
local FighterAnimations = require(script.Parent.FighterAnimations)
local Comfort = require(Shared.Shared.EffectsPreference) :: any
local Quest = require(Shared.Shared.QuestRules) :: any
local BossVoiceCues = require(Shared.Shared.BossVoiceCues) :: any
local Names = require(Shared.Shared.CombatCueNames) :: any
local Movement = (require(Shared.Shared.CombatSettings) :: any).Movement
local SfxCues = require(Shared.Shared.SfxCues)
local Controller = {}
Controller.__index = Controller
export type GameFeel = any

-- Moves whose confirmed results this controller presents itself, from the server's presentation metadata. A contact
-- shows one cue, its highest rank: a deflect over a hit, a hit over armour, armour over a break, a break over a block.
-- Metal throws its embers back up the blade.
local AUTHORED: { [string]: boolean } = { Jian_Heavy = true }
type ContactCue = { Rank: number, Slice: string, Stock: string, Gain: number, Metal: boolean }
local CUES: { [string]: ContactCue } = {
 DeflectSpark = { Rank = 5, Slice = "Deflect", Stock = "Clash", Gain = 0.62, Metal = true },
 Hit = { Rank = 4, Slice = "HeavyImpactArmour", Stock = "Flesh", Gain = 0.6, Metal = false },
 CounterHit = { Rank = 4, Slice = "HeavyImpactArmour", Stock = "Flesh", Gain = 0.6, Metal = false },
 Armored = { Rank = 3, Slice = "HeavyImpactArmour", Stock = "Clash", Gain = 0.45, Metal = true },
 GuardBreak = { Rank = 2, Slice = "BladeClash", Stock = "Clash", Gain = 0.6, Metal = true },
 StanceBreak = { Rank = 2, Slice = "StanceBreak", Stock = "Clash", Gain = 0.6, Metal = true },
 Block = { Rank = 1, Slice = "BladeClash", Stock = "Clash", Gain = 0.45, Metal = true },
}
local SAME_SWING = 0.25 -- the playback owner's seat limit: a clip further off the server's clock shows another swing
local FORGET = 1 -- seconds a presented contact is remembered
local HURT_WAIT = 0.1 -- seconds a health drop waits for the combat event that would own its cue
local HURT_GAP = 0.35 -- the quiet hurt cue never plays sooner than this after any hurt cue
-- The bell's monk (QuestRules.Guard, named on his model by AIService) speaks Q5 once a life, the first time he
-- sees anyone while the Emissary is near, and Q6 where he falls (story-grimdark.md section 1).
local KNOCKED_OUT_OF={Hitstun=true,GuardBroken=true,StaminaBroken=true,StanceBroken=true,KO=true,Dashing=true} -- a weapon art broken off before its blow draws none
local SIGHTED: { [string]: boolean } = { Alert = true, Engage = true, Combat = true }
local BARK_RANGE = 70 -- studs from the Emissary, the reach of the contact cues
local GUARD_POLL = 0.2 -- seconds between looks at the monk's AI mode

local function playSlice(self: GameFeel, key: string, gain: number, point: Vector3?): boolean
 if Audio.id(key)=="" then return false end
 local now=os.clock()
 local last=self.SlicePlayedAt[key]
 if last and now-last<0.08 then return true end
 local sound=if point then Audio.at(key,point,gain) else Audio.play(key,SoundService,gain,false,1,"ClipLength")
 if sound then self.SlicePlayedAt[key]=now end
 return true
end

local function moveKind(strike: any): string?
 local weapon=strike and strike.Move and Weapons.Weapons[strike.Weapon] -- the key ("Jian"), not the Id ("Jian_Sword")
 local move=weapon and Weapons.findMove(weapon,strike.Move)
 return move and move.Kind
end

-- The kind of the move whose window `time` falls in (Light, Heavy, RunningAttack, WeaponArt), else nil.
local function strikeKind(source: any, time: number): string?
 if not source then return nil end
 local strike=Strike.decode(source.Model:GetAttribute("AsuraStrike"))
 -- Combat batches can be sent after the active window while the server settles contact.
 -- 0.002: Start travels as text with three decimals, so it can sit just after a hit on its first tick.
 if not strike or not strike.Move or time<strike.Start-0.002 or time>strike.Start+strike.Active+0.15 then return nil end
 return moveKind(strike)
end
local function heavyStrike(source: any, time: number): boolean return strikeKind(source,time)=="Heavy" end

-- A cue's actor (CombatCueNames): a player's weapon for what the blade does, "Player" for the player's own body,
-- an enemy's Definition for both.
local function actorOf(e: any, body: boolean?): string?
 if not e then return nil end
 if e.Kind=="Player" then return if body then "Player" else (e.Snapshot and e.Snapshot.Weapon) end
 local d=e.Model and e.Model:GetAttribute("AsuraDefinition")
 return if type(d)=="string" then d else nil
end

-- What a blow meets, most exact name first: one twin's own body, a player's armour when the posture breaks, then the actor.
local function defended(kind: string, e: any): { string }
 local actor=actorOf(e)
 local chain=Names.chain(kind,actor)
 local who=if actor=="TwinSentinels" then BossVoiceCues.twinOf(e.Model:GetAttribute("AsuraLookKey"))
  elseif kind=="StanceBreak" and e and e.Kind=="Player" then e.Model:GetAttribute("AsuraArmorSet") else nil
 if type(who)=="string" then table.insert(chain,1,kind.."_"..who) end
 return chain
end

-- The first named sound in `chain` plays in place of the stock one, at the same moment and gain.
local function named(self: GameFeel, chain: { string }, gain: number, point: Vector3?): boolean
 for _,key in chain do if playSlice(self,key,gain,point) then return true end end
 return false
end

-- The first registered effect in `chain` plays in place of the stock one; a failing handler leaves the stock one.
local function namedEffect(chain: { string }, context: any): boolean
 for _,key in chain do
  local handler=Names.Effects[key]
  if handler then return (pcall(handler,context)) end
 end
 return false
end

function Controller.primary(kinds: { string }): string?
 local best,rank=nil,0
 for _,kind in kinds do
  local cue=CUES[kind]
  if cue and cue.Rank>rank then best,rank=kind,cue.Rank end
 end
 return best
end

-- Whether the attacker's clip still shows the swing a result came from: a result arriving after the next
-- action starts never holds or kicks that action.
local function showing(self: GameFeel, attacker: any, p: any): boolean
 local data,clip,_,move=self.Animations:Swing(attacker.Model)
 return data~=nil and move==p.Move and math.abs(workspace:GetServerTimeNow()-p.Start-clip)<=SAME_SWING
end

-- One authored contact, presented once whichever of its events arrives first: unlit embers and one sound for its
-- primary cue. No light, flash or ring. The stop of both bodies and the camera's kick are the shared ones (CombatFeedback),
-- so this heavy weighs what every other heavy does.
local function present(self: GameFeel, p: any, point: Vector3, event: any, direction: Vector3)
 if self.Presented[p.Key] then return end
 local now=os.clock()
 self.Presented[p.Key]={At=now,Attacker=p.Attacker}
 local kind=Controller.primary(p.Kinds)
 local cue=if kind then CUES[kind] else nil
 local attacker=self.State:Get(p.Attacker)
 if not cue then
  -- A whiff whose release beat never played here (its clip unloaded or not shown) still gets its one whoosh.
  if attacker and attacker.Root and table.find(p.Kinds,"Whiff") then
   local _,_,key=self.Animations:Swing(attacker.Model)
   local release=self.Releases[attacker.Model]
   if not release or release.Key~=key then Audio.at("GithubWhooshHeavy",attacker.Root.Position,0.3) end
  end
  return
 end
 local along=if attacker and attacker.Root then point-attacker.Root.Position else -Vector3.yAxis
 along=if along.Magnitude>0.1 then along.Unit else -Vector3.yAxis
 self.Vfx:thrust(point,if cue.Metal then Vector3.yAxis*0.3-along else along,cue.Metal)
 if not playSlice(self,cue.Slice,cue.Gain,point) then Audio.at(cue.Stock,point,cue.Gain) end
 if kind=="DeflectSpark" then Audio.at("ParryBass",point,0.28) end
 if attacker and showing(self,attacker,p) then
  local blow=table.clone(event)
  blow.Kind=kind -- a contact can raise several events: it weighs what its highest one does
  self.Feedback:Event(blow,direction)
 end
end

-- The release beat of an authored swing: one heavy whoosh at the attacker, whiff or not. The swing owns it until its
-- blade finishes, so a swing torn down sooner takes the whoosh with it.
local function released(self: GameFeel, model: Model, move: string, key: string, at: Vector3)
 local own=self.State:Own()
 if not AUTHORED[move] or not own or not own.Root or (at-own.Root.Position).Magnitude>70 then return end
 local previous=self.Releases[model]
 if previous and previous.Sound then Audio.stop(previous.Sound) end
 self.Releases[model]={Key=key,Sound=Audio.at("GithubWhooshHeavy",at,0.3)}
end

-- Damage with no combat event (falls, hazards, burns) plays the hurt cue quietly. A hit's event and its health drop
-- arrive in either order, so a drop waits for a late event to play its own cue, and no hurt cue follows within the gap.
local function watchHealth(self: GameFeel)
 local own=self.State:Own()
 local snapshot=own and own.Snapshot
 local hp=snapshot and snapshot.ActiveHP
 if not own or not own.Root or type(hp)~="number" or hp<=0 or snapshot.State=="KO" then
  self.HurtBody,self.HurtDue=nil,nil -- nothing sounds at KO, and the next body starts a fresh mark
  return
 end
 if own.Model~=self.HurtBody or snapshot.MaxHP~=self.HurtMax then
  -- A new body or a new maximum rescales health; neither is damage.
  self.HurtBody,self.HurtMax,self.HurtMark,self.HurtDue=own.Model,snapshot.MaxHP,hp,nil
  return
 end
 if snapshot.State=="DeathblowVictim" then self.HurtMark=hp; return end -- the blade's own hit sounds this loss when it goes in
 local now=os.clock()
 if hp>self.HurtMark then
  self.HurtMark=hp
 elseif self.HurtMark-hp>=1 then -- small burn losses add up until they reach 1
  self.HurtMark=hp
  self.HurtDue=self.HurtDue or now+HURT_WAIT
 end
 if self.HurtDue and now>=self.HurtDue then
  self.HurtDue=nil
  local last=self.SlicePlayedAt.PlayerHurt
  if not last or now-last>=HURT_GAP then playSlice(self,"PlayerHurt",0.45) end
 end
end

local function watchGuard(self: GameFeel, dt: number)
 self.GuardClock+=dt
 if self.GuardClock<GUARD_POLL then return end
 self.GuardClock=0
 if Hits.on() then
  Hits.burns(self.State,self.State:Own(),120,Audio) -- a burning body shows and sounds it
  local me=self.State:Own()
  if me and me.Root then
   Hits.notices(self.State,me,60,self.Folder,function(e: any) -- a foe wakes to you; Notice_<Definition> when elevenlabs-sfx has one
    if not named(self,Names.chain("Notice",actorOf(e,true)),0.6,e.Root.Position) then Audio.at("GithubWind",e.Root.Position,0.2) end
   end)
  end
 end
 for model in self.Sighted do if not model.Parent then self.Sighted[model]=nil end end
 local own=self.State:Own()
 if not own or not own.Root then return end
 for _,entity in self.State.Entities or {} do
  local model,root=entity.Model,entity.Root
  if entity.Kind=="Enemy" and model and root and not self.Sighted[model] and model:GetAttribute("AsuraSpawn")==Quest.Guard
   and SIGHTED[tostring(model:GetAttribute("AsuraAIMode"))] and (root.Position-own.Root.Position).Magnitude<=BARK_RANGE then
   self.Sighted[model]=true
   Audio.play("Bark_Monk_Sighted",root,0.8,false,1,"ClipLength") -- Q5, from his body as he comes
  end
 end
end
-- A dodge, from the frame it is shown: the ground he pushes off gives, and the air tears low behind him.
local function watchDodges(self: GameFeel)
 local own=self.State:Own()
 if not Hits.on() or not own or not own.Root then return end
 for id,entity in self.State.Entities or {} do
  local model,root,s=entity.Model,entity.Root,entity.Snapshot
  if not model or not root or not s or (root.Position-own.Root.Position).Magnitude>60 then continue end
  local mine=if id==self.State.LocalId then self.State:Presented(s) else nil
  local dodging=s.State=="Dashing" or (mine~=nil and mine.DashSeq~=nil)
  if not dodging then continue end
  local now,last=os.clock(),self.Dodged[model] or 0
  self.Dodged[model]=now
  if mine and mine.DashSeq and now-(self.Slipped[model] or 0)>0.6 then -- shown before the server answers, and only ever predicted with its whole safe window
   local window=if mine.Kind=="Roll" then Movement.RollInvulnerable else Movement.DashInvulnerable
   self.Slipped[model]=now
   task.delay(window.Start,function() if model.Parent then Hits.slip(self.Folder,model,root,window.Finish-window.Start) end end)
  end
  if now-last>0.12 then -- the shown dodge and the server's own can sit a frame or two apart: still one dodge
   local foot=root.Position-Vector3.new(0,2.8*model:GetScale(),0)
   require(script.Parent.GroundFx).kick(model,foot,1.9)
   task.delay(0.05,function() -- by now he is moving, so the wake knows which way
    local v=root.AssemblyLinearVelocity
    if model.Parent and Vector3.new(v.X,0,v.Z).Magnitude>4 then Hits.launch(self.Folder,foot,v,true) end
   end)
  end
 end
end
-- A boss special is never a weapon strike, so it publishes no AsuraStrike: its sound (Swing_<Actor>_<Move>) starts from its
-- warning mark instead, early by its own lead, and not at all if the move is called off first.
local function watchBossSwings(self: GameFeel)
 for _,entity in self.State.Entities or {} do
  local model=entity.Model
  if entity.Boss and model then
   local mark=model:GetAttribute("AsuraTelegraph")
   if mark~=self.Marks[model] then
    self.Marks[model]=mark
    local key,start=SfxCues.bossSwing(actorOf(entity),mark)
    local wait=if start then start-workspace:GetServerTimeNow() else -1
    if key and Audio.id(key)~="" and wait>-0.1 then
     task.spawn(function() -- a fresh Sound takes 0.3 to 0.5 s to load
      local sound=Instance.new("Sound"); sound.SoundId=Audio.id(key)
      pcall(ContentProvider.PreloadAsync,ContentProvider,{sound}); sound:Destroy()
     end)
     -- A stopped move keeps its mark but loses AsuraBossAttack; the hit itself clears that too, so it is read just before.
     local function sound(at: number)
      task.delay(math.max(0,at-0.1),function()
       if model:GetAttribute("AsuraBossAttack")==nil then return end
       task.wait(math.clamp(at,0,0.1))
       local root=entity.Root
       if not root or not model.Parent or model:GetAttribute("AsuraTelegraph")~=mark or (entity.Snapshot and entity.Snapshot.State=="KO") then return end
       local played=Audio.at(key,root.Position,0.6)
       if played then played.RollOffMaxDistance=220 end -- his arena is wider than the usual 120
      end)
     end
     sound(wait)
     for _,later in SfxCues.SwingAgain[key] or {} do sound(wait+later) end
    end
   end
  end
 end
end
-- A named swing cue (Swing_<Actor>_<Move>) sounds as each nearby strike's active window opens. Stock swings make no
-- sound here, so with no named id nothing changes; the Jian heavy keeps its own authored release whoosh.
local function watchSwings(self: GameFeel)
 local own=self.State:Own()
 if not own or not own.Root then return end
 for _,entity in self.State.Entities or {} do
  local model=entity.Model
  local raw=model and model:GetAttribute("AsuraStrike")
  if model and raw~=self.Strikes[model] then
   self.Strikes[model]=raw
   local strike=Strike.decode(raw)
   if strike and Hits.on() and moveKind(strike)=="WeaponArt" and not AUTHORED[strike.Move] and entity.Root and (entity.Root.Position-own.Root.Position).Magnitude<=90 then
    local root,yaw,opens=entity.Root,strike.Yaw,strike.Start-workspace:GetServerTimeNow()
    if opens>-0.1 then
     require(script.Parent.ArtLooks).strike(self.Folder,strike.Weapon,model,root,Vector3.new(-math.sin(yaw),0,-math.cos(yaw)),strike.Reach*strike.Scale,opens,strike.Active,
      function() return model:GetAttribute("AsuraStrike")==raw and not (entity.Snapshot and KNOCKED_OUT_OF[entity.Snapshot.State]) end,function(key: string,gain: number) if root.Parent then Audio.at(key,root.Position,gain) end end,
      function(strength: number) if entity.Id==own.Id then self.Camera:Impulse(root.CFrame.LookVector,strength,3*strength) end end)
    end
   end
   if strike and strike.Move and not AUTHORED[strike.Move] and entity.Root and (entity.Root.Position-own.Root.Position).Magnitude<=BARK_RANGE then
    local actor=actorOf(entity)
    local chain=Names.chain("Swing",actor,moveKind(strike))
    -- Swing_<Actor>_<Move> first: a boss move has no weapon kind, so this is how each one gets its own sound
    if actor and actor~="" then table.insert(chain,1,"Swing_"..actor.."_"..strike.Move) end
    local wait=strike.Start-workspace:GetServerTimeNow()
    if wait>-strike.Active and Names.first(chain,function(key) return Audio.id(key)~="" or Names.Effects[key]~=nil end) then
     task.delay(math.max(0,wait),function()
      local root=entity.Root
      if not root or model:GetAttribute("AsuraStrike")~=raw then return end -- the strike was cancelled first
      namedEffect(chain,{Kind="Swing",Point=root.Position,Direction=root.CFrame.LookVector,Source=model})
      if named(self,chain,0.35,root.Position) then self.Swung[model]=os.clock() end
     end)
    end
   end
  end
 end
end
function Controller.new(state: any, camera: any): GameFeel
 local folder = Instance.new("Folder"); folder.Name, folder.Parent = "AsuraFeel", workspace
 local self = setmetatable({State=state, Camera=camera, Folder=folder, Vfx=Vfx.new(folder),
  Feedback=Feedback.new(state,camera), Trails=Trails.new(state), SkinFx=SkinFx.new(state), Dissolve=Dissolve.new(state), Animations=FighterAnimations.new(state), Disconnects={}, SlicePlayedAt={}, Presented={}, Releases={}, Sighted={}, GuardClock=0,
  Strikes=setmetatable({},{__mode="k"}), Marks=setmetatable({},{__mode="k"}), Swung=setmetatable({},{__mode="k"}), Dodged=setmetatable({},{__mode="k"}), Slipped=setmetatable({},{__mode="k"})}, Controller)
 self.Trails.Animations = self.Animations
 self.Animations.OnRelease = function(model: Model, move: string, key: string, at: Vector3) released(self, model, move, key, at) end
 table.insert(self.Disconnects,state:OnEvent(function(event: any) self:OnEvent(event) end))
 table.insert(self.Disconnects,state:OnCue(function(cue: any) self:OnCue(cue) end))
 return self
end
function Controller.OnEvent(self: GameFeel, event: any)
 local source,target,own = self.State:Get(event.Source),self.State:Get(event.Target),self.State:Own()
 local kind=event.Kind
 local met,edge=ParryClash.told(kind,source and source.Model,target and target.Model) -- the blades have met: clash, sparks and light are out already
 local damage=kind=="Hit" or kind=="CounterHit" or kind=="Armored" or kind=="BleedProc" or kind=="Deathblow"
 if own and own.Root and event.Target==own.Id and (damage or kind=="Block" or kind=="KO") and event.Value>0 then
  playSlice(self,"PlayerHurt",0.65)
 end
 if (damage or kind=="StanceBreak") and target and target.Root and target.Model:GetAttribute("AsuraBoss") then -- its hit or break sound (BossVoiceCues); silent until ids exist
  for _,key in BossVoiceCues.hit(target.Model,event.Target,os.clock(),if kind=="StanceBreak" then "Break" else nil) do Audio.play(key,target.Root,1,false,1,"ClipLength") end
 end
 local point = event.Point or (if target and target.Root then target.Root.Position else nil)
 if not point or not own or not own.Root or (point-own.Root.Position).Magnitude>70 then return end
 if Hits.on() then Hits.state(self.Folder,kind,point,source,target,Audio.at) end -- out of breath, stance broken, down, health taken back
 if kind=="KO" and target and target.Kind=="Enemy" and target.Model:GetAttribute("AsuraSpawn")==Quest.Guard then
  Audio.at("Bark_Monk_Falls",point,0.8) -- Q6, where he fell
 end
 -- Named per-action cues (CombatCueNames): each takes the place of its stock cue only when it exists.
 local direction = if source and source.Root and target and target.Root then target.Root.Position-source.Root.Position else Vector3.yAxis
 if direction.Magnitude>0.1 then direction=direction.Unit end
 local context={Kind=kind,Point=point,Direction=direction,Source=source and source.Model,Target=target and target.Model}
 if event.Source==own.Id or event.Target==own.Id then -- the few blows that get an impact frame: a parry, a finishing blow, a boss's heavy that lands, a weapon's own art
  local boss=source and event.Target==own.Id and source.Model:GetAttribute("AsuraBoss")
  local frame=if kind=="DeflectSpark" then "Parry" elseif kind=="Deathblow" then "Great"
   elseif damage and kind~="BleedProc" and strikeKind(source,event.Time)==(if boss then "Heavy" else "WeaponArt") then "Heavy" else nil
  if frame and not met then Hits.frames(frame,point,direction,context.Source,context.Target) end
 end
 local function defeat()
  local chain=Names.chain("Death",actorOf(target,true))
  namedEffect(chain,context) -- the body's dissolve (EnemyDissolve) plays either way
  if not named(self,chain,0.75,point) then playSlice(self,"EnemyDefeat",0.75,point) end
 end
 if damage and target and target.Kind=="Enemy" then -- an enemy's own hurt sound; none by default
  local chain=Names.chain("Hurt",actorOf(target,true))
  namedEffect(chain,context); named(self,chain,0.7,point)
 end
 local tagged=event.Presentation
 if tagged and AUTHORED[tagged.Move] then
  -- Its own cues only: the stock burst, light, ring and whoosh stay off.
  if kind=="KO" and target and target.Kind=="Enemy" then defeat() end
  present(self,tagged,point,event,direction)
  return
 end
 if kind=="Whiff" and source and source.Root and (event.Source==own.Id or event.Target==own.Id) then
  -- The swing's true reach is already drawn from the server's committed strike (WeaponTrails), so
  -- a miss reads as distance there; ContactCues words the gap in the callouts.
  local chain=Names.chain("Whiff",actorOf(source),strikeKind(source,event.Time))
  namedEffect(chain,context)
  local swung=self.Swung[source.Model]
  if not named(self,chain,0.35,point) and not (swung and os.clock()-swung<1) then -- a named swing already sounded it
   local unarmed=source.Snapshot and source.Snapshot.Weapon=="Unarmed"
   Audio.at(if unarmed then "GithubWhooshLight" else "GithubWhooshHeavy",point,0.35)
  end
 elseif kind=="DeflectSpark" and not met then
  point=edge or point
  local chain=Names.chain("Deflect",actorOf(target)) -- the deflecting guard's weapon
  if not namedEffect(chain,context) then
   self.Vfx:burst(point,direction+Vector3.yAxis*0.5,Color3.fromRGB(255,173,65),math.random(25,40),55)
   if not Hits.parries(target and target.Model) then self.Vfx:ring(point,direction,Color3.fromRGB(255,200,105),4) end
  end
  if not named(self,chain,0.85,point) then
   if not playSlice(self,"Deflect",0.85,point) then Audio.at("Clash",point,0.85) end
   Audio.at("ParryBass",point,0.65)
  end
 elseif kind=="Block" or kind=="GuardBreak" or kind=="StanceBreak" then
  local chain=defended(kind,target)
  if not namedEffect(chain,context) then self.Vfx:burst(point,-direction,Color3.fromRGB(247,196,127),if kind=="Block" then 12 else 30,34) end
  local gain=if kind=="Block" then 0.5 else 0.9
  if not named(self,chain,gain,point) and not playSlice(self,if kind=="StanceBreak" then "StanceBreak" else "BladeClash",gain,point) then
   Audio.at("Clash",point,gain)
  end
 elseif damage then
  local weapon=if source and source.Snapshot then source.Snapshot.Weapon else ""
  local stone=weapon=="CalamityBoneCleaver" or (source and source.Model:FindFirstChild("ColossalWarhammer",true)~=nil)
  local chain=if kind=="Deathblow" then Names.chain("Deathblow",actorOf(source)) else Names.chain("Hit",actorOf(source),strikeKind(source,event.Time))
  -- A deathblow has its own event and no Hit with it: its finisher sound stands in for the generic hit (TIMING_CONTRACT 5.5).
  local impact=named(self,chain,if kind=="Deathblow" then 1.0 else 0.75,point)
   or (kind=="Deathblow" and playSlice(self,"Deathblow",1.0,point))
   or (Audio.id("HeavyImpactArmour")~="" and (kind=="Armored" or ((kind=="Hit" or kind=="CounterHit") and heavyStrike(source,event.Time)))
   and playSlice(self,"HeavyImpactArmour",0.75,point))
  -- The sword, the sabre and the glaive throw the stock blood today: their own wound (ContactFx) throws more, so it waits for the new hit looks.
  local early=kind~="Deathblow" and not Hits.on() and Weapons.Weapons[weapon]~=nil and Weapons.getById(weapon)==nil
  local shown=namedEffect(if early then Names.chain("Hit",actorOf(source)) else chain,context)
  if kind=="BleedProc" and Hits.on() then Hits.bleed(self.Folder,point,direction,target and target.Model) end
  if stone or weapon=="Unarmed" or kind=="Armored" then
   if not shown then self.Vfx:burst(point,direction,Color3.fromRGB(192,173,142),22,26) end
   if not impact then Audio.at(if stone then "GithubHeavyImpact" elseif kind=="Armored" then "Clash" else "GithubLightImpact",point,0.75) end
  else
   local excludes: {Instance}={}
   if source then table.insert(excludes,source.Model) end
   if target then table.insert(excludes,target.Model) end
   if not shown and not Hits.on() then self.Vfx:blood(point,direction,excludes) end
   if not impact then Audio.at("Flesh",point,0.7) end
  end
 elseif kind=="KO" and target and target.Kind=="Enemy" then
  defeat()
 elseif kind=="Evade" and source then -- Source dodged Target's strike; no stock cue here
  local chain=Names.chain("Dodge",actorOf(source,true))
  namedEffect(chain,context); named(self,chain,0.6,point)
 end
 self.Feedback:Event(event,direction)
end
-- Thrown salt lands as a low pale puff (the grave-robber captain): a few slow motes that drift and thin out over most
-- of a second. No light emission, and no camera kick, ring or rupture: it reads as dust, not a blow.
local Assets = require(Shared.Shared.PresentationAssets) :: any
local SALT = Color3.fromRGB(226, 222, 210)
local function saltPuff(folder: Instance, at: Vector3, radius: number)
 local texture = Assets.Textures.Smoke
 if type(texture) ~= "string" or texture == "" then return end
 local p = Instance.new("Part")
 p.Name, p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = "SaltPuff", true, false, false, false, false
 p.Transparency, p.Size, p.CFrame = 1, Vector3.one * 0.1, CFrame.new(at)
 local e = Instance.new("ParticleEmitter")
 e.Texture, e.Enabled, e.Rate, e.EmissionDirection, e.LockedToPart = texture, false, 0, Enum.NormalId.Top, false
 e.SpreadAngle, e.Drag, e.Acceleration = Vector2.new(70, 70), 2, Vector3.new(0, 1.5, 0)
 e.Speed, e.Lifetime, e.Rotation = NumberRange.new(radius * 0.4, radius * 0.8), NumberRange.new(0.6, 0.9), NumberRange.new(0, 360)
 e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.8), NumberSequenceKeypoint.new(1, 2.2) })
 e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(1, 1) })
 e.Color, e.LightEmission, e.LightInfluence = ColorSequence.new(SALT), 0, 1
 e.Parent = p; p.Parent = folder; e:Emit(if Comfort.reduced() then 4 else 10)
 game:GetService("Debris"):AddItem(p, 1.2)
end
function Controller.OnCue(self: GameFeel, cue: any)
 local own=self.State:Own()
 if not own or not own.Root then return end
 if cue.Kind=="Shockwave" then
  local d=cue.Data; local at=Vector3.new(tonumber(d.x) or 0,tonumber(d.y) or 0,tonumber(d.z) or 0)
  local radius=tonumber(d.radius) or 16
  -- Thrown salt (the grave-robber captain): a small pale puff where it lands; no camera kick, ring or rupture.
  if d.kind=="Salt" then saltPuff(self.Folder,at,math.min(radius,8)); return end
  -- Pole thrust (the toll captain, M1-04): a heavy whoosh only; no camera kick, ring or rupture.
  if d.kind=="Thrust" then Audio.at("GithubWhooshHeavy",at,0.55); return end
  local strength=math.clamp(1.2-(own.Root.Position-at).Magnitude/(radius*2.5),0,1)
  if strength<=0 then return end
  self.Camera:Impulse(own.Root.Position-at,strength,4*strength)
  local source=self.State:Get(cue.Source)
  if Hits.on(source) then
   Hits.ground(self.Folder,at,own.Root.Position-at,math.min(radius,24)); Audio.at("GithubHeavyImpact",at,0.9)
   return
  end
  self.Vfx:ring(at,Vector3.yAxis,Color3.fromRGB(237,93,44),math.min(radius,24))
  local excludes: {Instance}={own.Model}
  if source then table.insert(excludes,source.Model) end
  self.Vfx:rupture(at,own.Root.Position-at,excludes); Audio.at("GithubHeavyImpact",at,0.9)
 elseif cue.Kind=="WeaponReinforced" and cue.Source==own.Id then
  playSlice(self,"AnvilHammer",0.6)
 elseif cue.Kind=="DashDetail" and Hits.on() then -- how long the server says he cannot be touched; a spammed dodge is shorter, then none
  local entity=self.State:Get(cue.Source);local seconds=tonumber(cue.Data.iframeDuration)
  if entity and entity.Model and entity.Root and seconds and (entity.Root.Position-own.Root.Position).Magnitude<60 and os.clock()-(self.Slipped[entity.Model] or 0)>0.6 then
   Hits.slip(self.Folder,entity.Model,entity.Root,math.min(seconds,0.5))
  end
 elseif cue.Kind=="BossPhase" and Players.LocalPlayer:GetAttribute("AsuraEncounter")==cue.Data.boss then
  self.Camera:Impulse(Vector3.yAxis,0.7,-5)
 elseif Hits.on() and Hits.gains(cue.Kind) then
  local entity=self.State:Get(cue.Source)
  if entity and entity.Root and (entity.Root.Position-own.Root.Position).Magnitude<=80 then Hits.gained(self.Folder,cue.Kind,entity.Root,Audio.at) end
 elseif Hits.on() then
  local at,strength=Hits.landing(cue,own.Root.Position)
  if at then self.Camera:Impulse(own.Root.Position-at,strength,3*strength) end
 end
end
function Controller.PostAnimate(self: GameFeel,dt: number)
 self.Animations:PostAnimate(dt)
end
function Controller.Update(self: GameFeel,dt: number)
 self.Animations:Update(dt); self.Feedback:Update(dt); self.Vfx:Update(dt); self.Trails:Update(dt); self.SkinFx:Update(dt); self.Dissolve:Update(dt)
 for model,release in self.Releases do
  local data,clip,key=self.Animations:Swing(model)
  if key~=release.Key then
   if release.Sound then Audio.stop(release.Sound) end -- the swing ended before its blade finished
   self.Releases[model]=nil
  elseif data and clip>=data.ClipActiveEnd then
   release.Sound=nil -- the blade has finished: the whoosh plays out on its own
  end
 end
 local now=os.clock()
 for key,entry in self.Presented do
  if now-entry.At>FORGET or not self.State:Get(entry.Attacker) then self.Presented[key]=nil end
 end
 watchHealth(self)
 watchGuard(self,dt)
 watchSwings(self)
 watchBossSwings(self)
 watchDodges(self)
end
function Controller.Destroy(self: GameFeel)
 for _,disconnect in self.Disconnects do disconnect() end
 for _,release in self.Releases do if release.Sound then Audio.stop(release.Sound) end end
 table.clear(self.Releases); table.clear(self.Presented); table.clear(self.Sighted)
 self.Animations:Destroy();self.Feedback:Destroy();self.Trails:Destroy();self.SkinFx:Destroy();self.Dissolve:Destroy();self.Vfx:Destroy();self.Folder:Destroy()
end
return Controller
