# Hotbar: where the intricacy sits, and three directions for our bar

11 December 2026, game-ui-rebuild. The creator rejected the lion end cap ("Not sure why a lion is there that is not what I meant") and, before that, the flat bar ("our hotbar looks boring and not intricate at all, you need to look at really good UI systems"). This note records what eight well-regarded action-game HUDs do, then offers three directions for the creator to pick from. It supersedes the end-cap direction in section 9 of HOTBAR_ART_SPEC.md (lion and stepped end), which stays as history. Nothing is uploaded, restyled in game or changed in the Arsenal until the creator picks.

Renders: `tools/blender/ui/hotbar_directions.py`. The board (local) is `work/hotbar-art/directions/board.html` and `board/board.png`.

## What the references do (looked at in Steam community screenshots, in game, at native size)

| Game | Slot frame | Dividers and ends | Key caps | States | Where the intricacy actually is |
|---|---|---|---|---|---|
| Diablo IV | Square slots, thin copper rim that glows orange when ready | Bevelled slate seams; gargoyle sculptures at both ends | Separate grey bevelled caps under each slot, off the frame | Cooldown: dark veil wedge plus a large gold serif number | Material contrast (cold slate rail, warm copper rims) and the end sculptures |
| Black Myth: Wukong | Translucent hexagons with a hairline light rim and an inner line | None; free-floating cluster | Tiny rounded tag beside the slot | Empty: a diagonal slash. Charge: a white brush-stroke arc round the portrait | The calligraphic brush stroke; the frames are deliberately quiet |
| Final Fantasy XIV | Rounded square, pewter bevel (lit top edge, dark bottom), glossy icon | Plain gaps | The numeral breaks the frame at the top left, outlined | Radial clock sweep; combo slot gets a marching border | The bevel and the gloss, repeated many times |
| Wo Long: Fallen Dynasty | Diamonds (45 degree squares), torn ink-wash paper edges | None | Small grey pills beside the slot | Spells: coloured lacquer fill and a gold double rim; pips for charges | The paper texture and the gold double rim on the active pair |
| Throne and Liberty | Tight squares, black 1 px seams, on a gunmetal rail with a lit top edge | A keystone medallion breaks the rail top and bottom at the centre | Dark trapezoid tabs hung under each slot | Weapon swap lives in the keystone | The rail profile, the keystone and the hung tabs |
| Last Epoch | Wrought-iron frame round the whole row | Each divider is a post rising above the frame with a finial and a diamond stud; filigree and a chain run to the orbs | Small square badge inside each slot's bottom-right corner | Studs above slots light up for charges | The dividers: posts and finials repeat the ornament across the row |
| Grim Dawn | Plain recessed wells | An arched central crest with a medallion and a finial; sloped shoulders down to brackets | Numeral inside the bottom-right of the well | Active (mouse-bound) slots get a bright gilt frame | All the ornament gathers at the crest and ends; the slots stay plain |
| Guild Wars 2 | Little or no frame | Health orb splits the bar | White numeral centred under the icon | Gold ring for the active slot; red underline and a ban mark when unusable | The state language, not the frame |

Lessons we take, as principles (no motif, icon or font is reused):
1. Intricacy reads at 1x only when it repeats along the row: posts, finials and caps between slots (Last Epoch, Throne and Liberty), not a single figure at one end (our lion).
2. Keep the well itself plain and dark, so the glyph and the state read first (Grim Dawn, Diablo IV).
3. Put key caps on their own piece off the icon (Diablo IV, Throne and Liberty) or overlapping one corner (FFXIV); never on top of the glyph.
4. Selected means a change of material, not just brightness: a gilt frame (Grim Dawn, Wo Long).
5. Locked needs its own shape, not only a dark veil (Guild Wars 2's ban mark is the clearest).
6. Contrast of materials (cold and warm, matte and gloss) carries more than added detail.

## Three directions (one bar each; the eight slots and the Guard merge stay as landed)

Keys are M1, V, F, Shift, G, 1, E, R. Glyphs are the round-4 bone inlays. Each bar is shown with slot 1 selected, slot 4 cooling (60 percent, 6 s), slot 7 locked and the rest ready.

**A. Bell Rail (cast bronze).** A continuous aged-bronze rail with beaded top and foot mouldings. Octagon sockets with a raised, worn lip, and a boss on each top chamfer. Between sockets, a ribbed post crowned above the rail by a ruyi cloud-head finial. Ends: a stepped bracket set (upright, two arms reaching out, a bearing block). Key caps: elongated hex tabs hung under each socket, black lacquer faces with bone lettering (round 2: larger, after both critics found the first tabs too dim at 1x). Selected: the lip turns to gilt and blooms. Cooldown: the lacquer shade rises with a gilt meniscus. Locked: a bronze bar with rivets and a hasp across the well.

**B. Lacquer Panel (carved cinnabar).** One cinnabar-lacquer plaque whose ends are scalloped into cloud-collar lobes, each with a gilt boss. Carved leiwen runs in recessed bands along the top and bottom, between gilt hairlines. Windows have a raised cinnabar bezel with a gilt inner line and outer hairline. Dividers are gilt bars with a white-jade bead. Key caps are white-jade seals over each window's top-left corner. Selected: a heavy gilt frame with corner brackets. Locked: a window lattice over the well.

**C. Jade Cord (white jade and silk).** White-jade bi discs ringed with carved grain dots, strung on a twisted crimson silk cord. Button knots sit between discs, and tassels with gilt caps hang from both ends. Key caps are bronze seals hung from each disc on a short cord. Selected: a gilt bezel with three claws grips the disc. Locked: a riveted bronze band across the disc, sealed with a keyhole plate (round 2: the first version, red crossed cords, read as a delete mark).

Colours: bronze, lacquer, gilt and bone keep the existing palette. Cinnabar `#8A2A1B`, white jade `#D8CFB8` to `#ECE5D2` and silk `#7A2420` are new. No green: the jade is white nephrite.

## Critique, round 1 (11 Dec, agy and codex, each judging the 1x board against the eight references)

Both pick A. They agree on these points:
- All three directions read clearly when ready.
- Cooling was weak in all three: the 1 px meniscus was thin and the glyph lost under the shade. Round 2 thickens the gilt line to 2 px at 1x.
- Selected was weak in A and B, because gilt on warm bronze and on cinnabar is low contrast. Round 2 strengthens the bloom.
- Locked was weak or crude in B and C: B's lattice reads as a grid glyph and C's cords as a cancel X.
- The locked slot's E key was hard to read everywhere. Round 2 keeps locked ink at 75 percent.
- B's red and C's white rings outshine the glyphs. A keeps the glyphs strongest.

Still open, if A is picked:
- notch the key tabs into the bottom bezel instead of hanging them (agy);
- a radial cooldown sweep in place of the rising shade (both);
- a cleaner roofline with fewer or smaller finials (agy).

Next, after the creator picks one, or parts of several:
- 9-slice and atlas the chosen direction;
- run the blind glyph test (agy names each slot from the 1x row);
- read it in Studio at 1080p and 0.84 scale.

## A in game (12 Dec, the orchestrator's pick so work can go on; the creator can overrule)

- Sprites: `hotbar_directions.py --game` renders only A. The 58-unit slot pitch lands on the bar's 60 px step, so the geometry is unchanged except for two things. Every key gets the same tab width, because gamepad labels vary. The tabs are notched up into the foot bead (agy, round 1) and hang 8 px below the bar. The finials are smaller, on short stems (agy's lower roofline), and reach 11 px above the bar, clear of the vitals' bottom row.
- The art reaches from -33.5 to 505.5 px across and -11.2 to 68.9 px down, in 1x bar px; the bar frame is 472 x 61.
- `work/hotbar-art/game/sprites.py` cuts three sprites:
  - BellRail, 1024 x 189;
  - BellSelected, 120 x 120: the gilt lip for a pressed or held slot;
  - BellLocked, 120 x 120: the barred hasp for an "Off" slot (no flasks, empty spell, or winded).
- Wiring: `HotbarArt.luau` holds the three ids, all empty. Only when all three are set does `ActionBar` lay the rail under the row and `Hotbar.dress` change each slot:
  - the forged halo, body, rim, studs, notches and pip hide;
  - the glyph, cooldown shade and timer sit in the 38 px octagon well;
  - the key moves onto its tab;
  - the two sprites take the pressed and off states.
- Tested in `tools/test_hotbar.luau` section 9b.
- Not done, and still open:
  - the radial cooldown (the rising shade stays, with rounded corners);
  - the flask count still sits on the lip's lower right;
  - the blind glyph test;
  - a Studio read after upload.
- Side-by-side: `work/hotbar-art/game/sidebyside.html` (local), which puts today's bar and A in a Play frame beside the eight live reference crops.
- agy critique, 12 Dec 21:00. Scores at 1080p: today 3/10, Bell Rail 6/10. agy said hold for one polish pass. That pass is done:
  - Bronze about 28% darker, toward oil-rubbed (game mode only).
  - The gilt lip brighter, with a 5 px warm glow.
  - A 2-3 px drop shadow under the hasp, and the barred glyph dimmed to 0.7 transparency.
  - The bracket arm-end cylinders stand proud. Coplanar with the lower arm, they had shaded a black notch.
- One note not taken: agy asked for 2x finials. The finials already reach 11 px above the bar, and the vitals row sits about 9 px above it.
- agy could not open the reference screenshots and judged from memory of those games. My own reference crops are in `sidebyside.html`.

## A, ornament pass v2 (12-14 Dec)

The orchestrator held the upload for one ornament pass. These changes are in `hotbar_directions.py --game` only:

- **Rails.** A gilt cloud-scroll band runs along the top and a gilt key fret along the foot. Both sit on a dark recessed ground with bronze fillets.
- **Bells.** A spun cast bell hangs at each end bracket: profile, lip ring, and two rows of three bosses.
- **Colour breaks.** Worn gilt on the crests; dark recesses; pegs at both ends of every post rib; a gilt diamond clasp on the centre post, between Shift and G.
- **Brackets.** Chamfered uprights with a recessed key-fret panel. The tiny finials are gone: at 0.84 they read as 2-3 px teeth.
- **Light.** The key is a strip as long as the bar, so the right half's gilt no longer falls dark.
- **Tabs and count.** The Shift tab is 40 wide. When dressed, the flask count sits inside the octagon well (`ActionBar`, Count at 1,-9 / 1,-8).
- **Reach.** The rail reaches 7.6 bar px above the bar, inside the 9 px vitals clearance.

agy opened the real files this time: the eight reference screenshots, a sheet at matched 1080p pixel size, and the sprites. Its scores:

| Round | Bell Rail |
|-------|-----------|
| v1 | 6 |
| v2 | 7 |
| v2c | 8 |

At v2c the references scored Diablo IV 9, Grim Dawn 9, Last Epoch 8, Throne and Liberty 8, Wukong 7, Wo Long 6, Guild Wars 2 5, Final Fantasy XIV 4 and today's bar 3. agy and I both read the frame as sitting with Last Epoch and Throne and Liberty.

Remaining risks:
- The upper bracket blocks are still plain.
- The hasp is low-contrast in peripheral vision at 0.84.
- The flat white glyphs cost the whole bar about 2-2.5 points against the painted icons of the references. Painted skill icons would be their own job.

Reports are at `Downloads/w29q/hotbarA/v2/agy_critique_v2.md` and `v2c/agy_critique_v2c.md`. The sheet is at `v2c/sheet.png`.
