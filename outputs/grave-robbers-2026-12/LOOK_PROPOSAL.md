# Grave robbers: look proposal (expansion 98ba4c46, 19 Dec 2026)

Mock sheet: `outputs/grave-robbers-2026-12/GraveRobber_look_mock.png`. The sheet uses plain R15 boxes plus the attire pieces, with today's flat-tint digger on the top row. It shows layout and colour only. The build would use the same welded-part language as `EnemyAppearance` (CorruptWanderingMonk, CursedSwordsman), with edge bevels, mixed Fabric and Wood, and the dirt colour placed where a digger kneels and digs.

## Who they are (canon)
The diggers work for the Salt Compact, which buys grave goods by weight. They dig on the Canyon Tomb forecourt, and their ledger says "work the forecourt after dark". They are paid by the day and burn lamp oil. They are people, not the corrupted: no ember eyes and no glow apart from their own lamps.

## Digger: the worker
- **Head:** a canvas wrap over the crown, a face cloth over nose and mouth against tomb dust, and a wrap tail down the back. Masked face plus head wrap is the read at fight distance.
- **Body:** an undyed linen tunic over dark wool trousers, a cord belt, and a leather strap across the chest to a sack satchel on the left hip.
- **Lamp:** a small clay oil lamp hangs from the belt on the right. It carries a dim warm PointLight (Range about 6, no shadows), so a crew reads at dusk as points of lamplight.
- **Dirt:** canvas wraps on the forearms and shins. Spoil-coloured dust is on the shins and on the knees he kneels on.

## Captain: clearly senior (scale 1.1, as defined now)
- **Head:** a taller dark head wrap with a brim band. His face cloth is pulled down to the neck because he does not dig, so his face shows.
- **Body:** a long dark wool coat to the knee, a sacking mantle over the shoulders that widens the silhouette, and leather bracers.
- **Compact marks:** a salt-white Compact sash with the bronze weigher's token on it. A leather ledger case on the right hip ties to the ledger the player takes from him.
- **Lantern:** a bronze lantern hangs on his back. It is the one light the crew follows, and it is brighter than the diggers' lamps.

## What it needs
- **Code:** two entries in `src/server/EnemyAppearance.luau` LOOKS, `GraveRobberDigger` and `GraveRobberCaptain`. Nothing else changes, because `Apply` already runs for any definition with a look and the flat BodyColor stays as the fallback. The two lamp PointLights are the only runtime cost; a crew is 2–3 diggers plus the captain.
- **Existing uploaded pieces first:** I would try the uploaded `Lantern_Hanging` (Bellwood kit, rbxassetid://81149591646810) scaled down as the captain's lantern. If it does not read at hand size, I would build it from welded parts. Everything else is welded parts, as the other enemy looks are.
- **New uploads: none.**
- **Not touched:** the spade and the Dig clip (fb25a939), the guard roster, the stats, and the camp props.
- **Checks once you say yes:** a test that both looks apply on the R15 rig and stay out of the boss-tint path; one Play take at fight distance and at dusk with an agy blind read ("what are these people?"); then land.

Open choice for you: the captain's lantern, either the uploaded Bellwood piece scaled down (try it first) or welded parts only.
