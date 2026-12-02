# Monetisation: how Roblox games sell passes and paid items, and how Asura's Path should (GEN-27)

Creator, 2 December 2026, on the three switched-off shop offers: "find a way to best integrate it, and research how roblox games integrate vip passes and roblox paid items in games".

## 1. What the shop holds today

Every offer is left over from the cage-fighting prototype ("Fight Cash", "Ironline Boxing", "Golden Octagon Nameplate"). The purchase gates are closed (`Config.Features.PaidPurchases` and `Config.Release.PurchasesIntegrationPassed` are both false). The product ids 10001–10006 are placeholders, and no client UI sends `BuyBundle`.

| Offer | Price | Grants | Why it fails the genre rule |
|---|---|---|---|
| `Cash_Small`, `Cash_Medium`, `Cash_Large` | 49 / 199 / 699 R$ | 500 / 2,500 / 10,000 Essence | Essence buys levels, reinforcement, infusions, armour and Hermit stock. A bloodstain can also lose bought Essence. |
| `Spins_5` (badged STARTER), `Spins_25` | 99 / 399 R$ | Pulls on the weighted style gacha, with pity | Random paid items. Styles also carry XP and levels. |
| `VIP_Pass` | 499 R$, sold as a developer product | Double Style XP on duplicate pulls and duels | A paid progression multiplier, sold as a repeatable product rather than a pass. |

## 2. What comparable Roblox games sell

The table below lists the passes and prices read from Roblox's public catalogue API on 2 December 2026 (`apis.roblox.com/game-passes/v1/universes/<id>/game-passes`). The paid-access prices come from `games.roblox.com/v1/games`. Developer products are not listed publicly, so this covers passes only.

| Game | Visits | Entry | What the passes sell | Sells power? |
|---|---|---|---|---|
| Deepwoken | 1.67 B | 400 R$ | Two emote packs, 150 R$ each | No |
| Rogue Lineage | 387 M | 200 R$ | Name choice 350, mana colour choice 350, private duel servers 500 (nothing saves there), voice-stone emotes 250, two emote packs 150 | No |
| Arcane Odyssey | 157 M | Free | Animation packs 300–500, 17 magic-circle effect packs 150 each, two extra vanity slots 300, more emotes 200, ship colours 200, inventory loadouts 600, extra save files, longer-lasting notes 50 | No: cosmetics plus convenience |
| TYPE://SOUL | 819 M | Free | Private servers 799, 2x EXP 400 (early grades only), character packs for a side mode | A little, capped |
| Grand Piece Online | 1.36 B | Free | Battle passes, private servers 525, race reroll 250, face and emote packs 57–188, dungeon map choice 263 | Some |
| Shindo Life | 2.74 B | Free | Odds boosts (x2 Bloodline 1,275, x2 Element 640), extra slots, spin storage 700, server creator 399, outfits 500, emotes 150 | Yes |
| Blox Fruits | 65.8 B | Free | 2x Mastery 450, 2x Money 450, 2x Boss Drops 350, fruit notifier 2,700, a mythical sword 1,200, fast boats 350 | Yes |

**Reading:**
- The skill-based RPGs closest to Asura's Path sell no power: Deepwoken, Rogue Lineage and Arcane Odyssey. They sell:
  - an entry price;
  - gestures and animation sets;
  - colour and name choices;
  - cosmetic effect packs;
  - private servers, extra save files and loadouts.
- The grind games sell multipliers, odds boosts and gear.
- The genre research already rules out the second kind for a game whose fantasy is earned mastery (`genre-research.md:124,155`).

## 3. Roblox rules that shape the design

Sources: Roblox Creator Hub documentation, and the Roblox monetisation guide current on 2 December 2026.

- **Passes** are bought once and owned permanently. Roblox keeps ownership, and a refund removes it.
  - The server checks ownership with `MarketplaceService:GetPassOwnershipAsync` when a player joins and again on `PromptGamePassPurchaseFinished`.
  - A purchase event coming from the client is never trusted.
- **Pass free trials** went live on 2 December 2026. A trial gives the pass's benefits for one session.
  - Starting a trial fires the purchase-finished event, and no event fires when the trial ends.
  - So perks must be session effects that are re-checked, and anything permanent is granted only when `Owned` is true.
- **Developer products** can be bought repeatedly and are granted only in `ProcessReceipt`.
  - The grant is idempotent by `PurchaseId`.
  - `PurchaseGranted` is returned only after the grant is saved. Our `PersistenceService.ProcessReceipt` already works this way.
  - A refunded developer product is not taken back automatically. Our own code must revoke it from the Transaction Refunded webhook.
- **Managed pricing** combines regional pricing and price optimisation in one opt-in. Players in different regions see different prices.
  - The shop must therefore show live prices from `GetProductInfoAsync`, never the hard-coded `robuxPrice` fields.
  - VPN users see the default price.
- **Paid random items** are rolls bought with Robux, or with a currency that Robux can buy. For these:
  - odds must be shown before purchase;
  - players for whom `PolicyService` reports `ArePaidRandomItemsRestricted` must be kept away from them.

  If Essence is never sold, the Essence-paid style rolls and crates fall outside this rule.
- **Private servers** cost a monthly price set in the Creator Dashboard. Subscriptions are monthly and revocable. Rewarded video ads must be developer products.

## 4. Recommendation

1. **Never sell:**
   - Essence or any other currency;
   - ore, gems, spins or gourd charges;
   - XP, drop or odds multipliers;
   - revives, boss skips or respecs.

   Essence can be lost to a bloodstain, and buying mastery breaks the game's promise.
2. **Essence bundles: retire them.** Nothing replaces them one for one.
3. **Style Spin packs: retire the paid packs.** The style gacha belongs to the legacy duel mode. If it ever returns, spins stay earn-only, which keeps the rolls outside the paid-random-items rules.
4. **VIP: make it a real pass, with cosmetic and social perks only.** Proposed perks:
   - a jade honorific beside the name in chat, through a `TextChatService` prefix (no art needed);
   - an extra robe-dye palette (needs the dye work);
   - a bow and a seated-meditation gesture (need clips);
   - a personal lantern hung at the altars where the player rests (reuses the lantern kit).

   It gives no XP, Essence, drops, damage or survival. Every perk is a session effect, so free trials work. Working price 299–399 R$; comparable passes cost 150–500 R$.
5. **Paid items: cosmetic developer products, bought directly, never random.** In the game's own idiom:
   - sword tassels and sheath wraps (the jian tassel is a genre staple);
   - robe and sash sets;
   - qi circles for meditation and spellcasting, 150 R$ each (Arcane Odyssey's magic-circle model);
   - gourd skins;
   - gesture packs at 150 R$.

   A cosmetic starter set of about 99 R$ takes the place of the STARTER spins badge.
6. **Private servers:** switch them on in the Creator Dashboard at about 300–500 R$ a month, for friends' co-op and duel practice. For comparison: Rogue Lineage 500, Grand Piece Online 525, TYPE://SOUL 799.
7. **Not now:**
   - Subscriptions: there is no monthly value to offer yet.
   - Rewarded video ads: adverts break the tone.
   - Paid access: Deepwoken and Rogue Lineage charge 200–400 R$ to enter, but a new game needs the free funnel first.

## 5. Done in code (2 December 2026)

- `src/shared/ShopCatalog.luau`: the six legacy developer products are retired. A developer product may now grant only listed cosmetics.
- `src/server/ShopService.luau`:
  - `GrantBundle` grants cosmetics and nothing else.
  - The VIP doubling of Style XP on duplicate pulls is gone.
  - The roll gate's comment now says that rolls are never bought with Robux.
- `src/server/ProfileStore.luau`: the VIP doubling of duel Style XP is gone.
- The purchase gates stay closed. Nothing on sale changes, because nothing was on sale.

## 6. Creator decisions before anything goes on sale

- The pass name, its perks and its price.
- Creating the pass and the products on Roblox (Open Cloud through the Studio MCP). This puts them in the experience's store, so it waits for a yes.
- Which cosmetics to build first. Each needs art at the "stunning" bar.
- Private servers: on or off, and at what price.
- Paid access: no (recommended), or a price.

Once these are decided, the build is:
- the pass check on the server (join and purchase-finished), setting a `VIP` attribute;
- the chat honorific;
- live prices in the shop;
- the cosmetic products and their `ProcessReceipt` grants;
- the refund webhook.

## Sources

- [Roblox Creator Hub: monetisation](https://create.roblox.com/docs/production/monetization)
- [Roblox Creator Hub: paid random items](https://create.roblox.com/docs/production/monetization/paid-random-items)
- [Roblox Creator Hub: managed pricing](https://create.roblox.com/docs/production/monetization/managed-pricing)
- [Roblox Creator Hub: regional pricing](https://create.roblox.com/docs/production/monetization/regional-pricing)
- [Roblox DevForum: Introducing Regional Pricing for Developer Products](https://devforum.roblox.com/t/introducing-regional-pricing-for-developer-products/3971235)
- [Roblox DevForum: What features should I have for my VIP pass?](https://devforum.roblox.com/t/what-features-should-i-have-for-my-vip-pass/777907)
- [Roblox DevForum: Creating and maintaining a high income game while avoiding pay to win tactics](https://devforum.roblox.com/t/creating-and-maintaining-a-high-income-game-while-avoiding-pay-to-win-tactics/2200208)
- Pass lists and entry prices: Roblox public APIs, read 2 December 2026, for universes 1359573625 (Deepwoken), 1087859240 (Rogue Lineage), 1180269832 (Arcane Odyssey), 4871329703 (TYPE://SOUL), 648454481 (Grand Piece Online), 1511883870 (Shindo Life) and 994732206 (Blox Fruits).
