--!nonstrict
-- Studio-only server half of the new-opening check (tools/qa/opening_check.py). Injected for one Play session and never
-- saved; Studio runs on mock persistence, so nothing here reaches saved data. It turns the switch on (the workspace
-- attribute), then follows each player's AsuraOpeningBeat beats and prints flat "[OpeningQA] <player> run<n> key=value"
-- lines (nested JSON garbles in the console). Players are named Player1..n by join order, never by account name.
-- In a two-player StudioTestService run (args { Opening = true }) it ends the test with every line once both are done.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local RS = game:GetService("ReplicatedStorage")
if not RunService:IsStudio() then return end
local Rules = require(RS:WaitForChild("AsurasPath"):WaitForChild("Shared"):WaitForChild("OpeningRules"))
local Services = game:GetService("ServerScriptService"):WaitForChild("AsurasPath"):WaitForChild("Services")
local Characters = require(Services:WaitForChild("CharacterService"))
local Persistence = require(Services:WaitForChild("PersistenceService"))
workspace:SetAttribute(Rules.Attribute, true)
print("[OpeningQA] switch on")

local joined, finished, lines = 0, 0, {}
local okArgs, args = pcall(function() return game:GetService("StudioTestService"):GetTestArgs() end)
local inTest = okArgs and type(args) == "table" and args.Opening == true
local function friendOf(root: BasePart): any
	local best, found = math.huge, nil
	for _, e in Characters.Entities() do
		if e.Kind == "Enemy" and e.Model and e.Model.Name == Rules.FriendName then
			local d = (e.Root.Position - root.Position).Magnitude
			if d < best then best, found = d, e end
		end
	end
	return found
end

local function watch(p: Player)
	joined += 1
	local label, run, free, freeWeapon = "Player" .. joined, 0, nil, nil
	local function out(key: string, value: any)
		local line = string.format("[OpeningQA] %s run%d %s=%s", label, run, key, tostring(value))
		print(line)
		table.insert(lines, line)
	end
	task.spawn(function() -- the player's own numbers whenever no opening is running
		while p.Parent do
			local e = Characters.GetEntity(p.UserId)
			if e and p:GetAttribute("AsuraOpeningBeat") == nil then free, freeWeapon = e.Fighter.MaxHP, e.Fighter.Weapon end
			task.wait(0.25)
		end
	end)
	local started, duelAt, liftFrom, peak, s = 0, 0, 0, -math.huge, nil
	p:GetAttributeChangedSignal("AsuraOpeningBeat"):Connect(function()
		local beat, now = p:GetAttribute("AsuraOpeningBeat"), os.clock()
		local e = Characters.GetEntity(p.UserId)
		if beat == "Cutscene" then
			run += 1; started = now
			s = { minP = math.huge, minF = math.huge, near = math.huge, guarded = true, samples = 0 }
			local f = e and friendOf(e.Root)
			out("free_maxhp", free); out("loan_maxhp", e and e.Fighter.MaxHP); out("loan_weapon", e and e.Fighter.Weapon)
			out("friend", f ~= nil); out("gap", f and math.floor((f.Root.Position - e.Root.Position).Magnitude * 10) / 10)
			out("pos", e and string.format("%.0f,%.0f", e.Root.Position.X, e.Root.Position.Z))
		elseif beat == "Duel" then
			duelAt = now
			out("cutscene_s", string.format("%.1f", now - started))
			task.spawn(function()
				while p:GetAttribute("AsuraOpeningBeat") == "Duel" do
					local me = Characters.GetEntity(p.UserId)
					local f = me and friendOf(me.Root)
					if me and f and s then
						s.samples += 1
						s.minP, s.minF = math.min(s.minP, me.Fighter.ActiveHP), math.min(s.minF, f.Fighter.ActiveHP)
						s.near = math.min(s.near, (f.Root.Position - me.Root.Position).Magnitude)
						s.guarded = s.guarded and me.Fighter.KOProtected and f.Fighter.KOProtected
					end
					task.wait(0.25)
				end
			end)
		elseif beat == "Fall" and s then
			out("duel_s", string.format("%.1f", now - duelAt)); out("min_hp_player", math.floor(s.minP)); out("min_hp_friend", math.floor(s.minF))
			out("nearest", string.format("%.1f", s.near)); out("ko_protected", s.guarded); out("samples", s.samples)
		elseif beat == "Thread" then
			liftFrom, peak = e and e.Root.Position.Y or 0, -math.huge
			task.spawn(function()
				while p:GetAttribute("AsuraOpeningBeat") == "Thread" do
					local me = Characters.GetEntity(p.UserId)
					if me then peak = math.max(peak, me.Root.Position.Y) end
					task.wait(0.1)
				end
			end)
		elseif beat == "Wake" then
			if peak > -math.huge then out("lift", string.format("%.1f", peak - liftFrom)) end
			local at = e and e.Root.Position
			out("wake_off", at and string.format("%.1f", Vector2.new(at.X - Rules.WakeAt.X, at.Z - Rules.WakeAt.Z).Magnitude))
		elseif beat == nil and run > 0 then
			task.wait(0.5)
			local me = Characters.GetEntity(p.UserId)
			local profile = Persistence.Get(p.UserId)
			out("restored_maxhp", me and me.Fighter.MaxHP); out("restored_weapon", me and me.Fighter.Weapon)
			out("restored_ok", me ~= nil and me.Fighter.MaxHP == free and me.Fighter.Weapon == freeWeapon)
			out("friend_gone", me ~= nil and friendOf(me.Root) == nil)
			out("unchanged", p:GetAttribute("AsuraOpeningUnchanged"))
			out("flag", profile and profile.souls.world.story and profile.souls.world.story[Rules.Flag] == true)
			out("total_s", string.format("%.1f", os.clock() - started)); out("done", true)
			finished += 1
		end
	end)
end
for _, p in Players:GetPlayers() do watch(p) end
Players.PlayerAdded:Connect(watch)
if inTest then
	local began = os.clock()
	while finished < 2 and os.clock() - began < 420 do task.wait(1) end
	game:GetService("StudioTestService"):EndTest(table.concat(lines, "\n"))
end
