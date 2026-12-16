# Bloodline rolls: DRAFT, NOT APPROVED

Design, 16 Dec 2026. A reversible core is built behind a switch that is OFF (see the last section); players see nothing. Sources: your 14 Dec interview, the research in `work/interview_research/progression_bloodlines.md`, and Roblox's own paid-random-item pages (checked 16 Dec).

## Your decision first: selling rolls vs "Robux buys looks only"

Two things you said point different ways:
- **13 Dec**, asked about paid weapon unlocks, you typed **"Looks only"**. Our written shop rule (GEN-27) goes further: Robux never buys power, and nothing random is sold. That second part is our rule, not your words.
- **14 Dec**, asked whether bloodline rolls should be earned only or also sold, you typed **"find a cohesive mix of both"**. That is later and about this exact feature.

A bloodline changes how strong you are in the story, even in a tight band. So selling a roll that can land a bloodline needs an exception to our shop rule. Pick one way out:

- **A. Earn the bloodline, buy the look (simplest).** Bloodline rolls are earned by play only. Robux buys bloodline looks directly (aura, crest, eye glow), with no chance involved. The shop rule holds completely. Roblox needs no odds screen and no country check.
- **B. Two rolls (recommended).** The bloodline roll is earned only. A second roll, for your bloodline's *look* (one of several aura and crest variants), uses a token that play earns and Robux also sells: same table and same shown odds either way. This is **our reading** of "mix of both": earned power, buyable looks. Rolls really can be bought, but they never buy power, so "Looks only" holds. It needs an exception to "nothing random is sold", for looks only.
- **C. Sell the bloodline roll itself (closest to your literal words).** Same token, earned or bought, for the bloodline roll. Rare bloodlines stay inside a tight power band and are off in PvP. It needs an exception to the shop rule for bloodlines, and players may still read it as paying for strength.

We recommend B: it gives you sold rolls, as you asked on 14 Dec, while no Robux ever buys strength.

The rest of this sheet works under A, B or C. Where they differ, it says so.

## The first hour

1. The opening ends: the Bell Warden falls and the first chain is cut. The fate thread marks you, and you get your **first roll free**.
2. The roll screen shows every outcome and its odds before you roll, plus your pity count. Your bloodline is revealed with its look and one line of lore.
3. You try its gift on the first enemies on the road. Your character sheet shows the bloodline and the tokens you hold.
4. Your next token comes from your first sovereign kill, usually in hour two.

## How tokens are earned (estimates, not yet counted from the game)

- The first kill of each sovereign soul: 7 tokens (the Twins count as two).
- The first kill of each named underling (Warden, captains, quartermaster): about 4.
- Hidden lore finds: about 1 token per 3 finds.
- Harder replays after the story: 1 per sovereign per replay.

A first playthrough earns about 15 to 20 tokens, plus the free first roll. The Rare pity count is set at 15 so that one playthrough always reaches it.

## Odds (shown before every roll)

| Rarity | Chance | Bloodlines in the table | What it feels like |
|---|---|---|---|
| Common | 70% | 4 | A clear lean: stronger with heavy weapons, or quicker Qi. No active ability. |
| Uncommon | 24% | 3 | The lean plus a quiet passive, such as a short rally after a perfect deflect. |
| Rare | 5% | 2 | Its own active move and its own mark on the body. Other players notice it. |
| Legendary | 1% | 2 | Its own ability, aura and voice line, tied to one sovereign's land. |

The chances total 100%. Inside a rarity, each bloodline is equally likely.

**The power band:** combat keeps every bloodline's total strength close together. Rare ones differ in *kind* (a new move, a new look), not in *size*. All bloodlines are off in PvP and duels.

## Pity count

- The roll screen shows "Rolls since a Rare: 7 of 15". If 14 rolls pass without one, the 15th roll is a Rare or better.
- A Legendary has its own count: guaranteed by roll 80. Under A and B only harder replays reach that, so it stays a chase. Under C, those 80 rolls can be bought with Robux.
- Under A or B, play alone fills the bloodline counts. Under B, the look roll has its own count.

## Countries where Roblox restricts paid chance items

There, the Robux button is hidden and every earned path stays. Under A there is nothing to hide.

## What Roblox requires (checked on its own pages, 16 Dec)

- A token bought with Robux is a paid chance item. Odds must show as percentages totalling 100%, before the token is spent. They go on the roll screen or behind a button labelled "Details" (a bare "i" is not enough).
- A pity count counts as an odds changer, so its effect on the odds must be shown.
- A reward earned with no Robux needs no odds screen, but we show odds anyway so both paths look identical.
- No exemption for cosmetic-only rolls was found, so option B still needs the odds screen and the country check.

## Open questions

1. Which way out: A, B (recommended) or C?
2. In the interview you said "a low chance to start with one". This draft gives everyone a free first roll that always lands a bloodline. Which do you want? Choices: everyone starts with one / most start unmarked.
3. After a reroll, does your old bloodline go, or can you switch back to any bloodline you have rolled? Choices: gone / kept to switch at a shrine.
4. How many unused tokens can you hold? Choices: 3 / 10 / no limit.
5. A Legendary pity count at 80 rolls: keep it, or leave Legendary purely to chance? Choices: keep / pure chance.

## Built so far (OFF, 16 Dec): the orchestrator's pick, not yours

The orchestrator chose route B and "everyone starts with one" while you were away. Both can still change. Nothing is sold, uploaded or switched on. All names and gifts are draft placeholders.

- `src/shared/BloodlineRules.luau`: the tables, the odds shown before a roll (always 100% in total), the roll with both pity counts, earned tokens, the separate look roll and its token, and the switch (`Config.Enabled = false`). Your Q2 is one value, `StartChance` (1.0 now); Q3 is `RerollRule` ("Kept"; no shrine screen yet); Q4 is `MaxTokens` (99 as a storage bound only).
- Saves: a new `bloodline` field. Old saves load with an unrolled record; schema stays v4.
- `src/server/BloodlineService.luau`: decides each roll inside the save, so a client only ever shows a saved result. A repeated request replays it and spends nothing. No remote or screen calls it yet.
- Duels and the Colosseum never see a bloodline; the tilt leaves when a duel starts and returns when it ends.
- `tools/test_bloodline_rules.luau`: odds totals, pity, duplicate requests, the power band (every bloodline 5–7%), duels, old saves.
