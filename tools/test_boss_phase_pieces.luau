--!nonstrict
-- The two-phase pieces (Combat 19 Dec, orchestrator GO): unwired, so every live boss keeps today's attack lists and damage.
-- Run from the project root: lune run tools/test_boss_phase_pieces.luau
local World = require("../src/shared/WorldDefinitions")
local passed, failed = 0, 0
local function check(name: string, condition: any, detail: any?)
	if condition then passed += 1 else failed += 1; print("FAIL " .. name .. (if detail ~= nil then " (" .. tostring(detail) .. ")" else "")) end
end
local function snapshot(): string
	local ids = {}
	for id in World.Bosses do table.insert(ids, id) end
	table.sort(ids)
	local lines = {}
	for _, id in ids do
		for i, phase in World.Bosses[id].Phases do
			local moves = {}
			for _, m in phase.Attacks or {} do table.insert(moves, m.Id .. "/" .. m.Kind .. "/" .. tostring(m.Damage) .. "/" .. tostring(m.Windup)) end
			table.insert(lines, id .. ":" .. i .. "=" .. table.concat(moves, ",") .. (if phase.Once then "+once" else ""))
		end
	end
	return table.concat(lines, "\n")
end
-- Today's lists, phase by phase (mainline 19 Dec): Drust and Hester share one list across both phases, Shen has his own.
local TODAY = [[
AzureWyrm:1=Orbit/Leap/34/1.3,AzureTail/Tail/32/1.15,WingSweep/PerilousSweep/24/1.15,DescendingThunder/Leap/16/1.2,StormVanish/Leap/0/1.5,HeavenlyBreathRun/Breath/36/2
GrandmasterShen:1=FlowingJian/PerilousCut/15/0.8,HesitantMoon/PerilousCut/20/1.3,WheelOfHeaven/PerilousCut/16/1.35,PrayerBeads/Barrage/12/1.1,AbbotSweep/PerilousSweep/24/1
GrandmasterShen:2=BloodWave/Shockwave/30/1.1,GuandaoSkyfall/Leap/35/1.5,CrimsonEmbrace/PerilousGrab/40/1.2,RendingArc/PerilousCut/20/0.9,PhantomDrift/PerilousCut/26/1
SlumberingTitan:1=WorldTremor/Shockwave/34/2.15,CryptHand/PerilousGrab/48/2.25,MagmaWake/Ritual/25/2.65
SovereignWu:1=SoulSpears/Barrage/19/1.25,StarlessSingularity/Gravity/18/1.8,BloodflameRitual/Ritual/27/2.5
SovereignWu:2=SoulSpears/Barrage/19/1.25,StarlessSingularity/Gravity/18/1.8,BloodflameRitual/Ritual/27/2.5
TwinSentinels:1=LightningSpear/PerilousThrust/24/0.8,ThunderQuickstep/ShieldCharge/26/1
VenerableBaize:1=MeteorPounce/Leap/32/2.1,FeralClaws/PerilousSweep/23/0.9,RidgeMaw/PerilousGrab/38/1.15
VenerableBaize:2=MeteorPounce/Leap/32/2.1,FeralClaws/PerilousSweep/23/0.9,RidgeMaw/PerilousGrab/38/1.15]]
check("every boss keeps today's attack lists, kinds, damage and windups in every phase", snapshot() == TODAY, "\n" .. snapshot())
check("no live boss has a Once move yet", string.find(snapshot(), "+once", 1, true) == nil)
-- BossRoster.boss takes an own phase-2 list; nil keeps phase 1's (Drust and Hester today).
local fs = require("@lune/fs")
check("BossRoster gives phase 2 its own list when one is passed, else phase 1's", string.find(fs.readFile("src/shared/BossRoster.luau"),
	'phase(2, "Vow Unmade", "Unbound", weapon, hp, unboundMoves or moves, motion)', 1, true) ~= nil)
-- Drust's frost disc guard: MeteorPounce sets no Hold, so his attack lasts until the disc ends (BossAttackService) and no other
-- move of his (RidgeMaw) can land on a live disc (Combat 19 Dec; 32 + 24 + 38 = 94 cannot chain).
for _, m in World.Bosses.VenerableBaize.Phases[1].Attacks do
	if m.Id == "MeteorPounce" then check("MeteorPounce holds Drust until its disc ends (no Hold)", (m :: any).Hold == nil and m.Duration == 2.6) end
end
-- Unblockables under 1.2 s (orchestrator ruling 19 Dec): the 1.2 s floor holds for new phase-2 moves and gap closers; these live
-- moves are grandfathered at today's windups (each meets the 0.8 s floor and can be rolled). Another one, or one of these getting
-- shorter, fails here. Listed in work/orch_v/PHASE2_RULES_2026-12-19.md.
local GRANDFATHERED = {
	FlowingJian = 0.8, AbbotSweep = 1.0, -- Shen, phase 1
	BloodWave = 1.1, RendingArc = 0.9, PhantomDrift = 1.0, -- Shen, phase 2 (Chimera)
	FeralClaws = 0.9, RidgeMaw = 1.15, -- Drust
	AzureTail = 1.15, WingSweep = 1.15, -- Skarn
	LightningSpear = 0.8, -- the Twins (Zhao)
}
local Catalog = require("../src/shared/BossAttackCatalog")
local blockable = { Barrage = true, ShieldCharge = true, Hurl = true } -- CombatRules.applyBossAttack: everything else is unblockable
local found = {}
for _, list in Catalog do
	if type(list) ~= "table" then continue end
	for _, m in list do
		if type(m) == "table" and m.Kind and not blockable[m.Kind] and m.Windup < 1.2 - 1e-9 then found[m.Id] = m.Windup end
	end
end
local extra, shorter = {}, {}
for id, w in found do
	if GRANDFATHERED[id] == nil then table.insert(extra, id .. " " .. w) elseif w < GRANDFATHERED[id] - 1e-9 then table.insert(shorter, id .. " " .. w) end
end
local seen = 0
for _ in found do seen += 1 end
check("the scan sees all ten grandfathered moves in the catalog", seen == 10, seen)
check("no unblockable under 1.2 s beyond the grandfathered list", #extra == 0, table.concat(extra, ", "))
check("no grandfathered unblockable got shorter", #shorter == 0, table.concat(shorter, ", "))
check("every unblockable meets the 0.8 s general floor", (function() for _, w in found do if w < 0.8 - 1e-9 then return false end end return true end)())
print(string.format("boss phase pieces: %d passed, %d failed", passed, failed))
if failed > 0 then error("boss phase pieces regression failed") end
