--!nonstrict
-- Studio-only QA (Combat Systems, 10 Dec 2026): the hit-feel pilot's capture (creator question B3). One client in Play solo
-- swings the Jian at a standing dummy: a light, the heavy and the art, through the real intent path, while a video records.
-- Injected in memory by tools/qa/hit_feel_capture.py; nothing is saved. Logs each contact's server time and the client's
-- whoosh start times (status attribute HitFeelQA_Status: "ready", "done", "error").
-- Evidence type: seeded Studio diagnostic (player and dummy KO-protected, swings pushed as intents).
local Run = game:GetService("RunService")
if not Run:IsStudio() then return end
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local Http = game:GetService("HttpService")
local STS = game:GetService("StudioTestService")

local result = { kind = "Seeded Studio diagnostic: hit-feel pilot capture, one client (Play solo)", swings = {}, events = {}, whooshes = {} }
local function status(text: string) RS:SetAttribute("HitFeelQA_Status", text); print("[HitFeel] " .. text) end
local function untilTrue(fn, seconds: number): boolean
	local deadline = os.clock() + seconds
	repeat if fn() then return true end task.wait(0.25) until os.clock() > deadline
	return false
end
local remote = Instance.new("RemoteEvent")
remote.Name, remote.Parent = "HitFeelQA", RS
remote.OnServerEvent:Connect(function(_, data) result.whooshes, result.hitStop = data.whooshes, data.hitStop end)

local ok, err = xpcall(function()
	assert(untilTrue(function() return workspace:GetAttribute("AsuraReady") and #Players:GetPlayers() == 1 end, 900), "player joined")
	local C = require(SSS:WaitForChild("AsurasPath"):FindFirstChild("CharacterService", true))
	local A = Players:GetPlayers()[1]
	assert(untilTrue(function() return C.GetEntity(A.UserId) ~= nil end, 300), "player entity")
	local me = C.GetEntity(A.UserId)
	C.ForceWeapon(me.Id, "Jian")
	me.Fighter.KOProtected = true
	task.wait(3) -- the spawn settles; the dummy stands where the player already is (a teleport here does not take)
	local look = me.Root.CFrame.LookVector * Vector3.new(1, 0, 1)
	look = if look.Magnitude > 0.1 then look.Unit else Vector3.new(0, 0, -1)
	local site = me.Root.Position
	local ground = site.Y
	local dummyId = C.SpawnEnemy({ Name = "QA_HitFeelDummy", Weapon = "Unarmed",
		CFrame = CFrame.lookAt(site + look * (script:GetAttribute("Gap") or 4.5), site) }) -- Gap: set by the driver at inject (4.5 point-blank, ~6 fighting distance)
	assert(dummyId, "dummy")
	local d = C.GetEntity(dummyId)
	d.Fighter.KOProtected = true
	result.gap = script:GetAttribute("Gap") or 4.5
	result.dummyAt = { d.Root.Position.X, d.Root.Position.Y, d.Root.Position.Z, ground }
	local born = os.clock()
	d.Model.AncestryChanged:Connect(function(_, parent)
		result.dummyGone = result.dummyGone or { t = os.clock() - born, parent = tostring(parent), y = d.Root.Position.Y, trace = debug.traceback() }
	end)
	d.Humanoid.Died:Connect(function() result.dummyDied = os.clock() - born end)
	C.Subscribe(function(event)
		if event.Source == me.Id or event.Target == me.Id or event.Source == dummyId or event.Target == dummyId then
			table.insert(result.events, { kind = event.Kind, at = workspace:GetServerTimeNow(), value = event.Value,
				source = if event.Source == me.Id then "player" else tostring(event.Source), target = if event.Target == dummyId then "dummy" else tostring(event.Target),
				apart = (me.Root.Position - d.Root.Position).Magnitude })
		end
	end)
	task.wait(2)
	status("ready")
	assert(untilTrue(function() return RS:GetAttribute("HitFeelQA_Go") == true end, 900), "driver started")
	for _, step in { { "Light", 1.4 }, { "Light", 1.4 }, { "Heavy", 2.2 }, { "WeaponArt", 3.2 } } do
		me.Fighter.KOProtected = true
		local pushed = C.PushIntent(me.Id, step[1])
		local swing = { action = step[1], pushed = pushed, at = workspace:GetServerTimeNow() }
		table.insert(result.swings, swing)
		task.wait(0.15)
		local f = me.Fighter
		swing.state, swing.move, swing.air = f.State, f.Move and f.Move.Name, me.Omni and me.Omni.Air and me.Omni.Air.Airborne
		swing.apart = (me.Root.Position - d.Root.Position).Magnitude
		task.wait(step[2] - 0.15)
	end
	task.wait(1)
	remote:FireAllClients("Report")
	task.wait(2)
	status("done")
end, debug.traceback)
if not ok then result.error = tostring(err); status("error") end
local encoded = Http:JSONEncode(result)
print("[HitFeel RESULT] " .. encoded)
RS:SetAttribute("HitFeelQA_Result", encoded)
untilTrue(function() return RS:GetAttribute("HitFeelQA_EndNow") == true end, 900)
STS:EndTest(result)
