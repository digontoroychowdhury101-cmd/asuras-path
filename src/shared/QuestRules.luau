--!strict
-- ModuleScript: ReplicatedStorage/AsurasPath/Shared/QuestRules
-- The opening errand, "The Bell With No Tongue" (R&D slice, Dec 2026). Lady Lin offers it, the oath-bound monk of
-- encounter Fo01 keeps watch over a bell on the Bell Terrace road, the Emissary lifts the iron from under the bell,
-- and Master Smith Gao takes its measure. Progress lives in the set-only story flags (souls.world.story), so a death,
-- a rejoin or a repeated packet can never pay twice. Pure: read by DialogueService, DialogueActions, NarrativeWorld
-- and Objectives.
local Quest = {}

export type Stage = "Offer" | "Seek" | "Show" | "Done"
export type LedgerStage = "Ask" | "Accepted" | "Done"
export type Story = { [string]: boolean }

Quest.Flags = table.freeze({ Accepted = "BellQuest", Lifted = "BellQuestOre", Shown = "BellQuestDone", Closed = "BellQuestClosed" })
-- The bell stands twelve strides from the monk's post (Overworld.Encounters Fo01_A at -2540, -1606), on the north
-- shoulder of the opening road between the Monastery Gate and Bell Terrace altars: nine studs off the road's centre
-- line, between the road and the wayside shrine, clear of every part. Y is the terrain surface (raycast, Dec 2026).
Quest.Encounter, Quest.Guard = "Fo01", "Fo01_A"
Quest.Bell = Vector3.new(-2546.3, 86.7, -1616.2)
Quest.Reach = 14 -- studs from the bell at which the lift is honoured (the prompt itself reaches 10)
-- With the monk's own 45 Essence and one ore, the lift pays exactly the Jian's first reinforcement
-- (ProgressionRules: 250 Essence and one Spirit Iron Ore), so the errand ends at Gao's anvil.
Quest.Reward = table.freeze({ Qi = 205, Material = "SpiritIronOre", Count = 1 })
Quest.LiftTitle = "THE BELL"
Quest.LiftText = "Under the bell is dark iron, still warm. Someone paid for it."
-- Dialogue choices that change the errand: the action name, the NPC who may hear it, and the step it takes.
Quest.Actions = table.freeze({
	QuestAccept = table.freeze({ Npc = "Lin", Step = "accept" }),
	QuestShow = table.freeze({ Npc = "Gao", Step = "show" }),
	QuestClose = table.freeze({ Npc = "Lin", Step = "close" }),
	LedgerAccept = table.freeze({ Npc = "Digger", Step = "ledgerAccept" }),
	LedgerBreak = table.freeze({ Npc = "Digger", Step = "ledgerBreak" }),
	LedgerPersuade = table.freeze({ Npc = "FrightenedDigger", Step = "ledgerPersuade" }),
	LedgerRelease = table.freeze({ Npc = "Digger", Step = "ledgerRelease" }),
	LedgerSettle = table.freeze({ Npc = "Digger", Step = "ledgerSettle" }),
})
local MAX = 9007199254740991

-- Expansion M1-06: "The Chapter's ledger", road story with three doors (EX-18..21).
-- Progress lives in souls.world.story (set-only flags); Door 1 reads souls.world.minibosses.GraveRobberCaptain,
-- the camp handover checks ArcaneQi for Door 2, and Door 3 requires the bowl from the opened grave.
local LEDGER_FLAGS = table.freeze({
	Accepted = "LedgerAccepted",
	Bowl = "CarryingRobbedBowl",
	Handover = "LedgerFromDigger",
	Broken = "LedgerBroken",
	Released = "LedgerReleased",
	Settled = "LedgerSettled",
})
local LEDGER_DIGGER = table.freeze({
	Primary = "Gravedigger",
	Standin = "ChapterDigger",
})
local LEDGER_NOTICES = table.freeze({
	Broken = table.freeze({
		Who = "Frostmere townsfolk",
		Text = "The Salt Compact captain fell at Canyon Tomb. The Chapter has his ledger and can mark the graves again.",
	}),
	Released = table.freeze({
		Who = "Frostmere townsfolk",
		Text = "Word reached the well that a Compact digger gave up his book without a blow. The Chapter's vow is loosed at last.",
	}),
	Settled = table.freeze({
		Who = "Frostmere townsfolk",
		Text = "The gravedigger sat up half the night reading the foot of that bronze bowl. Every opened grave in Frostmere has its name again.",
	}),
})
local NOTICE_KEYS: { [string]: string } = {
	Broken = "Broken",
	Released = "Released",
	Settled = "Settled",
	ledgerBreak = "Broken",
	ledgerRelease = "Released",
	ledgerSettle = "Settled",
	LedgerBroken = "Broken",
	LedgerReleased = "Released",
	LedgerSettled = "Settled",
}

local function ledgerStage(story: Story?): LedgerStage
	local s: Story = story or {}
	if s[LEDGER_FLAGS.Broken] or s[LEDGER_FLAGS.Released] or s[LEDGER_FLAGS.Settled] then return "Done" end
	if s[LEDGER_FLAGS.Accepted] then return "Accepted" end
	return "Ask"
end

local function ledgerNode(story: Story?): string
	local stage = ledgerStage(story)
	if stage == "Done" then return "LedgerThanks" end
	return if stage == "Accepted" then "LedgerAccepted" else "LedgerAsk"
end

local function diggerFor(reachable: (string) -> boolean): string
	return if reachable(LEDGER_DIGGER.Primary) then LEDGER_DIGGER.Primary else LEDGER_DIGGER.Standin
end

local function noticeFor(ending: string?): string?
	local key = if type(ending) == "string" then NOTICE_KEYS[ending] else nil
	local entry = if key then (LEDGER_NOTICES :: any)[key] else nil
	return if entry then entry.Text else nil
end

Quest.Ledger = table.freeze({
	Flags = LEDGER_FLAGS,
	Captain = "GraveRobberCaptain",
	Words = 12,
	Digger = LEDGER_DIGGER,
	Notices = LEDGER_NOTICES,
	stage = ledgerStage,
	ledgerNode = ledgerNode,
	diggerFor = diggerFor,
	noticeFor = noticeFor,
})

-- Matches a Quest.Actions.Npc entry against the speaking NPC id. The "Digger" role accepts both the primary
-- gravedigger and the stand-in Chapter digger; Bell actions match their exact NPC id as before.
function Quest.matchesNpc(expected: string, npc: string): boolean
	if expected == "Digger" then
		return npc == LEDGER_DIGGER.Primary or npc == LEDGER_DIGGER.Standin
	end
	return expected == npc
end

function Quest.stage(story: Story?): Stage
	local s: Story = story or {}
	if s[Quest.Flags.Shown] then return "Done" end
	if s[Quest.Flags.Lifted] then return "Show" end
	if s[Quest.Flags.Accepted] then return "Seek" end
	return "Offer"
end

-- Lin's opening node while the six still bind the Emissary (EndingRules stage "Bound"). Nil keeps her greeting.
function Quest.linNode(story: Story?): string?
	local stage = Quest.stage(story)
	if stage == "Offer" then return "BellOffer" end
	if stage == "Seek" then return "BellReminder" end
	if stage == "Done" and not (story or {})[Quest.Flags.Closed] then return "BellDone" end
	return nil
end

-- Gao's opening node: he asks for the iron while the Emissary carries it.
function Quest.gaoNode(story: Story?): string?
	return if Quest.stage(story) == "Show" then "BellOre" else nil
end

-- The Hermit's greeting: he speaks of the bells only once the Emissary has lifted the iron (story.md section 3, stage 3).
function Quest.hermitNode(story: Story?): string
	local stage = Quest.stage(story)
	return if stage == "Show" or stage == "Done" then "GreetingBells" else "Greeting"
end

-- Reveal stage 5 (story.md section 3): once the Emissary has read both the Feast tablet (bowls set for seven) and
-- the Founders' Ledger (seven bells poured), Lin's answer about Shen changes to Q14, voiced as Voice_Lin_ShenLate.
Quest.ShenLateLore = table.freeze({ "Feast", "Founder" })
function Quest.shenNode(lore: { [string]: boolean }?): string
	local read = lore or {}
	for _, id in Quest.ShenLateLore do
		if not read[id] then return "Shen" end
	end
	return "ShenLate"
end

-- Applies one step to a profile record in place (inside Persistence.Transaction). Returns ok and a refusal.
-- The bell and bowl prompts take "lift" and "ledgerBowl". Dialogue choices use Quest.Actions.
function Quest.apply(step: string, p: any): (boolean, string?)
	local world = p.souls.world
	local story: Story = world.story or {}
	world.story = story
	local stage = Quest.stage(story)
	if step == "accept" then
		if stage ~= "Offer" then return false, "You already carry Lady Lin's errand" end
		story[Quest.Flags.Accepted] = true
		return true, nil
	elseif step == "lift" then
		-- Lifting also takes the errand, so a player who finds the bell before speaking to Lin is never shut out.
		if stage ~= "Offer" and stage ~= "Seek" then return false, "The iron is already yours" end
		story[Quest.Flags.Accepted] = true
		story[Quest.Flags.Lifted] = true
		p.qiEssence = math.min(MAX, p.qiEssence + Quest.Reward.Qi)
		local materials = p.inventory.Materials
		materials[Quest.Reward.Material] = math.min(MAX, (materials[Quest.Reward.Material] or 0) + Quest.Reward.Count)
		return true, nil
	elseif step == "show" then
		if stage == "Done" then return false, "Gao already knows the iron's weight" end
		if stage ~= "Show" then return false, "Bring the iron from under the bell" end
		story[Quest.Flags.Shown] = true
		return true, nil
	elseif step == "close" then
		if stage ~= "Done" then return false, "Gao has not seen the iron yet" end
		story[Quest.Flags.Closed] = true
		return true, nil
	elseif step == "ledgerAccept" then
		local lStage = ledgerStage(story)
		if lStage == "Done" then return false, "The Chapter's ledger is already closed." end
		if lStage ~= "Ask" then return false, "You already took the digger's errand." end
		story[LEDGER_FLAGS.Accepted] = true
		return true, nil
	elseif step == "ledgerBowl" then
		local lStage = ledgerStage(story)
		if lStage == "Done" then return false, "The Chapter's ledger is already closed." end
		if lStage ~= "Accepted" then return false, "Speak with a Chapter digger before taking the bowl." end
		if story[LEDGER_FLAGS.Bowl] then return false, "You already carry the robbed bowl." end
		story[LEDGER_FLAGS.Bowl] = true
		return true, nil
	elseif step == "ledgerBreak" then
		local lStage = ledgerStage(story)
		if lStage == "Done" then return false, "The Chapter's ledger is already closed." end
		if lStage ~= "Accepted" then return false, "Speak with the Chapter digger before closing the ledger." end
		local minibosses = world.minibosses or {}
		if minibosses[Quest.Ledger.Captain] ~= true then return false, "The grave-robber captain still holds the ledger." end
		story[LEDGER_FLAGS.Broken] = true
		return true, nil
	elseif step == "ledgerPersuade" then
		local lStage = ledgerStage(story)
		if lStage == "Done" then return false, "The Chapter's ledger is already closed." end
		if lStage ~= "Accepted" then return false, "Speak with a Chapter digger first." end
		if story[LEDGER_FLAGS.Handover] then return false, "The digger already gave you the ledger." end
		local rawQi = if type(p.attributes) == "table" then p.attributes.ArcaneQi else nil
		local qi = if type(rawQi) == "number" and rawQi >= 0 and rawQi <= 99 then math.floor(rawQi) else 0
		if qi < Quest.Ledger.Words then
			return false, string.format("ArcaneQi %d of %d: you cannot make out the name.", qi, Quest.Ledger.Words)
		end
		story[LEDGER_FLAGS.Handover] = true
		return true, nil
	elseif step == "ledgerRelease" then
		local lStage = ledgerStage(story)
		if lStage == "Done" then return false, "The Chapter's ledger is already closed." end
		if lStage ~= "Accepted" then return false, "Speak with the Chapter digger before closing the ledger." end
		if story[LEDGER_FLAGS.Handover] ~= true then return false, "Ask the frightened digger at Canyon Tomb for the ledger." end
		story[LEDGER_FLAGS.Released] = true
		return true, nil
	elseif step == "ledgerSettle" then
		local lStage = ledgerStage(story)
		if lStage == "Done" then return false, "The Chapter's ledger is already closed." end
		if lStage ~= "Accepted" then return false, "Speak with the Chapter digger before closing the ledger." end
		if story[LEDGER_FLAGS.Bowl] ~= true then return false, "Bring the bronze bowl from the opened grave first." end
		story[LEDGER_FLAGS.Settled] = true
		return true, nil
	end
	return false, "Choice unavailable"
end

return table.freeze(Quest)
