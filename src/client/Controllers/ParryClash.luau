--!strict
-- ModuleScript: StarterPlayer/StarterPlayerScripts/AsurasPath/Controllers/ParryClash
-- The player's sword and Anselm's glaive really meet in a perfect parry: this finds the moment, drives the two bodies through it (BladeMeet) and lets the clash,
-- the light and the sparks out of the one point where they touch, in the same picture. The button's own time and the announced blow say here, as the rule does on the server,
-- that it is a parry; the server's word then throws the blades apart, or lets the blow through. Only this player's own parry with the sword for now: every other one
-- keeps today's look, and so does one too far off to touch.
-- Off until it has been filmed and rated: the Workspace attribute AsuraBladesMeet = true turns it on, together with AsuraTrueMoment or AsuraAnselmStrings (Combat's):
-- only then does his warning name the tick that counts, and without it nothing here guesses.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local Shared = game:GetService("ReplicatedStorage").AsurasPath
local Rigs = require(Shared.Shared.BossRigs)
local Comfort = require(Shared.Shared.EffectsPreference) :: any
local Weapons = require(Shared.Simulation.WeaponSchema) :: any
local Tempo = require(Shared.Simulation.Tempo)
local Rules = require(Shared.Simulation.CombatRules) :: any
local Schema = require(Shared.Simulation.MoveSchema) :: any
local Posture = (require(Shared.Shared.CombatSettings) :: any).Posture
local ActorPose = require(script.Parent.ActorPose)
local Audio = require(script.Parent.SpatialAudio)
local Meet = require(script.Parent.BladeMeet)
local Hits = require(script.Parent.HitLooks)
local Smear = require(script.Parent.BladeSmear)

local Clash = {}
-- Where the steel of his polearm begins and ends, a point down its wood, and the middle of his head, in his rest pose at scale 1 (tools/qa/parry_gap.py). A new body with other hands needs only its own line here.
local STEEL: { [string]: { Vector3 } } = {
	AsuraBoss_GrandmasterShen_P1 = { Vector3.new(0.354, -1.563, -1.495), Vector3.new(-0.390, -2.137, -3.620), Vector3.new(0.874, -0.461, -0.486), Vector3.new(-0.1, 2.15, -0.25) },
	AsuraBoss_GrandmasterShen_P1_V1 = { Vector3.new(0.403, -1.584, -1.500), Vector3.new(-0.408, -2.156, -3.601), Vector3.new(0.891, -0.461, -0.497), Vector3.new(-0.11, 2.1, -0.12) }, -- his new first body: the straight shaft, his new head
	AsuraBoss_GrandmasterShen_P2 = { Vector3.new(0.540, -1.432, -1.490), Vector3.new(-0.575, -1.896, -3.421), Vector3.new(1.048, -0.454, -0.406), Vector3.new(-0.1, 2.15, -0.25) }, -- his own bent glaive, not the first form's
}
local UPPER = { "Waist", "Neck", "RightShoulder", "RightElbow", "RightWrist", "LeftShoulder", "LeftElbow", "LeftWrist" }
local HEARS = 0.4 -- seconds after his blow in which the server's word on it still comes
local NEAR = 14 -- studs: from here on his blow is remembered
local GUARDS = { Deflecting = true, Blocking = true }
local STRUCK = { Hit = true, CounterHit = true, Armored = true, Block = true, BleedProc = true, Deathblow = true, KO = true } -- his blow landed after all
local FREE = { Idle = true, Deflecting = true, Blocking = true, Blockstun = true }

type Foe = Meet.Foe & { Actor: Model, Skin: Model, Scaled: number, Skull: Vector3, Due: number? }
local foes: { [Model]: Foe } = {}
local own: (Meet.Own & { Model: Model, Scaled: number })? = nil
local rise: Meet.Rise? = nil
local live: { Clash: Meet.Clash, Foe: Foe, Verdict: boolean, Loud: boolean, Body: any }? = nil
local pressed, ready, warm = 0, false, false
local chain, window, pressedLast = 0, 0.1, 0 -- quick presses narrow the server's window (CombatRules.tryDeflect): the forecast narrows with it
local shown: { [Model]: number } = {}
local unseen: Model? = nil -- this foe's blow was parried and no meeting showed it

local function hinge(motor: any): Meet.Joint?
	if motor and motor:IsA("Motor6D") then return { Motor = motor, C0 = motor.C0, C1 = motor.C1 } end
	if motor and motor:IsA("AnimationConstraint") and motor.Attachment0 and motor.Attachment1 then return { Motor = motor, C0 = motor.Attachment0.CFrame, C1 = motor.Attachment1.CFrame } end
	return nil
end
-- The body's joint of that name. It hangs in a limb, one step down: a boss's skin has bones of the same names further in.
local function joint(model: Instance, name: string): Meet.Joint?
	for _, limb in model:GetChildren() do
		local found = hinge(limb:FindFirstChild(name))
		if found then return found end
	end
	return nil
end
local function whole(parts: { any }, count: number): boolean
	for n = 1, count do if not parts[n] then return false end end
	return true
end

local function foeOf(skin: Model): Foe?
	local actor, template = skin.Parent, skin:GetAttribute("Template")
	local steel = if type(template) == "string" then STEEL[template] else nil
	local def = steel and (Rigs.ByTemplate :: any)[template]
	if not steel or not def or not def.Grip or not actor or not actor:IsA("Model") then return nil end
	local place: Vector3? = nil
	for _, helper in def.Helpers do if helper.Bone == def.Grip.Weapon then place = helper.At end end
	local root, weapon, upper = actor:FindFirstChild("HumanoidRootPart"), actor:FindFirstChild(def.Grip.Weapon), {}
	for n, name in UPPER do upper[n] = joint(actor, name) :: any end
	local hips, held = joint(actor, "Root"), weapon and hinge(weapon:FindFirstChild(def.Grip.Weapon))
	if not place or not root or not hips or not held or not whole(upper, #UPPER) then return nil end
	local scale, rest = actor:GetScale(), Rigs.rest(actor, def)
	if not rest.RightHand or not rest.LeftHand or not rest.Head then return nil end
	local line = table.create(#def.Grip.Line)
	for n, at in def.Grip.Line do line[n] = (at - place) * scale end
	return { Actor = actor, Skin = skin, Scaled = scale, Skull = rest.Head:PointToObjectSpace(steel[4] * scale), RightPalm = rest.RightHand:PointToObjectSpace(def.Grip.Right * scale), LeftPalm = rest.LeftHand:PointToObjectSpace(def.Grip.Left * scale),
		Seat = function(held: CFrame, palm: Vector3): CFrame return Rigs.seat(held, line, palm) end, Root = root, Hips = hips, Waist = upper[1], Neck = upper[2], Weapon = held, Upper = upper, Foot = (steel[1] - place) * scale, Tip = (steel[2] - place) * scale, Haft = (steel[3] - place) * scale, Scale = scale, Past = {} }
end
local function ownOf(model: Model): any
	local root = model:FindFirstChild("HumanoidRootPart")
	local list = {}
	for n, name in { "Root", "Waist", "RightShoulder", "RightElbow", "RightWrist", "LeftShoulder", "LeftElbow", "LeftWrist" } do list[n] = joint(model, name) :: any end
	if not root or not whole(list, 8) then return nil end
	return { Model = model, Scaled = model:GetScale(), Root = root, Hips = list[1], Waist = list[2], Neck = joint(model, "Neck"), Left = { list[6], list[7], list[8] }, Shoulder = list[3], Elbow = list[4], Wrist = list[5], Scale = model:GetScale() }
end

local SOUNDS = { "ClashSwordGlaive1", "ClashSwordGlaive2", "ClashSwordGlaive3" } -- the sword's bright edge over the glaive's weight; not uploaded yet: until then today's two
local heard = 0
local function sound(at: Vector3)
	heard = heard % #SOUNDS + 1
	if Audio.at(SOUNDS[heard], at, 1) then return end
	if not Audio.at("Deflect", at, 0.85) then Audio.at("Clash", at, 0.85) end
	Audio.at("ParryBass", at, 0.65)
end

local function touch(entry: any, camera: any, context: any)
	local clash = entry.Clash
	local slide = (Vector3.new(0, 0.45, 0) - clash.Way).Unit -- on along his blow, and up off the edge
	Smear.clash(clash.Point)
	-- the fire of a true meeting; no switch of its own: it is only seen where these two blades meet. Its lamps are told where his head is: bowed into a cut it is up to 4 studs nearer.
	;(Hits :: any).parry(context, clash.Point, entry.Foe.Root.Position - (own :: any).Root.Position, slide, Meet.face(entry.Foe, entry.Foe.Skull))
	sound(clash.Point)
	camera:Impulse(-clash.Way, 0.45, 1.6)
end

local function ends(entry: any)
	ActorPose.push(entry.Foe.Actor, nil)
	if entry.Body then entry.Body:Destroy() end
	live = nil
end

-- The server's word on a blow between the two. True when the meeting has shown this parry already, so nobody draws, sounds or shakes it a second time.
-- For an own parry in which the blades did not meet, also the middle of the sword: no spark hangs in the air where nothing touches.
function Clash.told(kind: string, source: Model?, target: Model?): (boolean, Vector3?)
	local entry, mine = live, own
	if not mine then return false end
	if entry and kind == "DeflectSpark" and source == mine.Model and target == entry.Foe.Actor then
		entry.Verdict = true
		chain, pressedLast = 0, 0 -- a parry clears the chain, as in the rule
		shown[entry.Foe.Actor] = os.clock()
		return true
	end
	local clash = entry and entry.Clash
	if entry and clash and STRUCK[kind] and target == mine.Model and source == entry.Foe.Actor and not entry.Verdict and not clash.Freed then
		local now = Workspace:GetServerTimeNow()
		if not clash.Thrown or now - clash.Thrown < 0.2 then
			clash.Freed = now -- foretold wrongly: his glaive goes on through, and nothing is left that says parry
		end
	end
	local foe = target and foes[target]
	if kind == "DeflectSpark" and source == mine.Model and foe and foe.Due and Workspace:GetServerTimeNow() <= foe.Due + HEARS then
		unseen = target
		local hilt, tip = Meet.sword(mine)
		return false, hilt:Lerp(tip, 0.5)
	end
	return false
end
-- Whether his blow is held or thrown by the player's blade just now: a blade that was stopped draws no swing through the player (for WeaponTrails).
function Clash.meets(actor: Model): boolean
	return live ~= nil and live.Foe.Actor == actor and not live.Clash.Freed or Clash.showing(actor)
end
-- Whether his being thrown is drawn here just now (CombatFeedback's reel would throw his arm a second way).
function Clash.showing(actor: Model): boolean
	local at = shown[actor]
	return at ~= nil and os.clock() - at < 0.5
end

local function write(j: Meet.Joint, value: CFrame)
	j.Motor.Transform = value
	if live and (j == live.Foe.Weapon or table.find(live.Foe.Upper, j)) then return end -- his body is written after this and has to read it as his clip's
	ActorPose.noteWrite(j.Motor, value)
end

-- When his announced blow meets the player (server time), if it is one of his weapon's that can be parried, and whether it is a heavy one. The moment is the
-- server's own (AIService, Telegraph.moment), and his clip and the glint are timed by the same one, so what is seen is what is judged.
-- shortcut: the spinning cut (Art) keeps the old look; let it meet when his new strings are in.
local HELD = Weapons.get("Guandao")
local function lands(foe: Foe): (number?, boolean)
	if Workspace:GetAttribute("AsuraTrueMoment") ~= true and Workspace:GetAttribute("AsuraAnselmStrings") ~= true then return nil, false end
	if foe.Actor:GetAttribute("AsuraBossPhase") == 2 then return nil, false end -- his second form still fights by today's mind, whose warning names a moment before the tick that counts. Gone when it has its own (step two)
	local told = foe.Actor:GetAttribute("AsuraTelegraph")
	if type(told) ~= "string" then return nil, false end
	local class, id, text = string.match(told, "^(%a+)|([^|]*)|([%d%.]+)$")
	if not class or class == "Perilous" or id == "Guandao_Art" then return nil, false end
	local move = Weapons.findMove(HELD, id)
	return if move then tonumber(text) else nil, move ~= nil and move.Kind == "Heavy"
end

-- Whether the server will call this press a parry of the blow that counts at `moment`: its own rule, on its own tick for the press, with press and blow each
-- moved apart by SURE the worse way. A doubtful one shows no meeting: the server's word still brings its light and sound, and a parry shown and then denied is a lie.
-- The button must be down before the blow counts: later, it depends on the way to the server (ticket 1016, 26 Dec 2026: 4 ms after it, some counted and some not).
-- With no delay at all that already begins 14 ms before it (film 841), and over a slow line earlier too: the server waits GRACE at most (CharacterService.GRACE_CAP;
-- tools/test_parry_forecast.luau fails when the two part).
local SURE, GRACE = 0.002, 0.1
local function sure(pressedAt: number, moment: number, quick: number, span: number, ping: number): boolean
	local function timed(press: number, blow: number): boolean
		return Rules.isDeflectTimed({ State = "Deflecting", DeflectChain = quick, DeflectWindow = span, DeflectPressedAt = Tempo.snapTime(press) }, blow)
	end
	return pressedAt + SURE + (if ping < 0.02 then 0.014 else math.max(ping / 2 + Tempo.TickSeconds - GRACE, 0)) <= moment and timed(pressedAt - SURE, moment + SURE) and timed(pressedAt + SURE, moment - SURE)
end

local function meeting(clash: Meet.Clash, foe: Foe): any
	local body = ActorPose.attach(foe.Actor, foe.Root, false)
	if body then body:SetClipFeet(true); body:Land(0) end -- a boss has no pose writer of his own (FighterAnimations): this one is his while they meet; his feet are down at once
	return { Clash = clash, Foe = foe, Verdict = false, Loud = clash.Alone == true, Body = body } -- alone: the old light and sound are out already
end

-- After every other writer of joints (Bootstrap's PreSimulation, behind BossGrip), before physics places the limbs.
local last = 0
function Clash.step(state: any, camera: any, context: any)
	local clock = os.clock()
	local dt = math.min(clock - last, 0.05)
	last = clock
	if Workspace:GetAttribute("AsuraBladesMeet") ~= true then
		if live then ends(live) end
		return
	end
	local me = state:Own()
	local snapshot = me and me.Snapshot
	if not me or not me.Root or not snapshot or snapshot.Weapon ~= "Jian" then
		if live then ends(live) end
		own = nil
		return
	end
	if not own or own.Model ~= me.Model or own.Scaled ~= me.Model:GetScale() or not own.Wrist.Motor.Parent then own = ownOf(me.Model) end
	local mine, now = own, Workspace:GetServerTimeNow()
	if not mine then return end
	if not warm then
		warm = true
		Audio.preload(SOUNDS); Audio.preload({ "Deflect", "Clash", "ParryBass" }) -- a cold clip comes up to 0.9 s late
		local fetch = (Hits :: any).ready -- the fire's pictures too: a first parry without them shows only the old sparks
		if fetch then fetch() end
	end
	if state.Pressed ~= pressed then
		pressed, ready = state.Pressed or 0, state.GuardPredicted == true
		chain = if pressed - pressedLast <= Posture.DeflectSpamLockout + Tempo.TickSeconds then chain + 1 else 0 -- a tick more: the server counts whole ones
		pressedLast = pressed
		window = math.max(Posture.DeflectChainFloor, Schema.headDeflectWindow(snapshot.Injuries.Head) * (1 - Posture.DeflectSpamDecay) ^ chain)
	end
	local comes: Foe?, when = nil, 0 -- the blow this press parries, while it is still on its way
	local guarded = GUARDS[snapshot.State] == true or ready and FREE[snapshot.State] == true -- a press just before he was stunned parries nothing
	if not live or live.Clash.Next and now >= live.Clash.Next - 0.3 then -- the next blow of a string is parried like the first: by then his body is his clip's again
		for actor, foe in foes do if not actor.Parent or foe.Scaled ~= actor:GetScale() or not foe.Weapon.Motor.Parent then foes[actor] = nil end end
		for _, skin in CollectionService:GetTagged("AsuraSkinnedBoss") do
			local actor = skin.Parent
			if not skin:IsA("Model") or skin.Name == "AsuraBossSkinStaged" or not actor then continue end
			local foe: Foe? = foes[actor :: Model]
			if not foe or foe.Skin ~= skin then foe = foeOf(skin) end -- another body has another weapon
			if not foe then continue end
			foes[actor :: Model] = foe
			local contact: number?, heavy = nil, false
			if (foe.Root.Position - me.Root.Position).Magnitude < NEAR * foe.Scale then contact, heavy = lands(foe) end
			if contact and now >= contact - 0.3 and now <= contact + HEARS then foe.Due = contact end
			if not foe.Due or now > foe.Due + HEARS then
				table.clear(foe.Past)
				continue
			end
			Meet.remember(foe, now)
			if unseen == actor then
				local clash = Meet.turn(mine, foe, now)
				if clash then
					if live then ends(live) end
					live = meeting(clash, foe)
					break
				end
			end
			if not contact or now < contact - 0.3 or now > contact + Meet.LATE or not guarded or not sure(now - (clock - pressed), contact, chain, window, Players.LocalPlayer:GetNetworkPing()) then continue end
			if now < contact then comes, when = foe, contact end
			local clash = Meet.begin(mine, foe, now, contact, (Workspace.CurrentCamera :: Camera).CFrame.Position, heavy)
			if clash then
				if live then ends(live) end
				live = meeting(clash, foe)
				break
			end
		end
	end
	unseen = nil
	local entry = live
	if entry then rise = nil
	elseif comes or rise then -- the sword comes up to meet it
		rise = rise or { Share = 0 }
		if not Meet.rise(rise :: Meet.Rise, mine, comes, now, now - (clock - pressed), when, (Workspace.CurrentCamera :: Camera).CFrame.Position, comes ~= nil, dt, write) then rise = nil end
	end
	if not entry then return end
	local clash, foe = entry.Clash, entry.Foe
	if not foe.Actor.Parent or not foe.Weapon.Motor.Parent or clock - pressed > 2 then return ends(entry) end
	local busy = state.Predicted ~= nil or not FREE[snapshot.State] -- he does something else already: a long lock lets him go at once
	local hold = if busy then math.min(clash.Weight.Hold, 0.1) else clash.Weight.Hold
	if not clash.Thrown and not clash.Freed and now - clash.Began >= (if entry.Verdict then hold else math.max(Meet.WAIT, hold)) then
		clash.Thrown = now
		camera:Impulse(clash.Way, 0.2)
	end
	if clash.Thrown and not clash.Next then -- a string goes on although this blow was parried
		local after = lands(foe)
		if after and after > clash.Began + 0.25 then clash.Next = after end
	end
	local goes = Meet.draw(clash, mine, foe, now, busy, write, function(by: Vector3, hips: CFrame?, share: number?)
		if not entry.Body then return end
		ActorPose.push(foe.Actor, by, hips, share)
		entry.Body:SetFeet(not clash.Freed and not (clash.Thrown and now - clash.Thrown > Meet.ENDS - 0.1)) -- they are his clip's again within 0.08 s
		entry.Body:Apply(dt, clock)
	end, function(by: Vector3)
		local v = mine.Root.AssemblyLinearVelocity
		local still = if Comfort.reducedMotion() then 0 else 1 - math.clamp((math.sqrt(v.X * v.X + v.Z * v.Z) - 2) / 6, 0, 1) -- in a run the legs are the run's
		ActorPose.push(mine.Model, if by == Vector3.zero then nil else by * still, nil, nil, true) -- drawn with his next picture (FighterAnimations), and his feet step after it
	end)
	if not entry.Loud then
		entry.Loud = true
		touch(entry, camera, context)
	end
	if not goes then ends(entry) end
end

return Clash
