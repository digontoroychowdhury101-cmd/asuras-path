--!strict
local fs=require("@lune/fs")
local luau=require("@lune/luau")
local clock=require("@lune/task")
local passed,failed=0,0
local function check(ok: boolean,message: string)
 if ok then passed+=1 else failed+=1;print("FAIL "..message) end
end
local function load(name: string,environment: {[string]: any}): any
 local path="src/client/Controllers/"..name..".luau"
 return luau.load(fs.readFile(path),{debugName=path,environment=environment})()
end
local function signal(): any
 local callbacks: {()->()}={}
 return {
  Once=function(_,fn: ()->()) table.insert(callbacks,fn) end,
  Fire=function()
   local pending=table.clone(callbacks);table.clear(callbacks)
   for _,fn in pending do fn() end
  end,
 }
end
local instances: {any}={}
local function new(class: string): any
 local item: any={Name=class,TimeLength=0,Destroying=signal(),Ended=signal(),Loaded=signal()}
 function item:IsA(name: string) return class==name end
 function item:Play() self.IsPlaying=true end
 function item:Destroy()
  self.Parent=nil;self.IsPlaying=false;self.Destroying:Fire()
 end
 function item:FindFirstChild(name: string): any
  for _,child in instances do if child.Parent==self and child.Name==name then return child end end
  return nil
 end
 table.insert(instances,item)
 return item
end
local soundService=new("SoundService")
local assets={Audio={} :: {[string]: string},Limits={Voices=8}}
local shared={Shared={PresentationAssets=assets,InputMap={get=function() return {Keys={}} end}}}
local services: {[string]: any}={
 SoundService=soundService,
 ReplicatedStorage={AsurasPath=shared,WaitForChild=function() return shared end},
 Players={},UserInputService={},GuiService={},CollectionService={},
 TweenService={Create=function(_,group: any,_,goal: any) return {Play=function() group.Volume=goal.Volume end} end},
}
local game={GetService=function(_,name: string) return assert(services[name],name) end}
local enum={KeyCode={},RollOffMode={InverseTapered="InverseTapered"}}
local function mockRequire(module: any): any return module end
local audioEnvironment={game=game,Enum=enum,Instance={new=new},require=mockRequire,task=clock,TweenInfo={new=function() return {} end},
 Random={new=function() return {NextNumber=function() return 0.95 end} end}}
local Audio=load("SpatialAudio",table.clone(audioEnvironment))
local ticks=0 -- typewriter Tick cues played through HudKit
local modules={SpatialAudio=Audio,DialogueView={render=function() end,clear=function() end},
 HudKit={cue=function(name: string) if name=="Tick" then ticks+=1 end end,Sounds={Tick="Tick"}},HudVisibility={},PortraitCamera={}}
local waits: {number}={}
local dialogueTask=table.clone(clock)
dialogueTask.wait=function(seconds: number)
 table.insert(waits,seconds)
 return clock.wait(seconds)
end
local Dialogue=load("DialogueController",{game=game,Enum=enum,script={Parent=modules},require=mockRequire,task=dialogueTask})
check(Dialogue.resultTitle(nil)=="THE INSCRIPTION","missing result title uses the inscription banner")
check(Dialogue.resultTitle("THE BELL")=="THE BELL","custom result title is used")
check(Dialogue.resultTitle("")=="THE INSCRIPTION","empty result title uses the inscription banner")
check(Dialogue.resultTitle(42)=="THE INSCRIPTION","non-string result title uses the inscription banner")
check(Dialogue.resultTitle(string.rep("A",41))=="THE INSCRIPTION","41-character result title uses the inscription banner")
local maxTitle=string.rep("\u{00C9}",40)
check(Dialogue.resultTitle(maxTitle)==maxTitle,"40-character result title is accepted even with multibyte characters")

local key=Audio.voiceKey("Gao","Greeting")
check(key=="Voice_Gao_Greeting","cue uses the packet NPC and node")
check(Audio.characterDelay(3,100)==0.03,"clip length divided by character count")
check(Audio.characterDelay(1,200)==0.012,"fast pacing clamps to 0.012")
check(Audio.characterDelay(10,100)==0.06,"slow pacing clamps to 0.06")
check(Audio.characterDelay(0,100)==0.022,"unloaded clip keeps the default pacing")
check(Audio.characterDelay(1,0)==0.022,"empty subtitle avoids division by zero")

local controller=setmetatable({Generation=0,Camera={},Frame=function() end,
 UI={Altar={Visible=false}},Input={SetMenu=function() end},Remote={FireServer=function() end},
 View={Gui={},Subtitle={ContentText="Hello",Text="Hello"},Refocus=function() end}},Dialogue)
local packet={action="Dialogue",npc="Gao",node="Greeting",view={}}
local before=#instances
controller:Receive(packet)
check(controller.Voice==nil and Audio.stats().Voices==0 and #instances==before,"missing key creates and plays no sound")
check(waits[1]==0.022 and controller.View.Subtitle.MaxVisibleGraphemes==1,"silent dialogue starts typing immediately at the default rate")
clock.wait(0.2)
check(controller.View.Subtitle.MaxVisibleGraphemes==5 and ticks==1,"silent dialogue ticks on every fourth character")

assets.Audio[key]="rbxassetid://1"
controller:Receive(packet)
local first=assert(controller.Voice)
check(first.Parent==soundService and first.IsPlaying and first.PlaybackSpeed==1,"voice plays flat at pitch 1")
check(first.SoundGroup==soundService:FindFirstChild("Dialogue") and first.SoundGroup.Volume==1,"voice plays on the dialogue group at unity gain")
local music,ambience=soundService:FindFirstChild("Music"),soundService:FindFirstChild("Ambience")
local ducked=10^(-5/20)
check(music.Volume==0.8*ducked and ambience.Volume==0.7*ducked,"a voice line ducks Music and Ambience 5 dB under their bus levels")
first.TimeLength=0.2;first.IsLoaded=true;first.Loaded:Fire()
clock.wait(0.101)
check(waits[#waits]==0.04 and controller.View.Subtitle.MaxVisibleGraphemes==1,"loaded voice sets pacing and only the current generation types")
clock.wait(0.25)
check(controller.View.Subtitle.MaxVisibleGraphemes==5 and ticks==1,"a spoken line types to the end without the typewriter tick")

assets.Audio.Voice_Gao_Farewell="rbxassetid://2"
controller:Receive({action="Dialogue",npc="Gao",node="Farewell",view={}})
local second=assert(controller.Voice)
check(first.Parent==nil and Audio.stats().Voices==1,"new node releases the previous line")
check(music.Volume==0.8*ducked,"the next line holds the duck through the cut")
controller:Close(false)
clock.wait(0.11)
check(second.Parent==nil and controller.Voice==nil and controller.View.Subtitle.MaxVisibleGraphemes==0,"close releases voice and cancels pending text")
check(music.Volume==0.8 and ambience.Volume==0.7,"closing the dialogue lifts the duck back to the bus levels, not unity")
local quiet=assert(Audio.play("Clash",soundService))
check(music.Volume==0.8,"an effect leaves the music at its bus level")
Audio.stop(quiet)
local boss=10^(-4/20)
Audio.bossScore(true)
check(music.Volume==0.8 and ambience.Volume==0.7*boss,"a boss score lowers only the ambience, by 4 dB")
local line=assert(Audio.play(key,soundService,nil,false,1))
check(music.Volume==0.8*ducked and ambience.Volume==0.7*ducked*boss,"a voice line during a boss score stacks both ducks")
Audio.stop(line)
check(music.Volume==0.8 and ambience.Volume==0.7*boss,"the voice duck lifts and the boss duck holds")
Audio.bossScore(false)
check(music.Volume==0.8 and ambience.Volume==0.7,"the boss duck lifts when the score ends")

local unknown=assert(Audio.play(key,soundService,nil,false,1,"ClipLength"))
local long=assert(Audio.play(key,soundService,nil,false,1,"ClipLength"))
local effect=assert(Audio.play("Clash",soundService))
local override=assert(Audio.play("Clash",soundService,nil,false,1,15))
assets.Audio.Bark_Guard_1="rbxassetid://3"
local bark=assert(Audio.play("Bark_Guard_1",soundService))
check(bark.SoundGroup==first.SoundGroup and effect.SoundGroup==soundService:FindFirstChild("Effects")
 and effect.SoundGroup.Volume==1,"barks route to Dialogue and effects route to Effects")
before=#instances
load("SpatialAudio",table.clone(audioEnvironment))
check(#instances==before,"existing sound groups are reused")
bark.Ended:Fire()
check(bark.Parent==nil,"Ended releases a clip before its timeout")
long.TimeLength=32;long.IsLoaded=true;long.Loaded:Fire()
clock.wait(12.1)
check(effect.Parent==nil and override.Parent==soundService,"the default and custom lifetimes are independent")
clock.wait(3)
check(override.Parent==nil,"numeric lifetime releases the sound")
clock.wait(14.8)
check(unknown.Parent==soundService and long.Parent==soundService,"voice survives before the 30-second cap")
clock.wait(0.2)
check(unknown.Parent==nil and long.Parent==soundService,"only the unknown voice expires at the cap")
clock.wait(3)
check(long.Parent==nil and Audio.stats().Voices==0,"loaded long voice expires after clip length plus margin")
check(music.Volume==0.8 and ambience.Volume==0.7,"the duck lifts once the last line expires")

print((if failed==0 then "PASS" else "FAIL").." dialogue voice: "..passed.." passed, "..failed.." failed")
assert(failed==0,"dialogue voice regressions")
