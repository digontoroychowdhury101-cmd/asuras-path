--!strict
-- ModuleScript: ReplicatedStorage/AsurasPath/Shared/QuestRules
-- The opening errand, "The Bell With No Tongue" (R&D slice, Dec 2026). Lady Lin offers it, the oath-bound monk of
-- encounter Fo01 keeps watch over a bell on the Bell Terrace road, the Emissary lifts the iron from under the bell,
-- and Master Smith Gao takes its measure. Progress lives in the set-only story flags (souls.world.story), so a death,
-- a rejoin or a repeated packet can never pay twice. Pure: read by DialogueService, DialogueActions, NarrativeWorld
-- and Objectives.
local Quest = {}

export type Stage = "Offer" | "Seek" | "Show" | "Done"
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
})
local MAX = 9007199254740991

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
-- "lift" comes from the bell's prompt; the rest come from dialogue choices (Quest.Actions).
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
	end
	return false, "Choice unavailable"
end

return table.freeze(Quest)
