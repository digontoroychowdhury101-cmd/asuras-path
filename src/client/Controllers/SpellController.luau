--!strict
local ContextActionService=game:GetService("ContextActionService")
local UserInputService=game:GetService("UserInputService")
local Workspace=game:GetService("Workspace")
local Shared=game:GetService("ReplicatedStorage"):WaitForChild("AsurasPath")
local simFolder=Shared:WaitForChild("Simulation")
local Spells=require(simFolder:WaitForChild("SpellSchema") :: ModuleScript)
local InputMap=require(Shared:WaitForChild("Shared"):WaitForChild("InputMap") :: ModuleScript)
local Hud=require(script.Parent.SpellHud)
local Bar=require(script.Parent.ActionBar) -- the desktop hotbar's two spell slots
local Visibility=require(script.Parent.HudVisibility)
local Panel=require(script.Parent.ArsenalPanel)
local Vfx=require(script.Parent.SpellVfx)
local Showcase=require(script.Parent.SkillShowcase)
local Controller={}
Controller.__index=Controller
export type SpellController=typeof(setmetatable({} :: {State: any,Ui: any,Remote: RemoteEvent,Slots: {string},Cooldowns: {[string]: number},
 View: Hud.View,Panel: Panel.View,Showcase: Showcase.Showcase,Connections: {RBXScriptConnection},Unsubscribe: ()->()},Controller))
-- Spell and Arsenal inputs come from the shared InputMap (keyboard and gamepad alike).
local function keys(command: string): {Enum.KeyCode}
 local binding=InputMap.get(command);local list: {Enum.KeyCode}={}
 if binding then for _,field in {binding.Keys,binding.Pad} do for _,name in field do table.insert(list,(Enum.KeyCode :: any)[name]) end end end
 return list
end
function Controller.Cast(self: SpellController,slot: number)
 if self.Ui.Input.MenuOpen or UserInputService:GetFocusedTextBox() or self.Panel.Root.Visible or self.Ui.Altar.Visible or self.Ui.PrologueActive then return end
 local snapshot=self.State:OwnSnapshot();local id=self.Slots[slot];local s=if id then Spells.get(id) else nil
 if not snapshot or snapshot.State~="Idle" or not s then return end
 if (self.Cooldowns[id] or 0)>Workspace:GetServerTimeNow() then return end
 if snapshot.Qi<s.QiCost then self.Ui:ShowToast("Not enough Qi");return end
 self.Remote:FireServer({action="Cast",slot=slot});Bar.cast(slot)
end
function Controller.new(state: any,ui: any,net: Instance,camera: any?): SpellController
 local remote=net:WaitForChild("ArsenalIntent") :: RemoteEvent
 local self: any=setmetatable({State=state,Ui=ui,Remote=remote,Slots={"ThunderclapPalm","GaleStep"},Cooldowns={},Connections={}},Controller)
 local function toggle()
  if ui.Input.MenuOpen and not Panel.isOpen(self.Panel) then return end
  if Panel.isOpen(self.Panel) then Panel.close(self.Panel) else Panel.open(self.Panel);remote:FireServer({action="State"}) end
 end
 self.Panel=Panel.new(ui.Gui,function(packet: any) remote:FireServer(packet) end,function(command: string) return ui.Input:Label(command) end)
 self.View=Hud.new(ui.Gui,function(slot: number) self:Cast(slot) end,toggle)
 table.insert(self.Connections,self.Panel.Root:GetPropertyChangedSignal("Visible"):Connect(function()
  if self.Panel.Root.Visible then ui:CloseAltar() end
  ui.Input:SetMenu(self.Panel.Root.Visible, "Arsenal")
 end))
 table.insert(self.Connections,remote.OnClientEvent:Connect(function(packet: any)
  if type(packet)~="table" then return end
  if packet.action=="State" then
   self.Slots=packet.inventory.spellSlots;self.Cooldowns=packet.cooldowns or {};Panel.update(self.Panel,packet.inventory)
   -- A claimed cache stops offering itself, on this client only; the server still refuses a second claim.
   self.Claimed=packet.inventory.caches or {}
   local caches=workspace:FindFirstChild("WorldDiscoveryCaches")
   for id,claimed in self.Claimed do
    local chest=caches and caches:FindFirstChild(id)
    local prompt=chest and chest:FindFirstChildOfClass("ProximityPrompt")
    if prompt and claimed then prompt.Enabled=false end
   end
   if packet.open and not Panel.isOpen(self.Panel) then Panel.open(self.Panel) end
  elseif packet.action=="Cooldown" then self.Cooldowns[packet.id]=packet.untilTime
  elseif packet.action=="Result" and not packet.ok then ui:ShowToast(packet.message) end
 end))
 -- Chests stream in and out; a claimed one that streams back in must stay quiet.
 task.spawn(function()
  local caches=workspace:WaitForChild("WorldDiscoveryCaches",30)
  if not caches then return end
  table.insert(self.Connections,caches.ChildAdded:Connect(function(chest: Instance)
   local prompt=chest:FindFirstChildOfClass("ProximityPrompt")
   if prompt and self.Claimed and self.Claimed[chest.Name] then prompt.Enabled=false end
  end))
 end)
 -- Showcase sorceries (Supernova, Blazing Sun) take their own cues; everything else keeps SpellVfx.
 self.Showcase=Showcase.new(state,camera)
 self.Unsubscribe=state:OnCue(function(cue: any) if not Showcase.cue(self.Showcase,cue) then Vfx.cue(cue,state) end end)
 local function action(name: string,inputState: Enum.UserInputState,_input: InputObject): Enum.ContextActionResult
  if UserInputService:GetFocusedTextBox() or (self.Panel.Root.Visible and name~="QiArsenal") then return Enum.ContextActionResult.Pass end
  if inputState==Enum.UserInputState.Begin then
   if name=="QiArsenal" then toggle() else self:Cast(if name=="QiSpellOne" then 1 else 2) end
  end
  return Enum.ContextActionResult.Sink
 end
 ContextActionService:BindActionAtPriority("QiSpellOne",action,false,Enum.ContextActionPriority.High.Value+1,table.unpack(keys("SpellOne")))
 ContextActionService:BindActionAtPriority("QiSpellTwo",action,false,Enum.ContextActionPriority.High.Value+1,table.unpack(keys("SpellTwo")))
 ContextActionService:BindAction("QiArsenal",action,false,table.unpack(keys("Arsenal")))
 table.insert(self.Connections,Workspace:GetAttributeChangedSignal("AsuraReady"):Connect(function()
  if Workspace:GetAttribute("AsuraReady") then remote:FireServer({action="State"}) end
 end))
 if Workspace:GetAttribute("AsuraReady") then remote:FireServer({action="State"}) end
 return self
end
function Controller.Step(self: SpellController)
 local snapshot=self.State:OwnSnapshot()
 local input=self.Ui.Input
 Hud.update(self.View,self.Slots,self.Cooldowns,Workspace:GetServerTimeNow(),if snapshot then snapshot.Qi else 0,input.Device=="Touch",
  {input:Label("SpellOne"),input:Label("SpellTwo"),input:Label("Arsenal")})
 Bar.spells(self.Slots,self.Cooldowns,Workspace:GetServerTimeNow(),if snapshot then snapshot.Qi else 0)
 self.View.Root.Visible=Visibility.of(self.Ui).Combat
end
function Controller.Destroy(self: SpellController)
 for _,c in self.Connections do c:Disconnect() end;self.Unsubscribe()
 for _,name in {"QiSpellOne","QiSpellTwo","QiArsenal"} do ContextActionService:UnbindAction(name) end
 self.View.Root:Destroy();self.Panel.Root:Destroy();Vfx.destroy();Showcase.destroy(self.Showcase)
end
return Controller
