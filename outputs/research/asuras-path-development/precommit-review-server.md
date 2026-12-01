# Pre-Commit Review: Server and Shared Luau Changes

Read-only review of uncommitted server and shared Luau changes for double-spend/replay bugs, profile corruption, invariant regressions, nil-safety errors, and client/server protocol mismatches.

## 1. src/server/Services/DialogueService.luau

1. **Medium** — `src/server/Services/DialogueService.luau:101`
   - Line: `busy[id]=true;local ok,why=Actions.step(player,s.NPC,quest,function() return valid(player,s) end);busy[id]=nil`
   - Scenario: `Actions.step` calls `Actions.refresh(player.UserId)` outside its own `pcall` (`src/server/Services/DialogueActions.luau:100`). Because line 101 does not wrap `Actions.step` in `pcall` (unlike `Actions.decide` at line 92, `Actions.run` at line 117, and `Actions.lift` at line 125), any error thrown during `Actions.refresh` skips `busy[id]=nil`. That player remains locked out of `Service.Open`, `lore`, `handle`, and `bell` until they leave the server.
   - Fix: Wrap `Actions.step` in `pcall`, clear `busy[id]=nil` unconditionally, and return if `not (success and ok)`.

2. **Medium** — `src/server/Services/DialogueService.luau:111`
   - Line: `send(player,s);return`
   - Scenario: After the yielding quest transaction at lines 100-103 succeeds, the player can step out of range or get hunted by a foe before line 104 runs. The Heartbeat loop at line 137 clears `sessions[id]=nil` and sends `{action="Close"}`. Execution then reaches line 111 without re-checking `valid(player,s)` and calls `send(player,s)`, re-opening the dialogue UI on the client for a closed session whose future clicks are silently dropped at line 81.
   - Fix: Add `if quest and not valid(player,s) then return end` immediately after the `if quest then ... end` block (before mutating `s.Node` at line 104).

## 2. src/server/Services/DialogueActions.luau

No finding.

## 3. src/shared/DialogueRules.luau

No finding.

## 4. src/shared/QuestRules.luau

No finding.

## 5. src/server/ProfileStore.luau

No finding.

## 6. src/server/ForgeService.luau

1. **Low** — `src/server/ForgeService.luau:108`
   - Line: `m[item]-=count;p.qiEssence+=count*trade.Sell`
   - Scenario: `p.qiEssence` is not bounded at `9007199254740991` (unlike `src/shared/QuestRules.luau:88`). If a player near the integer cap sells items whose payout crosses `9007199254740991`, `ProfileStore.Transaction` rejects the write with the internal schema error `"Invalid Qi or attributes"` instead of capping or returning a clear refusal. The profile is not corrupted because validation refuses the write.
   - Fix: Clamp with `p.qiEssence=math.min(9007199254740991,p.qiEssence+count*trade.Sell)` or assert `p.qiEssence<=9007199254740991-count*trade.Sell`.

## 7. src/server/ShopService.luau

No finding.

## 8. src/shared/NarrativeCatalog.luau

No finding.

## 9. src/server/Services/NarrativeWorld.luau

No finding.

## 10. src/shared/Objectives.luau

No finding.

## 11. src/server/CharacterService.luau

No finding.

## 12. src/server/Services/AIService.luau

No finding.

## 13. src/server/Services/BossAttackService.luau

No finding.

## 14. src/shared/BossEncounterRules.luau

No finding.

## 15. src/shared/ArsenalCatalog.luau

No finding.

## 16. src/shared/PresentationAssets.luau

No finding.

## Summary

| File | Findings | Highest severity |
| --- | ---: | --- |
| `src/server/Services/DialogueService.luau` | 2 | medium |
| `src/server/Services/DialogueActions.luau` | 0 | none |
| `src/shared/DialogueRules.luau` | 0 | none |
| `src/shared/QuestRules.luau` | 0 | none |
| `src/server/ProfileStore.luau` | 0 | none |
| `src/server/ForgeService.luau` | 1 | low |
| `src/server/ShopService.luau` | 0 | none |
| `src/shared/NarrativeCatalog.luau` | 0 | none |
| `src/server/Services/NarrativeWorld.luau` | 0 | none |
| `src/shared/Objectives.luau` | 0 | none |
| `src/server/CharacterService.luau` | 0 | none |
| `src/server/Services/AIService.luau` | 0 | none |
| `src/server/Services/BossAttackService.luau` | 0 | none |
| `src/shared/BossEncounterRules.luau` | 0 | none |
| `src/shared/ArsenalCatalog.luau` | 0 | none |
| `src/shared/PresentationAssets.luau` | 0 | none |
