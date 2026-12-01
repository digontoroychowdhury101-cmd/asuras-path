# Card R3: currency, smithing and trade

Scope: read-only research on the repo at branch `ux/onboarding-overhaul`. Nothing in `src/` was changed. Line numbers are from the working tree on 2026-12-01. Anything marked "inference" is my reading or an assumption, not something the code or a doc states.

Two names for one currency: the code field is `qiEssence`; the UI says "Essence" in some places and "Qi" in others (`src/server/Services/WagerService.luau:94` says "Not enough Qi", `src/shared/ProgressionRules.luau:35` says "Not enough Essence"). This note says Qi.

## 1. Current state

### 1.1 Currencies and materials

| Name | Where it lives | Start value |
|---|---|---|
| Qi (`qiEssence`) | profile top level; mirrored to `souls.essence` by `src/server/ProfileBridge.luau:10` and read back at `:26` | 500 on a fresh profile (`src/shared/RPGProfile.luau:14-15`) |
| Unbanked Qi | in-memory per session, `Session.Unbanked` (`src/server/Services/WorldService.luau:43,362`) | 0 |
| Materials (`inventory.Materials`, id to count) | `src/shared/RPGInventory.luau:335` | empty `{}` |
| `styleSpins`, `ownedCosmetics` | boxing-era fields still in the schema | 5 spins (`src/shared/ProfileSchema.luau:71`) |
| Remembrance tokens, spent flags | `souls.inventory`, not a currency; free one-shot forge (`src/simulation/ArsenalInventory.luau:269-279`) | none |

Material ids and Hermit prices: `src/shared/NarrativeCatalog.luau:289-291`.

| Material | Hermit price (Qi) |
|---|---|
| SpiritIronOre | 80 |
| StarfallShard | 240 |
| DragoniteCore | 700 |
| Crimson Fire, Celestial Lightning, Abyssal Void gems | 600 each |
| LastBreathTalisman (warding, 30 s) | 400 |

Stack bounds are only the integer-safe range, 0 to 9007199254740991 (`src/shared/RPGInventory.luau:358,373`). There is no stack cap in play terms.

### 1.2 Sources

| Source | Amount | Reference |
|---|---|---|
| Mob kill, Qi | Corrupt Wandering Monk 45, Cursed Swordsman 80, Hollow-Bell Warden body 60, Sparring Phantom 0 (pays nothing) | `src/shared/WorldDefinitions.luau:377,403,432,466`; zero-pay rule `src/server/Services/WorldService.luau:1218` |
| Every kill with Essence > 0, mob or boss | +1 SpiritIronOre, +30 mastery XP (mob) or +250 (boss) | `WorldService.luau:1223-1226` |
| Mob Qi is held as Unbanked, flushed to the profile in a Transaction | | `WorldService.luau:1227-1229`, `:321-352` |
| Hollow-Bell Warden, first defeat | +400 Qi and a gourd charge | `WorldDefinitions.luau:441`; claim `WorldService.luau:1184`; idempotent via the miniboss flag `ProfileStore.luau:939-965` |
| Sovereign, first defeat only | +8 ore, +4 StarfallShard, +2 DragoniteCore, +1 gem (rotates by boss count mod 3) and the boss `Essence` (Shen 4000; generated legends `hp*4`) | `ProfileStore.luau:911-934`; `WorldDefinitions.luau:538`; `BossRoster.luau:47` |
| Lore inscriptions, once each | 100,125,125,150,150,125,175,200,250 = 1,400 total | `NarrativeCatalog.luau:279-287`; `ProgressionRules.luau:60-63` |
| Hidden cache (Founders' Kiln) | 2 StarfallShard + 3 ore, once | `src/shared/ArsenalCatalog.luau:33`; one-claim rule `ArsenalInventory.luau:280-287` |
| Hermit | sells only, never buys | `src/server/ForgeService.luau:217-227` |
| Wager win | floor(stake x 1.8); refund returns stake | `src/shared/ArenaRules.luau:19-22` |
| Crate duplicate | refund 25 or 50 | `ShopCatalog.luau:48-49`; `ShopService.luau:73` |

Not found in the repo: any sell-back, any item drop other than the sovereign bundle, and any player-to-player trade.

### 1.3 Sinks

| Sink | Price | Reference |
|---|---|---|
| Weapon +1 to +10 | `floor(250*(tier+1)^1.5)` Qi plus material (below) | `ProgressionRules.luau:24-27` |
| Infusion | 300 Qi + 1 matching gem; one infusion per weapon, same affinity refused | `ProgressionRules.luau:8,45-50` |
| Armour acquire | Cinnabar Guard 1200 Qi + 3 ore (needs Desecrated Cloister altar); Iron Oath 3600 Qi + 2 StarfallShard (needs Twin Sentinels down) | `src/shared/ArmorRules.luau:105,108,171-189` |
| Armour reinforce | `floor(Base*(lvl+1)^1.4)`, Base 120 / 280 / 480, max +5; ore for lvl 0-2 (1,2,3), StarfallShard for lvl 3-4 (1,2) | `ArmorRules.luau:98-108,166-169` |
| Attribute level-up at Lady Lin | `floor(150*n^1.4)`, n = current level; level = 1 + sum(attr-10) | `ProgressionRules.luau:9-12`; `DialogueActions.luau:124-135` |
| Hermit purchase | fixed catalogue price, 1 unit per call | `ForgeService.luau:217-227` |
| Style spin / crates / cosmetics | 150 / 100,200 / 250-3500 Qi | `ShopCatalog.luau:48-54,169-215`; `ShopService.luau:27-86` |
| Wager loss | stake. Expected value at 50/50 is 0.9 x stake, a small sink | `ArenaRules.luau:14-22` |
| Death | the whole banked purse plus unbanked drops into one bloodstain; a second death before recovery destroys the old stain | `ProfileStore.luau:832-855`, `:857-873`; `WorldService.luau:652-675` |
| LastBreathTalisman | consumed on use | `src/server/Services/LootService.luau:78-112` |

### 1.4 Weapon upgrade costs per tier (computed from `Rules.upgradeCost`)

| Tier | Qi | Material | Count |
|---|---|---|---|
| 0 to 1 | 250 | SpiritIronOre | 1 |
| 1 to 2 | 707 | SpiritIronOre | 2 |
| 2 to 3 | 1,299 | SpiritIronOre | 3 |
| 3 to 4 | 2,000 | SpiritIronOre | 4 |
| 4 to 5 | 2,795 | StarfallShard | 1 |
| 5 to 6 | 3,674 | StarfallShard | 2 |
| 6 to 7 | 4,630 | StarfallShard | 3 |
| 7 to 8 | 5,656 | StarfallShard | 4 |
| 8 to 9 | 6,750 | DragoniteCore | 1 |
| 9 to 10 | 7,905 | DragoniteCore | 2 |
| Total | 35,666 | 10 ore, 10 shards, 3 dragonite | |

Each tier adds 10% to the weapon's scaling (`ProgressionRules.luau:17`). Ore comes free with kills. Shards and dragonite do not: only bosses, one cache and the Hermit supply them. Buying all of them from the Hermit adds 10 x 240 + 3 x 700 = 4,500 Qi, so +10 costs about 40,166 Qi. Armour reinforce totals: Ashen 2,971, Cinnabar 6,936, Iron Oath 11,890 Qi for +5 (formula computed from `ArmorRules.luau:166-169`). Level-ups 1 to 10 cost 13,849 Qi in total (`ProgressionRules.luau:12`).

### 1.5 Persistence and transaction semantics

Store: DataStore `AsuraProfiles_v1`, key `"Player_"..id` (`src/server/PersistenceService.luau:245`, `ProfileStore.luau:588`). In Studio with `StudioLiveData=false` it is an in-memory mock (`PersistenceService.luau:238-243`). The engine is built with `attempts=4` and a lease of `Config.Backend.LeaseSeconds` = 180 (`PersistenceService.luau:247-248`; `Config.luau:10`). Autosave runs every 45 s (`Config.luau:10`; `PersistenceService.luau:289-301`).

`Persistence.Transaction(id, fn)` is `engine:Transaction` (`PersistenceService.luau:268`). Behaviour, in order (`src/server/ProfileStore.luau:632-692`):

1. Local gate: no cached record, no session, or an expired lease returns `"Profile session unavailable"` (`:633-636`).
2. Per-server mutex: if `busy[id]` is set it returns `"Profile is busy"` at once. It does not queue (`:637-639`). A forge click during an autosave can therefore be refused (inference: the autosave goes through the same call, `PersistenceService.luau:292`).
3. `Store.Retry` runs `UpdateAsync` up to 4 times, waiting min(2^(n-1), 4) seconds between attempts, so 1, 2, 4 (`:533-547`). It stops early once the callback produced a refusal or a no-op (`:660-662`).
4. Inside the `UpdateAsync` callback, per attempt (`:128-158`):
   - The stored lease must be this server's owner and unexpired, else the callback returns nil and the call ends as `"Profile ownership lost"` (`:131-134`, `:166-171`).
   - `old.lastOperation == operationId` returns the stored record unchanged. This is the guard for a retry after a lost reply (`:135-137`). The id is `owner:counter` (`:124`).
   - The stored profile is re-migrated (`Schema.Migrate`), so every check in `fn` runs against the stored record, not the cache (`:138`).
   - `fn` runs under `pcall`. An error becomes a refusal with the `file:line:` prefix stripped, and the write is cancelled (`:140-144`). `fn` returning `false` is a clean no-op (`:145-148`).
   - `Bridge.reconcile` syncs the `souls` view (`:149`), then `Schema.Validate` must pass (`:151`).
   - The record is bounded to 3,500,000 bytes (`:111,130-133`) and written with `revision+1` and a renewed lease (`:152-158`).
5. On success the cache is replaced with the result (`:173`).

Because `fn` can run up to four times, it must not carry side effects other than writing local variables that are overwritten each run (the forge does exactly this with `reached`, `ForgeService.luau:161-165`).

Idempotency ledgers that exist: `receipts` (Robux, cap 10,000, product mismatch asserts, `ProfileStore.luau:703-721`), `appliedMatches` and `pendingMatches` (`:723-`), `arenaWagers` keyed by match id with `Pending`/`Settled` (`src/shared/RPGProfile.luau:45-50`). The wager path also keeps a separate durable journal, `Match_<id>` in `AsuraSpectatorWagers_v1`, using `UpdateAsync` create-if-absent (`src/server/MatchJournal.luau:5-11`, `WagerLedger.luau:6-11`), with recovery on a 5 s loop and after each match (`WagerService.luau:31-42,70,121-126`). This is the closest existing pattern to what the auction needs.

Forge calls follow one shape (`ForgeService.luau:157-168`): check position with `Forge.smith` (idle or resting, outside a duel, within 18 studs of Gao, `:142-149`), read the cached profile, run the pure refusal check, then run the same rule inside `Transaction`. The panel quote carries the tier it was shown for, and a moved weapon answers "The quote is out of date" (`ProgressionRules.luau:30-38`; `ForgeQuote.luau:128`).

Findings worth a ticket:
- `Forge.Trade` has no sell path and no request id. A double click sends two valid purchases; both charge correctly, so this is a UI issue, not a duplication bug (`ForgeService.luau:217-227`).
- `Forge.Trade` takes `Catalog.Trades[item]`, so 7 ids are purchasable. Gems are purchasable for 600, but the infusion also costs 300 Qi, so an infusion costs 900 Qi when bought (inference from `ProgressionRules.luau:8` and `NarrativeCatalog.luau:290`).
- Bloodstain risk is the main soulslike sink. It applies to the banked purse, not only the unbanked part (`ProfileStore.luau:843-846`).
- Unknown (not verified): whether `BossArenas.loot` (`WorldService.luau:1014`, `BossArenas.luau:156`) pays a Qi orb on top of `RecordBossDefeat`'s `essence`. If it does, the boss faucet is counted twice below.

## 2. Sources and sinks per hour

Assumptions (all inference; no play telemetry exists in the repo):
- A1: 40 ordinary kills per hour of active play, about one per 90 s.
- A2: kill mix 55% monks, 45% swordsmen, so mean Qi per kill = 0.55x45 + 0.45x80 = 60.75, about 61.
- A3: 3 deaths per hour. One in four leaves an unrecovered stain. Mean banked purse at death 800 Qi.
- A4: 1.5 of those deaths happen in boss fights (used for repair in section 3).
- A5: mobs respawn on rest (`AIService.luau:1023-1027`), so kills are repeatable.

| Flow per hour | Qi | Ore | Basis |
|---|---|---|---|
| Faucet: kills | +2,430 | +40 | 40 x 60.75; 40 x 1 |
| Sink: expected stain loss | -600 | 0 | 3 x 0.25 x 800 |
| Sink: repair (proposed, 3.3) | -390 | 0 | 1.5 x about 260 |
| Sink: Hermit shards for +4 to +8 | -240 per shard bought | 0 | 1 to 4 per tier |
| Sink: weapon, levels, armour | whatever remains | | player choice |
| Net before player spend | about +1,440 | +40 | |

One-off sources: lore 1,400, Warden 460 (400 + 60 body), cache 2 shards + 3 ore, each sovereign 8/4/2 + gem + essence.

Reading the numbers (inference):
- Ore is never short. Tier 0 to 3 needs 1 ore per 250 to 500 Qi, and kills give 1 ore per 61 Qi, so ore piles up unspent. This is why selling ore back must pay little (3.2).
- Shards and dragonite gate the middle and late game. That is a good gate; keep them off kill drops.
- Reaching +10 costs about 40,000 Qi, or about 17 hours at the faucet above with no other spending. Add levels and armour and the total goes past 60,000 Qi. This is a long game, so a repair sink of about 15% of income is affordable. Tuning is a design call; I did not playtest.

## 3. Blacksmith: crafting, upgrades, repair

### 3.1 What exists

Gao already reinforces weapons, infuses them, equips forged weapons, and sells/reinforces armour (`ForgeService.luau:157-216`). Remembrance forging is also his, free and one-shot (`LootService.luau:71-77`, `ArsenalInventory.luau:269-279`). "Crafting" from raw materials into new weapons does not exist; new weapons come from caches and remembrances only (`ArsenalInventory.luau:280-287`).

### 3.2 "Broken" in this game

There is no durability. A search of `src/` finds only a "ranked durability" comment about match journals (`ColosseumService.luau:452`). Nothing wears a weapon down.

Smallest design that suits a soulslike: a one-bit `Broken` flag per owned weapon, set only when the player dies in a boss fight while holding it as main hand. The loss is bounded and visible, it gives a reason to return to Gao after a defeat, and it needs no per-hit tracking.

- Effect while `Broken`: the weapon's forge bonus uses `floor(Level/2)` instead of `Level` (a tuning choice, changeable in one place, `ProgressionRules.stats` takes the tier as a parameter, `ProgressionRules.luau:16-17`). Infusion stays attached. The weapon stays usable, so a player is never locked out of a fight.
- Unbroken weapons never degrade. Mobs never break weapons.
- Level 0 weapons can break, but the effect is nil at tier 0 (floor(0/2) = 0); skip setting the flag for Level 0 to avoid a pointless repair.

Schema work the lead must do first: `RPGInventory.migrate` rebuilds every weapon as `{Level, Infusion}` only (`RPGInventory.luau:341-342`), and every `Transaction` re-migrates the stored record (`ProfileStore.luau:138`). A new `Broken` field would be dropped on the next save unless `migrate` and `validate` (`:368-371`) both carry it. Bump nothing else; the field is optional and absent means false.

### 3.3 Costs

- Repair Qi = `max(100, floor(0.2 x upgradeCost(Level-1)))`, the price of the last tier you bought, at 20%. Examples: +1 weapon 100; +3 weapon uses `upgradeCost(2)` = 1,299, so 259; +5 weapon uses `upgradeCost(4)` = 2,795, so 559; +10 weapon uses `upgradeCost(9)` = 7,905, so 1,581.
- No material cost. Materials already gate upgrades; a second material gate on repair punishes the death twice.
- Upgrading a `Broken` weapon is refused with "Repair it first", so no player puts 3,000 Qi into a half-strength blade.

### 3.4 Server-authoritative flow

New `Forge.Repair(id, weapon, level)` in `src/server/ForgeService.luau`, same shape as `Forge.Upgrade` (`:157-168`):

1. `Forge.smith(id)`: within 18 studs of Gao, idle or resting, not in a duel (`:147-149`). Else "Visit Master Smith Gao".
2. `Persistence.Get(id)`; nil answers "Your record is unavailable".
3. `Rules.repairRefusal(profile, weapon, level)` (new, in `ProgressionRules`): refuses with "Weapon is locked", "The quote is out of date" (when `level` differs from `Level`, same pattern as `:32`), "Not broken", "Not enough Essence".
4. `Persistence.Transaction(id, fn)` where `fn` re-asserts `Forge.smith(id)` and calls `Rules.repair(p, weapon, level)`, which re-runs the refusal check on the stored record, then does `p.qiEssence -= cost; w.Broken = nil` in one write.
5. Duplicate request: the second call finds `Broken == nil` and answers "Not broken"; no second charge. A retry after a lost reply is covered by `lastOperation` (`ProfileStore.luau:135-137`).
6. Set the flag in the boss-death path with its own `Transaction` keyed to the fight: the flag write is idempotent (set true; no cost), so no ledger is needed. Death handling lives in `WorldService.onPlayerDeath` (`:652`); that file belongs to another slice, so the lead decides where to hook it.
7. The client panel gets repair price and state through `ForgeQuote.of`, adding `Broken` and `RepairCost` (display only; the server recomputes, `ForgeQuote.luau:4-7`).

Add `Repair` to the `PURCHASES` set in `src/server/Services/DialogueService.luau:24` and route it in `DialogueActions.run` (`:118-123`) behind `s.Panel=="Forge"`.

## 4. Merchant buying and selling

- NPC: the Wandering Hermit stays the merchant (`NarrativeCatalog.luau:269-273,289-291`; `ForgeService.luau:217`). Gao keeps forging and armour. The split already matches the dialogue: the Hermit says "My prices are fixed" (`NarrativeCatalog.luau:272`).
- Prices: fixed. Dynamic pricing needs state shared across servers, adds exploit surface, and contradicts the line above. Use the table in 1.1 as the buy price.
- Sell-back (new `Forge.Sell`, same position and Transaction shape as `Forge.Trade`):

| Item | Buy | Sell | Rate |
|---|---|---|---|
| SpiritIronOre | 80 | 10 | 12.5% (kills hand it out free, see section 2) |
| StarfallShard | 240 | 60 | 25% |
| DragoniteCore | 700 | 175 | 25% |
| Gems | 600 | 150 | 25% |
| LastBreathTalisman | 400 | 100 | 25% |

Sell is always below buy, so buy-then-sell loses money and no loop exists. With ore sold at 10 Qi and 40 ore per hour, the sell-back adds at most 400 Qi per hour (about 16% over the kill faucet).

- Anti-exploit rules:
  - Prices come only from the server catalogue; the client sends item id and count, never a price (existing pattern, `ForgeService.luau:218,222`).
  - Count is an integer from 1 to 99; reject anything else before the store call.
  - Inside the `Transaction`, re-assert the position and that `Materials[item] >= count`, then `Materials[item] -= count; qiEssence += count x price`, all in one write. Cancel on error so the store is untouched.
  - The existing tabs share one `busy` mutex per profile, so two sells cannot interleave on one server (`ProfileStore.luau:637-639`).
  - Rate limit: reuse `IntentProtocol.Take` as `LootService` does (`LootService.luau:115-116`).
  - The Hermit only buys what it sells (the 7 catalogue ids). Weapons, armour, lore and remembrances are never sellable.
  - Keep `Sparring Phantom pays nothing` (`WorldService.luau:1218`) so nothing is farmable at zero risk.
  - Equipped or worn items cannot be sold: armour and weapons are not in the sell list, so this holds by construction.

## 5. Auction house (design only)

Not production code. Goal: no duplicated items, no lost currency, whatever crashes.

### 5.1 What can be listed, and IDs

- Tradable goods: Materials (count) and LastBreathTalisman. Valuables: a forged weapon with its `Level` and `Infusion`. The profile has no per-item instance id today (weapons are keyed by weapon id, materials by count, `RPGInventory.luau:335-361`), so the listing mints one.
- Persistent ids: `listingId = HttpService:GenerateGUID(false)`, the same call `PersistenceService.luau:247` uses. Store key `L_<guid>` is 38 characters, under the 50-character key limit (https://create.roblox.com/docs/cloud-services/data-stores/error-codes-and-limits). A weapon moved into escrow keeps a `serial` equal to its `listingId` so its history is traceable.
- Weapon trade rule (decision for the creator): a weapon you sell leaves your profile entirely, since `Weapons` allows only one per id. A buyer who already owns that weapon id is refused at listing view time and again at delivery; the listing then rolls back to the seller. This must be checked inside the delivery Transaction.
- Never tradable: Unarmed, Jian (`RPGInventory.luau:376` requires them), remembrance tokens, lore, the equipped main-hand weapon.

### 5.2 Records

Profile (one new table, `p.market`, bounded and validated like `arenaWagers`, `RPGProfile.luau:45-50,69-73`):

```
p.market = {
  processed = { [requestId] = "Listed"|"Held"|"Delivered"|"Claimed"|"Cancelled" },  -- processed-request ledger, cap 512, never evicted while a journal entry is open
  escrow    = { [listingId] = { kind, id, qty, level?, infusion? } },               -- seller-side goods
  holds     = { [requestId] = { listingId, price } },                                -- buyer-side Qi
  journal   = { [requestId] = { op, listingId, step } },                           -- steps below
}
```

Listing, in a dedicated DataStore `AsuraAuction_v1`, key `L_<listingId>`:

```
{ v = int, state = "Open"|"Sold"|"Cancelled"|"Expired",
  seller, item = {...}, price, fee, endsAt,
  buyer?, buyReq?, proceeds = { amount, claimed } }
```

### 5.3 Request ids and the processed ledger

The client generates `requestId` (a GUID) once per button press and resends the same id on retry. The server accepts only ids that are non-empty strings of at most 64 characters matching `^[%w_-]+$`. Every mutating step writes `processed[requestId]` in the same `UpdateAsync` as its balance change. This is the `Store.Receipt` pattern (`ProfileStore.luau:703-721`): if the id is present the call is a clean no-op (return, not error), so a retried or doubled request never applies twice. Do not evict ids while a journal entry for them is open; evict oldest `Claimed`/`Cancelled` first when the table reaches 512.

### 5.4 The order of writes (two-phase, no step can duplicate or destroy)

A profile and a listing are two keys, so no single write covers both. The rule that makes it safe: debit first with a journal entry, then create the other side idempotently, then mark done. A crash between steps leaves a journal entry that recovery finishes.

List:
1. Seller Transaction: check ledger; verify item and quantity; move item from inventory to `escrow[listingId]`; journal `{List, step="Escrowed"}`.
2. `UpdateAsync("L_"..listingId)`: create if absent (`old or newRecord`). Idempotent, same shape as `MatchJournal:Create` (`MatchJournal.luau:5-11`).
3. Write the index entry to MemoryStore (5.6).
4. Seller Transaction: journal step "Done".

Buy:
1. Buyer Transaction: check ledger; check `qiEssence >= price`; debit; `holds[reqId] = {listingId, price}`; journal `{Buy, step="Held"}`.
2. `UpdateAsync("L_"..listingId)`: if `state=="Open"` and `endsAt > now` then set `state="Sold"`, `buyer`, `buyReq=reqId`, `proceeds={amount=price-fee, claimed=false}`, `v+1`. Otherwise return the record unchanged. This is the single writer: Roblox serializes `UpdateAsync` on one key and re-runs the callback on conflict, so two buyers cannot both see `Open` and win (inference from UpdateAsync semantics; the repo relies on the same property for leases at `ProfileStore.luau:131-134`).
3. Read the result. If `buyReq == reqId`, this buyer won: Buyer Transaction delivers the item and clears the hold (`processed[reqId]="Delivered"`). If not, the buyer lost: Buyer Transaction refunds the hold (`processed[reqId]="Cancelled"`).
4. The seller claims later (5.5).

Cancel by seller: `UpdateAsync` sets `Open` to `Cancelled` only if still `Open`; then a Seller Transaction returns `escrow[listingId]` to inventory under the ledger. Expiry is the same with `state="Expired"`, triggered by whoever reads the listing past `endsAt`.

Seller claim (proceeds): the seller may be offline or on another server, so proceeds wait inside the listing. On join or on opening the market panel: read each listing the seller's `escrow` names; if `Sold` and `proceeds.claimed==false`, run a Seller Transaction that credits `proceeds.amount`, deletes `escrow[listingId]`, and sets `processed[claim:listingId]="Claimed"`. The profile write is the commit point. Marking `claimed=true` on the listing afterwards is only cleanup; if it is lost, the next claim finds the ledger entry and does nothing.

### 5.5 Recovery

- On player join (after `Persistence.Load`, the same hook point as `WagerService.Recover`, `WagerService.luau:31-42`): walk `p.market.journal`.
  - `Escrowed`, no listing found (older than 10 minutes): return the item and mark `Cancelled`. Younger entries: retry steps 2 to 4.
  - `Held`: read the listing. `Sold` with `buyReq == reqId`: deliver. `Sold` to someone else, or `Cancelled`/`Expired`: refund. `Open`: retry step 2 (buyer still wants it) or refund if `endsAt` passed.
  - Sold listings with unclaimed proceeds: claim.
- On server start: no global scan is needed, because each entry belongs to a profile and is recovered at that player's next join. A separate sweeper reads open listings with `endsAt` in the past from the MemoryStore index and expires them, so unsold escrow comes back even when the seller stays offline for days (they get it on join).
- Run recovery on a 5 s loop only for players with a non-empty journal, as the wager loop does (`WagerService.luau:121-126`). Cheap when empty.

### 5.6 Cross-server visibility

- MemoryStore sorted map `market_by_price` (and one per category): key `<paddedPrice>_<listingId>`, value `{listingId, v}`. The index is a cache, not the truth. It is not durable and its entries expire at 45 days at most; values are 32 KB and a structure holds 1,000,000 items (https://create.roblox.com/docs/cloud-services/memory-stores). A lost index entry hides a listing but cannot lose an item, because the listing in the DataStore and the seller's `escrow` still exist; the sweeper can rebuild the index from escrow on join.
- Show a listing only after re-reading the DataStore record at purchase time; ignore the index `v` if it is stale.
- MessagingService publishes "listing changed" so other servers drop the row in open panels. Delivery is best effort, so treat a message only as a hint to refresh. I did not find MessagingService's size or rate limits in the memory-store doc page I fetched; check the MessagingService class reference before sizing the topic (inference).
- Budgets: `UpdateAsync` uses both read and write budgets, 300 + 40 x players reads and 300 + 20 x players writes per minute (https://create.roblox.com/docs/cloud-services/data-stores/error-codes-and-limits). Profile saves share this. Browse from MemoryStore, not from DataStore, and cap purchases per player per minute.

### 5.7 Fees as a sink

Seller pays `fee = max(1, floor(price x 0.05))` on a sale, deducted from `proceeds` (`price - fee`). Add a listing deposit of 2% (min 10 Qi), taken at step 1 of Listing and not refunded on expiry; refunded on seller cancel only if cancelled within 1 minute. Both leave the economy. Fee rounding uses `floor`, so a fee is never rounded up and total Qi in the world never rises on a trade. Rates are tuning guesses (inference).

### 5.8 What must never happen, and the invariant that stops it

| Failure | Stopped by |
|---|---|
| Item duplicated | Item leaves inventory in the same write that records escrow (step 1), and returns only through a ledgered Transaction (cancel, expiry, delivery) |
| Item lost | Escrow is on the seller profile until `Sold` is confirmed in the listing; recovery returns or delivers it |
| Qi duplicated | Each credit is written with its ledger id in one `UpdateAsync`; a repeat sees the id and does nothing |
| Qi lost | Buyer hold exists until the listing says Sold-to-me or not; recovery refunds or delivers by that one record |
| Two buyers for one listing | Single `UpdateAsync` on the listing key; callback checks `state=="Open"` |
| Buyer delivered and refunded both | The listing's `buyReq` decides; deliver only if equal, refund only if not equal |
| Self-purchase or wash trading for fee evasion | Refuse `buyer == seller`; fees are charged by the server |

## 6. Smallest playable loop for the slice

Check against `ProgressionRules.upgradeCost` (`ProgressionRules.luau:24-27`) and the starting inventory: a new profile holds 500 Qi, no materials, `Jian` at Level 0 (`RPGProfile.luau:14-15`, `RPGInventory.luau:335`).

Tier 0 to 1 costs `floor(250 x 1^1.5)` = 250 Qi plus 1 SpiritIronOre (`:25-26`). The starting 500 Qi already covers the Qi side, so ore is what gates the first forge.

Encounter (Desecrated Monastery spawns, `WorldDefinitions.luau:496-502`): kill DM_Monk_Hall_A (45), DM_Monk_Hall_B (45), DM_Swordsman_Bridge (80) and DM_Swordsman_Cloister (80). Those four are the only mix of these two foes that sums to exactly 250 (45a + 80b = 250 gives a = 2, b = 2). Whether the slice build keeps those spawns is unknown to me (the Overworld may re-site them, `NarrativeCatalog.luau:301-309` shows the cutover); the lead should match on the same sum with whatever it keeps.

Numbers:

| Step | Qi | Ore | Source |
|---|---|---|---|
| Fresh profile | 500 | 0 | `RPGProfile.luau:15` |
| Clear 4 foes | +250 | +4 | 45+45+80+80; 1 ore per kill, `WorldService.luau:1226` |
| After reward | 750 | 4 | |
| Forge Jian 0 to 1 at Gao | -250 | -1 | `upgradeCost(0)` |
| After spend | 500 | 3 | |

The reward's Qi (250) equals the forge's Qi (250) exactly, so the purse ends at its starting 500 and the forge was paid for by the fight. Ore is paid 4 for a need of 1; the 3 left over are the first half of the next forge (tier 1 to 2 needs 2 ore and 707 Qi, `:25-26`). If the lead wants ore exact too, cap this encounter's ore at 1; that needs a code change at `WorldService.luau:1226`, which I would not do (it would cut the free ore that carries the first four tiers).

Alternative with no matching sum: the Hollow-Bell Warden alone (`DM_Warden_Graves`) pays 60 + 400 = 460 Qi and 1 ore, leaving 210 spare Qi after the 250 forge. It matches on ore, not on Qi.

Two checks that this loop depends on (neither verified in play): the unbanked Qi must be flushed before the player opens the forge (`DialogueActions.run` calls `World.Flush(player.UserId, 3)` first, `DialogueActions.luau:116`, which covers it), and the player must not die with the 250 unbanked, or it falls into a stain (`ProfileStore.luau:843`).

Stretch: after the spend, `Rules.milestones` returns "Forged" (`ProgressionRules.luau:70`), which the slice can use as its completion flag without a new profile field.

## 7. Test plan (Lune, run with `python3 tools/lune_compat.py tools/<file>.luau`)

Existing coverage to extend, not duplicate: `tools/test_progression_and_lore.luau` (upgrade ladder `:44-52`, refusals `:54-60`), `tools/test_armor.luau`, `tools/test_persistence_migration.luau` (transaction guards `:130-200`), `tools/test_arsenal_codex.luau`. Run `python3 tools/lune_compat.py --all` after adding files (`lune_compat.py:12`).

Tests that need no Studio, using `Store.new` with a fake DataStore as `test_persistence_migration.luau:25,171-176` does:

1. `tools/test_economy_slice.luau`, pure rules.
   - Fresh `Schema.Default` has 500 Qi, empty Materials, Jian 0.
   - Award 45+45+80+80 Qi and 4 ore, then `Rules.upgrade(p,"Jian",0)`: Qi 500, ore 3, Level 1. Assert `upgradeCost(0)` equals `(250,"SpiritIronOre",1)`.
   - Table test of all ten `upgradeCost` rows in 1.4 and the total 35,666.
   - A second upgrade right after needs 707 Qi and 2 ore; with Qi 500 it refuses "Not enough Essence".
2. `tools/test_forge_repair.luau`, once `Rules.repair` exists.
   - Repair cost for Levels 1, 3, 5, 10 equals 100, 259, 559, 1,581.
   - Refuses unowned, not broken, stale `level`, short Qi; a refusal leaves Qi and the flag unchanged.
   - `Broken` survives `Schema.Migrate` and `Schema.Validate` (fails today by design, `RPGInventory.luau:341-342`).
   - Upgrade of a broken weapon is refused.
   - Repair twice in a row charges once.
3. `tools/test_merchant_sell.luau`.
   - For every Trades id, sell price < buy price; buy then sell never raises Qi.
   - Count 0, -1, 1.5, 100, NaN refuse with no write.
   - Sell more than held refuses inside the transaction when the cache is stale (mutate the stored record between `Get` and `Transaction`).
4. `tools/test_transaction_semantics.luau`, against the fake store.
   - Lost-reply retry: make `UpdateAsync` apply the write then throw once; assert one debit only, via `lastOperation` (`ProfileStore.luau:135-137`).
   - Refusal cancels with no backoff (already covered `:179-184`; keep as a regression for the new calls).
   - `busy` returns "Profile is busy" for a nested call.
   - Record over 3.5 MB refuses with "Profile byte budget exceeded".
5. `tools/test_auction_model.luau`, a pure-Luau model of 5.4 (no Roblox services), with a fake two-key store. Property tests with a seeded random scheduler that interleaves steps and injects a crash after every write:
   - Invariant 1: total Qi (buyer + seller + fees sink + holds + unclaimed proceeds) is constant across any interleaving.
   - Invariant 2: every item exists in exactly one place (inventory, escrow, buyer inventory).
   - Two buyers, one listing: exactly one `Sold`, the other refunded.
   - Same `requestId` sent 2 to 5 times: one effect.
   - Crash after each of the four List steps and each Buy step, then run recovery: end state is "listed" or "returned", never both, never neither.
   - Expiry racing a purchase: one wins.
6. Wager regression: keep `Rules.settle` idempotent (`ArenaRules.luau:19-22`); settle twice pays once.

Gaps no Lune test can close, to record separately on Windows: live DataStore `UpdateAsync` contention, MemoryStore expiry and throttling, MessagingService delivery loss, and two-client play. Single-client and multiplayer results go in separate records (project rule).

## Blockers

None. Open questions for the creator: whether broken weapons are wanted at all, and whether weapons may be auctioned given the one-per-id rule.
