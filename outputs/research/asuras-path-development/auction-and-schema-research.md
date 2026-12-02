# Auction house questions and the schema bump

Written 2 December 2026 by a Sonnet research agent. Research only; nothing in `src/` changed. The lead decides.

Method. I read `auction-house-design.md` (agy's design, open questions 1 to 7), `economy.md`, `genre-research.md`, backlog rows PL-M7a, PL-M7b, EC-13 and EC-14, `src/shared/ProfileSchema.luau`, `src/shared/RPGProfile.luau` and `src/server/ProfileStore.luau`. I fetched five Roblox docs pages. Facts from comparable games come from web search snippets and fan wikis, not from official sources; I mark them as such. Anything not verified is marked **unverified**.

## 0. Assumption about weapons (item 4 of the brief)

I assume **weapons are not auctionable at launch**. Only the seven stackable `Catalog.Trades` materials are listed. Reasons are in section 1, question 1. Section 5 says what changes if weapons are included.

## 1. The open questions

Roblox facts used below (checked on 2 Dec 2026):

- DataStore budgets per experience per minute: read `300 + 40 x CCU`, write `300 + 20 x CCU`. `UpdateAsync` spends from both budgets and from both per-key throughput limits (25 MB/min read, 4 MB/min write). Each queue holds 30 requests; a full queue drops requests with errors 301 to 306. Names and keys max 50 characters; a value max 4,194,304 characters. Source: https://create.roblox.com/docs/cloud-services/data-stores/error-codes-and-limits
- Best practices: use `UpdateAsync` when a write depends on the current value or several servers may write the key. A failed call may still have completed on the backend, so unknown outcomes need handling. Writes across several keys are not atomic. The page does not mention trading. Source: https://create.roblox.com/docs/cloud-services/data-stores/best-practices
- MemoryStore is not durable. Quota `64 KB + 1.2 KB x users` of memory and `1000 + 120 x CCU` request units a minute. Max TTL 45 days. Item value max 32 KB. `GetRangeAsync` costs 1 unit per item returned. Source: https://create.roblox.com/docs/cloud-services/memory-stores
- MessagingService: the guide page (https://create.roblox.com/docs/cloud-services/cross-server-messaging) states no delivery guarantee. The reference page (https://create.roblox.com/docs/reference/engine/classes/MessagingService) was not fetched, so the design's quota figures are **unverified** here. Treat messages as hints only, as the design already does.
- Trading rule: if `PolicyService:GetPolicyInfoForPlayerAsync` returns `IsPaidItemTradingAllowed == true`, users may trade virtual items bought with Robux or with in-experience currency. For ineligible users, creators "must not allow them to access the ability to trade" paid items. Source: https://create.roblox.com/docs/production/monetization/paid-random-items (the fetched page text said this; the URL redirected from `.../virtual-items`). The `PolicyService` class page lists only `ArePaidRandomItemsRestricted` and `IsEligibleToPurchaseCommerceProduct`, not `IsPaidItemTradingAllowed` (https://create.roblox.com/docs/reference/engine/classes/PolicyService). So the design's use of `IsPaidItemTradingAllowed` rests on the monetisation page and DevForum threads, not on the class reference. **Partly unverified.**
- I found no Roblox page on session locking at the URL I tried (404). `ProfileStore` already uses its own lease (`src/server/ProfileStore.luau:650`, "old.session.id ~= self.options.owner"), and the best-practices page says the autosave interval must be shorter than the lock expiry.
- I found no Roblox document that forbids player-to-player trade of in-experience items for in-experience currency. Roblox Terms of Use were not retrieved directly. **Unverified.** The Qi currency is not bought with Robux today (`Config.Features.PaidPurchases = false`, `src/shared/Config.luau:34`).

### Q1. Materials only, or forged weapons too?
- Options: (a) the seven stackable materials only; (b) weapons too.
- Comparables: Elden Ring has no trade at all; Path of Exile has no auction house by design (secondary sources quote its 2017 "Trade Manifesto" as wanting trade to be hard, **quote unverified**), and trades happen face to face after a site search; WoW lists gear but much end-game gear binds on pickup (from memory, **unverified**); Albion Online trades everything but drops gear on death; Pet Simulator 99 and similar games trade the main progression item, which is the pet (fan guides, unreliable).
- Roblox constraints: none specific. The repo constraints are heavy. `RPGInventory` allows one weapon per id (`src/shared/RPGInventory.luau:22-27` per the design). `Bridge.reconcile` re-creates a removed weapon unless `souls.inventory.weapons` is also cleared (`src/server/ProfileBridge.luau:28-34`). `RPG.validate` fails on mastery for an unowned weapon: `if not p.inventory.Weapons[id] ... return false,"Invalid mastery"` (`src/shared/RPGProfile.luau:68`).
- **Recommendation: (a), materials only.** Reason: a soulslike's build-defining gear is the thing the player earns. Trading it removes the reason to fight. It also removes a duplication hazard that the test plan would otherwise have to prove away. Cost: fewer reasons to list, which matters (see section 4).

### Q2. Where is the auction house?
- Options: (a) one board or NPC in the Sanctuary beside Gao; (b) any altar.
- Comparables: WoW and Albion tie markets to town buildings. Black Desert's Central Market is reached from cities (from memory, **unverified**).
- Constraint: the repo already gates by proximity (`Forge.smith` within 18 studs, `src/server/ForgeService.luau:9`).
- **Recommendation: (a), a board in the Sanctuary.** Reason: it fits the soulslike's hub-and-return rhythm, needs no new gating code, and keeps request volume low. Cost: players must return to hub to trade.

### Q3. Fee, deposit, duration, listing cap, price band
- Design values: 5% sale fee, 2% deposit (min 10 Qi, refunded on cancel within 60 s), 24 h or 72 h, 10 listings, 25% to 100% of Hermit price.
- Comparables (all from search snippets and fan wikis, so treat as approximate): WoW retail takes about 5% on faction houses and 15% on the neutral one, and charges a deposit that scales with duration; Albion has been reported at about 1% setup plus 4% sale in 2017 and about 2.5% order fee plus 4% tax later, and the fee numbers have changed over time; Black Desert's official wiki says 30% market commission plus 5% territory tax. So 5% is at the low end of what MMOs charge.
- Finding, not a number: the price band ceiling is 100% of the Hermit price, and the Hermit sells unlimited supply (design section 6.1). A buyer would never pay above the Hermit price, and a seller can only undercut it. That makes the auction a discount board for Hermit goods, not a market with scarcity. Economy.md says the repo has no item drop except the sovereign bundle and no trade (`economy.md:46`). Materials are therefore not scarce.
- **Recommendation: keep the design's numbers as launch placeholders (5%, 2%, 24 h and 72 h, 10 listings) and make them one table in `AuctionRules` so tuning needs no schema change.** Reason: the values are conventional, the sink is small, and the real risk is demand, not fee. Cost: untuned until real data exists.

### Q4. Who may use it?
- Options: Warden defeat; Soul Level; `Player:IsVerified()`; a mix.
- Roblox: `IsVerified` semantics and effect on minors are **unverified**; I could not confirm them in docs.
- Alt-account risk is real: 500 starting Qi per fresh account (`src/shared/RPGProfile.luau:15`) can be funnelled to a main.
- **Recommendation: require the Hollow-Bell Warden defeat flag (`souls.world.minibosses.HollowBellWarden`, already tracked) and do not require `IsVerified`.** Reason: an in-game progress gate costs an alt hours of play, needs no external dependency, and cannot lock out players for account reasons. Cost: a determined farmer can still clear the Warden on alts.

### Q5. Archive finished listings?
- Options: keep forever; purge after 90 days through Open Cloud.
- Roblox: I found no storage cap on DataStore key count (**unverified**). A finished listing is roughly 500 bytes.
- **Recommendation: keep forever for now, no purge job.** Reason: a purge job needs an Open Cloud API key and its own failure modes, and the audit trail is the only cross-party proof of a sale. Revisit if listings exceed about 100,000 keys. Cost: unbounded key growth.

### Q6. Roblox trade-policy check
- The design could not find a Roblox tutorial for player trading, and neither could I. The only official rule I found is the `IsPaidItemTradingAllowed` one, which covers items bought with Robux or with currency that Robux buys.
- **Recommendation: read `IsPaidItemTradingAllowed` and refuse to list or buy when it is not true, using the 60 s fail-closed cache pattern already in `src/server/ShopService.luau:12-26`.** Reason: it costs one cached call, and Qi may become Robux-purchasable later. Cost: some regions lose the feature even though nothing paid exists yet. The creator should also read the Terms of Use directly; I did not.

### Q7. Schema bump: see section 2.

## 2. The schema bump from 4 to 5

### 2.1 Which part of the design needs it
Only one claim in the design depends on the number: that an older server must not save a profile that holds `profile.market` and drop it. The design says this in section 2.3 and 6.2 (threat 4).

The design's other reason, in question 7, is wrong. It says "Without it, escrow cannot share one `UpdateAsync` with `qiEssence`". Atomicity comes from `market` living inside the same profile record as `qiEssence`, written by one `UpdateAsync("Player_" .. id, ...)` (`src/server/ProfileStore.luau:647`). The version number does not decide that.

Why an old server would drop `market`: every `Transaction` runs `self.schema.Migrate(old.profile, id)` (`src/server/ProfileStore.luau:657`). `Migrate` builds a fresh `Default` and copies only fields it knows (`src/shared/ProfileSchema.luau:227`), and `RPG.apply` rebuilds the RPG fields one by one (`src/shared/RPGProfile.luau:8-51`). An unknown field is not copied, so it is lost on the next save. An older server holding escrowed items would silently destroy them.

What the bump does: `Migrate` throws for a newer profile (`src/shared/ProfileSchema.luau:230-231`, `error("Profile schema is newer than this server supports", 0)`), and `Validate` rejects any version other than the current one (`:164`). So an old server fails closed instead of stripping.

### 2.2 Could additive optional fields under version 4 serve?
Yes, with conditions. The repo already did this once: `routeFlags` is "additive" (`src/shared/RPGProfile.luau:34`). The method:

1. Add `market` handling to `RPG.apply` and `RPG.validate`: absent means empty; validate caps and shapes when present; write the field only when non-empty.
2. Keep `CURRENT_SCHEMA_VERSION = 4`.
3. Ship that code with `Config.Features.AuctionHouse = false`. No profile can gain a non-empty `market` while the flag is off. Wait until every running server has the new code. Then flip the flag.

What this does not protect: a rollback of the code after the flag is on. The older code would strip `market`. The bump would instead lock those players out until a forward fix. Both are bad; the strip is silent and destroys value, the lock-out is loud and recoverable.

### 2.3 What a bump to 5 would require
- `ProfileSchema.luau:52` to 5, and every profile migrates to 5 on its next save, whether or not it ever lists.
- `Migrate` accepts a v4 raw (it already rebuilds from `Default`, so this is mostly free) and stamps v5.
- Tests that pin 4: `tools/test_omni_combat.luau:39` (`"local CURRENT_SCHEMA_VERSION = 4"`) must change. `tools/test_progression_and_lore.luau:33` uses `schemaVersion=5` as the "future schema fails closed" case; 5 would become current, so that test must move to 6. `tools/qa/PrivateBackendValidation.luau` and `tools/test_backend.luau` use 1, 2 and 99 and are unaffected.
- A rollback plan. There is no v5-to-v4 downgrade. Rolling back code locks out every player who saved under v5, that is, everyone who played after the deploy, not only auction users. Rollback would need a v5-aware reader kept in the old branch.
- The project rule in `CLAUDE.md` says "Follow Schema version 4"; the creator would have to amend it.

### 2.4 Which is safer for existing saves
Additive under 4, with the flag-gated rollout. Existing saves do not change on deploy, so there is no one-way door and no blast radius over non-auction players. A bump rewrites every player's record version at once and cannot be undone by reverting code.

The risk that remains with additive is a rollback after the flag is on. Reduce it by keeping the flag off until the new code has been live for a full deploy cycle, and by adding a test that `Migrate` round-trips a non-empty `market` (this test is also needed under a bump).

Today the risk is small either way: the place is only saved to Development and never published (`CLAUDE.md`), so no live players exist (**inferred** from the "Never Publish" rule and `PROJECT_STATE.md`).

**Recommendation: no bump. Add `market` as an optional additive field under version 4, flag-gated.** Cost: older-server stripping is prevented by deploy discipline instead of by the schema, so one human step stays in the loop.

## 3. Is an auction house the right next feature?

What I found:
- The game is single-player first with co-op. Multiplayer is still unverified (`PROJECT_STATE.md`, and `genre-research.md:156`: "Multiplayer is still unverified"). `Config.Features.Matchmaking = false` (`src/shared/Config.luau:34`).
- A market needs scarcity and a population. Today materials come only from the Hermit's fixed-price stock, and the repo has no item drops other than the sovereign bundle (`economy.md:46`). The Hermit also sets the price ceiling (section 1, Q3).
- The genre's best-known entries (Elden Ring, and Path of Exile by design) either have no trade or make it deliberately hard. A cross-server market is the Albion, WoW or Black Desert pattern, and those are population games.
- Cost is large: new `AuctionService`, `AuctionLedger`, a remote, a UI, a MemoryStore index, a private-cloud test pass and a release gate (`auction-house-design.md` sections 7 and 8). The design's own test plan requires a private cloud cross-job run before enabling.

**Recommendation: no, not the next feature.** Reason: with one population, one scarce-free item list and a single-player core, the auction would be empty or a discount board. Cost of waiting: none visible; the design is complete and filed.

Smaller steps that test demand first, cheapest first:
1. **Merchant sell-back** (`economy.md` section 5, "sell is always below buy"). It gives materials a use and a sink with no schema change, no cross-server code and no new DataStore. It also shows whether players accumulate materials at all.
2. **Telemetry only.** Log concurrent players, co-op session length, materials held at death and at Hermit visits. The backlog already plans telemetry. Without it, no one can say if a market is wanted.
3. **Trigger for building.** Start the auction only when co-op is verified in Play and you see sustained concurrent players. I propose a trigger of "at least 20 concurrent players on most evenings and a visible pile of unsold materials". These numbers are my guess, not from a source.
4. Optional and safe now: **EC-14**, the pure Luau auction-model test (`tools/test_auction_model.luau`). It is offline, touches no profile or schema, and proves the fee, deposit and duplicate-request rules cheaply. It can be done before any creator answer, since it only needs the fee numbers as parameters. (The backlog marks it as waiting for the answers; I think it need not wait.)

## 4. Roblox-trading comparables in one place

- Pet Simulator 99: trading is central; the guides I found mention a trade value cap (25 billion gems), a trading plaza with an entry requirement, and "trust trade" scams. All from commercial and fan sites; **unreliable**. I found no evidence of a trade tax there.
- Blox Fruits: I found nothing on trade limits.
- Lesson with a basis in the sources: Roblox trading games trade the item that is the progression. Asura's Path's progression item is the weapon, which section 1 recommends excluding. A materials-only market is therefore weaker than those games' trading, not equivalent to it.

## 5. If weapons are excluded, or included (EC-13)

My assumption is excluded. With that:

| Topic | Weapons excluded (assumed) | Weapons included |
|---|---|---|
| Item fields | `kind = "Material"`, `id`, `qty` only | add `level`, `infusion`, and `Broken` if EC-13 adds it |
| Resurrection trap (`ProfileBridge.luau:28-34`) | does not arise | must clear `souls.inventory.weapons`, `reinforcement`, and handle `weaponMastery` in the same `Transaction` |
| One-per-id rule | not relevant | buyer must not own the id, checked at hold time and delivery |
| Schema | `market` field only | `market` plus a `Broken` field carried through `RPGInventory.migrate` and `validate` (`economy.md:152`) |
| Recommended 4 vs 5 | still additive under 4 | still additive under 4, since `Broken` is optional too |
| Test plan | drop section 8.1 weapon items | keep them; add a broken-weapon sale case |
| Q1 to Q6 | unchanged | Q4 gate should move later (a weapon is worth more to launder) |

The schema recommendation does not depend on the weapon decision. Both `market` and `Broken` are optional and absent means false or empty.

## 6. Summary of recommendations

1. Q1 materials only. 2. Q2 Sanctuary board. 3. Q3 keep 5%, 2%, 24 h and 72 h, 10 listings, in one table. 4. Q4 gate on the Hollow-Bell Warden flag; no `IsVerified`. 5. Q5 keep listings, no purge. 6. Q6 enforce `IsPaidItemTradingAllowed` fail-closed. 7. Q7 no bump; additive `market` under version 4, flag off until all servers carry the code.
8. Do not build the auction yet. Do merchant sell-back and telemetry first, and EC-14 if wanted.

## 7. Not verified

- MessagingService quotas and delivery wording (reference page not read).
- `IsPaidItemTradingAllowed` is not on the `PolicyService` class page; I relied on the monetisation page.
- Roblox Terms of Use on in-experience trading; `Player:IsVerified()` behaviour; any DataStore key-count cap.
- All comparable-game fee figures (Albion, WoW, Black Desert) and the Pet Simulator 99 facts come from search snippets of fan or commercial sites.
- The claim that no live players exist is inferred from the "Never Publish" rule.
