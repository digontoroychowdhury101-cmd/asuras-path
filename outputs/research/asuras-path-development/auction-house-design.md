# M7 Player Auction House Design

## 1. Summary

1. M7 adds a cross-server player auction house backed by `DataStoreService` as the sole source of truth and `MemoryStoreService` as an ephemeral browse and expiry index (`https://create.roblox.com/docs/cloud-services/data-stores/best-practices`, `https://create.roblox.com/docs/cloud-services/memory-stores/best-practices`).
2. Ownership moves in two durable phases: seller items enter `profile.market.escrow` and buyer Qi enters `profile.market.holds` inside the player's leased `AsuraProfiles_v1` record before any cross-server listing mutation runs (`src/server/PersistenceService.luau:17`, `src/server/ProfileStore.luau:632-693`).
3. Every mutating client call carries a client-generated `requestId` recorded atomically in `profile.market.receipts` inside the same `GlobalDataStore:UpdateAsync` callback as the balance or inventory change, mirroring `Store.Receipt` (`src/server/ProfileStore.luau:703-721`, `https://create.roblox.com/docs/reference/engine/classes/GlobalDataStore`).
4. Cross-server purchase races serialize on one listing key `"L_" .. listingId` in DataStore `AsuraAuction_v1` via `GlobalDataStore:UpdateAsync`, where only the winning `buyReqId` transitions `state` from `"Open"` to `"Sold"` and every loser refunds its hold (`outputs/research/asuras-path-development/economy.md:246-249`, `https://create.roblox.com/docs/reference/engine/classes/GlobalDataStore`).
5. Crashes, disconnects, and `DataModel:BindToClose` cutoffs leave open entries in `profile.market.escrow` or `profile.market.holds` that `AuctionService.Recover` resolves idempotently on next join and on a 5-second loop, matching `WagerService.Recover` (`src/server/Services/WagerService.luau:31-42,121-126`, `https://create.roblox.com/docs/reference/engine/classes/DataModel`).

---

## 2. Data Model

### 2.1 Authoritative Stores vs. Ephemeral Indexes

Player inventory and Qi live in DataStore `AsuraProfiles_v1` under key `"Player_" .. userId` (`src/server/PersistenceService.luau:17`, `src/server/ProfileStore.luau:565,646`). Permanent player state stays under one key per player when below the 4,194,304-byte limit (`https://create.roblox.com/docs/cloud-services/data-stores/best-practices`, `https://create.roblox.com/docs/cloud-services/data-stores/error-codes-and-limits`). Shared cross-server auction listings live in a dedicated DataStore `AsuraAuction_v1`, matching the separate journal store pattern of `AsuraMatches_v1` (`src/server/Services/ColosseumService.luau:236`) and `AsuraSpectatorWagers_v1` (`src/server/Services/WagerLedger.luau:13`). `MemoryStoreService` holds only browse and expiry indexes because memory store entries expire at most after 45 days and must never hold permanent inventory (`https://create.roblox.com/docs/cloud-services/memory-stores`, `https://create.roblox.com/docs/cloud-services/memory-stores/best-practices`).

### 2.2 Listing Record

- **Store:** DataStore `AsuraAuction_v1` (name length 15, within the 50-character DataStore name limit; `https://create.roblox.com/docs/cloud-services/data-stores/error-codes-and-limits`, `outputs/research/asuras-path-development/economy.md:224`).
- **Key:** `"L_" .. listingId`, where `listingId = HttpService:GenerateGUID(false)` (38 characters, within the 50-character DataStore key limit; `src/server/PersistenceService.luau:19`, `outputs/research/asuras-path-development/economy.md:207`, `https://create.roblox.com/docs/cloud-services/data-stores/error-codes-and-limits`).
- **Fields** (extending `outputs/research/asuras-path-development/economy.md:226-230` and matching `os.time` timestamps in `src/server/MatchJournal.luau:8`):

| Field | Type | Meaning |
|---|---|---|
| `v` | `number` | Monotonic integer version starting at `1`, incremented on every state change (`outputs/research/asuras-path-development/economy.md:227`). |
| `listingId` | `string` | GUID matching the key suffix (`outputs/research/asuras-path-development/economy.md:207`). |
| `state` | `"Open" \| "Sold" \| "Cancelled" \| "Expired"` | Single authoritative lifecycle state (`outputs/research/asuras-path-development/economy.md:227`). |
| `sellerId` | `number` | Seller `Player.UserId` integer, allowing negative Studio local-server IDs (`src/shared/ProfileSchema.luau:165-166`). |
| `listReqId` | `string` | Seller idempotency key that created the listing (`outputs/research/asuras-path-development/economy.md:234`). |
| `item` | `{ kind: "Material" \| "Weapon", id: string, qty: number, level: number?, infusion: string? }` | Item snapshot; `qty` is `1..99` for materials (`outputs/research/asuras-path-development/economy.md:192`) and `1` for weapons; `level` (`0..10`) and `infusion` match `src/shared/RPGInventory.luau:24-25,52-53`. |
| `price` | `number` | Whole-number Qi buyout price within safe integer bounds (`src/shared/RPGInventory.luau:8-9`). |
| `fee` | `number` | Server-computed sale fee `math.max(1, math.floor(price * 0.05))` (`outputs/research/asuras-path-development/economy.md:274`). |
| `deposit` | `number` | Server-computed listing deposit `math.max(10, math.floor(price * 0.02))` (`outputs/research/asuras-path-development/economy.md:274`). |
| `createdAt` | `number` | `os.time()` creation timestamp (`src/server/PersistenceService.luau:19`). |
| `endsAt` | `number` | `createdAt + durationSeconds` expiration timestamp (`outputs/research/asuras-path-development/economy.md:228`). |
| `buyerId` | `number?` | Winning buyer `Player.UserId`, set only when `state == "Sold"` (`outputs/research/asuras-path-development/economy.md:229`). |
| `buyReqId` | `string?` | Winning buyer idempotency key, set only when `state == "Sold"` (`outputs/research/asuras-path-development/economy.md:229`). |
| `soldAt` | `number?` | `os.time()` timestamp when `state` moved to `"Sold"` (for audit; `https://create.roblox.com/docs/production/analytics/economy-events`). |
| `proceeds` | `{ amount: number, claimed: boolean }` | `amount = price - fee`; `claimed` starts `false` and marks cleanup after seller payout (`outputs/research/asuras-path-development/economy.md:229,254,274`). |

### 2.3 Escrow Record

- **Store and key:** DataStore `AsuraProfiles_v1`, key `"Player_" .. userId`, inside a new `profile.market` table migrated and validated alongside `profile.arenaWagers` (`src/server/PersistenceService.luau:17`, `src/server/ProfileStore.luau:646`, `src/shared/RPGProfile.luau:45-50,69-73`, `outputs/research/asuras-path-development/economy.md:213-221`).
- **Schema version bump:** Bump `CURRENT_SCHEMA_VERSION` from `4` to `5` in `src/shared/ProfileSchema.luau:52` so older servers reject newer profiles instead of stripping `profile.market` on save (`src/shared/ProfileSchema.luau:229-232`).
- **Seller item escrow map** `profile.market.escrow[listingId]` (cap 10 open entries; `outputs/research/asuras-path-development/economy.md:218`):

| Field | Type | Meaning |
|---|---|---|
| `listingId` | `string` | Matching listing GUID (`outputs/research/asuras-path-development/economy.md:218`). |
| `listReqId` | `string` | Seller idempotency key (`outputs/research/asuras-path-development/economy.md:234`). |
| `item` | `{ kind: "Material" \| "Weapon", id: string, qty: number, level: number?, infusion: string? }` | Exact copy of removed inventory item (`outputs/research/asuras-path-development/economy.md:218`). |
| `price` | `number` | Requested buyout price in Qi (`outputs/research/asuras-path-development/economy.md:228`). |
| `deposit` | `number` | Listing deposit deducted at Step 1 (`outputs/research/asuras-path-development/economy.md:274`). |
| `createdAt` | `number` | `os.time()` when escrowed (`src/server/PersistenceService.luau:19`). |
| `endsAt` | `number` | `os.time()` expiry deadline (`outputs/research/asuras-path-development/economy.md:228`). |
| `state` | `"Escrowed" \| "Published"` | `"Escrowed"` before `"L_" .. listingId` is confirmed in `AsuraAuction_v1`; `"Published"` after (`outputs/research/asuras-path-development/economy.md:241-244`). |

- **Buyer Qi escrow map** `profile.market.holds[buyReqId]` (cap 10 open entries; `outputs/research/asuras-path-development/economy.md:219`):

| Field | Type | Meaning |
|---|---|---|
| `buyReqId` | `string` | Buyer idempotency key (`outputs/research/asuras-path-development/economy.md:219,234`). |
| `listingId` | `string` | Target listing GUID (`outputs/research/asuras-path-development/economy.md:219`). |
| `item` | `{ kind: "Material" \| "Weapon", id: string, qty: number, level: number?, infusion: string? }` | Expected item snapshot checked before hold (prevents duplicate unique-weapon holds; `src/shared/RPGInventory.luau:22-27`, `outputs/research/asuras-path-development/economy.md:208`). |
| `price` | `number` | Debited Qi held in escrow (`outputs/research/asuras-path-development/economy.md:219,247`). |
| `createdAt` | `number` | `os.time()` when hold was placed (`src/server/PersistenceService.luau:19`). |
| `state` | `"Held"` | Open until listing confirms `"Sold"` to `buyReqId` or loss/cancel/expiry (`outputs/research/asuras-path-development/economy.md:247-249`). |

### 2.4 Receipt Record

- **Atomic per-player receipt ledger:** `profile.market.receipts[requestId]` inside `AsuraProfiles_v1` key `"Player_" .. userId` (`src/server/ProfileStore.luau:646,703-721`, `outputs/research/asuras-path-development/economy.md:217,234`). Every balance or inventory change writes its receipt in the same `UpdateAsync` callback so retries see an existing key and exit cleanly (`src/server/ProfileStore.luau:707-720`).
- **Fields of `profile.market.receipts[requestId]`:**

| Field | Type | Meaning |
|---|---|---|
| `op` | `"List" \| "Buy" \| "Cancel" \| "Expire" \| "Claim"` | Operation type (`outputs/research/asuras-path-development/economy.md:220`). |
| `listingId` | `string` | Related listing GUID (`outputs/research/asuras-path-development/economy.md:220`). |
| `outcome` | `"Listed" \| "Delivered" \| "Refunded" \| "Returned" \| "Claimed"` | Terminal settlement result (`outputs/research/asuras-path-development/economy.md:217`). |
| `qiDelta` | `number` | Signed integer Qi applied in the committing transaction (`outputs/research/asuras-path-development/economy.md:234`). |
| `at` | `number` | `os.time()` commit timestamp (`src/server/PersistenceService.luau:19`). |

- **Ledger bound and pruning:** Cap `profile.market.receipts` at 512 entries and prune oldest terminal entries past 480 whose `listingId` is absent from `profile.market.escrow` and `profile.market.holds`, mirroring the 480/512 pruning pattern in `src/server/Services/WagerService.luau:99-100` and `src/shared/RPGProfile.luau:71` (`outputs/research/asuras-path-development/economy.md:234`).
- **Cross-party settlement proof:** The `"L_" .. listingId` record in `AsuraAuction_v1` retains `sellerId`, `buyerId`, `buyReqId`, `price`, `fee`, `soldAt`, and `proceeds` after sale so both sides can independently verify settlement even after profile ledger pruning (`outputs/research/asuras-path-development/economy.md:227-229,254`).

### 2.5 Ephemeral MemoryStore Maps, Queue, and MessagingService Topic

| Service and call | Name | Key / Sort Key / Value | TTL / Limit basis |
|---|---|---|---|
| `MemoryStoreService:GetSortedMap` | `"AsuraAuction_ByPrice_" .. category` (categories `"Material"`, `"Weapon"`) | Key `listingId` (36 chars <= 128); numeric sort key `price`; value `{ listingId, v, sellerId, item, price, endsAt }` (~200 B <= 32 KB) | TTL `math.clamp(endsAt - os.time() + 300, 60, 3888000)` (`https://create.roblox.com/docs/cloud-services/memory-stores/sorted-map`, `https://create.roblox.com/docs/cloud-services/memory-stores`). |
| `MemoryStoreService:GetSortedMap` | `"AsuraAuction_ByExpiry"` | Key `listingId`; numeric sort key `endsAt`; value `{ listingId, sellerId, endsAt }` | TTL `math.clamp(endsAt - os.time() + 86400, 60, 3888000)` so sweepers can query overdue items (`https://create.roblox.com/docs/cloud-services/memory-stores/sorted-map`). |
| `MemoryStoreService:GetQueue` | `"AsuraAuction_ExpireQueue"` (invisibility timeout `30` s) | Item `{ listingId, endsAt }` (~80 B <= 32 KB), priority `0` | TTL `3600` s; 30 s invisibility timeout avoids duplicate sweeper work (`https://create.roblox.com/docs/cloud-services/memory-stores/queue`). |
| `MessagingService:SubscribeAsync` / `PublishAsync` | Topic `"AsuraAuction_Events_v1"` (22 chars <= 80) | Payload `{ op, listingId, v, category }` (~120 B <= 1,024 B) | Best-effort cache invalidation hint only (`https://create.roblox.com/docs/cloud-services/cross-server-messaging`, `https://create.roblox.com/docs/reference/engine/classes/MessagingService`). |

---

## 3. Flows

All flows run server-side only after validating packet shape, rate limits via `IntentProtocol.Take`, proximity/non-combat state, and `PolicyService:GetPolicyInfoForPlayerAsync` (`src/infrastructure/IntentProtocol.luau:12-27`, `src/server/Services/DialogueActions.luau:15-19`, `src/server/ShopService.luau:12-26`, `https://create.roblox.com/docs/scripting/events/remote`, `https://create.roblox.com/docs/reference/engine/classes/PolicyService`). Before any mutating flow, the server calls `WorldService.Flush(userId, 3)` so unbanked session Qi is banked first (`src/server/Services/DialogueActions.luau:31`, `src/server/Services/WorldService.luau:372-380`).

### 3.1 List

1. Client generates `listReqId` (GUID, `^[%w_-]+$`, max 64 chars) once per submit click and sends `{ action = "List", reqId = listReqId, item = {...}, price = price, duration = duration }` over `AuctionIntent` (`outputs/research/asuras-path-development/economy.md:234`).
2. Server validates shape, positive integer `price` within bounds, allowed `duration` (e.g., 24 h or 72 h), tradable item ID (refusing `Unarmed`, `Jian`, equipped `MainWeapon`/`OffWeapon`, lore, remembrances, and armour), and active `PolicyService` permission (`src/shared/RPGInventory.luau:59`, `src/shared/RPGProfile.luau:57`, `outputs/research/asuras-path-development/economy.md:209`, `https://create.roblox.com/docs/reference/engine/classes/PolicyService`).
3. Server pre-checks cached `Persistence.Get(sellerId)`: `profile.market.receipts[listReqId]` absent, active escrow count `< 10`, item owned, and `profile.qiEssence >= deposit` (`src/server/ForgeService.luau:26-27,88-89`).
4. Server mints `listingId = HttpService:GenerateGUID(false)` (`src/server/PersistenceService.luau:19`) and computes `deposit = math.max(10, math.floor(price * 0.02))` and `fee = math.max(1, math.floor(price * 0.05))` (`outputs/research/asuras-path-development/economy.md:274`).
5. **Phase 1 (Seller Profile Commit):** Server runs `Persistence.Transaction(sellerId, fn)` (`src/server/PersistenceService.luau:40`, `src/server/ProfileStore.luau:632-693`). Inside `fn`:
   - If `p.market.receipts[listReqId]` exists, return `false` (no-op; `src/server/ProfileStore.luau:663-665`).
   - Re-assert escrow count `< 10`, item ownership, and `p.qiEssence >= deposit`.
   - Deduct item from `p.inventory.Materials[id]` (or, if weapons are enabled, remove `p.inventory.Weapons[id]`, `p.souls.inventory.weapons[id]`, `p.souls.inventory.reinforcement[id]`, and handle `p.weaponMastery[id]` per Section 6.2; `src/server/ProfileBridge.luau:28-34`, `src/shared/RPGProfile.luau:68`).
   - Deduct `p.qiEssence -= deposit`.
   - Insert `p.market.escrow[listingId]` with `state = "Escrowed"` and `p.market.receipts[listReqId] = { op = "List", listingId = listingId, outcome = "Listed", qiDelta = -deposit, at = now }` (`outputs/research/asuras-path-development/economy.md:241`).
6. **Phase 2 (Listing Commit):** Server calls `AsuraAuction_v1:UpdateAsync("L_" .. listingId, fn)` under retry backoff (`src/server/ProfileStore.luau:533-547`, `src/server/MatchJournal.luau:5-11`, `https://create.roblox.com/docs/reference/engine/classes/GlobalDataStore`). Callback returns `old or newListingRecord` (idempotent create-if-absent).
7. **Phase 3 (Mark Published):** Server runs `Persistence.Transaction(sellerId, fn)` setting `p.market.escrow[listingId].state = "Published"` if still `"Escrowed"` (`outputs/research/asuras-path-development/economy.md:244`).
8. **Phase 4 (Best-Effort Index & Broadcast):** Under `pcall`, server writes the listing summary to `AsuraAuction_ByPrice_<category>:SetAsync` and `AsuraAuction_ByExpiry:SetAsync`, then publishes `{ op = "Open", listingId = listingId, v = 1, category = category }` via `MessagingService:PublishAsync` (`https://create.roblox.com/docs/cloud-services/memory-stores/sorted-map`, `https://create.roblox.com/docs/cloud-services/cross-server-messaging`).
9. Server logs the deposit sink via `AnalyticsService:LogEconomyEvent` and refreshes the seller client via `Loot.Sync` and `AuctionIntent` (`src/server/Services/LootService.luau:28-34`, `https://create.roblox.com/docs/production/analytics/economy-events`).

### 3.2 Buy

1. Client generates `buyReqId` once per buy click and sends `{ action = "Buy", reqId = buyReqId, listingId = listingId, expectedPrice = price, expectedVersion = v }` over `AuctionIntent` (`outputs/research/asuras-path-development/economy.md:234`, quote-match pattern from `src/shared/ProgressionRules.luau:28-32`).
2. Server reads the live listing record via `AsuraAuction_v1:GetAsync("L_" .. listingId)` (never trusting MemoryStore or client price; `outputs/research/asuras-path-development/economy.md:268`). Server rejects if missing, `state ~= "Open"`, `endsAt <= os.time()`, `sellerId == buyerId`, `price ~= expectedPrice`, or `v ~= expectedVersion` (`outputs/research/asuras-path-development/economy.md:286`).
3. Server pre-checks `Persistence.Get(buyerId)`: `profile.market.receipts[buyReqId]` absent, `profile.market.holds[buyReqId]` absent, active holds `< 10`, `profile.qiEssence >= listing.price`, and if `item.kind == "Weapon"`, buyer does not own `item.id` and holds no open buy hold for `item.id` (`src/shared/RPGInventory.luau:22-27`, `outputs/research/asuras-path-development/economy.md:208`).
4. **Phase 1 (Buyer Hold):** Server runs `Persistence.Transaction(buyerId, fn)` (`src/server/ProfileStore.luau:632-693`). Inside `fn`:
   - If `p.market.receipts[buyReqId]` or `p.market.holds[buyReqId]` already exists, return `false` (no-op).
   - Re-assert holds `< 10`, `p.qiEssence >= listing.price`, and weapon uniqueness if applicable.
   - Deduct `p.qiEssence -= listing.price`.
   - Write `p.market.holds[buyReqId] = { buyReqId = buyReqId, listingId = listingId, item = listing.item, price = listing.price, createdAt = now, state = "Held" }` (`outputs/research/asuras-path-development/economy.md:247`).
5. **Phase 2 (Authoritative Listing Claim):** Server runs `AsuraAuction_v1:UpdateAsync("L_" .. listingId, fn)` under retry (`https://create.roblox.com/docs/reference/engine/classes/GlobalDataStore`, `outputs/research/asuras-path-development/economy.md:248`). Inside the non-yielding callback:
   - If `old == nil`, return `nil` (cancel write).
   - If `old.state == "Sold"` and `old.buyReqId == buyReqId`, return `old` (idempotent replay of own win).
   - If `old.state ~= "Open"` or `old.endsAt <= now` or `old.price ~= expectedPrice` or `old.sellerId == buyerId`, return `nil` (buyer lost; cancel write).
   - Otherwise mutate `old.state = "Sold"`, `old.buyerId = buyerId`, `old.buyReqId = buyReqId`, `old.soldAt = now`, `old.v += 1`, `old.proceeds = { amount = old.price - old.fee, claimed = false }`, and return `old` (`outputs/research/asuras-path-development/economy.md:248`).
6. **Phase 3 (Buyer Settle):** Server inspects the listing result (re-reading via `GetAsync` if `UpdateAsync` returned `nil` on cancellation; `https://create.roblox.com/docs/reference/engine/classes/GlobalDataStore`):
   - **Win (`record.state == "Sold"` and `record.buyReqId == buyReqId`):** Run `Persistence.Transaction(buyerId, fn)` that verifies `p.market.holds[buyReqId] ~= nil`, adds `record.item` to `p.inventory`, deletes `p.market.holds[buyReqId]`, and writes `p.market.receipts[buyReqId] = { op = "Buy", listingId = listingId, outcome = "Delivered", qiDelta = -record.price, at = now }` (`outputs/research/asuras-path-development/economy.md:249`).
   - **Loss (any other terminal state or different `buyReqId`):** Run `Persistence.Transaction(buyerId, fn)` that verifies `p.market.holds[buyReqId] ~= nil`, refunds `p.qiEssence += hold.price`, deletes `p.market.holds[buyReqId]`, and writes `p.market.receipts[buyReqId] = { op = "Buy", listingId = listingId, outcome = "Refunded", qiDelta = 0, at = now }` (`outputs/research/asuras-path-development/economy.md:249`).
7. **Phase 4 (Index Cleanup & Broadcast):** On win, under `pcall`, remove `listingId` from `AsuraAuction_ByPrice_<category>` and `AsuraAuction_ByExpiry`, and publish `{ op = "Sold", listingId = listingId, v = record.v, category = category }` via `MessagingService:PublishAsync` (`https://create.roblox.com/docs/cloud-services/memory-stores/sorted-map`, `https://create.roblox.com/docs/cloud-services/cross-server-messaging`).
8. Server logs the buyer spend and 5% fee sink via `AnalyticsService:LogEconomyEvent` and refreshes the buyer client (`https://create.roblox.com/docs/production/analytics/economy-events`).

### 3.3 Cancel

1. Client sends `{ action = "Cancel", reqId = cancelReqId, listingId = listingId }` over `AuctionIntent` (`outputs/research/asuras-path-development/economy.md:234`).
2. Server verifies `Persistence.Get(sellerId)` has `profile.market.escrow[listingId]` (`outputs/research/asuras-path-development/economy.md:252`).
3. **Phase 1 (Authoritative Cancel):** Server runs `AsuraAuction_v1:UpdateAsync("L_" .. listingId, fn)` (`https://create.roblox.com/docs/reference/engine/classes/GlobalDataStore`). Inside `fn`:
   - If `old == nil`, return `nil`.
   - If `old.sellerId ~= sellerId`, return `nil`.
   - If `old.state == "Open"`, set `old.state = "Cancelled"`, `old.v += 1`, and return `old`; otherwise return `nil` (already `"Sold"`, `"Cancelled"`, or `"Expired"`).
4. **Phase 2 (Seller Return):** Server reads the authoritative listing state:
   - If `state == "Cancelled"` (or if `old == nil` and `escrow.state == "Escrowed"`), run `Persistence.Transaction(sellerId, fn)`: if `p.market.receipts["ret:" .. listingId]` exists return `false`; return `escrow.item` to `p.inventory`; refund `escrow.deposit` only if `now - escrow.createdAt <= 60` (`outputs/research/asuras-path-development/economy.md:274`); delete `p.market.escrow[listingId]`; write `p.market.receipts["ret:" .. listingId]` and `p.market.receipts[cancelReqId]` with `outcome = "Returned"`.
   - If `state == "Sold"`, inform seller the item already sold and route to Claim Proceeds (3.5).
   - If `state == "Expired"`, route to Expire return (3.4).
5. **Phase 3 (Index Cleanup & Broadcast):** Under `pcall`, remove `listingId` from both MemoryStore sorted maps and publish `{ op = "Cancelled", listingId = listingId, v = record.v, category = category }` via `MessagingService:PublishAsync` (`https://create.roblox.com/docs/cloud-services/memory-stores/sorted-map`, `https://create.roblox.com/docs/cloud-services/cross-server-messaging`).

### 3.4 Expire

1. **Trigger (two redundant paths):**
   - **Sweeper path:** Every 30 seconds (with random jitter to avoid spikes; `https://create.roblox.com/docs/cloud-services/memory-stores/best-practices`), a server queries `AsuraAuction_ByExpiry:GetRangeAsync(Enum.SortDirection.Ascending, 20, nil, { sortKey = os.time() })` and enqueues overdue `{ listingId, endsAt }` entries into `AsuraAuction_ExpireQueue:AddAsync` (`https://create.roblox.com/docs/cloud-services/memory-stores/sorted-map`, `https://create.roblox.com/docs/cloud-services/memory-stores/queue`). A worker loop calls `AsuraAuction_ExpireQueue:ReadAsync(10, false, 0)` (30 s invisibility timeout).
   - **Lazy / seller-join path:** Any buyer read or `AuctionService.Recover(sellerId)` that sees `endsAt <= os.time()` runs Step 2 directly, so expiry never depends on MemoryStore staying populated (`outputs/research/asuras-path-development/economy.md:252,262`).
2. **Authoritative Expiry:** Server runs `AsuraAuction_v1:UpdateAsync("L_" .. listingId, fn)` (`https://create.roblox.com/docs/reference/engine/classes/GlobalDataStore`). If `old and old.state == "Open" and old.endsAt <= now`, set `old.state = "Expired"`, `old.v += 1`, and return `old`; else return `nil`.
3. **Cleanup:** Under `pcall`, remove `listingId` from `AsuraAuction_ByPrice_<category>`, `AsuraAuction_ByExpiry`, and (for sweeper) `AsuraAuction_ExpireQueue:RemoveAsync(readId)` (`https://create.roblox.com/docs/cloud-services/memory-stores/queue`). Publish `{ op = "Expired", listingId = listingId, v = v, category = category }` via `MessagingService:PublishAsync` (`https://create.roblox.com/docs/cloud-services/cross-server-messaging`).
4. **Item Return (Seller Online or Next Join):** The seller's server runs `Persistence.Transaction(sellerId, fn)`: if `p.market.receipts["ret:" .. listingId]` exists return `false`; restore `escrow.item` to `p.inventory` (deposit is NOT refunded on expiry; `outputs/research/asuras-path-development/economy.md:274`); delete `p.market.escrow[listingId]`; write `p.market.receipts["ret:" .. listingId] = { op = "Expire", listingId = listingId, outcome = "Returned", qiDelta = 0, at = now }`.

### 3.5 Claim Proceeds

1. Triggered on seller join (`AuctionService.Recover`), on the 5-second loop when `next(profile.market.escrow) ~= nil`, or when the seller opens the market panel and clicks Claim (`outputs/research/asuras-path-development/economy.md:254,263`, `src/server/Services/WagerService.luau:31-42,121-126`).
2. For each `listingId` in `profile.market.escrow`, server reads `AsuraAuction_v1:GetAsync("L_" .. listingId)`.
3. If `record.state == "Sold"` and `record.sellerId == sellerId`:
   - **Phase 1 (Authoritative Payout Commit):** Server runs `Persistence.Transaction(sellerId, fn)` (`src/server/ProfileStore.luau:632-693`). Inside `fn`:
     - Let `claimKey = "claim:" .. listingId`. If `p.market.receipts[claimKey]` exists, delete stale `p.market.escrow[listingId]` if still present and return `true` (idempotent; `outputs/research/asuras-path-development/economy.md:254`).
     - Assert `p.market.escrow[listingId] ~= nil`.
     - Credit `p.qiEssence = math.min(9007199254740991, p.qiEssence + record.proceeds.amount)` (`src/shared/RPGProfile.luau:16`).
     - Delete `p.market.escrow[listingId]`.
     - Write `p.market.receipts[claimKey] = { op = "Claim", listingId = listingId, outcome = "Claimed", qiDelta = record.proceeds.amount, at = now }` (`outputs/research/asuras-path-development/economy.md:254`).
   - **Phase 2 (Listing Cleanup):** After Phase 1 succeeds, call `AsuraAuction_v1:UpdateAsync("L_" .. listingId, fn)` to set `old.proceeds.claimed = true` (`outputs/research/asuras-path-development/economy.md:254`). If Phase 2 fails, the listing still shows `claimed = false`, but `p.market.escrow[listingId]` is gone and `p.market.receipts[claimKey]` prevents any double payout (`outputs/research/asuras-path-development/economy.md:254`).
4. Server notifies the seller client via `AuctionIntent` and refreshes progression/inventory (`src/server/Bootstrap.server.luau:134-139`).

---

## 4. The Four Failure Cases

### 4.1 Ownership and Escrow

- **Who owns the item while listed:** Neither the seller's live inventory nor any buyer owns it; the listing's escrow contract owns it. The item is deleted from `p.inventory` and placed into `p.market.escrow[listingId]` inside one `Persistence.Transaction` (`GlobalDataStore:UpdateAsync` on `"Player_" .. sellerId`), so the seller cannot equip, upgrade, infuse, consume, or re-list it while listed (`src/server/ProfileStore.luau:646-677`, `outputs/research/asuras-path-development/economy.md:241,280`).
- **Who owns Qi during a purchase:** Buyer Qi is deducted from `p.qiEssence` into `p.market.holds[buyReqId]` inside one `Persistence.Transaction` before touching `AsuraAuction_v1`, so the buyer cannot spend the same Qi at Gao, the Hermit, the Colosseum wager board, or a second listing (`src/server/ForgeService.luau:84-94`, `src/server/Services/WagerService.luau:95-102`, `outputs/research/asuras-path-development/economy.md:247`).
- **Exact guard:**
  - `ProfileStore:Transaction` enforces session-lease ownership (`old.session.id == self.options.owner` and `old.session.expires > now`) and runs `ProfileSchema.Validate` inside `GlobalDataStore:UpdateAsync("Player_" .. id, fn)` (`src/server/ProfileStore.luau:646-677`, `https://create.roblox.com/docs/reference/engine/classes/GlobalDataStore`).
  - `AsuraAuction_v1:UpdateAsync("L_" .. listingId, fn)` is the single authority that transfers ownership from seller escrow to winning `buyerId`/`buyReqId` (`outputs/research/asuras-path-development/economy.md:248,284`).
- **Recovery path:**
  - If `state == "Sold"` with `buyReqId == hold.buyReqId`, the buyer's `AuctionService.Recover` delivers the item and clears `holds[buyReqId]`; the seller's `AuctionService.Recover` credits `proceeds.amount` and clears `escrow[listingId]` (`outputs/research/asuras-path-development/economy.md:254,260`).
  - If `state == "Cancelled"` or `"Expired"`, the seller's `AuctionService.Recover` returns `escrow[listingId].item` to `p.inventory` and clears `escrow[listingId]` (`outputs/research/asuras-path-development/economy.md:252`).

### 4.2 Duplicate Requests (Double Clicks and Retries)

- **Failure modes:** Rapid UI double-clicks, client network retries with the same `requestId`, and DataStore lost replies where `UpdateAsync` commits remotely before throwing an error back to the server (`src/server/ProfileStore.luau:653-655`, `tools/qa/PrivateBackendValidation.luau:74-84`).
- **Exact guards (four layers):**
  1. **Per-player server busy lock and token bucket:** `busy[userId]` drops overlapping in-flight requests on the same server, and `IntentProtocol.Take` enforces rate limits (`src/server/Services/DialogueService.luau:68-69,114-116`, `src/server/ProfileStore.luau:637-639`, `src/infrastructure/IntentProtocol.luau:21-27`).
  2. **Client idempotency key (`reqId`):** Validated as a non-empty string `<= 64` chars matching `^[%w_-]+$` (`outputs/research/asuras-path-development/economy.md:234`). Inside `Persistence.Transaction`, if `p.market.receipts[reqId]` or `p.market.holds[reqId]` already exists, `fn` returns `false` (cancelled no-op write, zero retries, zero second debit; `src/server/ProfileStore.luau:663-665,678-683`).
  3. **`ProfileStore` operation deduplication:** Each `Persistence.Transaction` stamps `lastOperation = self.options.owner .. ":" .. self.operation`. If `UpdateAsync` commits and the reply is lost, `Store.Retry` re-runs `UpdateAsync`, sees `old.lastOperation == operationId`, and returns `old` unchanged (`src/server/ProfileStore.luau:641-642,653-655`).
  4. **Listing-side idempotency:** Listing creation returns `old or newListingRecord` (`src/server/MatchJournal.luau:5-11`), and Buy returns `old` unchanged when `old.state == "Sold"` and `old.buyReqId == buyReqId` (`https://create.roblox.com/docs/reference/engine/classes/GlobalDataStore`).
- **Recovery path:** When a duplicate `reqId` arrives after an earlier reply was lost, the server reads the already-committed receipt from `profile.market.receipts[reqId]` (or resumes the open hold/escrow via `AuctionService.Recover`) and resends the final state to the client without re-charging (`src/server/ProfileStore.luau:707-712`, `outputs/research/asuras-path-development/economy.md:234`).

### 4.3 Concurrent Purchases (Two Buyers Across Servers)

- **Failure mode:** Buyer A on Server 1 and Buyer B on Server 2 both see `"L_" .. listingId` as `"Open"` in `AsuraAuction_ByPrice_<category>` and click Buy at the same millisecond (`outputs/research/asuras-path-development/economy.md:248`).
- **Exact guard:**
  - Both servers debit their own buyer's profile into `p.market.holds[buyReqId]` first (Phase 1).
  - Both servers call `AsuraAuction_v1:UpdateAsync("L_" .. listingId, fn)` (Phase 2). Roblox serializes `UpdateAsync` per key; if Server 1 commits first, Server 2's transform callback is automatically re-invoked with Server 1's fresh value (`https://create.roblox.com/docs/reference/engine/classes/GlobalDataStore`).
  - Inside `fn`, Server 1 sees `old.state == "Open"` and `old.endsAt > now`, writes `old.state = "Sold"`, `old.buyerId = A`, `old.buyReqId = reqA`, and returns `old`.
  - Server 2's re-run sees `old.state == "Sold"` with `old.buyReqId == reqA ~= reqB`, so it returns `nil`, cancelling the write (`https://create.roblox.com/docs/reference/engine/classes/GlobalDataStore`).
- **Recovery path:**
  - Server 1 sees `record.buyReqId == reqA`, runs Buyer A's delivery `Persistence.Transaction`, deletes `holds[reqA]`, and writes `receipts[reqA].outcome = "Delivered"` (`outputs/research/asuras-path-development/economy.md:249`).
  - Server 2 sees `UpdateAsync` returned `nil`, verifies via `GetAsync("L_" .. listingId)` that `buyReqId ~= reqB`, runs Buyer B's refund `Persistence.Transaction`, restores `hold.price` to Buyer B's `qiEssence`, deletes `holds[reqB]`, and writes `receipts[reqB].outcome = "Refunded"` (`outputs/research/asuras-path-development/economy.md:249,285`).
  - Because `buyReqId` on `"L_" .. listingId` is immutable once `"Sold"`, Buyer B can never receive the item and Buyer A can never receive a refund (`outputs/research/asuras-path-development/economy.md:285`).

### 4.4 Interrupted Transactions (Server Shutdown or Player Disconnect)

- **Failure mode:** A server terminates (with `DataModel:BindToClose` enforcing a hard 30-second cap; `https://create.roblox.com/docs/reference/engine/classes/DataModel`, `src/server/Bootstrap.server.luau:55,348-380`) or a player disconnects (`Players.PlayerRemoving`; `src/server/Bootstrap.server.luau:196-212`) between Phase 1 and Phase 3 of List, Buy, Cancel, or Claim.
- **Exact guard:**
  - `Bootstrap` stops new loads (`Persistence.StopLoading()`), runs `AuctionService.Close(deadline)` to stop new auction requests and wait briefly for in-flight transactions before `Persistence.Close(deadline)` releases profile leases (`src/server/Bootstrap.server.luau:353-370`, `src/server/PersistenceService.luau:76-88`).
  - If the server hard-crashes before releasing leases, `ProfileStore` leases expire after `Config.Backend.LeaseSeconds` (180 s), fencing the dead server from late writes while allowing the player's next server to take over (`src/shared/Config.luau:10`, `src/server/ProfileStore.luau:581-583,649-652`, `tools/qa/PrivateCrossJob.server.luau:130-143`).
  - Every partial state is durably recorded in `profile.market.escrow` or `profile.market.holds` before any second key is touched (`outputs/research/asuras-path-development/economy.md:238`).
- **Recovery path on next join (`AuctionService.Recover(userId)` called from `Bootstrap.hydrate` after `Persistence.Load`):**
  1. **Open `escrow[listingId]` with `state == "Escrowed"`:** Read `AsuraAuction_v1:GetAsync("L_" .. listingId)`.
     - If listing exists: resume List Phase 3 (`state = "Published"`) and re-insert into MemoryStore (`outputs/research/asuras-path-development/economy.md:259`).
     - If listing is absent and `now - createdAt < 600` (10 min): retry List Phase 2 (`UpdateAsync` create-if-absent) then Phase 3 and MemoryStore (`outputs/research/asuras-path-development/economy.md:259`).
     - If listing is absent and `now - createdAt >= 600`: run Seller Transaction to return `escrow.item` and `escrow.deposit`, delete `escrow[listingId]`, and record `receipts["ret:" .. listingId]` with `outcome = "Returned"` (`outputs/research/asuras-path-development/economy.md:259`).
  2. **Open `escrow[listingId]` with `state == "Published"`:** Read `AsuraAuction_v1:GetAsync("L_" .. listingId)`.
     - If `state == "Sold"`: run Claim Proceeds (3.5) (`outputs/research/asuras-path-development/economy.md:254,261`).
     - If `state == "Cancelled"` or `"Expired"`: run item return Transaction (3.3/3.4) (`outputs/research/asuras-path-development/economy.md:252`).
     - If `state == "Open"` and `endsAt <= now`: run Expire (3.4) (`outputs/research/asuras-path-development/economy.md:252`).
     - If `state == "Open"` and `endsAt > now`: re-insert into `AsuraAuction_ByPrice_<category>` and `AsuraAuction_ByExpiry` if missing from MemoryStore (`outputs/research/asuras-path-development/economy.md:267`).
  3. **Open `holds[buyReqId]` (`state == "Held"`):** Read `AsuraAuction_v1:GetAsync("L_" .. hold.listingId)`.
     - If `record == nil`: refund `hold.price` and write `receipts[buyReqId].outcome = "Refunded"` (`outputs/research/asuras-path-development/economy.md:260`).
     - If `record.state == "Sold"` and `record.buyReqId == buyReqId`: deliver `record.item`, delete `holds[buyReqId]`, and write `receipts[buyReqId].outcome = "Delivered"` (`outputs/research/asuras-path-development/economy.md:260`).
     - If `record.state == "Sold"` (to another `buyReqId`), `"Cancelled"`, or `"Expired"`: refund `hold.price`, delete `holds[buyReqId]`, and write `receipts[buyReqId].outcome = "Refunded"` (`outputs/research/asuras-path-development/economy.md:260`).
     - If `record.state == "Open"` and `record.endsAt > now`: either refund immediately (simplest UX: player does not get surprise-charged hours later after disconnecting) or retry Buy Phase 2; this design defaults to **refund on reconnect** if `now - hold.createdAt > 15` so an interrupted buyer is never surprised by a stale purchase (`outputs/research/asuras-path-development/economy.md:260`).
  4. **Periodic sweep:** A 5-second background loop calls `AuctionService.Recover(userId)` only for online players with non-empty `escrow` or `holds`, matching `src/server/Services/WagerService.luau:121-126` (`outputs/research/asuras-path-development/economy.md:263`).

---

## 5. Limits and Costs

### 5.1 DataStoreService Budgets and Per-Flow Cost

- **Platform quotas:** Read budget is `300 + 40 * concurrentUsers` requests/min; write budget is `300 + 20 * concurrentUsers` requests/min (`https://create.roblox.com/docs/cloud-services/data-stores/error-codes-and-limits`). Every `UpdateAsync` consumes **both** 1 read and 1 write (`https://create.roblox.com/docs/reference/engine/classes/GlobalDataStore`, `https://create.roblox.com/docs/cloud-services/data-stores/error-codes-and-limits`).
- **Queue and size caps:** Each request queue caps at 30 requests before dropping with error codes 301–306; per-key throughput caps at 25 MB/min read and 4 MB/min write over a 60-second window; key/store names cap at 50 characters and values at 4,194,304 bytes (`https://create.roblox.com/docs/cloud-services/data-stores/error-codes-and-limits`). `ProfileStore` further caps profile records at 3,500,000 conservative JSON bytes (`src/server/ProfileStore.luau:111,130-133`).
- **Shared budget impact:** `AsuraProfiles_v1` autosaves every 45 s (`src/shared/Config.luau:10`, `src/server/PersistenceService.luau:58-74`), plus `AsuraMatches_v1`, `AsuraSpectatorWagers_v1`, and `AsuraAuction_v1` share the same experience-wide DataStore budget (`https://create.roblox.com/docs/cloud-services/data-stores/error-codes-and-limits`).
- **DataStore calls per auction operation (happy path, 0 retries):**
  - **Browse:** 0 DataStore calls (reads MemoryStore + short server cache; `outputs/research/asuras-path-development/economy.md:270`).
  - **List:** 3 `UpdateAsync` calls (seller escrow, listing create, mark published) = 3 reads + 3 writes.
  - **Buy:** 1 `GetAsync` (live check) + 3 `UpdateAsync` (buyer hold, listing claim, buyer delivery/refund) = 4 reads + 3 writes.
  - **Cancel:** 2 `UpdateAsync` (listing cancel, seller item return) = 2 reads + 2 writes.
  - **Claim proceeds:** 1 `GetAsync` + 2 `UpdateAsync` (seller credit, mark `proceeds.claimed = true`) = 3 reads + 2 writes.
  - **Capacity check:** At 100 concurrent players, write budget is `300 + 2,000 = 2,300` writes/min (`https://create.roblox.com/docs/cloud-services/data-stores/error-codes-and-limits`). Autosaves use ~133 writes/min (`100 * 60 / 45`; `src/shared/Config.luau:10`), leaving >2,100 writes/min (~700 List or Buy transactions/min across the whole experience).

### 5.2 MemoryStoreService Quotas

- **Platform quotas:** Request quota is `1,000 + 120 * concurrentUsers` Request Units (RU) per minute globally, with 100,000 RU/min max per individual sorted map or queue (`https://create.roblox.com/docs/cloud-services/memory-stores`). Memory quota is `64 KB + 1.2 KB * concurrentUsers` globally, with 100 MB and 1,000,000 items max per structure (`https://create.roblox.com/docs/cloud-services/memory-stores`).
- **Item and RU costs:** Keys and sort keys cap at 128 characters, values at 32 KB, and TTL at 45 days (`3,888,000` s) (`https://create.roblox.com/docs/cloud-services/memory-stores/sorted-map`, `https://create.roblox.com/docs/cloud-services/memory-stores`). `SetAsync`/`RemoveAsync`/`AddAsync` cost 1 RU; `GetRangeAsync` and `Queue:ReadAsync` cost 1 RU per item returned (`https://create.roblox.com/docs/cloud-services/memory-stores`).
- **Quota control:** Each server caches each category's top page (20 items = 20 RUs per `GetRangeAsync`) in server memory for 5 seconds, invalidated early by `MessagingService` hints (`https://create.roblox.com/docs/cloud-services/memory-stores/best-practices`, `https://create.roblox.com/docs/cloud-services/cross-server-messaging`). With ~200 B per sorted-map entry, 100 CCU yields 184 KB of memory quota (~900 concurrent indexed entries across both maps, or ~450 active listings); if active listings approach 80% of memory quota, shard or trim old browse cache entries and monitor via the Memory Store Observability Dashboard (`https://create.roblox.com/docs/cloud-services/memory-stores`, `https://create.roblox.com/docs/cloud-services/memory-stores/best-practices`).

### 5.3 MessagingService Quotas

- **Platform quotas:** Topic max 80 chars, payload max 1,024 bytes (`https://create.roblox.com/docs/cloud-services/cross-server-messaging`). Publish limit is `600 + 240 * playersInServer` messages/min per server; receive limit is `40 + 80 * servers` per topic/min and `400 + 200 * servers` game-wide/min; subscriptions cap at `20 + 8 * playersInServer` per server (`https://create.roblox.com/docs/cloud-services/cross-server-messaging`).
- **Usage:** One server subscription (`AsuraAuction_Events_v1`) and one ~120-byte publish per List/Buy/Cancel/Expire state change; servers coalesce bursts locally if publish volume approaches budget (`https://create.roblox.com/docs/cloud-services/cross-server-messaging`).

### 5.4 Listing Caps, Rate Limits, and Fees

- **Caps:** Max 10 active `escrow` listings per seller and max 10 active `holds` per buyer (keeps `profile.market` small under the 3.5 MB `ProfileStore.JsonByteUpperBound` and bounds `Recover` DataStore reads on join; `src/server/ProfileStore.luau:111,131`).
- **Per-player rate limits:** Use `IntentProtocol.Take` (`src/infrastructure/IntentProtocol.luau:21-27`) with token bucket `rate = 0.2/s, burst = 2` for List/Buy/Cancel (at most 12 mutations/min/player) and `rate = 1/s, burst = 4` for Browse/Refresh (`outputs/research/asuras-path-development/economy.md:270`).
- **Duration bounds:** Listing duration is chosen from fixed server presets: 24 hours (86,400 s) or 72 hours (259,200 s), both far below the 45-day MemoryStore TTL (`https://create.roblox.com/docs/cloud-services/memory-stores`).
- **Fees (Qi sinks):**
  - **Sale fee:** `math.max(1, math.floor(price * 0.05))`, deducted from seller proceeds (`proceeds.amount = price - fee`), using `math.floor` so total Qi in the economy never increases on a trade (`outputs/research/asuras-path-development/economy.md:274`, `https://create.roblox.com/docs/production/game-design/balance-virtual-economies`).
  - **Listing deposit:** `math.max(10, math.floor(price * 0.02))`, charged at List Phase 1, non-refundable on expiry, refunded only on seller cancel within 60 seconds (`outputs/research/asuras-path-development/economy.md:274`).
  - **Telemetry:** Emit `AnalyticsService:LogEconomyEvent` with `Enum.AnalyticsEconomyFlowType.Sink` for deposits and sale fees (`https://create.roblox.com/docs/production/analytics/economy-events`).

---

## 6. Abuse Cases

### 6.1 Price Manipulation

- **Threats:**
  1. Listing cheap materials (e.g., 1 `SpiritIronOre`, Hermit price 80 Qi; `src/shared/NarrativeCatalog.luau:45`) at absurd prices to transfer Qi or distort perceived market value.
  2. Listing a high-demand item at 1 Qi and swapping/cancelling or exploiting stale UI prices.
  3. Flooding the browse sort order with 1-unit junk listings to hide real offers.
- **Mitigations:**
  - **Server price bands:** For the 7 `Catalog.Trades` items (`src/shared/NarrativeCatalog.luau:45-47`), enforce server-side per-unit bounds anchored to Hermit price: floor `25%` of Hermit price (matching proposed merchant sell-back floor; `outputs/research/asuras-path-development/economy.md:180-186`) and ceiling `100%` of Hermit price (the Hermit sells unlimited supply at fixed prices, so above-Hermit pricing has no legitimate market purpose; `src/server/ForgeService.luau:84-94`, `src/shared/NarrativeCatalog.luau:28,45-47`).
  - **Quote pinning:** Buy requests include `expectedPrice` and `expectedVersion`; `UpdateAsync` refuses if either mismatches (`src/shared/ProgressionRules.luau:28-32`).
  - **Deposit and slot cap:** The 2% non-refundable deposit (`min 10 Qi`) and 10-listing cap make spam flooding costly (`outputs/research/asuras-path-development/economy.md:274`).

### 6.2 Item Duplication

- **Threats:**
  1. Listing an item, then disconnecting or racing a forge/consume call so the item remains in inventory AND appears in the listing.
  2. Replaying a Cancel, Expire, or Buy delivery call to credit the item twice.
  3. **Repo-specific weapon-resurrection trap:** If weapons are tradable and a transaction sets `p.inventory.Weapons[id] = nil` without also clearing `p.souls.inventory.weapons[id]`, `Bridge.reconcile` (`src/server/ProfileBridge.luau:28-34`) re-creates `p.inventory.Weapons[id] = {Level = 0}` before saving — duplicating the weapon! Additionally, `RPG.validate` (`src/shared/RPGProfile.luau:68`) fails with `"Invalid mastery"` if `p.weaponMastery[id]` remains for an unowned weapon.
  4. **Rolling-deploy schema strip:** An older server running `CURRENT_SCHEMA_VERSION = 4` saving a profile with `p.market` would drop `escrow`/`holds`/`receipts` (`src/shared/ProfileSchema.luau:52,225-290`).
  5. **Stale-server write:** A closing server writing after another server took over the player's lease.
- **Mitigations:**
  - **Debit-before-publish & atomic receipts:** Item leaves `p.inventory` and enters `p.market.escrow` in the same `UpdateAsync` as `p.market.receipts[listReqId]`; item returns or delivers only inside a `Persistence.Transaction` keyed by `receipts["ret:" .. listingId]` or `receipts[buyReqId]` (`src/server/ProfileStore.luau:646-677,703-721`, `outputs/research/asuras-path-development/economy.md:280-285`).
  - **Single-server mutex & cross-server lease fence:** `ProfileStore.busy[id]` prevents concurrent forge/talisman/auction transactions on one server (`src/server/ProfileStore.luau:637-639`), and `old.session.id == self.options.owner` inside `UpdateAsync` fences stale servers (`src/server/ProfileStore.luau:649-652`, `tools/qa/PrivateCrossJob.server.luau:57-61`).
  - **Bridge and schema guards:** Bump `CURRENT_SCHEMA_VERSION` to `5` (`src/shared/ProfileSchema.luau:52,230-232`). If weapons become listable, clear `p.souls.inventory.weapons[id]`, `p.souls.inventory.reinforcement[id]`, and archive or clear `p.weaponMastery[id]` in the same `Transaction` (`src/server/ProfileBridge.luau:28-34`, `src/shared/RPGProfile.luau:68`), and never allow `Unarmed`, `Jian`, or equipped weapons (`src/shared/RPGInventory.luau:59`, `src/shared/RPGProfile.luau:57`).

### 6.3 Alt-Account Laundering and Death-Vault Abuse

- **Threats:**
  1. Farming one-time fresh-account rewards (500 starting Qi in `src/shared/RPGProfile.luau:15`, 1,400 lore Qi in `src/shared/NarrativeCatalog.luau:34-43`, or Hollow-Bell Warden 400 Qi in `outputs/research/asuras-path-development/economy.md:38`) on throwaway alts and funneling them to a main via overpriced listings.
  2. Using listings or buy holds to shield banked Qi from bloodstain loss on death (`src/server/ProfileStore.luau:832-855`).
  3. Circumventing regional paid-item trading restrictions once `Config.Features.PaidPurchases` is enabled (`src/shared/Config.luau:11,34`, `src/shared/ShopCatalog.luau:242-251`).
- **Mitigations:**
  - **Self-trade block and friction:** Reject `buyerId == sellerId` (`outputs/research/asuras-path-development/economy.md:286`). The 5% sale fee + 2% deposit (`outputs/research/asuras-path-development/economy.md:274`) and strict price bands (6.1) make transferring Qi through junk items impossible at a profit and punish using listings as a death-proof vault.
  - **Eligibility gates:** Require minimum progression (e.g., `profile.defeatedBosses` or `profile.souls.world.minibosses.HollowBellWarden == true` or `Rules.level(profile.attributes) >= 5`; `src/shared/ProgressionRules.luau:9-11`, `src/server/ProfileStore.luau:939-964`) and optionally gate trading on `Player:IsVerified()` (`https://create.roblox.com/docs/production/game-design/balance-virtual-economies`, Roblox account verification guidance).
  - **Paid-item compliance:** Query `PolicyService:GetPolicyInfoForPlayerAsync(player)` on join/trade and fail closed when `IsPaidItemTradingAllowed ~= true`, reusing the caching pattern in `src/server/ShopService.luau:12-26` (`https://create.roblox.com/docs/reference/engine/classes/PolicyService`).
  - **Audit trail:** Immutable `sellerId`, `buyerId`, `price`, `fee`, and `soldAt` on `"L_" .. listingId` plus `AnalyticsService:LogEconomyEvent` allow detecting repeated pairwise transfers (`https://create.roblox.com/docs/production/analytics/economy-events`).

---

## 7. Integration With Existing Services

| Existing module / file | Symbols reused or updated | Role in M7 |
|---|---|---|
| `src/shared/ProfileSchema.luau` | `CURRENT_SCHEMA_VERSION` (`:52`), `ProfileSchema.Default` (`:61`), `ProfileSchema.Validate` (`:162`), `ProfileSchema.Migrate` (`:225`) | Bump schema version `4 -> 5`; prevent older servers from stripping `profile.market` (`:230-232`). |
| `src/shared/RPGProfile.luau` | `RPG.apply` (`:8`), `RPG.validate` (`:52`) | Fail-closed migration and validation of `p.market` (`escrow`, `holds`, `receipts`), matching `p.arenaWagers` (`:45-50,69-73`). |
| `src/shared/RPGInventory.luau` | `Inventory.integer` (`:8`), `Inventory.id` (`:11`), `Inventory.validate` (`:45`) | Shared integer/id bounds and weapon/material inventory constraints (`:40-59`). |
| `src/server/ProfileStore.luau` | `Store.new` (`:519`), `Store.Retry` (`:533`), `Store.Transaction` (`:632`), `Store.Copy` (`:97`), `Store.JsonByteUpperBound` (`:112`) | Leased `UpdateAsync` engine, `lastOperation` retry deduplication, and 3.5 MB record guard. |
| `src/server/PersistenceService.luau` | `Service.Get` (`:39`), `Service.Transaction` (`:40`), `Service.PublicProfile` (`:53`), `Service.Close` (`:77`) | All buyer/seller mutations; strip `p.market.receipts` in `PublicProfile` (`:55`) while exposing safe escrow/hold summaries. |
| `src/server/ProfileBridge.luau` | `Bridge.toSouls` (`:8`), `Bridge.reconcile` (`:24`) | Syncs `p.qiEssence` with `p.souls.essence` (`:10,26`); must be respected if weapons are ever removed (`:28-34`). |
| `src/server/MatchJournal.luau` & `src/server/Services/WagerLedger.luau` | `Journal:Create` (`MatchJournal.luau:5`), `StudioLiveData` mock switch (`WagerLedger.luau:9-13`) | Template for new `src/server/Services/AuctionLedger.luau` wrapping `AsuraAuction_v1` with an in-memory Studio mock when `Config.Backend.StudioLiveData == false` (`src/shared/Config.luau:10`). |
| `src/server/Services/WagerService.luau` | `Service.Recover` (`:31`), 5 s loop (`:121-126`), `Service.Close` (`:128`), 480/512 pruning (`:99-100`) | Direct architectural blueprint for new `src/server/Services/AuctionService.luau`. |
| `src/server/ForgeService.luau` | `near` (`:9`), `Forge.Trade` (`:84`) | Pre-check cache then re-assert inside `Persistence.Transaction`; reuse `Catalog.Trades` prices (`src/shared/NarrativeCatalog.luau:45-47`). |
| `src/server/Services/DialogueActions.luau` & `DialogueService.luau` | `Actions.near` (`DialogueActions.luau:15`), `World.Flush` (`DialogueActions.luau:31`), `Actions.refresh` (`DialogueActions.luau:123`) | Same non-combat, non-duel, non-hunted (`AI.IsHunting`, `WorldService.IsInBossFight`) gating and post-commit refresh (`Characters.RefreshProgression`, `WorldService.Refresh`, `Loot.Sync`). |
| `src/server/ShopService.luau` | `canRoll` (`:12-26`) | Reuse fail-closed 60 s `PolicyService:GetPolicyInfoForPlayerAsync` cache pattern, checking `IsPaidItemTradingAllowed` (`https://create.roblox.com/docs/reference/engine/classes/PolicyService`). |
| `src/infrastructure/IntentProtocol.luau` | `Protocol.Take` (`:21`), `keys` (`:12`), `finite` (`:9`) | Strict flat packet validation and per-player token buckets for `AuctionIntent`. |
| `src/shared/Config.luau` & `ConfigValidator.luau` | `Config.Backend` (`:10`), `Config.Features` (`:33`), `Config.Release` (`:11`), `Validator.Validate` (`ConfigValidator.luau:107-109`) | Add `Features.AuctionHouse` and `Release.AuctionIntegrationPassed` (must also update `ConfigValidator.luau:108` allowlist). |
| `src/server/Bootstrap.server.luau` | `hydrate` (`:147`), `release` (`:196`), `shutdown` (`:348`), `teardown` (`:81`), startup (`:414-417`) | Start `AuctionService.Start()` beside `Wagering.Start(Colosseum)`; call `AuctionService.Recover(userId)` in `hydrate` beside `Colosseum.Recover` (`:179`); call `AuctionService.Close(deadline)` in `shutdown` before `Persistence.Close(deadline)` (`:358-370`). |
| `default.project.json` | `ReplicatedStorage/AsurasPath/Net` (`:486-512`), `Shared` (`:189-440`), `ServerScriptService/AsurasPath/Services` (`:531-700`) | Add `AuctionIntent` `RemoteEvent` under `Net`, `AuctionRules` under `Shared`, and `AuctionService` + `AuctionLedger` under `Services`. |

---

## 8. Test Plan

Report local regression, Studio multi-client, and private cloud results separately; a local mock pass does not prove live Roblox service behavior (`tools/verify_all.sh:2-3`, `outputs/research/asuras-path-development/economy.md:349`).

### 8.1 Local Mocks (Plain Luau / `lune_compat.py`, No Studio)

Add `tools/test_auction_house.luau` using injectable fake `DataStoreService`, `MemoryStoreService` (sorted map + invisibility-timeout queue), `MessagingService`, and clock/retry hooks, following the exact fake-`UpdateAsync` harness in `tools/test_persistence_migration.luau:20-26,165-214`. Run via `work/bin/luau/luau tools/test_auction_house.luau` and `python3 tools/lune_compat.py --all` (`tools/verify_all.sh:49,80`, `tools/lune_compat.py:12`).

1. **Schema and migration checks:**
   - Old v4 profile with `market == nil` migrates to v5 with empty `escrow`, `holds`, `receipts` and passes `ProfileSchema.Validate` (`src/shared/ProfileSchema.luau:162,225`).
   - Corrupt `market` table asserts in `ProfileSchema.Migrate` (never silently dropped; `src/shared/ProfileSchema.luau:280-286`).
   - v4 server refuses v5 profile (`src/shared/ProfileSchema.luau:230-232`).
   - Receipt ledger prunes oldest terminal entries past 480 while refusing to prune any `listingId` still in `escrow` or `holds` (`src/server/Services/WagerService.luau:99-100`).
2. **Ownership and escrow invariants (seeded random scheduler):**
   - Total Qi invariant (`sum(qiEssence) + sum(holds.price) + sum(unclaimed proceeds) + sum(collected fees + non-refunded deposits) == constant`) holds after every step across random List/Buy/Cancel/Expire/Claim interleavings (`outputs/research/asuras-path-development/economy.md:340-341`).
   - Item conservation invariant (every item unit exists in exactly one of `inventory`, `escrow`, or buyer `inventory`) holds after every step (`outputs/research/asuras-path-development/economy.md:342`).
3. **Duplicate requests:**
   - Re-sending the same `listReqId`, `buyReqId`, or `cancelReqId` 5 times applies once and returns deterministic status (`src/server/ProfileStore.luau:707-712`).
   - Lost-reply fault injection (fake `UpdateAsync` commits then throws once) debits once via `lastOperation` (`src/server/ProfileStore.luau:653-655`, `tools/qa/PrivateBackendValidation.luau:74-84`).
4. **Concurrent purchases:**
   - Two separate `ProfileStore` engine instances (`ServerA`, `ServerB`) race `Buy` on one `"L_" .. listingId` with coroutine yields inside `UpdateAsync`; assert exactly one `"Sold"` winner receives the item and the loser receives a full Qi refund (`outputs/research/asuras-path-development/economy.md:343`).
   - Expiry racing a purchase: exactly one of `"Sold"` or `"Expired"` wins (`outputs/research/asuras-path-development/economy.md:346`).
5. **Interrupted transactions (crash injection after every phase):**
   - Inject crash after List Phase 1, 2, and 3; after Buy Phase 1 and 2 (both win and loss); after Cancel Phase 1; after Claim Phase 1. Run `AuctionService.Recover` on reload and assert both Qi and item conservation invariants hold (`outputs/research/asuras-path-development/economy.md:345`).
6. **Abuse and validation checks:**
   - Self-buy (`buyerId == sellerId`), out-of-band price, `NaN`/negative/fractional `qty` or `price`, stale `expectedPrice`/`expectedVersion`, `Unarmed`/`Jian`/equipped weapon, over-10 listing cap, and `IsPaidItemTradingAllowed == false` all refuse with zero store mutation (`src/shared/RPGInventory.luau:8-9,59`, `https://create.roblox.com/docs/reference/engine/classes/PolicyService`).
   - If weapons are enabled, assert `Bridge.reconcile` does not resurrect a listed weapon (`src/server/ProfileBridge.luau:28-34`) and `RPG.validate` does not fail on `weaponMastery` (`src/shared/RPGProfile.luau:68`).

### 8.2 Studio Multi-Client Check (2+ Local Clients)

Follow the unmapped Studio diagnostic harness pattern in `tools/qa/ShenMultiClient.server.luau:10-12,50-60` (Test > Clients and Servers > Local Server, 2 or 3 clients; never save QA scripts into the place).

1. **Client A (Seller) + Client B (Buyer) happy path:** A lists 2 `SpiritIronOre` for 100 Qi via `AuctionIntent`; verify A's inventory drops by 2 and Qi drops by 10 (deposit), B sees the listing in Browse, B buys it, B receives 2 ore and loses 100 Qi, and A claims 95 Qi (5% fee) on next tick/claim (`outputs/research/asuras-path-development/economy.md:274`).
2. **Two-client race (Client B + Client C buying Client A's listing):** Fire both `Buy` intents simultaneously from B and C; assert one gets the item and the other gets a refund toast with unchanged net Qi.
3. **Disconnect mid-purchase:** Inject a 2-second yield before Buy Phase 3, kick/disconnect Buyer B during the yield, rejoin B (or reload profile in the harness), and assert `AuctionService.Recover` completes delivery (on win) or refund (on loss) with zero loss or duplication.
4. **Combat and proximity guard:** Confirm `AuctionIntent` refuses while `AI.IsHunting` or `WorldService.IsInBossFight` is true (`src/server/Services/DialogueActions.luau:15-19`).

### 8.3 Private Cloud Cross-Job Check (Before Enabling Release Gate)

Follow `tools/qa/PrivateBackendValidation.luau:20-31` and `tools/qa/PrivateCrossJob.server.luau:21-68` in an isolated test universe with `StudioLiveData = true` (outside Studio) to verify live `DataStoreService:UpdateAsync` conflict retries, real `MemoryStoreSortedMap` / `MemoryStoreQueue` throttling and TTL expiry, `MessagingService` cross-server invalidation, and `BindToClose` shutdown recovery before setting `Config.Release.AuctionIntegrationPassed = true` (`src/shared/Config.luau:11`).

---

## 9. Open Questions for the Creator

1. **Materials-only M7 launch vs. forged weapons:** `RPGInventory` allows only one weapon per weapon ID (`src/shared/RPGInventory.luau:22-27`), `ProfileBridge.reconcile` resurrects removed weapons unless `souls.inventory.weapons` is also cleared (`src/server/ProfileBridge.luau:28-34`), and `RPG.validate` rejects `weaponMastery` for unowned weapons (`src/shared/RPGProfile.luau:68`). Should M7 launch with only the 7 stackable `Catalog.Trades` items (`src/shared/NarrativeCatalog.luau:45-47`), or should forged weapons be tradable too (and if so, should mastery XP stay archived or reset)?
2. **Access point in the world:** Should the auction house open only beside a specific Sanctuary NPC or board (like `Forge.smith` within 18 studs of Gao or `WagerService.near` at the Colosseum; `src/server/ForgeService.luau:9-16`, `src/server/Services/WagerService.luau:19-21`), or from any kindled altar?
3. **Fee, deposit, and price-band numbers:** Are the 5% sale fee, 2% listing deposit (min 10 Qi, 60 s cancel grace), 24 h / 72 h durations, 10-listing cap, and 25%–100% Hermit price band acceptable starting values (`outputs/research/asuras-path-development/economy.md:180-186,274`)?
4. **Progression and alt-account gate:** What minimum gate should unlock auction access — defeating the Hollow-Bell Warden (`src/server/ProfileStore.luau:939-964`), reaching a minimum Soul Level (`src/shared/ProgressionRules.luau:9-11`), requiring `Player:IsVerified()`, or a combination?
5. **Listing record archival:** Completed `"L_" .. listingId` keys in `AsuraAuction_v1` remain indefinitely for audit and recovery unless purged (`https://create.roblox.com/docs/cloud-services/data-stores/best-practices`). Should we retain them indefinitely or add an Open Cloud archival/TTL purge job after 90 days?
6. **Documentation verification note:** Web search of `create.roblox.com/docs` did not locate a standalone Roblox tutorial page titled "Implement player trading" (Roblox's native trading APIs cover website Limiteds only, not in-experience items). All platform API claims above are cited directly to the verified Roblox `GlobalDataStore`, `DataStoreService` limits/best-practices, `MemoryStoreService`, `MessagingService`, `PolicyService`, `DataModel`, `RemoteEvent`, and economy analytics/balancing documentation pages (`https://create.roblox.com/docs/production/game-design/balance-virtual-economies`, `https://create.roblox.com/docs/production/analytics/economy-events`).
7. **Profile schema version (added by the lead, 2 Dec 2026):** this design bumps `CURRENT_SCHEMA_VERSION` from 4 to 5 (section 2.3) so that an older server cannot strip `profile.market` on save. The project rule is "Follow Schema version 4" (`CLAUDE.md`, Modern Luau Standards). The bump needs the creator's approval before any implementation. Without it, escrow cannot share one `UpdateAsync` with `qiEssence`, and the design's atomic guarantees in sections 4.1 and 4.2 no longer hold.

## Lead review (2 Dec 2026)
- Written by agy (Gemini 4 Neon High). The run hit agy's 10-minute print limit after section 9, so it returned no handoff block. The file itself is complete.
- 18 cited repo lines were spot-checked against the tree and all matched, among them `PersistenceService.luau:17,19`, `ProfileSchema.luau:52`, `ProfileStore.luau:111,646,649,663,703,707`, `WagerService.luau:31,121`, `ProfileBridge.luau:28`, `Config.luau:10`, `MatchJournal.luau:8`, `WagerLedger.luau:13`, `ColosseumService.luau:236`, `RPGInventory.luau:59` and `NarrativeCatalog.luau:45`. The Roblox docs URLs were not re-read.
- Status: design only (M7). Nothing in `src/` changes until the creator answers questions 1 to 4 and 7.
