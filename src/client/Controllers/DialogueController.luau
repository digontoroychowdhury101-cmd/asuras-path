--!strict
local Players=game:GetService("Players")
local UserInput=game:GetService("UserInputService")
local GuiService=game:GetService("GuiService")
local CollectionService=game:GetService("CollectionService")
local Shared=game:GetService("ReplicatedStorage").AsurasPath
local Audio=require(script.Parent.SpatialAudio)
local View=require(script.Parent.DialogueView)
local Kit=require(script.Parent.HudKit)
local Forge,Layout=require(script.Parent.HudForge),require(script.Parent.HudLayout)
local InputMap=require(Shared.Shared.InputMap)
local Visibility=require(script.Parent.HudVisibility)
local Portrait=require(script.Parent.PortraitCamera)
local CODEX_KEYS: {[Enum.KeyCode]: boolean}={}
for _,name in (InputMap.get("Codex") :: any).Keys do CODEX_KEYS[(Enum.KeyCode :: any)[name]]=true end
local Controller={};Controller.__index=Controller
-- Costume parts ignore spatial queries and can occlude the speaker, so hide the local avatar.
local function hideAvatar(self: any,character: Model?)
 for part,original in self.Hidden or {} do if part.Parent then part.LocalTransparencyModifier=original end end
 self.Hidden=nil
 if not character then return end
 local hidden={}
 for _,d in character:GetDescendants() do if d:IsA("BasePart") then hidden[d]=d.LocalTransparencyModifier;d.LocalTransparencyModifier=1 end end
 self.Hidden=hidden
end
function Controller.new(camera: any,input: any,ui: any,state: any?): any
 local self=setmetatable({Camera=camera,Input=input,UI=ui,Revision=0,Generation=0,Open=false,Links={},ReturnAltar=nil},Controller) :: any
 self.Remote=Shared.Net:WaitForChild("DialogueIntent")
 self.View=View.new(Players.LocalPlayer:WaitForChild("PlayerGui"))
 self.View.Close.Activated:Connect(function() self:Close(true) end)
 self.View.Refocus=function() if UserInput.GamepadEnabled then GuiService.SelectedObject=self.View.Focus or self.View.Buttons[1] or self.View.Close end end
 local slot=Layout.Regions.Codex;local codex=Forge.plate(ui.Gui,"CodexButton","Codex",slot.Size[1],slot.Size[2]);codex.Position=UDim2.new(slot.At[1],slot.Offset[1],slot.At[2],slot.Offset[2]) -- the forged plate, as the vitals and boss bar (20 Dec 2026)
 self.UnplaceCodex=Kit.onViewport(function(v: Vector2) codex.Position=UDim2.new(slot.At[1],slot.Offset[1],slot.At[2],slot.Offset[2]+Layout.columnDrop(v.Y)) end);self.Codex=codex;Visibility.register(codex,"Pointer");local tab=codex:FindFirstChild("KeyTab") :: Frame
 local function caption()
  local key=input:Label("Codex");(tab:FindFirstChild("Key") :: TextLabel).Text=key;tab.Visible=key~="" and key~="—"
  View.hint(self.View,input.Device)
 end
 caption()
 local previousDevice=input.OnDeviceChanged
 input.OnDeviceChanged=function(device: string) if previousDevice then previousDevice(device) end;caption() end
 self.RestoreDevice=function() input.OnDeviceChanged=previousDevice end
 ui.OnSummon=function(altarId: string) self.Remote:FireServer({action="Summon",id=altarId}) end
 ui.OpenCodex=function() if not self.Open then self.Remote:FireServer({action="Codex"}) end end -- Respite menu shortcut
 table.insert(self.Links,codex.Activated:Connect(function() if not input.MenuOpen then self.Remote:FireServer({action="Codex"}) end end))
 table.insert(self.Links,UserInput.InputBegan:Connect(function(key: InputObject,used: boolean)
  if used or UserInput:GetFocusedTextBox() then return end
  if CODEX_KEYS[key.KeyCode] and not input.MenuOpen and Visibility.of(ui).Guidance then self.Remote:FireServer({action="Codex"})
  -- Roblox reserves Escape for its own menu (the event arrives processed), so Backspace is the desktop back key, as in Respite.
  elseif self.Open and (key.KeyCode==Enum.KeyCode.Backspace or key.KeyCode==Enum.KeyCode.Escape or key.KeyCode==Enum.KeyCode.ButtonB) then self:Close(true) end
 end))
 ui.OnDeathShown=function() self:Close(false) end -- KO keeps the same body, so Humanoid.Died can miss it.
 local lastHp: number?=nil
 table.insert(self.Links,game:GetService("RunService").Heartbeat:Connect(function()
  if not self.Open or not state then lastHp=nil;return end
  local own=state:OwnSnapshot();local hp=own and own.ActiveHP
  if type(hp)=="number" and lastHp and hp<lastHp then lastHp=nil;self:Close(false);return end
  lastHp=if type(hp)=="number" then hp else nil
 end))
 local function watch(character: Model) -- one Died link at a time (batch 26: none kept per respawn)
  if self.DiedLink then self.DiedLink:Disconnect();self.DiedLink=nil end
  local humanoid=character:FindFirstChildOfClass("Humanoid")
  if humanoid then self.DiedLink=humanoid.Died:Connect(function() self:Close(false) end) end
 end
 local player=Players.LocalPlayer
 if player.Character then watch(player.Character) end
 table.insert(self.Links,player.CharacterAdded:Connect(function(character: Model) self:Close(false);watch(character) end))
 table.insert(self.Links,player.CharacterRemoving:Connect(function() self:Close(false) end))
 table.insert(self.Links,self.Remote.OnClientEvent:Connect(function(p: any) self:Receive(p) end))
 return self
end
function Controller.Close(self: any,toAltar: boolean?) -- A farewell or Leave returns to Lin's summoning altar.
 Audio.stop(self.Voice);self.Voice=nil
 if self.Portrait then self.Portrait:Destroy();self.Portrait=nil end
 local altar=self.ReturnAltar;self.ReturnAltar=nil
 self.Generation+=1;local wasOpen=self.Open;self.Open=false;self.UI.DialogueOpen=false;self.View.Gui.Enabled=false;self.Camera.DialogueFrame=nil;hideAvatar(self,nil)
 if wasOpen then self.Input:SetMenu(false,"Dialogue");self.Remote:FireServer({action="Close"}) end
 View.clear(self.View);self.View.ForgeWeapon=nil;self.View.ArmorSet=nil
 if wasOpen and toAltar and altar and not self.UI.DeathShown then self.UI:OpenAltar(altar) end
end
function Controller.Frame(self: any,p: any)
 local character=Players.LocalPlayer.Character
 local root=character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
 local original=Portrait.speaker(p.npc,workspace:FindFirstChild("JadeCataclysm"),CollectionService:GetTagged("AsuraNPC"))
 local exclude: {Instance}={workspace.CurrentCamera}
 if character then table.insert(exclude,character) end
 if original then table.insert(exclude,original) end
 local viewer=if root then root.Position else p.point+Vector3.zAxis*8
 local probe=Portrait.probe(exclude)
 local subject=p.point+Vector3.new(0,2,0)
 if p.projection and original and original:IsA("Model") then
  local spirit=original:Clone()
  for _,child in spirit:GetDescendants() do
   if child:IsA("BasePart") then child.Transparency=0.35;child.CanCollide=false;child.CanQuery=false
   elseif child:IsA("ProximityPrompt") or child:IsA("BillboardGui") then child:Destroy() end
  end
  local spot=Portrait.spiritSpot(p.point,viewer,probe)
  spirit.Parent=workspace.CurrentCamera;spirit:PivotTo(CFrame.lookAt(spot,Vector3.new(viewer.X,spot.Y,viewer.Z)))
  self.Portrait=spirit;subject=spot+Vector3.new(0,2,0)
 end
 local speaker=self.Portrait or original
 local head=speaker and speaker:FindFirstChild("Head",true)
 local face=if head and head:IsA("BasePart") then head.Position else subject
 local screen=workspace.CurrentCamera.ViewportSize.Y -- Keep the face between the letterbox and panel.
 local inset=if self.View.Gui.IgnoreGuiInset then 0 else GuiService:GetGuiInset().Y
 self.Camera.DialogueFrame=Portrait.aim(Portrait.choose(subject,viewer,probe),face,if screen>inset then View.faceY(screen,inset) else 0.3)
 hideAvatar(self,character)
end
function Controller.resultTitle(title: unknown): string
 local text=if type(title)=="string" then title else ""
 local length=utf8.len(text) or 0
 return if length>0 and length<=40 then text else "THE INSCRIPTION"
end
function Controller.Receive(self: any,p: any)
 if p.action=="Close" then self:Close(p.reason=="Farewell");return end
 if p.action=="Result" then self.UI:ShowBanner(Controller.resultTitle(p.title),tostring(p.message),2);return end
 if p.action=="Refused" then self.UI:ShowToast(tostring(p.message));return end
 if not p.view or self.UI.DeathShown then return end
 if self.UI.Altar.Visible then self.UI:CloseAltar() end
 if self.Portrait then self.Portrait:Destroy();self.Portrait=nil end -- a replacement conversation
 self.Generation+=1;local generation=self.Generation
 Audio.stop(self.Voice);self.Voice=nil
 if not self.Open then self.Input:SetMenu(true,"Dialogue") end
 self.Open=true;self.UI.DialogueOpen=true;self.View.Gui.Enabled=true
 if p.action=="Dialogue" then
  self.Revision=p.revision;self.ReturnAltar=p.altar
  View.render(self.View,p,function(packet: any) packet.revision=self.Revision;self.Remote:FireServer(packet) end)
  self:Frame(p)
  self.Voice=Audio.playDialogue(p.npc,p.node)
 else self.ReturnAltar=nil;self.Camera.DialogueFrame=nil;hideAvatar(self,nil);View.codex(self.View,p.view,p.id) end
 local voice: Sound?=self.Voice
 if voice then voice.Destroying:Once(function() if self.Voice==voice then self.Voice=nil end end) end
 self.View.Subtitle.MaxVisibleGraphemes=0
 local count=utf8.len(self.View.Subtitle.ContentText) or #self.View.Subtitle.Text
 task.spawn(function()
  if voice and voice.TimeLength<=0 and count>0 then task.wait(0.1) end
  for i=1,count do
   if generation~=self.Generation then return end
   self.View.Subtitle.MaxVisibleGraphemes=i
   local speaking=voice~=nil and voice.Parent~=nil and voice.IsPlaying
   if i%4==0 and not speaking then Kit.cue(Kit.Sounds.Tick,0.08,0.8) end -- the tick stands in for a voice, so a spoken line types without it
   task.wait(Audio.characterDelay(if speaking and voice then voice.TimeLength else 0,count))
  end
 end)
 self.View.Refocus()
end
function Controller.Destroy(self: any)
 self:Close(false);if self.DiedLink then self.DiedLink:Disconnect() end;for _,c in self.Links do c:Disconnect() end;self.RestoreDevice();self.UI.OnSummon=nil;self.UI.OpenCodex=nil;self.UnplaceCodex();self.Codex:Destroy();self.View.Gui:Destroy()
end
return Controller
