# Hero of the Grand Soul against the PBZ route study, section 7

8 December 2026, rbx-openworld-ref. This compares three boss-access patterns from `HERO_OF_THE_GRAND_SOUL.md` with the first route that `outputs/research/wayfinding-pbz/ROUTE_STUDY.md` section 7 designs for Asura's Path. That route runs from the Bamboo Shrine to the ossuary court (7.1), and the same section covers the Twins' court (7.2). For each pattern, the sections below say what the route already has, what it lacks, and one change, naming the file or module and the landmark. The change list at the end is for canon-world, which owns the route slice. This doc changes no game code.

Directions use the compass: north is −Z (`SakuraCompass`).

## 1. A rest point at the tutorial boss's door

**The reference.**
- A fragment stands at the tutorial boss's door in both builds checked.
- A defeated player came back there and was fighting again about 7 s later in the older build. In the current build the boss leaps in about 30 s after the fragment's menu. *(HotGS rows 10a and 11; V1@8:20–8:32, V6@7:58–8:28, frames)*
- Players reach the door through the fragment's menu, so the fragment is already their respawn point when they first lose.

**What the route has.**
- `Altar_OssuaryForecourt` (Ossuary Forecourt, `Overworld.luau:103`, landed in c6da21ad). It stands at (−2190, 373, −4766), on the forecourt's north side and off the processional way's axis.
- The court's west door is at about x −2110 on z −4720, so the altar is about 90 studs from the door: a 4 s walk. That is shorter than either reference build.
- It is off the tracker's long route (`Overworld.LongRoute`), as section 7 asks.
- Our true tutorial boss already matches: `Altar_ColosseumAntechamber` stands 140 studs short of `Gate_AshColosseum`, the Shen barrier (`Overworld.luau:97, 826`), about 6 s on foot.

**What it lacks.**
- In our game an altar becomes the respawn point only when the player kneels at it (`WorldService.restAt`, lines 840–844).
- A player who walks past the forecourt altar into the court and dies comes back at the Bamboo Shrine, about 1,700 studs and 76 s away. The altar the route built for them does nothing on that first death.
- In the reference the menu sits on the way in, so this cannot happen.

**Change.**
- At `Altar_OssuaryForecourt`, the first time a player enters the court's forecourt without having rested there, show a one-time cue pointing them to the altar. Two options:
  - the gravedigger (M1-06), who already stands on the forecourt, calls them to kneel; or
  - the altar's flame flares.
- Server side: the court-gate path in `WorldService`, once `VenerableBaize` becomes a live court. canon-world writes the line.
- Do not set the respawn point without a rest. That would change the rest rule, which is the orchestrator's call.

## 2. The white rune: a way round the boss

**The reference.**
- In the current opening, a white light beside the door's fragment leaves the first region without the fight.
- It grants the region badge with the boss unbeaten. One player lost at least twice and then took it. *(HotGS rows 10a, 11 and 13; V6@7:41, 10:26–10:32, frames)*

**What the route has.**
- The ossuary court is a branch, not a wall. From the Gate Terrace, the main road runs on north to the Headwater Gorge and the Snow Refuge, and the court lies down an optional edge (`Overworld.luau:892`).
- The orchestrator ruled on 8 Dec that the court has no boss requirement. The R5 pillar pair at the crossing advises and blocks nothing (`RegionGates.luau`).
- So the way round already exists: a player who turns back from the door loses nothing and can go on north.

**What we keep without a way round.**
- Shen's barrier stays as it is, because the project's hard limits protect it. HotGS R7 left this out on purpose.
- The Twins' court and the two other courts that `Requires = "GrandmasterShen"` (`Overworld.luau:373, 429, 471`) stay gated behind Shen. Section 7.2 shows that gate from a distance with a bronze bar on the door.

**What it lacks.**
- Nothing at the fork tells the player the court is optional, or that the road north is the other way on.
- The Gate Terrace waystone is placed: `GateWaystone_Stele` and `GateWaystone_Lantern` (`BiomeDressing.luau:1272-1273`). But its two carved directions wait on a readable sign the game does not have yet (section 7, build status).
- The reference states its way round in a caption, beside the rest point, at the moment of choice.

**Change.**
- Give `GateWaystone_Stele` on the Gate Terrace its two carved lines:
  - north: the Snow Refuge;
  - east: the ossuary, under the bell tower.
- Each line names what can be seen down its way (HotGS R9).
- This needs one small, reusable readable-sign piece: a SurfaceGui on the stele face, read when near, with no prompt. It goes in the BiomeDressing build path or a new client module.
- canon-world writes the two lines. The same piece later serves the Bamboo Shrine waystone that HotGS section 9 proposes for the Twins' detour.

## 3. A fragment a short walk before a later boss

**The reference.**
- Before a later named boss, the runner unearthed a fragment.
- After a short walk, a black screen and a red tunnel, the boss's bar was up within about two minutes. *(HotGS section 6; V7@14:20–16:30, frames)*
- Both boss doors checked have a rest point near them.

**What the route has.**
- **Ossuary court:** the forecourt altar (item 1), plus the Gate Terrace with its lantern 380 studs up the way. That covers it.
- **Twins' court:** the nearest rest point is the Bamboo Shrine. The surveyed walk to the gate is 1,176 studs: about 53 s walking, or 35 s sprinting (`tools/test_twins_court.luau:43-48`).
- That is inside HotGS R7's 90 s bar, which is why HotGS section 9 said the court needs no new altar.

**What it lacks.**
- Every retry repeats the hardest leg of the route: the turn at the clue standards, past the far stair that section 7.2 calls a decoy, then 230 studs down the west wall and round the corner.
- The reference's retries start within 7 to 30 s of the door, never before a navigation choice.
- Fifty-three seconds passes R7 on time, but the retry still runs through the decoy turn every time.

**Change (two levels; the orchestrator rules on the second).**
1. **Cheaper, no new id.** Build section 7.2's made line along the Twins' west wall leg, in the court dressing in `Overworld.luau`: toppled column drums or paving every 20 to 30 studs, from the clue standards at (−2050, −3210) to the south-west corner at about (−2030, −2980). A retry then follows a laid path instead of re-reading the turn.
2. **If the Studio walk shows the runback over about 60 s with slopes and fights,** add a Twins forecourt altar, the way c6da21ad added the ossuary one: a new persistent id, additive only, off the tracker's long route. Place it on the last 130-stud leg west of the Muster (`Overworld.luau:395`, centred at (−1900, −2984)), with the landmark loop surveying the spot, so the runback drops to under 10 s.

## Agreement with section 7

- Section 7's forecourt altar, waystone lantern and bronze-bar door are the same three tools the reference uses at its boss doors: a rest point, a lit mark and a gate state you can read from a distance. Nothing in section 7 conflicts with HotGS R2, R7 or R9.
- One gap shows only when the two are set side by side: in our game an altar is kindled only by resting. Section 7 places the altar but does not get the player to kneel at it, so item 1's cue is the one change with no counterpart in either study.

## Change list for canon-world

| # | Landmark | File or module | Change | Owner of the words |
|---|---|---|---|---|
| 1 | Ossuary Forecourt altar | `WorldService` court-gate path, `Altar_OssuaryForecourt` | A one-time cue to kneel at the altar on first entering the forecourt unrested, from the gravedigger or a flame flare | canon-world |
| 2 | Gate Terrace waystone | `BiomeDressing.luau:1272` `GateWaystone_Stele`, plus a small readable-sign piece | Two carved directions, each naming the view down its way (north the Snow Refuge, east the ossuary) | canon-world |
| 3a | Twins' west wall leg | court dressing in `Overworld.luau` (TwinSentinels) | A made line of drums or paving every 20 to 30 studs, from the standards to the south-west corner | none (dressing) |
| 3b | Twins' approach | `Overworld.luau` altars (new id) | A Twins forecourt altar, only if the Studio walk runs over about 60 s | orchestrator rules; canon-world names it |
