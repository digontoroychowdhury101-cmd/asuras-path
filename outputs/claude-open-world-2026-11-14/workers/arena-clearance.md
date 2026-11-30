# Reserved arena clearance (backlog item 12)

All five reserved arenas are 180 × 100 × 180 (`src/shared/Overworld.luau:276`). The question is whether a player can kite, dodge and keep the camera clear inside 90 studs of the centre.

## Inputs read from the code

- **Camera:** `MIN_DISTANCE, MAX_DISTANCE = 8, 16` (`src/client/Controllers/CameraController.luau:28`). The boom spherecasts against walls and cranes up when it hits.
- **Player movement:** dash 14 studs and roll 11 (`src/shared/CombatSettings.luau:241–243`). Walk speed is 22.4 studs a second.
- **Boss reach:**
  - Gap closer range 36–40 (`BossRoster.luau:39, 68`).
  - Pursuit leap with an 18-stud radius (`BossTactics.luau:72`).
  - Unblockable shockwave with a 32-stud radius (`BossRoster.luau:41`).
- **Boss body scale:** Baize 1.5, Titan 3, Wu 1.2, Zhao 1.2, Wyrm 2.2 (`BossRoster.luau:52–56`). Body radius is taken as about 4 × scale.

## Needed half-extent

Half-extent = body + worst reach (the 40 gap closer) + one dash out (14) + camera boom (16) + wall probe (2).

| Boss | Scale | Needed half-extent | 180 margin | Wall pressure | Proposal |
|---|---|---|---|---|---|
| Sovereign Wu | 1.2 | 77 | 13 | teleports, so it rarely pins | keep 180 |
| Twin Sentinels (Zhao and the Iron Bull) | 1.2 | 77, with two bodies cutting lanes | 13 | two attackers pin the player | 200 |
| Venerable Baize | 1.5 | 78 | 12, less where the frost pillars block lanes | pillars | 220 |
| Azure Wyrm | 2.2 | 81, plus aerial passes | 9 | aerial | 240 |
| Slumbering Titan | 3 | 84 | 6 | colossus body and lunges | 240 |

## Camera share of the floor

The full 16-stud camera boom works anywhere more than 16 studs from a wall:
- 180 arena: 68% of the floor.
- 240 arena: 75%.
- 280 arena: 78%.

Outside that band the camera cranes upward, so the fight is still readable but flatter.

## Recommendation

Keep the combat floor as proposed above, and let the monumental architecture stand outside a 6-stud margin (`Pad.ArenaMargin`) so it frames the fight without cutting into it. The routes audit suggested 280–320 for dragon-scale fights. These numbers do not support that: a larger floor mostly adds walking between exchanges.

This needs a creator decision. Changing a size moves the reserved pads in `Overworld.luau`, which is integration work for Claude after approval.

## Not checked

- Real boss motion and attack paths in Play. This table is arithmetic from the configured values.
- Per-attack lunge distances beyond the gap closer, which `src/` does not define separately.
