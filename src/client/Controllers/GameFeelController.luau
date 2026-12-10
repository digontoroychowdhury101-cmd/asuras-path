--!strict
-- Authoritative events drive presentation; damage and timing stay on the server.
local Players = game:GetService("Players")
local SoundService = game:GetService("SoundService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("AsurasPath")
local Strike = require(Shared.Simulation.StrikeGeometry)
local Weapons = require(Shared.Simulation.WeaponSchema)
local Audio = require(script.Parent.SpatialAudio)
local Vfx = require(script.Parent.CombatVfx)
local Feedback = require(script.Parent.CombatFeedback)
local Trails = require(script.Parent.WeaponTrails)
local SkinFx = require(script.Parent.SkinWeaponFx)
local Dissolve = require(script.Parent.EnemyDissolve)
local FighterAnimations = require(script.Parent.FighterAnimations)
local Comfort = require(Shared.Shared.EffectsPreference) :: any
local Quest = require(Shared.Shared.QuestRules) :: any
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
local RECOVERY_HOLD = 1 / 30 -- a stop may still hold the clip this far into recovery
local FORGET = 1 -- seconds a presented contact is remembered
local HURT_WAIT = 0.1 -- seconds a health drop waits for the combat event that would own its cue
local HURT_GAP = 0.35 -- the quiet hurt cue never plays sooner than this after any hurt cue
-- The bell's monk (QuestRules.Guard, named on his model by AIService) speaks Q5 once a life, the first time he
-- sees anyone while the Emissary is near, and Q6 where he falls (story-grimdark.md section 1).
local SIGHTED: { [string]: boolean } = { Alert = true, Engage = true, Combat = true }
local BARK_RANGE = 70 -- studs from the Emissary, the reach of the contact cues
local GUARD_POLL = 0.2 -- seconds between looks at the monk's AI mode
-- A swing's whoosh starts this long before its contact frame: the swipe cuts peak 0.1 s in (sfx auditions,
-- swipes/*_pick.ogg), so they peak on contact. Until those are uploaded each kind plays the stock whoosh it replaces.
local SWIPE_LEAD = 0.1
local SWIPES: { [string]: { Key: string, Stock: string } } = {
 Light = { Key = "SwipeLight", Stock = "GithubWhooshLight" },
 Heavy = { Key = "SwipeHeavy", Stock = "GithubWhooshHeavy" },
 RunningAttack = { Key = "SwipeHeavy", Stock = "GithubWhooshHeavy" },
 WeaponArt = { Key = "SwipeArt", Stock = "GithubWhooshHeavy" },
}

local function playSlice(self: GameFeel, key: string, gain: number, point: Vector3?): boolean
 if Audio.id(key)=="" then return false end
 local now=os.clock()
 local last=self.SlicePlayedAt[key]
 if last and now-last<0.08 then return true end
 local sound=if point then Audio.at(key,point,gain) else Audio.play(key,SoundService,gain,false,1,"ClipLength")
 if sound then self.SlicePlayedAt[key]=now end
 return true
end

local function heavyStrike(source: any, time: number): boolean
 if not source then return false end
 local strike=Strike.decode(source.Model:GetAttribute("AsuraStrike"))
 -- Combat batches can be sent after the active window while the server settles contact.
 if not strike or not strike.Move or time<strike.Start or time>strike.Start+strike.Active+0.15 then return false end
 local weapon=Weapons.getById(strike.Weapon)
 local move=weapon and Weapons.findMove(weapon,strike.Move)
 return move~=nil and move.Kind=="Heavy"
end

function Controller.primary(kinds: { string }): string?
 local best,rank=nil,0
 for _,kind in kinds do
  local cue=CUES[kind]
  if cue and cue.Rank>rank then best,rank=kind,cue.Rank end
 end
 return best
end

-- The attacker's clip while it still shows the swing a result came from, else nil: a result arriving after the next
-- action starts never holds or kicks that action.
local function showing(self: GameFeel, attacker: any, p: any): (any, number)
 local data,clip,_,move=self.Animations:Swing(attacker.Model)
 if not data or move~=p.Move or math.abs(workspace:GetServerTimeNow()-p.Start-clip)>SAME_SWING then return nil,0 end
 return data,clip
end

-- One authored contact, presented once whichever of its events arrives first: unlit embers and one sound for its
-- primary cue. A hit also stops the attacker's clip for its CombatFeedback.HITSTOP length while it is in its contact frames, and gives the
-- attacker's own camera one small nudge; each once per swing. No light, flash, ring or FOV change.
local function present(self: GameFeel, p: any, point: Vector3)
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
 if not playSlice(self,cue.Slice,cue.Gain,point) then Audio.at(cue.Stock,point,cue.Gain) end
 if kind=="DeflectSpark" then Audio.at("ParryBass",point,0.28) end
 local swing=p.Attacker..":"..p.Start
 local hold=0
 if (kind=="Hit" or kind=="CounterHit") and attacker and not self.Presented[swing] then
  self.Presented[swing]={At=now,Attacker=p.Attacker}
  local data,clip=showing(self,attacker,p)
  if data and clip>=data.ClipContact and clip<=data.ClipActiveEnd+RECOVERY_HOLD then
   hold=Feedback.HITSTOP[kind]
   self.Feedback:HitStop({attacker.Model},hold)
  end
  local own=self.State:Own()
  if data and own and own.Id==p.Attacker and not Comfort.reducedMotion() and not Comfort.reducedFlashes() then self.Camera:Impulse(along,0.1) end
 end
 -- The sound lands on contact; the embers come out when the hold ends (creator video 09, rule 4).
 local throw=if cue.Metal then Vector3.yAxis*0.3-along else along
 if hold>0 then task.delay(hold,self.Vfx.thrust,self.Vfx,point,throw,cue.Metal) else self.Vfx:thrust(point,throw,cue.Metal) end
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

-- Every other swing's whoosh, once, on the first frame inside SWIPE_LEAD of its contact frame (a swing seen first
-- inside that window whooshes at once; one seen past contact does not). The lead is in real seconds, converted to the
-- clip's clock by the swing's own clip-to-real ratio. Kept in Releases, so a whiff adds no second whoosh.
local function swipe(self: GameFeel, entity: any)
 local data,clip,key,move=self.Animations:Swing(entity.Model)
 if not data or not move or AUTHORED[move] or not data.Startup or data.Startup<=0 then return end
 local watch=self.Swipes[entity.Model]
 if not watch or watch.Key~=key then watch={Key=key,Fired=false}; self.Swipes[entity.Model]=watch end
 local contact=data.ClipContact
 if watch.Fired or clip>=contact or clip<contact-SWIPE_LEAD*contact/data.Startup then return end
 watch.Fired=true
 local weapon=entity.Snapshot and Weapons.Weapons[entity.Snapshot.Weapon] -- snapshots carry the weapon type
 local found=weapon and Weapons.findMove(weapon,move)
 local sound=SWIPES[found and found.Kind or ""] or SWIPES.Heavy
 local previous=self.Releases[entity.Model]
 if previous and previous.Sound then Audio.stop(previous.Sound) end
 self.Releases[entity.Model]={Key=key,Sound=Audio.at(if Audio.id(sound.Key)~="" then sound.Key else sound.Stock,entity.Root.Position,0.3)}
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
function Controller.new(state: any, camera: any): GameFeel
 local folder = Instance.new("Folder"); folder.Name, folder.Parent = "AsuraFeel", workspace
 local self = setmetatable({State=state, Camera=camera, Folder=folder, Vfx=Vfx.new(folder),
  Feedback=Feedback.new(state,camera), Trails=Trails.new(state), SkinFx=SkinFx.new(state), Dissolve=Dissolve.new(state), Animations=FighterAnimations.new(state), Disconnects={}, SlicePlayedAt={}, Presented={}, Releases={}, Swipes={}, Sighted={}, GuardClock=0}, Controller)
 self.Trails.Animations = self.Animations
 self.Animations.OnRelease = function(model: Model, move: string, key: string, at: Vector3) released(self, model, move, key, at) end
 table.insert(self.Disconnects,state:OnEvent(function(event: any) self:OnEvent(event) end))
 table.insert(self.Disconnects,state:OnCue(function(cue: any) self:OnCue(cue) end))
 return self
end
function Controller.OnEvent(self: GameFeel, event: any)
 local source,target,own = self.State:Get(event.Source),self.State:Get(event.Target),self.State:Own()
 local kind=event.Kind
 local damage=kind=="Hit" or kind=="CounterHit" or kind=="Armored" or kind=="BleedProc" or kind=="Deathblow"
 if own and own.Root and event.Target==own.Id and (damage or kind=="Block" or kind=="KO") and event.Value>0 then
  playSlice(self,"PlayerHurt",0.65)
 end
 local point = event.Point or (if target and target.Root then target.Root.Position else nil)
 if not point or not own or not own.Root or (point-own.Root.Position).Magnitude>70 then return end
 if kind=="KO" and target and target.Kind=="Enemy" and target.Model:GetAttribute("AsuraSpawn")==Quest.Guard then
  Audio.at("Bark_Monk_Falls",point,0.8) -- Q6, where he fell
 end
 local tagged=event.Presentation
 if tagged and AUTHORED[tagged.Move] then
  -- Its own cues only: the stock burst, light, ring, whoosh, stop and camera kick stay off.
  if kind=="KO" and target and target.Kind=="Enemy" then playSlice(self,"EnemyDefeat",0.75,point) end
  present(self,tagged,point)
  return
 end
 local direction = if source and source.Root and target and target.Root then target.Root.Position-source.Root.Position else Vector3.yAxis
 if direction.Magnitude>0.1 then direction=direction.Unit end
 local hold=self.Feedback:Event(event,direction)
 -- Sounds land on contact; bursts, rings and blood come out when the hold ends (creator video 09, rule 4).
 local function fx(show: (...any) -> (), ...: any) if hold>0 then task.delay(hold,show,...) else show(...) end end
 if kind=="Whiff" and source and source.Root and (event.Source==own.Id or event.Target==own.Id) and not self.Releases[source.Model] then
  -- The swing's true reach is already drawn from the server's committed strike (WeaponTrails), so
  -- a miss reads as distance there; ContactCues words the gap in the callouts.
  local unarmed=source.Snapshot and source.Snapshot.Weapon=="Unarmed"
  Audio.at(if unarmed then "GithubWhooshLight" else "GithubWhooshHeavy",point,0.35)
 elseif kind=="DeflectSpark" then
  fx(self.Vfx.burst,self.Vfx,point,direction+Vector3.yAxis*0.5,Color3.fromRGB(255,173,65),math.random(25,40),55)
  fx(self.Vfx.ring,self.Vfx,point,direction,Color3.fromRGB(255,200,105),4)
  if not playSlice(self,"Deflect",0.85,point) then Audio.at("Clash",point,0.85) end
  Audio.at("ParryBass",point,0.65)
 elseif kind=="Block" or kind=="GuardBreak" or kind=="StanceBreak" then
  fx(self.Vfx.burst,self.Vfx,point,-direction,Color3.fromRGB(247,196,127),if kind=="Block" then 12 else 30,34)
  local gain=if kind=="Block" then 0.5 else 0.9
  if not playSlice(self,if kind=="StanceBreak" then "StanceBreak" else "BladeClash",gain,point) then
   Audio.at("Clash",point,gain)
  end
 elseif damage then
  local weapon=if source and source.Snapshot then source.Snapshot.Weapon else ""
  local stone=weapon=="CalamityBoneCleaver" or (source and source.Model:FindFirstChild("ColossalWarhammer",true)~=nil)
  -- A deathblow has its own event and no Hit with it: its finisher sound stands in for the generic hit (TIMING_CONTRACT 5.5).
  local impact=(kind=="Deathblow" and playSlice(self,"Deathblow",1.0,point))
   or (Audio.id("HeavyImpactArmour")~="" and (kind=="Armored" or ((kind=="Hit" or kind=="CounterHit") and heavyStrike(source,event.Time)))
   and playSlice(self,"HeavyImpactArmour",0.75,point))
  if stone or weapon=="Unarmed" or kind=="Armored" then
   fx(self.Vfx.burst,self.Vfx,point,direction,Color3.fromRGB(192,173,142),22,26)
   if not impact then Audio.at(if stone then "GithubHeavyImpact" elseif kind=="Armored" then "Clash" else "GithubLightImpact",point,0.75) end
  else
   local excludes: {Instance}={}
   if source then table.insert(excludes,source.Model) end
   if target then table.insert(excludes,target.Model) end
   fx(self.Vfx.blood,self.Vfx,point,direction,excludes)
   if not impact then Audio.at("Flesh",point,0.7) end
  end
 elseif kind=="KO" and target and target.Kind=="Enemy" then
  playSlice(self,"EnemyDefeat",0.75,point)
 end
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
  self.Vfx:ring(at,Vector3.yAxis,Color3.fromRGB(237,93,44),math.min(radius,24))
  local excludes: {Instance}={own.Model}
  local source=self.State:Get(cue.Source);if source then table.insert(excludes,source.Model) end
  self.Vfx:rupture(at,own.Root.Position-at,excludes); Audio.at("GithubHeavyImpact",at,0.9)
 elseif cue.Kind=="WeaponReinforced" and cue.Source==own.Id then
  playSlice(self,"AnvilHammer",0.6)
 elseif cue.Kind=="BossPhase" and Players.LocalPlayer:GetAttribute("AsuraEncounter")==cue.Data.boss then
  self.Camera:Impulse(Vector3.yAxis,0.7,-5)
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
 local own=self.State:Own()
 for model in self.Swipes do if not model.Parent then self.Swipes[model]=nil end end
 if own and own.Root then
  for _,entity in self.State.Entities or {} do
   if entity.Model and entity.Root and (entity.Root.Position-own.Root.Position).Magnitude<=BARK_RANGE then swipe(self,entity) end
  end
 end
 local now=os.clock()
 for key,entry in self.Presented do
  if now-entry.At>FORGET or not self.State:Get(entry.Attacker) then self.Presented[key]=nil end
 end
 watchHealth(self)
 watchGuard(self,dt)
end
function Controller.Destroy(self: GameFeel)
 for _,disconnect in self.Disconnects do disconnect() end
 for _,release in self.Releases do if release.Sound then Audio.stop(release.Sound) end end
 table.clear(self.Releases); table.clear(self.Presented); table.clear(self.Sighted)
 self.Animations:Destroy();self.Feedback:Destroy();self.Trails:Destroy();self.SkinFx:Destroy();self.Dissolve:Destroy();self.Vfx:Destroy();self.Folder:Destroy()
end
return Controller
