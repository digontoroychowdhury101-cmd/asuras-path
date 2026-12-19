"""Measure, trim, level and encode the December 2026 ElevenLabs SFX audition takes. Deterministic; re-run freely.

Usage:
    python -I process_auditions.py --libs DIR --raw RAW_DIR --out OUT_DIR

DIR holds soundfile, numpy, scipy and pyloudnorm (pip install --target DIR ...). The raw takes are downloads, so the
script runs isolated (-I) and takes every path as an argument.

Reads RAW_DIR/<sound>_<take>.mp3 for the takes in SOUNDS. Writes into OUT_DIR:
    <sound>_<take>.ogg            one-shots: trimmed, mono, levelled (gapless Ogg Vorbis)
    <sound>_<take>_sheet.ogg      footsteps: the usable steps of one take, 0.25 s apart, for Sound.PlaybackRegion
    steps/<sound>_<take>_sN.ogg   the same steps as single files
    wind_storm_<take>_loop.ogg    stereo loop with a 1 s equal-power crossfade; wind_storm_ab_loop.ogg chains both takes
    manifest.csv, metrics.json, index.html (a local listening page)

Levels follow outputs/research/asuras-path-development/audio.md section 7:
    hit, tele  30 Hz high-pass, -18 LUFS integrated, true peak <= -3 dBTP
    steps      80 Hz high-pass; one gain-only level for every set: -24 LUFS momentary max, or lower if a kept step's peaks need it
    bed        -28 LUFS integrated, true peak <= -6 dBTP
Gain comes first. A look-ahead limiter may take up to 3 dB off the peaks; any shortfall left is reported, not forced.
Positional sounds go mono as (L+R)/2, or as the louder channel when the sum cancels more than 1.5 dB.
Loudness is ITU-R BS.1770-4 via pyloudnorm; a clip shorter than one 400 ms block is zero-padded to one block.
True peak is 4x polyphase oversampling (scipy resample_poly), close to BS.1770-4 Annex 2.
"""
import argparse, csv, hashlib, html, json, os, sys

ap = argparse.ArgumentParser()
ap.add_argument("--libs", required=True)
ap.add_argument("--raw", required=True)
ap.add_argument("--out", required=True)
ap.add_argument("--set", default="combat", choices=("combat", "skarn", "skarn2", "wublink", "drust", "cairnsteps", "cairnrock", "bloodmoon", "skarnfx", "drustpaw", "groundsteps", "actions", "dec17", "dec19", "dec19v", "dec19hit", "dec19wu", "dec19drust", "ashpalm20", "ashpalm20r", "courtveil20"),
                help="combat: the 7 Dec set (out: auditions/); skarn: the 8 Dec Azure Wyrm set (out: auditions/skarn/); "
                     "skarn2: the 10 Dec Skarn_<Cue> set for the Wyrm chat's v2 clips (raw: raw/skarn_v2/, out: auditions/skarn2/); "
                     "wublink: Hester's (SovereignWu) blink, 10 Dec (raw: raw/wu_blink/, out: auditions/wublink/); "
                     "drust: Drust's (VenerableBaize) voice and SFX, 10 Dec (raw: raw/drust/, out: auditions/drust/); "
                     "cairnsteps: Cairn's (SlumberingTitan) Footfall steps, 10 Dec (raw: raw/cairn_steps/, out: auditions/cairnsteps/); "
                     "cairnrock: Cairn's rock magic (SlabSweep, CairnMaul, HeaveStone), 10 Dec (raw: raw/cairn_rock/, out: auditions/cairnrock/); "
                     "bloodmoon: the Blood Moon domain cast for styl-vfx, 10 Dec (raw: raw/blood_moon/, out: auditions/bloodmoon/); "
                     "skarnfx: Skarn's storm effects for styl-vfx's WyrmEffects, 10 Dec (raw: raw/skarn_fx/, out: auditions/skarnfx/); "
                     "drustpaw: Drust's paw on stone for his BambooPass court, 11 Dec (raw: raw/drust_paw/, out: auditions/drustpaw/); "
                     "groundsteps: the player's steps on dirt, grass, sand, mud, wood and water, 12 Dec, levelled to the combat set's stone and snow (raw: raw/ground_steps/, out: auditions/groundsteps/); "
                     "actions: dodge, jump, land, flask drink and heal, GuardBreak, StanceBreak and the grave-robbers' dig, 12 Dec (raw: raw/actions/, out: auditions/actions/)"
                     "; dec17: held batches A1, D, E and F, 17 Dec (raw: raw/dec17/, out: auditions/dec17/)"
                     "; dec19: opening cues and boss vocal SFX, 19 Dec (raw: raw/dec19/, out: auditions/dec19/)"
                     "; dec19v: boss voice lines, 19 Dec (raw: raw/dec19v/, out: auditions/dec19v/)")
args = ap.parse_args()
sys.path.insert(0, os.path.abspath(args.libs))
import numpy as np, soundfile as sf, pyloudnorm as pn
from scipy.ndimage import minimum_filter1d, uniform_filter1d
from scipy.signal import butter, find_peaks, resample_poly, sosfilt, welch

RAW, OUT = os.path.abspath(args.raw), os.path.abspath(args.out)
os.makedirs(os.path.join(OUT, "steps"), exist_ok=True)

FLOW = "R8vGrGIgua61WFlycjGH"  # ElevenLabs flow; model eleven_text_to_sound_v3; generated 7 Dec 2026, 12:16-12:17 UTC
if args.set == "skarn2":
    FLOW = "TtzipQdcuboFlKGs5hbp"  # generated 10 Dec 2026, 04:04-04:06 UTC
elif args.set == "wublink":
    FLOW = "tVW1WBRajhUavM1PFZns"  # generated 10 Dec 2026, 04:40-04:41 UTC
elif args.set == "drust":
    FLOW = "8EATtX8W7uJnrc0b7u2N"  # generated 10 Dec 2026, 04:47 UTC
elif args.set == "cairnsteps":
    FLOW = "jts9ynV1rvu0cio9FnyU"  # generated 10 Dec 2026, 04:59 UTC
elif args.set == "cairnrock":
    FLOW = "mIxKkBhBaX4uAWno2lWs"  # generated 10 Dec 2026, 05:39 UTC
elif args.set == "bloodmoon":
    FLOW = "qycu8mpPFsFEAvcaqPqo"  # generated 10 Dec 2026, 08:09 UTC
elif args.set == "skarnfx":
    FLOW = "Gr52gCkoHdXfjcl6Kme1"  # generated 10 Dec 2026, 08:45 UTC
elif args.set == "drustpaw":
    FLOW = "8EATtX8W7uJnrc0b7u2N"  # generated 11 Dec 2026, about 02:40 UTC
elif args.set == "groundsteps":
    FLOW = "R8vGrGIgua61WFlycjGH"  # generated 12 Dec 2026, 09:39 UTC
elif args.set == "actions":
    FLOW = "9kTjwlueu9uFfmlcwNsQ"  # generated 12 Dec 2026, 09:48 UTC (nodes copied from the section 21 swipe nodes for their short durations)
elif args.set == "dec17":
    FLOW = "7VAKuqokHXCaDSwnlj2C"  # generated 17 Dec 2026, 12:25-12:40 UTC
elif args.set in ("ashpalm20", "ashpalm20r", "courtveil20"):
    FLOW = "oscgtbhdZZiKx1e7GVkw"  # generated 20 Dec 2026, 19:48 UTC on the 19th (05:48 AEDT)
elif args.set in ("dec19", "dec19v", "dec19hit", "dec19wu", "dec19drust"):
    FLOW = "RTnDntd0q830iTCUX94B"  # generated 19 Dec 2026, 04:51 UTC
SOUNDS = {
    "deflect": dict(cls="hit", label="Deflect pool", secs=1.0, infl=0.5, loop=False,
        prompt="Sword parry: a steel blade glances off another steel blade, sharp bright metallic ting with a short clean ring, close-mic, dry. No voices, no music.",
        takes={"a": "p6uHdsBikDXJRJJXzzl0", "b": "RLP0EtvXY3XK9GjnFOfD", "c": "GscBU24dxO2wN60BHb1H"}),
    "guardbreak": dict(cls="hit", label="Guard break", secs=1.5, infl=0.5, loop=False,
        prompt="Heavy blow batters a raised sword aside: harsh steel crack, the blocking blade knocked away with a ringing wobble, a heavy thud underneath, close-mic, dry. No voices, no music.",
        takes={"a": "GP4JW73w0GfbsS7mgr0q", "b": "DK9Vxkz4AHzuWV45IfJu", "c": "8PrvBXZZLNRpIaYttRbL"}),
    "deathblow": dict(cls="hit", label="Deathblow", secs=2.0, infl=0.5, loop=False,
        prompt="Finishing sword thrust driven through armour into a body: sharp steel stab, wet flesh, armour crunch, deep heavy boom, short tail, close-mic. No voices, no screams, no music.",
        takes={"a": "dg9R3ftuu5HbwVeHsXjx", "b": "24k20Y8c2XAP1GTVyDog", "c": "i92IVilIjXyB8nQfrJaE"}),
    "bossslam": dict(cls="hit", label="Boss heavy slam", secs=3.0, infl=0.5, loop=False,
        prompt="Colossal stone fist slams into rocky ground: deep sub-bass boom, cracking rock, gravel and debris scattering, short low rumble tail, dry. No voices, no music.",
        takes={"a": "h78eQ2lKMGAdnD9SatCh", "b": "9THftAPYQ4r2Q3LPI6aD", "c": "qk7T5mouAIexZQP7VSJ5"}),
    "tele_deflect": dict(cls="tele", label="Telegraph: deflect", secs=1.0, infl=0.5, loop=False,
        prompt="Single quick blade shing: one clean bright metallic ring, high and short, light shimmer tail, dry. No voices, no music.",
        takes={"a": "U0666UkcILJHSUUCWquZ", "b": "4sgfHlSg3ZedsYBVZPPF", "c": "bNmKsJfBMLM4E1PZZH77"}),
    "tele_perilous": dict(cls="tele", label="Telegraph: perilous", secs=1.2, infl=0.5, loop=False,
        prompt="Urgent warning hit: a sharp struck bronze plate with a fast rising dissonant metallic screech, tense, one hit, dry. No voices, no music.",
        takes={"a": "wNqTMfAucPMrWOl5SvnS", "b": "bCLkP0jklYVwdPc1HIeg", "c": "mH1cVg7MwUPRX76VkaDz"}),
    "tele_clear": dict(cls="tele", label="Telegraph: clear", secs=1.2, infl=0.5, loop=False,
        prompt="Deep low warning thrum: one heavy war drum hit with a swelling sub-bass rumble beneath, ominous, dry. No voices, no music.",
        takes={"a": "lZdZ82b39m2PVAZWckt7", "b": "3jFFpPuvThL18QsOFCUt", "c": "lwSXsKETm9abGL4l9oVU"}),
    "steps_stone": dict(cls="steps", label="Footsteps: stone", secs=4.0, infl=0.6, loop=False,
        prompt="Footsteps of one person in leather boots walking on stone flagstones, six evenly spaced steps, steady pace, close-mic, dry. No voices, no music.",
        takes={"a": "HOOhw3jHgQwbrBXJsZY8", "b": "sZrfoaL2Kb2XvXhSPraH"}),
    "steps_snow": dict(cls="steps", label="Footsteps: snow", secs=4.0, infl=0.6, loop=False,
        prompt="Footsteps of one person in leather boots walking through fresh snow, crisp crunch on each step, six evenly spaced steps, steady pace, close-mic, dry. No wind, no voices, no music.",
        takes={"a": "W8mp6svbljBvsGLLKT35", "b": "tBq70CkrsJK8Ek8lv6vi"}),
    "wind_storm": dict(cls="bed", label="Storm-height wind loop", secs=10.0, infl=0.4, loop=True,
        prompt="Howling high-altitude storm wind over a bare mountain summit, strong steady gale with slow surging gusts and a low moaning whistle. No rain, no thunder, no voices, no music.",
        takes={"a": "nqTvC0l5rn73lCXa7kLX", "b": "AmUg8jnVgLjq2mdBLZ4U"}),
    # Skarn, the Azure Wyrm (8 Dec 2026, about 03:40 AEDT; design notes in outputs/research/skarn-placidusax/STUDY.md section 6).
    "skarn_whump": dict(set="skarn", cls="hit", label="Skarn: wing whump", secs=1.5, infl=0.5, loop=False,
        prompt="Enormous leathery dragon wing downstroke: one deep heavy whump of displaced air, low sub-bass thud with a soft heavy membrane flap, felt more than heard, outdoors, dry. No voices, no roar, no music.",
        takes={"a": "7hb3YYDMOqBCX2KBfe8u", "b": "BI9ofpBD9TrZ3qprHI8W", "c": "7ffdud2gAR9thciYTYlB"}),
    "skarn_bolt": dict(set="skarn", cls="hit", label="Skarn: bolt crack and roll", secs=3.0, infl=0.5, loop=False,
        prompt="Close lightning strike: an instant sharp electric crack that splits the air, then a deep rolling thunder rumble fading away across a mountain. No rain, no voices, no music.",
        takes={"a": "j4Fsd9k5VbE7Y7gtkj0z", "b": "TkunWreOgj6PJXZkgkiD", "c": "6DYqIGiQUC7LNIvXjHLy"}),
    "skarn_hiss": dict(set="skarn", cls="tele", label="Skarn: ring hiss", secs=1.2, infl=0.5, loop=False,
        prompt="Rising electric hiss: crackling static charge building fast in the air, sizzling and rising in pitch and loudness, cut off sharply at its peak. No thunder, no voices, no music.",
        takes={"a": "Mm2moBrpRiJ3zJA21seG", "b": "ct9jcvQ7P9COXa0WgT3m", "c": "chhdW0OnEIIPHm7Z53UP"}),
    "skarn_roar": dict(set="skarn", cls="hit", label="Skarn: roar", secs=3.0, infl=0.5, loop=False,
        prompt="Huge ancient serpent dragon roar: a deep resonant bellow with a rasping throat growl and a long reverberant tail, an enormous creature, not a lion and not human. No speech, no music.",
        takes={"a": "FTSgndvMSccOm9woQ0M5", "b": "OZnOH0lT4qoUw7Ir7qD9", "c": "6IlwltYwQrPPD1oUFRop"}),
    "skarn_storm": dict(set="skarn", cls="bed", label="Skarn: storm-bed rumble", secs=10.0, infl=0.4, loop=True,
        prompt="Low distant storm rumble: continuous deep thunder rolling far off inside heavy clouds, a slow sub-bass drone with faint static crackles. No rain, no howling wind, no close strike, no voices, no music.",
        takes={"a": "xVLdlMMbJlsMiGe6p5JU", "b": "xxPjlcuUOs9WyrY0jm7P"}),
    # Follow-up (8 Dec, about 03:45 AEDT, orchestrator): a steady bed to sit under the swell, and an upper wing layer for phones.
    "skarn_bed": dict(set="skarn", cls="bed", label="Skarn: steady storm bed", secs=10.0, infl=0.5, loop=True,
        prompt="Steady distant thunder rumble bed: constant low rolling thunder far away inside heavy storm clouds, the same even level from start to end, no swells, no sudden strikes, faint static crackle. No rain, no howling wind, no voices, no music.",
        takes={"a": "HePRjhlHYGwQHfsjUNCC", "b": "MfpkLa1qgqnqDHaYbi4X"}),
    "skarn_push": dict(set="skarn", cls="hit", label="Skarn: wing push (upper layer)", secs=1.0, infl=0.5, loop=False,
        prompt="One huge leathery wing flap: a fast whoosh of air pushed through a heavy membrane, airy swish with a soft leathery snap at the end of the stroke, close, dry. No voices, no roar, no music.",
        takes={"a": "jl4QPinmZcw0Vw5Okhdo", "b": "ITdSxAWWMqWBAJJ78Ut1", "c": "1bjPamK9Z7vOZVzXcDYp"}),
    # Skarn_<Cue> (10 Dec 2026, 15:00-15:06 AEDT): the Wyrm chat's cue list for its v2 clips (skarn-sfx-cues.md in the
    # orchestrator's notes folder) and Skarn's sheet in docs/canon/BOSS_SHEETS.md: a storm of torn leather, chain and iron,
    # with one tired man under it; never a stock dragon, dinosaur or lion roar, and never a bell or gong (threat marks).
    # swell = a quiet one-shot at -24 LUFS.
    "Skarn_WingBeat": dict(set="skarn2", cls="hit", label="Skarn_WingBeat (Hover downstroke, 4 takes)", secs=1.2, infl=0.5, loop=False,
        prompt="One enormous wing downstroke from a colossal winged beast hovering in a storm: a deep, slow whump of heavy torn leather membrane pushing a wall of air, low chest-felt thud peaking in the middle of the stroke, flapping ragged edges, gust of wind trailing off. Huge and heavy, like a sail the size of a house. Close, dry, no voice, no music, no roar.",
        takes={"a": "dtlgYX4hOnzN68Sq7igJ", "b": "RjgftarTJUsSP4HO5qn0", "c": "qcUa0lDqkug0NRayA9Xh", "d": "vQCsWwjNrvi7EaAtV6CF"}),
    "Skarn_WingBeatCruise": dict(set="skarn2", cls="hit", label="Skarn_WingBeatCruise (FlyForward, lighter)", secs=1.0, infl=0.5, loop=False,
        prompt="A single heavy wing stroke of a huge winged beast cruising through storm wind: a fast-attack whoosh of thick torn leather membrane, a low air thump, the ragged wing edges fluttering, wind rushing past. Lighter and quicker than a hover beat but still massive. No voice, no music.",
        takes={"a": "hP7bmz6pj0y5UYJ7gED9", "b": "K9xbQPtKjZf7Rfs0otSa"}),
    "Skarn_WingUpstroke": dict(set="skarn2", cls="swell", label="Skarn_WingUpstroke (optional, quiet)", secs=0.6, infl=0.5, loop=False,
        prompt="Very soft rustle of huge leathery wings folding and tucking on an upstroke: thick hide creasing, a gentle low air draw, quiet and close. No impact, no voice, no music.",
        takes={"a": "ndmpuZAEbsPJtNrTj7uf", "b": "bAy8hSBiixr9WDt7rq0n"}),
    "Skarn_GlideWind": dict(set="skarn2", cls="bed", label="Skarn_GlideWind (seamless loop)", secs=2.8, infl=0.5, loop=True,
        prompt="Steady storm wind streaming over huge outstretched leathery wings held locked in a glide: a constant airy rush with a faint low membrane flutter and a soft whistle through small holes torn in the wings. Even level throughout, seamless loop. No beats, no voice, no music.",
        takes={"a": "BIvfFfi6lpeP1FoyaxLc", "b": "YCm3IrJfQgEc9WWRWeg9"}),
    "Skarn_TakeoffCrouch": dict(set="skarn2", cls="hit", label="Skarn_TakeoffCrouch", secs=0.6, infl=0.5, loop=False,
        prompt="A colossal beast crouching to leap: thick iron-hard claws gripping and scraping rough stone, gravel crunching, a deep creak of heavy weight loading onto the legs. Low and heavy, short. No voice, no music.",
        takes={"a": "wUbu19BRLzZezdklTlX9", "b": "fyggNhxhrq06xbDVhgBV"}),
    "Skarn_TakeoffBeat": dict(set="skarn2", cls="hit", label="Skarn_TakeoffBeat (Takeoff 0.55 s, heaviest)", secs=1.3, infl=0.5, loop=False,
        prompt="The first and heaviest wing downstroke of a colossal winged beast launching off a mountain ledge: a huge booming whump of torn leather wings slamming the air down, a blast of dust and grit scattering over stone, deep sub-bass thump, wind roaring away. Enormous. No voice, no music.",
        takes={"a": "9vDtaKKGNdPfwRvAVfgK", "b": "4qKrRvcRvVuQLghPHfb2"}),
    "Skarn_LandFlare": dict(set="skarn2", cls="hit", label="Skarn_LandFlare", secs=0.7, infl=0.5, loop=False,
        prompt="Huge leathery wings flaring wide to brake before landing: a deep billowing air-brake swoosh, the membrane snapping taut and catching wind like a giant sail, gust rushing forward. No impact, no voice, no music.",
        takes={"a": "AI1qptggRHUDVjQD2jgS", "b": "8gjPpyvWFOQ38FHGx10T"}),
    "Skarn_LandImpact": dict(set="skarn2", cls="hit", label="Skarn_LandImpact (hind 0.08 s, fore 0.20 s)", secs=0.8, infl=0.5, loop=False,
        prompt="A colossal four-legged beast landing on a stone mountaintop in two stages: first the hind legs hit with a deep heavy thud, then a split second later the forelegs slam down with a second ground-shaking thud, claws scraping stone, small rocks and dust scattering. Very low, very heavy. No voice, no music.",
        takes={"a": "LZOPTGiYMTnmCF3yeLtg", "b": "SWrZAWq7gGVM2BxUDcHi"}),
    "Skarn_Roar": dict(set="skarn2", cls="hit", label="Skarn_Roar (voice; DescendingThunder 1.15-2.75 s)", secs=2.0, infl=0.5, loop=False,
        prompt="An ancient storm creature's bellow: it begins as rolling thunder rumbling deep inside a huge throat, then opens into a hoarse, grinding bellow with crackling storm wind in it and an iron-like rasp, ending in a long breathy exhale. Lonely and old rather than ferocious. Not a dinosaur, not a lion, not a stock monster roar. No music.",
        takes={"a": "xJZSQiQJGrdKTsDquAAQ", "b": "NdZWgDobP5OWutVLkSwI"}),
    "Skarn_BreathInhale": dict(set="skarn2", cls="hit", label="Skarn_BreathInhale", secs=1.0, infl=0.5, loop=False,
        prompt="A colossal creature rearing back and drawing a huge deep breath: storm air sucked hard through an enormous throat and iron scales, wind whistling, rising tension, a faint electric crackle building at the end. No exhale, no voice, no music.",
        takes={"a": "pIgHURmQk1OKyG2VUzfi", "b": "ikuOWZi1ITUEkjUeDj2o"}),
    "Skarn_BreathRoar": dict(set="skarn2", cls="hit", label="Skarn_BreathRoar (voice; impact at 2.0 s)", secs=3.2, infl=0.5, loop=False,
        prompt="An ancient storm creature roaring a stream of lightning breath: a hoarse thunderous bellow from a huge throat that turns into a roaring rush of crackling electric storm wind, a heavy blast about halfway through, then the stream fading out with sizzling static. Old and storm-throated. Not a dinosaur, not a lion. No music.",
        takes={"a": "fDubs8LuyVFsQ9Yy8lEx", "b": "xN9Ww4sk0GFhNXAh1pdI"}),
    "Skarn_WingSweepWhoosh": dict(set="skarn2", cls="hit", label="Skarn_WingSweepWhoosh", secs=0.8, infl=0.5, loop=False,
        prompt="One huge sideways sweep of a giant leathery wing used as a weapon: a rising heavy whoosh of thick membrane cutting the air, peaking in a powerful air blast with ragged edges cracking like canvas in a gale. Very large and heavy. No voice, no music.",
        takes={"a": "hKVjQAijxrbDj0UCRsQf", "b": "8S3VUQxlOl474qeQWmgH"}),
    "Skarn_TailWhip": dict(set="skarn2", cls="hit", label="Skarn_TailWhip", secs=0.8, infl=0.5, loop=False,
        prompt="A massive scaly tail whipping round in a full spin: a heavy rising swoosh of a thick armoured tail through the air ending in a sharp cracking snap, iron-hard scales rattling. Heavy and fast. No voice, no music.",
        takes={"a": "Nuo5EGwQLYHgr7kF1eeZ", "b": "qYNRU8HhXQsgzUaPnLCy"}),
    "Skarn_DiveScream": dict(set="skarn2", cls="hit", label="Skarn_DiveScream", secs=1.6, infl=0.5, loop=False,
        prompt="A colossal winged creature diving from the sky: wind tearing and howling louder and higher past locked leathery wings as it plunges, building to a harsh rasping screech of storm air at the moment of the strike. No music, not a bird call.",
        takes={"a": "BtpIOFX3cyfrtOuJ9SQE", "b": "vBmBi2ZA9I5VpWQ72ycS"}),
    "Skarn_VanishWrap": dict(set="skarn2", cls="hit", label="Skarn_VanishWrap", secs=0.6, infl=0.5, loop=False,
        prompt="Huge leathery wings snapping shut around a body, then a sharp electric crackle and zap as it vanishes into lightning: a fast heavy fold, a whoosh sucked inward, a bright sizzling static snap. Short. No voice, no music.",
        takes={"a": "qvz3ZnMRhD4yFVTnFpSt", "b": "jjqtwOIoXeiX2fWqffI3"}),
    "Skarn_VanishArrive": dict(set="skarn2", cls="hit", label="Skarn_VanishArrive (thunderclap)", secs=1.0, infl=0.5, loop=False,
        prompt="A sudden close thunderclap as a colossal winged creature reappears out of lightning: a sharp cracking boom with a metallic ring in its tail, then huge leathery wings flaring open with a heavy air blast and rolling thunder fading. No voice, no music.",
        takes={"a": "8JSh5gSEyuZl2RC5rKxO", "b": "cdiOGdbOM749MDlTClaz"}),
    "Skarn_Bite": dict(set="skarn2", cls="hit", label="Skarn_Bite", secs=0.5, infl=0.5, loop=False,
        prompt="A huge armoured jaw snapping shut on empty air: a deep heavy clack of massive teeth, a short grind of iron-hard scales, a snort of breath. Very short and heavy. No voice, no music.",
        takes={"a": "b0kYtGW1dSnW5ZWYsSU9", "b": "Ft5txWF792zdjBF9hruW"}),
    "Skarn_PostureGroan": dict(set="skarn2", cls="hit", label="Skarn_PostureGroan (voice; heaves at 0.7 and 1.25 s)", secs=1.7, infl=0.5, loop=False,
        prompt="A huge ancient creature winded and staggering: a pained, low grinding groan from a massive throat with iron scales grating, then two heavy heaving breaths with a wet snort. Hurt and tired, not a shriek, not a reptile hiss. No music.",
        takes={"a": "K5emfMxFz7UU7rAXJlfL", "b": "COBAODLgrH0BZmksm45W"}),
    "Skarn_DeathCry": dict(set="skarn2", cls="hit", label="Skarn_DeathCry (voice; collapse at 1.5 s)", secs=2.0, infl=0.5, loop=False,
        prompt="An ancient storm creature's dying cry: a long hoarse rising bellow full of thunder and wind that breaks and falls, its last exhale thinning from a storm gust into a tired, almost human sigh, then a heavy body collapsing onto stone. Mournful, not ferocious. No music.",
        takes={"a": "kkBnkOOHXvPKmeHo4ohn", "b": "fwbkExR0ry3ctWkWqS2O"}),
    "Skarn_IdleBreath": dict(set="skarn2", cls="swell", label="Skarn_IdleBreath (quiet)", secs=2.0, infl=0.5, loop=False,
        prompt="A colossal creature resting and breathing slowly: a low rumbling breath like distant thunder in a huge chest, air whistling softly through torn wing membranes as it settles its wings, a faint leathery rustle. Quiet and calm. No voice, no music.",
        takes={"a": "Oc8oNMRTLQYioxDQwtJS", "b": "GFLA8hGkFs5ZVJiyC2Au"}),
    "Skarn_ChainGrind": dict(set="skarn2", cls="hit", label="Skarn_ChainGrind (sheet identity layer, not on the cue list)", secs=2.0, infl=0.5, loop=False,
        prompt="Heavy iron chain links grinding and dragging across polished jade stone as a huge chained body uncoils: a slow grating scrape, links clanking and catching, a deep creak of strain. Heavy and slow. No bells, no voice, no music.",
        takes={"a": "V9g4nfUFIZ5vfJk0Ouaa", "b": "TGLQR2MNH4H24AWacksy"}),
    "Skarn_ThunderRing": dict(set="skarn2", cls="hit", label="Skarn_ThunderRing (sheet identity layer, not on the cue list)", secs=2.0, infl=0.5, loop=False,
        prompt="A close lightning strike: a violent cracking thunderclap that ends on a short metallic ring, as if the bolt struck a huge iron plate, then a low rolling rumble fading. Not a bell, not a gong. No voice, no music.",
        takes={"a": "W3QENiPkinqraVIVns6Q", "b": "pEakeUdVUyguvICpI2nc"}),
    # 10 Dec 15:36 AEDT: sheet 6's "Voice cues for the v2 clips" (c5885087) asks for a faint human chest sound under the
    # PostureGroan heaves; the Wyrm chat's 15:26 rows add HitGrunt (4 variants, quieter than PostureGroan) and DeathblowCry.
    "Skarn_PostureGroanV2": dict(set="skarn2", cls="hit", label="Skarn_PostureGroan, v2 (human chest under the heaves)", secs=1.7, infl=0.5, loop=False,
        prompt="A colossal ancient storm creature winded and staggering: a low pained groan like old iron straining under weight, then two deep heaving breaths, and under each heave a faint human chest sound shows through, a man's strained breath buried inside the huge body. Tired and hurt, never a whimper, not a reptile hiss. No music.",
        takes={"a": "b1waJGjhcqLsIoXltUP3", "b": "J1IAgGjuWz26Ep6XRXTZ"}),
    "Skarn_HitGrunt": dict(set="skarn2", cls="swell", label="Skarn_HitGrunt (voice; HitLight at 0.08 s, 0.3 s, 4 variants)", secs=0.5, infl=0.5, loop=False,
        prompt="A huge ancient storm creature struck by a blade: one short low grunt from a massive throat, a rough exhale of storm air with a faint iron rasp, quick and heavy, then gone. Restrained, not a roar, not a shriek. No music.",
        takes={"a": "aFveWTBJt7FT7bRW1VHP", "b": "gHWtIYL06I0JG9M0M42Y", "c": "Yul5Kf6zeMVQnSLXluwD", "d": "dFhM2ZFHMsKzXIcTEHUN"}),
    "Skarn_DeathblowCry": dict(set="skarn2", cls="hit", label="Skarn_DeathblowCry (voice; cry 0.12-0.6 s, slam 0.95 s, bounce 1.1 s)", secs=1.4, infl=0.5, loop=False,
        prompt="A colossal storm creature dealt a killing blow: a short hoarse cry of thunder and iron breaking from its throat, then a moment later its huge chest and leathery wings slam down onto stone with a deep heavy thud, and a small bounce as the body settles. Mournful, not ferocious. No music.",
        takes={"a": "3yQnAtBAYIXObR3UMJuD", "b": "C0K7PVw9eNBOpBMNQCvf"}),
    # Hester's (SovereignWu) blink, 10 Dec 2026, 15:40 AEDT: the Wu session's cue note; sound identity from BOSS_SHEETS.md 5
    # (five glass chimes tuned against each other, never the ShenJadeChime threat mark). Times run from the server's gather cue t0.
    "WuTeleportGather": dict(set="wublink", cls="tele", label="WuTeleportGather (gather, t0 to 0.5 s; ends clean)", secs=0.6, infl=0.5, loop=False,
        prompt="A quick inward breath of air, as if a quiet room inhales, under five small glass chimes tuned against each other, tightening upward in pitch together, then stopping cleanly. Delicate and tense. Not a bell, not jade, no gong. No voice, no music.",
        takes={"a": "O25edcpzdqKjWRbvaYmR", "b": "t7AZCTtFLAFy6gsNQWB9"}),
    "WuVanish": dict(set="wublink", cls="hit", label="WuVanish (t0+0.5 s, about 0.25 s, cuts the chimes)", secs=0.5, infl=0.5, loop=False,
        prompt="A short soft implosion of air, a muffled inward pop that cuts off a faint glass chime instantly. Very short and clean, no crackle, no whoosh tail, no reverb. No voice, no music.",
        takes={"a": "jt13EHMWPe0oOCy8MH5n", "b": "BqPGbJpWwbLtjl6wazvQ"}),
    "WuArrive": dict(set="wublink", cls="hit", label="WuArrive (t0+0.5 s at the destination, about 0.6 s)", secs=0.9, infl=0.5, loop=False,
        prompt="Displaced air gently exhaling outward as someone appears from nowhere, then a single small glass chime settling and ringing softly away, with a faint rustle of silk robes. Calm and soft tail. Not a bell, not jade, no gong. No voice, no music.",
        takes={"a": "nhZJRKAygPyIWhm8GGN0", "b": "CMvZ0x4MPB9aRgjiVREV"}),
    "WuTeleportGather_P2": dict(set="wublink", cls="tele", label="WuTeleportGather_P2 (P2 gather with the bloodflame hiss)", secs=0.6, infl=0.5, loop=False,
        prompt="A quick inward breath of air, as if a room inhales, under five small glass chimes tightening upward in pitch, with a dry high hiss of burning blood-red flame underneath, then stopping cleanly. Tense. No wood crackle, not a bell, not jade, no gong. No voice, no music.",
        takes={"a": "ZCzWrrzueVEAcjSwvWuH", "b": "wjWFOsuNpFhRJ0H9sTFI"}),
    "WuVanish_P2": dict(set="wublink", cls="hit", label="WuVanish_P2 (P2 vanish with the bloodflame hiss)", secs=0.5, infl=0.5, loop=False,
        prompt="A short soft implosion of air with a dry high hiss of flame snuffed out at the same instant, cutting off a faint glass chime. Very short and clean, no wood crackle, no whoosh tail. No voice, no music.",
        takes={"a": "brOvAambKtMhL40E9VT5", "b": "155lpj223k612F2aPn3H"}),
    "WuArrive_P2": dict(set="wublink", cls="hit", label="WuArrive_P2 (P2 arrive with the bloodflame hiss)", secs=0.9, infl=0.5, loop=False,
        prompt="Displaced air exhaling outward as someone appears, a dry high hiss of blood-red flame flaring under it, then a single small glass chime settling softly away. Soft tail. No wood crackle, not a bell, not jade, no gong. No voice, no music.",
        takes={"a": "BZIec6mdi7SJpaKxhbGh", "b": "Rhg4jZH5jAo6wvL51nm0"}),
    # Drust (VenerableBaize), 10 Dec 2026, 15:47 AEDT: cues from the Titan session's TITAN_BAIZE_CUES.md; character from BOSS_SHEETS.md 3
    # (starved, hoarse, devoted; never a wolf howl, a stock lion or a dragon).
    "Drust_Breath": dict(set="drust", cls="bed", label="Drust_Breath (idle, 4.0 s loop)", secs=4.0, infl=0.5, loop=True,
        prompt="Slow wet frost breathing of a large starved beast at rest, drawn through clenched fangs, a hoarse throat unused for centuries that rasps and catches on the inhale, misty air on the exhale. Steady, seamless loop. Not a wolf, not a dragon. No music.",
        takes={'a': '831nvi5es9Y6HfwzdEAs', 'b': 'spCm7hEIP4ZvngRrWNTc'}),
    "Drust_RoarWake": dict(set="drust", cls="hit", label="Drust_RoarWake (voice; his first sound)", secs=2.6, infl=0.5, loop=False,
        prompt="A huge frost beast roars for the first time in centuries: it starts cracked and broken as if the throat tears, then opens into a full hoarse chest roar, raw and unpractised, wet with frost breath. Starved and devoted. Not a lion, not a wolf howl, not a dragon. No music.",
        takes={'a': 'rFI4m1bsAWTWOUojLqEz', 'b': 'waIWsklSAeW6Q8waJPRD'}),
    "Drust_RoarCrimson": dict(set="drust", cls="hit", label="Drust_RoarCrimson (voice; Transform at 45%)", secs=2.5, infl=0.5, loop=False,
        prompt="A frost beast's second roar, lower and wetter than its first, hoarse and raw, while hard crystal grows over its body with a rising glassy ringing and creaking that swells under the roar. Not a lion, not a wolf, not a dragon. No music.",
        takes={'a': '0ZpIt8Jqqz3zpvCofmBN', 'b': 'pH7fnNfeWuSl5YawqiTX'}),
    "Drust_Transform": dict(set="drust", cls="hit", label="Drust_Transform (SFX; ice crack early, crimson crystal ring rising to 1.55 s)", secs=2.5, infl=0.5, loop=False,
        prompt="Thick ice cracking sharply and splitting open to dark water underneath, then a ringing of hard crystal spreading and rising in pitch, glassy and cold, swelling to a peak and holding. No voice, no music.",
        takes={'a': 'JPUQWGepT4Nu06XhtBP9', 'b': 'Gxrc8C8er33SEd9G1jU9'}),
    "Drust_Huff": dict(set="drust", cls="swell", label="Drust_Huff (voice; circling, scenting)", secs=1.0, infl=0.5, loop=False,
        prompt="A large frost beast scenting the air while circling: two or three short sharp sniffing huffs through the nose, frosty and hoarse. Close, quiet. No growl, no music.",
        takes={'a': 'Z4zmBS5RViuCiOJI8YnZ', 'b': 'stPWQWMXYT5MaVxbp8Ud'}),
    "Drust_Rumble": dict(set="drust", cls="swell", label="Drust_Rumble (voice; circling, chest)", secs=1.6, infl=0.5, loop=False,
        prompt="A deep low warning rumble from the chest of a large starved beast, hoarse and raspy, slow, with frost breath in it. Not a dog growl, not a lion. No music.",
        takes={'a': 'jG050c3QE0s0EFrlmF7P', 'b': 'kBedy9PVrFRcMpiA6ATN'}),
    "Drust_Click": dict(set="drust", cls="swell", label="Drust_Click (voice; circling, throat)", secs=0.5, infl=0.5, loop=False,
        prompt="A single dry clicking sound deep in the throat of a large beast, a hard wet click of the throat, low and close. No growl, no music.",
        takes={'a': 'aFd2aHkdvn0lZ74E7TUO', 'b': 'hcN7IACfA3Wq0ASPH71k'}),
    "Drust_Hiss": dict(set="drust", cls="hit", label="Drust_Hiss (voice; on hit)", secs=0.6, infl=0.5, loop=False,
        prompt="A large frost beast struck hard: one choked hiss forced through clenched fangs, frosty and hoarse, cut short. Never a yelp, never a whimper. No music.",
        takes={'a': 'CpnPUoP5nv4DzDUUHVLX', 'b': 'oJHNY8UeQ3VLYrodBUKj'}),
    "Drust_Call": dict(set="drust", cls="swell", label="Drust_Call (voice; Death, after 1.7 s, the gentlest sound)", secs=2.0, infl=0.5, loop=False,
        prompt="A dying great beast lying down makes one soft low call, a gentle mournful hum-like moan from a hoarse throat, calling to someone it loves, fading into a breath. Tender, quiet. Not a howl. No music.",
        takes={'a': 'NKycnKEfqPMVt7TLXtrz', 'b': 'bWZkW8rrZ4euQui0uuAV'}),
    "Drust_Paw": dict(set="drust", cls="steps", label="Drust_Paw (SFX; padded paws on snow, claws on ice; 4 per walk cycle)", secs=0.5, infl=0.5, loop=False,
        prompt="One heavy padded paw of a huge beast pressing down onto packed snow with a soft crunch, and its claws clicking on ice. Single footstep. No voice, no music.",
        takes={'a': 'btHP0EXh1X1y10Yik63O', 'b': 'hBvA9AEuXFtmUM4xOqa0', 'c': 'R0hN5QpnHbeVirxOOVKl', 'd': 's0hxAbPkLMMXez76y0Ne'}),
    # Orchestrator 11 Dec: Drust fights on rock (BambooPass, Pillar court), not snow; take a above is the fallback.
    # The player's steps on the ground the overworld is mostly made of, 12 Dec 2026 (creator: "foot crunching on the ground").
    # Same wording as steps_stone/steps_snow, one surface each; 2 takes at influence 0.3.
    "Ground_Dirt": dict(set="groundsteps", cls="steps", label="Footsteps: dirt", secs=4.0, infl=0.3, loop=False,
        prompt='Footsteps of one person in leather boots walking on a dry packed dirt path with a little loose gravel, six evenly spaced steps, steady pace, close-mic, dry. No voices, no music.',
        takes={'a': 'PGR1xLnAudBd0bCaxvaQ', 'b': 'qutc3XVyW33HDEqTLFjO'}),
    "Ground_Grass": dict(set="groundsteps", cls="steps", label="Footsteps: grass", secs=4.0, infl=0.3, loop=False,
        prompt='Footsteps of one person in leather boots walking through short grass and dry fallen leaves on soft earth, soft swish and rustle on each step, six evenly spaced steps, steady pace, close-mic, dry. No voices, no music.',
        takes={'a': 'T5Y9hHm9HzcSX9O5MdHE', 'b': 'frEoHiGwhHTUXJuLlvqV'}),
    "Ground_Sand": dict(set="groundsteps", cls="steps", label="Footsteps: sand", secs=4.0, infl=0.3, loop=False,
        prompt='Footsteps of one person in leather boots walking on soft dry desert sand, a soft sinking crunch and hiss of sand on each step, six evenly spaced steps, steady pace, close-mic, dry. No wind, no voices, no music.',
        takes={'a': 'rkM2tR6IdcU8sR0Cy44k', 'b': 'JmcpTmwwsSadphrKQpnf'}),
    "Ground_Mud": dict(set="groundsteps", cls="steps", label="Footsteps: mud", secs=4.0, infl=0.3, loop=False,
        prompt='Footsteps of one person in leather boots walking through thick wet mud, a soft wet squelch and suck on each step, six evenly spaced steps, steady pace, close-mic, dry. No rain, no voices, no music.',
        takes={'a': 'PVAAfg1CyQkIaLN7OVau', 'b': 'SCGA8ELvNKW3Q80onR60'}),
    "Ground_Wood": dict(set="groundsteps", cls="steps", label="Footsteps: wood", secs=4.0, infl=0.3, loop=False,
        prompt='Footsteps of one person in leather boots walking on old hollow wooden bridge planks, a hollow knock with a slight creak on each step, six evenly spaced steps, steady pace, close-mic, dry. No water, no voices, no music.',
        takes={'a': 'q2YN7GHv7iRIBUAA08wT', 'b': 'YyWIV3OBgg5IuhworI58'}),
    "Ground_Water": dict(set="groundsteps", cls="steps", label="Footsteps: water", secs=4.0, infl=0.3, loop=False,
        prompt='Footsteps of one person in leather boots wading through ankle-deep shallow water over stones, a short splash on each step, six evenly spaced steps, steady pace, close-mic. No rain, no voices, no music.',
        takes={'a': 'XJgubPaEY8k9Ukrx5uSs', 'b': 'nQakxN7HMphoeMHsxq1q'}),
    # Batch 3 of the unique-sound goal, 12 Dec 2026 (styl-vfx asks 20:26-20:36: dodge, jump/land, flask, guard breaks, the robbers' Dig).
    "Dodge_Player": dict(set="actions", cls="hit", label="Dodge (Player): boot push + cloth rush", secs=0.6, infl=0.5, loop=False,
        prompt='A martial artist dashing quickly sideways to dodge: one short sharp push of a leather boot on dirt and a fast rush of cloth robes through the air, close. No impact, no voice, no music.',
        takes={'a': 'a9wX3mXgojO0YrX34WDB', 'b': '5rLvUH2JBuBlZWKFApmO', 'c': 'nJYpRtBBXSzEoQ5TyXz4'}),
    "Jump_Player": dict(set="actions", cls="hit", label="Jump push-off", secs=0.5, infl=0.5, loop=False,
        prompt='A martial artist leaping upward: a quick scuff of leather boots pushing off the ground and a soft lift of cloth robes, close. No landing, no voice, no music.',
        takes={'a': 'T0gbc0boFHZr99pRPELJ', 'b': 'UclUN7zxZkbfPeureGfZ', 'c': 'HcK4vuHC7LRW9Q0BVhMI'}),
    "Land_Player": dict(set="actions", cls="hit", label="Landing thump", secs=0.6, infl=0.5, loop=False,
        prompt='A martial artist landing on packed ground after a jump: a firm double thump of both leather boots and a short settle of cloth robes, close and dry. No voice, no music.',
        takes={'a': 'ElEOnhj1T9s3CTmrM1iP', 'b': 'ZEMbW2RsO93UqQITbApc', 'c': 'B1h0hQUhlVyJBXFKvNQK'}),
    "HealDrink": dict(set="actions", cls="swell", label="Flask: uncork + two gulps", secs=1.6, infl=0.5, loop=False,
        prompt='Drinking from a gourd flask: a soft wooden cork pulled with a hollow pop, then two slow gulps of liquid, close and dry. No voice words, no music.',
        takes={'a': 'YQU3NFdDw1AXNpI7fN9C', 'b': '1ERenqycrz4nGp24As4j', 'c': '59ex4NDFabgKzqfmhLaz'}),
    "HealLand": dict(set="actions", cls="swell", label="Flask: the heal lands", secs=1.2, infl=0.5, loop=False,
        prompt='A warm soft healing shimmer: a gentle low swell of air with a faint glassy chime rising and settling, calm and quiet, like warmth spreading through the body. No voice, no music, no bells ringing out.',
        takes={'a': 'oWD5LTTXSgZkpvWToyIN', 'b': 'wY4dZTT3Kzhbvfk02uI2', 'c': 'bYQpwJetwpPuYO5CXrET'}),
    "GuardBreak": dict(set="actions", cls="hit", label="GuardBreak: torn metal shriek + stagger", secs=0.9, infl=0.5, loop=False,
        prompt='A sword guard smashed open by a heavy blow: a harsh torn metal shriek of blades scraping apart and a heavy body staggering back on gravel, close. No voice, no music.',
        takes={'a': 'YwkddAFPW1vgAlEKESoU', 'b': 'XBr6OH7XIALGct63GmOD', 'c': 'aKP3gDmoB5VQonD7PdnD'}),
    "StanceBreak": dict(set="actions", cls="hit", label="StanceBreak: stagger scuff", secs=0.8, infl=0.5, loop=False,
        prompt='A fighter losing balance after a heavy hit: a heavy stumbling scuff of boots dragging across dirt and gravel and a dull thud of weight, close. No metal, no voice, no music.',
        takes={'a': 'xxx9vVjI21WE1Z6WNlmf', 'b': '6AaLG7fMsOxbS3InvVUs', 'c': 'xC2UxxUjsdVzQPEPrguO'}),
    "GraveDig": dict(set="actions", cls="hit", label="Grave robbers: shovel bite + dirt toss (Dig marker)", secs=1.4, infl=0.5, loop=False,
        prompt='Digging a grave: an iron shovel blade biting into packed earth with a crunch, then a scoop of loose dirt tossed onto a pile, close outdoors. No voice, no music.',
        takes={'a': 'PNOA8abHKzYCXTbiHvdK', 'b': '10yMWI8YO9t1GSGmcMnu', 'c': 'XKXBHxvGyH1VdC24wm2N'}),
    "Drust_PawStone": dict(set="drustpaw", cls="steps", label="Drust_PawStone (SFX; padded paw on worn stone, dry claw click; Footfall marker)", secs=0.5, infl=0.3, loop=False,
        prompt="A single footstep of a huge heavy beast's padded paw set down on worn flat stone, deep low soft thud of weight first, then a short dry click of claws on the stone, one step only, close, no snow, no gravel, no sliding",
        takes={'a': '7t6LkmbylkUwsXa7rChR', 'b': 'mezj1wdWSjgoeBiFEZeK', 'c': '3anQAMhNf5oOPIrSZB6r', 'd': 'pKlOs0MUZ4cAsEmSGVXS'}),
    # Cairn's Footfall steps, 10 Dec 2026, 15:59 AEDT (orchestrator: the Footfall-marker consumer; creator: the Titan's
    # "steps should be heavy"). BOSS_SHEETS.md 4: a headstone set down, heel first, the slab settling after it.
    "Cairn_Footfall": dict(set="cairnsteps", cls="hit", label="Cairn_Footfall (walk: heel, settle about 0.15 s later, thump)", secs=1.0, infl=0.5, loop=False,
        prompt="One footstep of a colossal stone giant: a huge headstone set down on rock, the heel lands first with a deep stone knock, the heavy slab settles a moment later with a grinding scrape, then a low ground thump fades. Slow, enormous, single step. No voice, no music.",
        takes={"a": "lVf0qEUCPUz4gulHv24y", "b": "uAL3aJBkMoQMQQnI3ANK", "c": "bb12oMRBay4Wp4w23QqC"}),
    "Cairn_FootfallRun": dict(set="cairnsteps", cls="hit", label="Cairn_FootfallRun (run: more thump, less settle)", secs=0.8, infl=0.5, loop=False,
        prompt="One heavy running footstep of a colossal stone giant: a massive stone slab slammed down onto rock with a deep booming thump and a short crack of grit, little settle. Enormous weight, single step. No voice, no music.",
        takes={"a": "GpKR9DqUiwRihPJe1Q24", "b": "K76P1FZjXQFVK3SrdXOF", "c": "zVXXRL4u1dZSlicyhHYf"}),
    # Cairn's rock magic, 10 Dec 2026, 16:39 AEDT (creator: "his arm can extend to become a sword or hammer, he can hurl
    # boulders"; orchestrator's approved moveset, TITAN_ROCK_MAGIC_DRAFT.md). Heavy and slow, no voice.
    "Cairn_RockGrow": dict(set="cairnrock", cls="swell", label="Cairn_RockGrow (blade/hammer growth 0.2-1.2 s: grind, cracks, root creak)", secs=1.6, infl=0.5, loop=False,
        prompt="Huge slabs of granite slowly growing and grinding together around a giant stone arm: deep heavy stone-on-stone grinding, sharp rock cracks splitting at intervals, and old tree roots creaking and stretching under strain. Slow, enormous, building in three steps. No voice, no music.",
        takes={"a": "LJkAv4ngiinHSgUBrNty", "b": "10CMzeVKaggDfXnG1jP2", "c": "cSocoV6e2vycBrCU9Bx6"}),
    "Cairn_RipHeave": dict(set="cairnrock", cls="swell", label="Cairn_RipHeave (HeaveStone 0-2.4 s: floor tears, boulder lifted)", secs=2.0, infl=0.5, loop=False,
        prompt="A colossal stone giant rips a massive boulder out of a rock floor: the ground tears with a deep cracking rumble, gravel and dirt pour off, then a slow heavy grinding lift as the huge stone is heaved up. Enormous weight, slow. No voice, no grunt, no music.",
        takes={"a": "ei2L0hPAmkXugcaXfBNf", "b": "NgxJwDLZlC314Je0UsDy", "c": "YEpPzFfOjuK0CZW5EVKE"}),
    "Cairn_BoulderBurst": dict(set="cairnrock", cls="hit", label="Cairn_BoulderBurst (HeaveStone landing or pillar burst)", secs=1.8, infl=0.5, loop=False,
        prompt="A giant granite boulder lands on stone ground and bursts apart: a massive deep boom on impact, the rock shattering into large chunks, heavy debris tumbling and scattering outward, settling dust. Huge and heavy. No voice, no music.",
        takes={"a": "I9CXTyiW22wwFHz62IZu", "b": "ch5gGBL3GtIWUdjVBeZ6", "c": "UJYKV9P50ACzpNcJApSc"}),
    "Cairn_HammerBite": dict(set="cairnrock", cls="hit", label="Cairn_HammerBite (CairnMaul impact 2.6 s, wrench free)", secs=2.2, infl=0.5, loop=False,
        prompt="An enormous stone hammer slams down and bites deep into a rock floor: one huge deep crushing impact with the floor cracking open, a short stuck pause, then a slow heavy grinding wrench as the stone head is dragged free with scraping rock. Slow, colossal. No voice, no music.",
        takes={"a": "B7LdRTUZ4oemprvujmgQ", "b": "eeQ8QCTRegjz8DrlHwqE", "c": "pGGqyQ2sbqNJe3P3TiWy"}),
    # v2 after agy's listening audit (10 Dec 16:55): RockGrow as three distinct locks with root creak and a firm settle;
    # RipHeave held as a rising strain through the lift, no rockfall tail.
    "Cairn_RockGrow2": dict(set="cairnrock", cls="swell", label="Cairn_RockGrow2 (three slab-locks about 0.35 s apart, root creak, firm settle)", secs=1.4, infl=0.6, loop=False,
        prompt="Three distinct slow locking steps of huge granite slabs fitting onto a giant stone arm, about a third of a second apart. Each lock: a heavy dry granite scrape, a sharp mid-range rock crack, and a low creak of petrified roots underneath. Ends on one firm stone settle. No falling gravel, no voice, no music.",
        takes={"a": "3ETIKbIAWbB5CLmDTUFR", "b": "TRud3EZubL9X7scnMriU", "c": "SjKdLhqanBE1RW5TdJRH"}),
    "Cairn_RipHeave2": dict(set="cairnrock", cls="swell", label="Cairn_RipHeave2 (tear 0-1.3 s, rising strain to 2.4 s)", secs=2.4, infl=0.6, loop=False,
        prompt="A colossal stone giant slowly tears a huge boulder out of a rock floor: a deep tearing rock crack and rumble with little pebble spray, then a rising, straining stone grind and deep root groan as the enormous weight is lifted, building steadily to the end. No explosive start, no rockfall at the end, no voice, no music.",
        takes={"a": "ktcEPtclO2gsJe4PiitK", "b": "40ZmafY15yKIUFujxrVv", "c": "u6B7qtcMZHZhlCW2iF5f"}),
    # Blood Moon domain cast, 10 Dec 2026 (styl-vfx brief; beat sheet in outputs/research/styl-vfx/BLOOD_MOON.md). Times from cast.
    "BloodMoonPool": dict(set="bloodmoon", cls="swell", label="BloodMoonPool (t 0.00, 0.8 s: low wet swell)", secs=1.0, infl=0.5, loop=False,
        prompt='A thick dark liquid slowly welling up and spreading across a stone floor: a low wet swell, viscous and heavy, a soft deep gurgle opening outward. No splash, no drips, no voice, no music.',
        takes={'a': 'BNL8jJdADCPeMf0Qqbum', 'b': '4lxgypJXdWru2ndnY8Wm'}),
    "BloodMoonFlood": dict(set="bloodmoon", cls="swell", label="BloodMoonFlood (t 0.80, 0.8 s: rushing sweep, bronze ring at the end)", secs=1.0, infl=0.5, loop=False,
        prompt='A broad wave of thick dark liquid rushing outward across a vast stone floor in one fast sweep, then a soft resonant ring of an old bronze band closing at the end. No splash, no voice, no music.',
        takes={'a': 'BkAheyx72Jef2Bwhl6wQ', 'b': 'Tf2RLse5oJmYYrjun2iv'}),
    "BloodMoonDrop": dict(set="bloodmoon", cls="swell", label="BloodMoonDrop (t 1.60, 1.5 s: sub drop, the world ducks)", secs=1.8, infl=0.5, loop=False,
        prompt='A deep cinematic sub-bass drop with a pressure change, like the air thickening as all light drains away; the surrounding sound muffles and ducks into a low hollow hum. No impact, no voice, no music.',
        takes={'a': 'B7tYbINzgaTHKJqVv0PQ', 'b': 'aiE3tUX7pPdLL4oV7VzA'}),
    "BloodMoonRise": dict(set="bloodmoon", cls="swell", label="BloodMoonRise (t 2.40, 2.4 s: rising drone and wordless choir swell, peak at 4.6)", secs=2.6, infl=0.5, loop=False,
        prompt='A dark rising low drone with a distant wordless choir-like swell building steadily, ominous and vast, peaking at the very end. Sustained tones only, no words, no melody, no drums, no impact.',
        takes={'a': '1jYVq4CT9OhZrMC3hVS8', 'b': 'kBklGSWzK4mX6wMjZIMM'}),
    "BloodMoonDrone": dict(set="bloodmoon", cls="bed", label="BloodMoonDrone (t 4.6-9.2 hold: steady drone loop that Eclipse chokes off (added: the brief's drone has no key))", secs=5.0, infl=0.5, loop=True,
        prompt='A steady dark low drone with a faint wordless choir-like pad underneath, ominous, even level, no swells. Sustained tones only, no words, no melody, no drums.',
        takes={'a': 'pRT979Nck9CUKWbGSx0w', 'b': 'wQU7zbeaPouJEqcr8KqM'}),
    "BloodMoonPillar": dict(set="bloodmoon", cls="hit", label="BloodMoonPillar (t 4.60 + 0.2 k x6, 0.6 s: stone grind up, dull thud)", secs=0.8, infl=0.5, loop=False,
        prompt='One heavy stone pillar grinding up out of a stone floor: a short deep stone-on-stone grind rising quickly, then one dull heavy thud as it settles, a little dust. Single pillar. No voice, no music.',
        takes={'a': 'WQV0fqoYRE861LIbUXMD', 'b': 'so7eWDIdKV0VJfV2th3y', 'c': 'hzy32ClAwyMbMBvURDCY'}),
    "BloodMoonRing": dict(set="bloodmoon", cls="swell", label="BloodMoonRing (t 6.00, 1.6 s: scraping bronze draw rising in pitch)", secs=1.8, infl=0.5, loop=False,
        prompt='A huge old bronze ring being drawn slowly around in a circle: a long scraping metallic draw, gritty and resonant, rising steadily in pitch. No impact, no voice, no music.',
        takes={'a': 'oduTHXkYtzpCdOf3RmlP', 'b': 'C7llEg6rZ92fymRJCs5q'}),
    "BloodMoonLock": dict(set="bloodmoon", cls="hit", label="BloodMoonLock (t 7.60, 0.5 s: heavy bronze lock clank)", secs=0.8, infl=0.5, loop=False,
        prompt='One heavy old bronze lock slamming shut: a deep solid metallic clank with a short low resonance. Single hit. No voice, no music.',
        takes={'a': 'CwkrCIPkLfAFqhIUTb1Q', 'b': 'kwAnUDIGvTVYZI8rktOy'}),
    "BloodMoonEclipse": dict(set="bloodmoon", cls="swell", label="BloodMoonEclipse (t 9.20, 0.6 s: cold intake, drone chokes off)", secs=0.8, infl=0.5, loop=False,
        prompt='A cold sharp inward rush of air, like a vast breath pulled in, with a low drone abruptly choking off. Short. No voice, no breathing person, no music.',
        takes={'a': 'INcJhbiZ6XvumrycraqJ', 'b': 'jT25THMbUzfcW9nKzqO4'}),
    "BloodMoonCollapse": dict(set="bloodmoon", cls="swell", label="BloodMoonCollapse (t 9.80, 0.8 s: reversed suction to near silence at 10.55)", secs=1.0, infl=0.5, loop=False,
        prompt='A rising reversed suction sound, energy collapsing inward to a single point, accelerating and cutting off into silence at the end. No impact, no voice, no music.',
        takes={'a': 'XnrtwAJrJT0IQfoQJueQ', 'b': 'AtFwaewktFYwUJH02U4S'}),
    "BloodMoonBurst": dict(set="bloodmoon", cls="hit", label="BloodMoonBurst (t 10.60, 1.2 s: deep boom, long low tail, no high crack)", secs=2.0, infl=0.5, loop=False,
        prompt='A deep soft cinematic boom of a huge energy release, round and heavy with no sharp crack and no high end, followed by a long low rumbling tail. No debris clatter, no voice, no music.',
        takes={'a': 'vsFZ0NTEfgtO3wFIWnev', 'b': 'YjychybjNE62sBceAcoa'}),
    "BloodMoonSky": dict(set="bloodmoon", cls="swell", label="BloodMoonSky (t 10.80, 2.6 s: rolling low rumble and wind)", secs=2.8, infl=0.5, loop=False,
        prompt='A rolling low thunderless rumble of dark heavy clouds overhead with a cold moaning wind and faint drifting embers, ominous and wide. No thunder crack, no rain, no voice, no music.',
        takes={'a': 'awgrtk8cvx9q8z8MvnpJ', 'b': 'swKn9KQTQcmkZnHrCOT3'}),
    "BloodMoonRecede": dict(set="bloodmoon", cls="swell", label="BloodMoonRecede (t 13.40, 1.6 s: reversed sweep thinning to a small liquid close)", secs=1.8, infl=0.5, loop=False,
        prompt='A reversed whooshing sweep that thins out and fades, ending in one small soft liquid gulp as a dark pool closes. No splash, no voice, no music.',
        takes={'a': 'arOLocrJlPs2BJHwYh7f', 'b': '1DWF96sYxgIQHiwK2vd2'}),
    # Eclipse v2 after agy's pass (10 Dec 19:20): both v1 takes read as a human gasp.
    "BloodMoonEclipse2": dict(set="bloodmoon", cls="swell", label="BloodMoonEclipse2 (t 9.20, 0.6 s: non-vocal vacuum air-suck, drone chokes off)", secs=0.8, infl=0.6, loop=False,
        prompt="Icy wind sucked backwards into a vacuum: a cold reversed rush of air pulled inward through a vast empty space, while a deep low drone is choked off abruptly into silence. Atmospheric, non-human. No breath, no gasp, no inhale, no human voice, no music.",
        takes={"a": "knxXpxizMKcOuxfwrbgq", "b": "Ai62R4AlJgv0q6vdHLqF", "c": "soRwcVUMX0MNlo7p5Wd9"}),
    # Skarn's storm effects for styl-vfx (WyrmEffects.luau keys), 10 Dec 2026. All 'swell' class (-24 LUFS): under his roar and the player's hits.
    "Skarn_MarkCrackle": dict(set="skarnfx", cls="swell", label="Skarn_MarkCrackle (danger ring appears, up to 7 deep 0.24 s apart: quiet low static fizz)", secs=0.9, infl=0.5, loop=False,
        prompt='Low electrical static building on stone ground before a lightning strike: a quiet dry fizz with a low ground hum and small crackles, rising slightly. Real high-voltage electricity, subtle. No zap, no synth, no music.',
        takes={'a': 'm2bCFtv17HplRayb8cpV', 'b': '9LoHnKXccVEAzeHYDmQN', 'c': 'lxoMhr2fHA2UiL2GWgtJ'}),
    "Skarn_BoltStrike": dict(set="skarnfx", cls="swell", label="Skarn_BoltStrike (each of 7 bolts 0.24 s apart: crack on frame 1, rolling thunder, stone hiss)", secs=2.2, infl=0.5, loop=False,
        prompt='A real lightning bolt striking a stone mountaintop very close: one sharp dry high-voltage crack at the very start, then a short rolling thunder and a hiss of scorched stone. Natural, heavy, not sci-fi. No music.',
        takes={'a': '9Lo4xmw4f4A7ASkjSrYp', 'b': 'b0e8b3EFHwTZYH6zrbsr', 'c': 'KxQPPPMVCY5rmXdTqVK6'}),
    "Skarn_GroundImpact": dict(set="skarnfx", cls="swell", label="Skarn_GroundImpact (tail spin and dive landing: thud, crackle burst, grit)", secs=1.0, infl=0.5, loop=False,
        prompt='A huge dragon slamming down onto a stone court: one heavy deep thud on stone, a burst of electrical crackle, and grit and pebbles scattering outward. No roar, no voice, no music.',
        takes={'a': 'TbPZcuj484UMydLUWsw0', 'b': 'txIMzEZMyomyM5MwIX9k'}),
    "Skarn_SweepGust": dict(set="skarnfx", cls="swell", label="Skarn_SweepGust (wing-sweep contact: wind wall with grit, faint static tick)", secs=0.8, infl=0.5, loop=False,
        prompt='A sudden wall of wind blasting across a stone courtyard, blowing grit and sand across the ground, with one faint static tick. Natural wind gust. No wing flap, no whoosh effect, no voice, no music.',
        takes={'a': 'vFfPRmFCrhiyPWQ5aAFE', 'b': 'KuaCFVhuuRGpSMnEqTS6'}),
    "Skarn_BreathStream": dict(set="skarnfx", cls="swell", label="Skarn_BreathStream (3.2 s from breath start: high-voltage roar-hiss, crackling sheath, stone sizzle)", secs=3.4, infl=0.5, loop=False,
        prompt='A continuous stream of real lightning pouring onto stone: a steady loud high-voltage roaring hiss with a crackling electrical sheath and the sizzle of scorched rock, even and sustained throughout. No voice, no roar, no synth, no music.',
        takes={'a': 'qbwgewFBxl6Q9DwB5z2m', 'b': 'q1kwsobCcf9b3dX7tw9d'}),
    "Skarn_StormGather": dict(set="skarnfx", cls="swell", label="Skarn_StormGather (vanish warning, 2.5-3.5 s: cloud thickens, wind rises, rain starts, two soft rumbles)", secs=3.4, infl=0.5, loop=False,
        prompt='A storm gathering overhead on a mountain peak: wind rising steadily, heavy clouds thickening, the first drops of rain starting, and two soft deep rumbles of thunder inside the clouds near the end. No crack, no music.',
        takes={'a': 'SeX7ZammddzGF6P4Wc6Q', 'b': 'TbZ7U87Su6fhgWas7mht'}),
    "Skarn_TailCrackle": dict(set="skarnfx", cls="swell", label="Skarn_TailCrackle (tail-swipe tell: charge 0-0.9 s, snap at about 1.05 s)", secs=1.3, infl=0.5, loop=False,
        prompt="Electricity charging up along a dragon's tail: high-voltage crackling building steadily for most of a second, then one sharp electric snap like a whip crack at the end. Real electricity. No zap, no synth, no voice, no music.",
        takes={'a': 'GhMCCPJML5ybq5x1OZ1L', 'b': 'GG1UnIrtdcDKKyIpZHsy'}),
    # StormGather v2 after agy (10 Dec 19:50): both v1 takes put the thunder early.
    "Skarn_StormGather2": dict(set="skarnfx", cls="swell", label="Skarn_StormGather2 (steady build, two soft rumbles only in the last second)", secs=3.2, infl=0.65, loop=False,
        prompt="A mountain storm slowly building: quiet wind that rises steadily louder throughout, heavy clouds closing in, light rain beginning halfway through, and only at the very end two soft distant thunder rumbles inside the clouds. No thunder at the start, no crack, no music.",
        takes={"a": "U1r2iwLDu8d8F1ikD5A8", "b": "WzKQW9xKKf2MNF4cynm7", "c": "yBGyuXvvyYn8UxJfzZGB"}),
    # dec17: held batches A1 (hits/blocks per weapon), D (Midnight Scythe), E (Skarn steps), F (retakes),
    # PROMPT_SHEETS.md; generated 17 Dec 2026 about 12:25-12:40 UTC. Swings, hits and blocks are 'hit' class; the aura is a bed.
    'Hit_Unarmed': dict(set="dec17", cls="hit", label='Hit_Unarmed', secs=0.6, infl=0.5, loop=False,
        prompt='Bare knuckles striking a padded torso through cloth, a tight dry thump, no metal. Close and short, peaking at once. No voice, no music.',
        takes={'a': 'oa0ewlVy9vx4atJ0LG5t', 'b': 'CvsS20yADK0jW8Ih2CtR', 'c': 'mssOK7vqcCw5yjLg9LWp'}),
    'Hit_Unarmed_Heavy': dict(set="dec17", cls="hit", label='Hit_Unarmed_Heavy', secs=0.9, infl=0.5, loop=False,
        prompt='A palm strike driving into a chest, deep cloth thud with a short exhale of air from the body. Close and short, peaking at once. No voice, no music.',
        takes={'a': 'vxiKKwmpBGi747FrrJC3', 'b': 'wl90sqGz2XX8cytXk4jP', 'c': 'XyFzro8OBJnwndQQaMGG'}),
    'Block_Unarmed': dict(set="dec17", cls="hit", label='Block_Unarmed', secs=0.6, infl=0.5, loop=False,
        prompt='Forearms crossing to take a punch, a dull bone-on-cloth knock, quick and close. Close and short, peaking at once. No voice, no music.',
        takes={'a': 'h55Y6D32c3YXuOo15YDy', 'b': 'FappQ7y22vYAFJdh7cRp', 'c': 'XNrc9XaXDtJuhQOeRUYB'}),
    'Hit_Jian': dict(set="dec17", cls="hit", label='Hit_Jian', secs=0.6, infl=0.5, loop=False,
        prompt='A thin straight sword slicing cloth and skin, a fast clean hiss and a light flesh tick. Close and short, peaking at once. No voice, no music.',
        takes={'a': 'MQDC7VHwtNswloKObCgS', 'b': 'CsEJb0rNEIlxQQYJRgTz', 'c': 'YqlCuhPPNxa0CnCJOI0U'}),
    'Hit_Jian_Heavy': dict(set="dec17", cls="hit", label='Hit_Jian_Heavy', secs=0.9, infl=0.5, loop=False,
        prompt='A straight sword thrust punching through padded armour, a sharp pierce and a soft wet stop. Close and short, peaking at once. No voice, no music.',
        takes={'a': 'zcDw4EAefCQeYnGJgvVn', 'b': 'SlsKqDWjW3bqJQaBUAkf', 'c': 'EHwHdmIVBBx8RfXUg6DH'}),
    'Block_Jian': dict(set="dec17", cls="hit", label='Block_Jian', secs=0.6, infl=0.5, loop=False,
        prompt='A slender sword blade parrying another blade, a bright thin steel scrape, damped at once, no ring. Close and short, peaking at once. No voice, no music.',
        takes={'a': 'YXSS5ZQl8qOpW8H01XGX', 'b': 'KYQxHlIOFYXkybAU0smP', 'c': 'FjDepUZoNd402uHd9BOG'}),
    'Hit_Dao': dict(set="dec17", cls="hit", label='Hit_Dao', secs=0.6, infl=0.5, loop=False,
        prompt='A curved saber cutting across a body, a broad slash with a wet cloth rip. Close and short, peaking at once. No voice, no music.',
        takes={'a': 'CDxUdGKSowznZ83EqSmS', 'b': 'tFZboZOC9rFohy8Bm4bN', 'c': '9Af7RqYooZAwi70hrotf'}),
    'Hit_Dao_Heavy': dict(set="dec17", cls="hit", label='Hit_Dao_Heavy', secs=0.9, infl=0.5, loop=False,
        prompt='A two-handed saber chop biting into a shoulder, heavy cut with a dull bone knock. Close and short, peaking at once. No voice, no music.',
        takes={'a': 'dtebz1qtrPvN7YdN1zT8', 'b': 'AIDxJGjHCl9HyYiP5cEN', 'c': 'lkY5vtG56f4RIoC79rb3'}),
    'Block_Dao': dict(set="dec17", cls="hit", label='Block_Dao', secs=0.6, infl=0.5, loop=False,
        prompt='A broad saber edge catching a blow, a heavier steel clang with a short scrape. Close and short, peaking at once. No voice, no music.',
        takes={'a': 'Lk3wS5tMkmntx5bB7eOT', 'b': 'FXIqLRlsFQ3ixJEYDcY6', 'c': 'uctkKBkgxIg25mGvJXij'}),
    'Hit_Guandao': dict(set="dec17", cls="hit", label='Hit_Guandao', secs=0.6, infl=0.5, loop=False,
        prompt='A long glaive blade sweeping into a body, a wide cut with a wooden haft thrum. Close and short, peaking at once. No voice, no music.',
        takes={'a': 'CfiMc7hqgWn63SRiIGIb', 'b': 'y4IJgX8Hw5YtZpzW265D', 'c': 'Ezm2r80XSfFMZovOOGwH'}),
    # Hit_Guandao_Heavy d-f: regenerated 17 Dec 12:50 UTC at influence 0.6 after agy heard a bell or gong in a-c; prompt: A heavy polearm blade chopping down into a body: a dull, deep, wet chop into flesh and padded cloth with a short woody shudder of the wooden haft, dead and damped at once. No ring, no bell, no gong, no metallic tone. No voice, no music.
    'Hit_Guandao_Heavy': dict(set="dec17", cls="hit", label='Hit_Guandao_Heavy', secs=0.9, infl=0.5, loop=False,
        prompt="A glaive's full-weight downward cleave, a deep chop and the haft shuddering. Close and short, peaking at once. No voice, no music.",
        takes={'a': 'pLeY9vDLOZXuDksHKX2L', 'b': 'LXoIN8nygULBDMArbn9u', 'c': '6SBh4sKkhu1lXxffkPJ7', 'd': '8eQfyQlJVySEk2cGpuIe', 'e': '2KQzzQ80tSfTqfldtvTt', 'f': '233QDIC8S2glWtaUS2OE'}),
    'Block_Guandao': dict(set="dec17", cls="hit", label='Block_Guandao', secs=0.6, infl=0.5, loop=False,
        prompt='A wooden polearm haft blocking a strike, a hard wood crack with a little iron. Close and short, peaking at once. No voice, no music.',
        takes={'a': 'ACtiLCi5g1cQBpQpwDi4', 'b': 'jpgQbjQL1cL4jkByXcoa', 'c': 'rxWAzxiaM8J3T6TlN4Gn'}),
    'Hit_Odachi': dict(set="dec17", cls="hit", label='Hit_Odachi', secs=0.6, infl=0.5, loop=False,
        prompt='A very long blade drawn through a body, a long tearing cut, smooth and heavy. Close and short, peaking at once. No voice, no music.',
        takes={'a': 'cKhNhOs6czxVN8WIRJZC', 'b': 'RspjXLQ52NnBGMUbkNrt', 'c': 'CP0VU6NKKtRYUORTHpC9'}),
    'Hit_Odachi_Heavy': dict(set="dec17", cls="hit", label='Hit_Odachi_Heavy', secs=0.9, infl=0.5, loop=False,
        prompt='A huge two-handed blade landing a full swing, a massive cleave and a low thud. Close and short, peaking at once. No voice, no music.',
        takes={'a': 'KwScIAHbzqkWJWxeZPHW', 'b': 'bFhKMB3ISea2fxPIeqgq'}),
    # Block_Odachi d-f: retake round 18 Dec 00:00 at influence 0.6 for the 3/5 group; prompt: The broad flat of a huge greatsword catching a heavy blow, a deep dull dead steel thunk, muffled at once like steel struck against a padded post. Close and short, peaking at once. No ring, no bell, no tone, no voice, no music.
    'Block_Odachi': dict(set="dec17", cls="hit", label='Block_Odachi', secs=0.6, infl=0.5, loop=False,
        prompt='A wide long blade braced against a blow, a deep heavy steel clank, damped at once, no ring. Close and short, peaking at once. No voice, no music.',
        takes={'a': 'nE52srzSDqzXRwGEmx1s', 'b': '2hOGvHwR7iV5z8Ap4qT5', 'c': 'eQEpkUaWB9Fginb7AqC9', 'd': 'ayDnxgPCmDAYq79VAqXW', 'e': 'whGbTK4uxvX7ztrxkb87', 'f': 'FjwBXqNyNoI8ERIvVu4N'}),
    'Hit_TwinDaggers': dict(set="dec17", cls="hit", label='Hit_TwinDaggers', secs=0.6, infl=0.5, loop=False,
        prompt='Two short blades stabbing in quick succession, two small sharp punctures. Close and short, peaking at once. No voice, no music.',
        takes={'a': '1SdDVlf3c6gANBGHHIfn', 'b': 'nPVBqp53VolIO0h0b1f2', 'c': 'Dvnmb5MdQI4Wzog1o2cz'}),
    'Hit_TwinDaggers_Heavy': dict(set="dec17", cls="hit", label='Hit_TwinDaggers_Heavy', secs=0.9, infl=0.5, loop=False,
        prompt='Both daggers driven in together, a doubled stab and a short twist of cloth. Close and short, peaking at once. No voice, no music.',
        takes={'a': 'GjGOhDfQboTKkc6DSVSP', 'b': '4K0Xch36oUtI2o3BDEgk', 'c': '2EoXSgunetle2ePn22y1'}),
    # Block_TwinDaggers d-f: retake round 18 Dec 00:00 at influence 0.6 for the 3/5 group; prompt: Two short iron daggers crossed to catch a blade, a tight dry double clack of iron, dull and dead at once. Close and short, peaking at once. No ring, no chime, no ping, no voice, no music.
    'Block_TwinDaggers': dict(set="dec17", cls="hit", label='Block_TwinDaggers', secs=0.6, infl=0.5, loop=False,
        prompt='Two short sai crossed to catch a blade, a quick double metal click. Close and short, peaking at once. No voice, no music.',
        takes={'a': 'p3E8NwYfgYPFDKQeKdRG', 'b': 'BbeUU3bjdxOl0H8i10fX', 'c': '0BqqElnz5PAm2iUEWTgE', 'd': 'zQXZPpBh8Jnnm3ymcj4D', 'e': 'QK7MdZAuGnx3dH66Esvl', 'f': 'UJ16mKHcXRL187TFCFs4'}),
    'Hit_ChainScythe': dict(set="dec17", cls="hit", label='Hit_ChainScythe', secs=0.6, infl=0.5, loop=False,
        prompt='A sickle hooking into a body with a chain rattle trailing behind. Close and short, peaking at once. No voice, no music.',
        takes={'a': 'Cv4BZFe0m0FDzuuxEX0a', 'b': 'KWTU9J0um6e5U6Q72GDs', 'c': 'Y0V1X2nFTnv24ccEPZEC'}),
    'Hit_ChainScythe_Heavy': dict(set="dec17", cls="hit", label='Hit_ChainScythe_Heavy', secs=0.9, infl=0.5, loop=False,
        prompt='A weighted chain wrapping and the sickle biting deep, rattle into a heavy chop. Close and short, peaking at once. No voice, no music.',
        takes={'a': 'jv6XMM9kvx71r4khfclm', 'b': 'pmkRfiswYzbdUyfJtzau', 'c': '1ZiiEFfkwViNCANgflui'}),
    'Block_ChainScythe': dict(set="dec17", cls="hit", label='Block_ChainScythe', secs=0.6, infl=0.5, loop=False,
        prompt='A chain pulled taut between two hands to catch a blow, a hard chain snap. Close and short, peaking at once. No voice, no music.',
        takes={'a': 'kiRqy1wM2M0qqVQOKu0P', 'b': 'jB3OpZ5EasN852bgINRp', 'c': 'yBT8iuzH4MMZepC4pQpD'}),
    'Hit_WarFan': dict(set="dec17", cls="hit", label='Hit_WarFan', secs=0.6, infl=0.5, loop=False,
        prompt="An iron folding fan's edge slashing cloth, a crisp papery cut with a metal rib tick. Close and short, peaking at once. No voice, no music.",
        takes={'a': 'Z8wQsFfD3clgJEgzwrga', 'b': 'TQxIIceWlzXaci75p050', 'c': 'Gi3OQBih8K4ST3Dqiqpx'}),
    'Hit_WarFan_Heavy': dict(set="dec17", cls="hit", label='Hit_WarFan_Heavy', secs=0.9, infl=0.5, loop=False,
        prompt='A closed iron fan struck like a club into a ribcage, a hard rib crack and a fan snap. Close and short, peaking at once. No voice, no music.',
        takes={'a': 'dcIGKDWRBbQK3JQ9QJt4', 'b': 'vSuJMNSGuczblEwOyqFp', 'c': '13SGEhyZUldpUQvXrkgT'}),
    'Block_WarFan': dict(set="dec17", cls="hit", label='Block_WarFan', secs=0.6, infl=0.5, loop=False,
        prompt='An iron fan opened to take a blow, a flat metallic slap with the ribs rattling. Close and short, peaking at once. No voice, no music.',
        takes={'a': '0W8rlfxgPYOwOyMb9C2f', 'b': 'infpIyOfQrZ3HcPwfjIc', 'c': 'jstudQ1qEWYzcpyFgFwn'}),
    'Hit_Catalyst': dict(set="dec17", cls="hit", label='Hit_Catalyst', secs=0.6, infl=0.5, loop=False,
        prompt='A wooden spell staff striking a body, a solid wood knock with a faint jade hum. Close and short, peaking at once. No voice, no music.',
        takes={'a': 'qz2qmQWVgFutffdHtIXN', 'b': '13Jj8lXOIm4R0CbmfR9q', 'c': 'BsZ2Yqev5RR6FucmMixd'}),
    'Hit_Catalyst_Heavy': dict(set="dec17", cls="hit", label='Hit_Catalyst_Heavy', secs=0.9, infl=0.5, loop=False,
        prompt='A staff swung two-handed into a head, a heavy wood crack and a short hum swelling. Close and short, peaking at once. No voice, no music.',
        takes={'a': 'PE8aqsG3WOvJyarxrSTT', 'b': 'gnJBmo5nNDIfZ8KBoLxV', 'c': 'MwD3c5UMjX6zCN8YiKla'}),
    'Block_Catalyst': dict(set="dec17", cls="hit", label='Block_Catalyst', secs=0.6, infl=0.5, loop=False,
        prompt='A staff held crosswise to block, a dry wooden clack with a faint jade hum, no ring. Close and short, peaking at once. No voice, no music.',
        takes={'a': 'jcOOhOr3dpS798pqFFzr', 'b': 'GKzhDw2oyj6OMOjZQvKU', 'c': '3OGZUFmE7OKgUNjZOyy1'}),
    'Hit_PrayerOfTheDefiled': dict(set="dec17", cls="hit", label='Hit_PrayerOfTheDefiled', secs=0.6, infl=0.5, loop=False,
        prompt='A bronze censer swung on its chain into a body, a dull bronze bonk and ash puff. Close and short, peaking at once. No voice, no music.',
        takes={'a': '35pO5rzXETLVtejzjL8X', 'b': 'gQrXj8nXthJ2QCUkarr1', 'c': '9BwvnYU93hZCNBvKhmwY'}),
    # Hit_PrayerOfTheDefiled_Heavy d-f: regenerated 17 Dec 12:50 UTC at influence 0.6 after agy heard a bell or gong in a-c; prompt: A heavy bronze censer smashed down onto a body: a dull dead bonk of thick metal into padded cloth, muffled at once, chain links slapping, a puff of ash. No ring, no bell, no gong, no chime, no tone. No voice, no music.
    'Hit_PrayerOfTheDefiled_Heavy': dict(set="dec17", cls="hit", label='Hit_PrayerOfTheDefiled_Heavy', secs=0.9, infl=0.5, loop=False,
        prompt='The censer brought down full weight, a deep bronze clang, chain slack, ash scattering. Close and short, peaking at once. No voice, no music.',
        takes={'a': 'oenH7iREJ6hjlNlsFQeZ', 'b': 'Q4pj3jaTlNu2cYMvqHQu', 'c': 'd266P0kzp0eKOKOCH4Uy', 'd': 'hVZ2vsW1H2Z3jCKLBa0j', 'e': 'rN5VX2rjXpX1nZ7SIzl7', 'f': 'qHcXR6X7DXslhKSQTRGT'}),
    'Block_PrayerOfTheDefiled': dict(set="dec17", cls="hit", label='Block_PrayerOfTheDefiled', secs=0.6, infl=0.5, loop=False,
        prompt="The censer's chain wrapped to take a blow, a bronze clatter and chain links grinding. Close and short, peaking at once. No voice, no music.",
        takes={'a': 'wBGIprcGkYDFcLjFyWKj', 'b': 'i4FLNz61rTtrfW6KnVcb', 'c': 'ZIx7iDlMFi2s7kfgqmPv'}),
    'Hit_CalamityBoneCleaver': dict(set="dec17", cls="hit", label='Hit_CalamityBoneCleaver', secs=0.6, infl=0.5, loop=False,
        prompt="A heavy bone-handled cleaver chopping flesh, a thick butcher's chop. Close and short, peaking at once. No voice, no music.",
        takes={'a': '1nEGA2htaDnJnRgWpejC', 'b': 'HAlY8odzuzz0tuGmkApU', 'c': 'CvsBH2hl5qKhXUvbsJLy'}),
    'Hit_CalamityBoneCleaver_Heavy': dict(set="dec17", cls="hit", label='Hit_CalamityBoneCleaver_Heavy', secs=0.9, infl=0.5, loop=False,
        prompt='A great cleaver splitting through bone, a crunching crack and a heavy stop. Close and short, peaking at once. No voice, no music.',
        takes={'a': 'VoDyUeTV1WqYej1iJ5tP', 'b': 'qdmAZytHr50j04tTyz24', 'c': 'ByhjOFaAASAvKUtqbaBI'}),
    'Block_CalamityBoneCleaver': dict(set="dec17", cls="hit", label='Block_CalamityBoneCleaver', secs=0.6, infl=0.5, loop=False,
        prompt='A thick cleaver flat taking a blow, a dead, heavy iron thunk. Close and short, peaking at once. No voice, no music.',
        takes={'a': 'iGbCMne6LnVvoIN9gv26', 'b': 'hxSln3W1hGMuW7TdXIk3', 'c': 'j6bsvpSNYBDxfjAO8Q25'}),
    # Hit_HeavenPiercingGuandao d-f: retake round 18 Dec 00:00 at influence 0.6 for the 3/5 group; prompt: A heavy glaive blade slicing into a body, an instant sharp cut into cloth and flesh with a quick electric snap right at the impact. The cut lands first and the snap is brief. Close and short, peaking at once. No long buzz, no hum, no voice, no music.
    'Hit_HeavenPiercingGuandao': dict(set="dec17", cls="hit", label='Hit_HeavenPiercingGuandao', secs=0.6, infl=0.5, loop=False,
        prompt='A glaive cut with a faint electric crackle riding the blade. Close and short, peaking at once. No voice, no music.',
        takes={'a': '0xc4ShAzRCvDLrnPpNzj', 'b': '6Or2kWplalal8uXYjvC9', 'c': 'zurUQphzI7XSt93AfICM', 'd': 'fQFYtLXI5RV1hjnDZ7gy', 'e': 'WI0Va6jCtr8AYkEbDuPQ', 'f': 'w2ESpU2a6qPzCsGH9OxK'}),
    'Hit_HeavenPiercingGuandao_Heavy': dict(set="dec17", cls="hit", label='Hit_HeavenPiercingGuandao_Heavy', secs=0.9, infl=0.5, loop=False,
        prompt='A glaive cleave landing with a short thunder snap at the moment of impact. Close and short, peaking at once. No voice, no music.',
        takes={'a': 'DIMsTssDJ5ZCiDTqek97', 'b': 'nOhYHIl7mXQYotPjzqmt', 'c': 'nukw9jji4LKBAOZYMXGT'}),
    # Block_HeavenPiercingGuandao d-f: retake round 18 Dec 00:00 at influence 0.6 for the 3/5 group; prompt: A wooden glaive haft knocking hard against a sword, an instant dry crack of hardwood with one short electric snap. Close and short, peaking at once. No hiss, no long static, no ring, no voice, no music.
    'Block_HeavenPiercingGuandao': dict(set="dec17", cls="hit", label='Block_HeavenPiercingGuandao', secs=0.6, infl=0.5, loop=False,
        prompt='A glaive haft blocking with a brief static crackle off the blade. Close and short, peaking at once. No voice, no music.',
        takes={'a': '0dNidLJhrg9M9uFu5t2U', 'b': 'd5Z2Srk5GCtchzduqEVW', 'c': 'TqztmC1jFYpp1NERIO8m', 'd': '7fasJJ8JOuYdl1RISNbD', 'e': 'JOvCZFbryLAqQVfoEqx7', 'f': 'wDa1qXVQl0bOg0zIfzsm'}),
    'Swing_MidnightScythe': dict(set="dec17", cls="hit", label='Swing_MidnightScythe', secs=0.9, infl=0.5, loop=False,
        prompt='A colossal scythe blade sweeping low through the air, a deep slow whoosh peaking almost at once, with a muted bronze hum under it like a large bell vibrating that was never struck, no strike, no ring-out. No voice, no music.',
        takes={'a': '2xgugDpa4H1bSrFRwppc', 'b': 'PiWdM42VkqvZVtVbq0Zn', 'c': 'llmc2KLQLT8QV2gJD2PX'}),
    'Swing_MidnightScythe_Heavy': dict(set="dec17", cls="hit", label='Swing_MidnightScythe_Heavy', secs=1.4, infl=0.5, loop=False,
        prompt="A colossal scythe's full-weight reap, a heavy low whoosh, and a dark bronze hum swelling for a third of a second as if a great bell were waking without being struck, then sinking away, no strike, no clang. No voice, no music.",
        takes={'a': 'kFXZyQHJmfXpCzyKjQ3o', 'b': 'qxBWMxQPXNY2QU21PaoE', 'c': 'x22yb75F5W7qIAhieQoN'}),
    'Aura_MidnightScythe': dict(set="dec17", cls="bed", label='Aura_MidnightScythe', secs=8.0, infl=0.5, loop=True,
        prompt='A very faint, low, steady hum of old bronze resonating by itself, with a soft dry crackle of drifting embers and ash, calm and close, seamless loop. No strike, no bell ring, no voice, no music.',
        takes={'a': 'N7Y45qOKT6Z3AoSwRCRo', 'b': 'n1Rthl1KvgBIB8uDYvep'}),
    'Swing_MidnightScythe_WeaponArt': dict(set="dec17", cls="hit", label='Swing_MidnightScythe_WeaponArt', secs=2.2, infl=0.5, loop=False,
        prompt='A full spinning turn of a colossal scythe, a long circling whoosh, then a deep bronze hum that swells and hangs for a second like an unstruck bell, under falling ash, no strike, no clang. No voice, no music.',
        takes={'a': 'vcJ5XQeec2Kmf76VCXGM', 'b': 'YNRQ3WpCqpLNkTRRKUWK', 'c': 'xF5jpf3RvenVcxGDNV9C'}),
    'Skarn_Footfall': dict(set="dec17", cls="hit", label='Skarn_Footfall', secs=0.5, infl=0.5, loop=False,
        prompt='One paw of a colossal dragon set down on stone, a deep heavy thud felt in the ground, then a short claw scrape and a little grit, close. No roar, no voice, no music.',
        takes={'a': '4rVI464e04nWdzumPjBw', 'b': '59EpY54RBqHWn8EdAnoO', 'c': 'KqgmPxNRRSxqUIVlZqVM', 'd': 'JFYHLI3CcVMsCewon7k8'}),
    'Skarn_LopeLand': dict(set="dec17", cls="hit", label='Skarn_LopeLand', secs=0.5, infl=0.5, loop=False,
        prompt="A colossal dragon's bounding stride landing on a pair of paws, one heavy double thud 60 ms apart, with a claw skid on stone. No roar, no voice, no music.",
        takes={'a': 'fP6rDtnKYGHmgaidPfMH', 'b': 'RmikZbP2V5AAgbXDtVyX', 'c': 'w6Jy443c9N8bfKmIXmGS', 'd': 'PYQJ0mehzCoiyXFxV9ds'}),
    'Skarn_DiveBeat': dict(set="dec17", cls="hit", label='Skarn_DiveBeat', secs=0.5, infl=0.5, loop=False,
        prompt='One short shallow beat of huge half-folded leather wings in a steep dive, a quick low whump with rushing air, lighter and faster than a full wingbeat. No roar, no voice, no music.',
        takes={'a': '3NnFljfPt2D5ZUKAmYcN', 'b': 'YnGNP2hAgzy2hHFbqcvO', 'c': 'i1HbiVB30fUa8mfpAA4t', 'd': 'cfK1daelGXcjfIwGKE1i'}),
    # Swing_ChainScythe d-f: retake round 18 Dec 00:00 at influence 0.6 for the 3/5 group; prompt: A sickle on a weighted iron chain whipped through the air in a tight arc, a fast low whoosh with a soft dry rattle of iron links. No metallic ping, no ring, no clang, no voice, no music.
    'Swing_ChainScythe': dict(set="dec17", cls="hit", label='Swing_ChainScythe', secs=0.55, infl=0.5, loop=False,
        prompt='A weighted chain and sickle whipped through the air in a tight arc, a fast low whoosh with a soft dry chain rattle trailing, no metallic ping, no ring, no clang. No voice, no music.',
        takes={'a': 'Wk1zNehAEBCz4c3mHJKa', 'b': 'dFSOQjeCE8V5wf0a1K2l', 'c': 'fi2mzDR8xFTeSuc4jkFP', 'd': 'd9XLN6mlcFIVZ7aeSbyj', 'e': 'UQslbMWjAav22bxuGYCw', 'f': 'JJu7UsHQ2jFUYQdPdsCg'}),
    # Swing_Odachi d-f: retake round 18 Dec 00:00 at influence 0.6 for the 3/5 group; prompt: A huge two-handed greatsword swung hard through the air, a deep heavy broad whoosh, low and full-bodied, swelling and falling away. No high whistle, no ring, no metal ping, no voice, no music.
    'Swing_Odachi': dict(set="dec17", cls="hit", label='Swing_Odachi', secs=0.6, infl=0.5, loop=False,
        prompt='A very long two-handed greatsword cleaving slowly through the air, a deep heavy low whoosh with weight and body, broader than a sword, no ring, no metal ping. No voice, no music.',
        takes={'a': 'W9U0SNYoGDc5dpXD3sXe', 'b': '9hsoCNkHqJxCPtyJlXf2', 'c': 'xnzPSfKUsU9PWBLNLGE8', 'd': 'uM9XHuKYmof7Lf1DN4tT', 'e': 'ut7iDvJ8Id6x5xE4STdX', 'f': '9Rb1Zp3NHpnZIms2MzRO'}),
    # StanceBreakStumble d-f: retake round 18 Dec 00:00 at influence 0.6 for the 3/5 group; prompt: Boots skidding briefly on gravel and stone, then a heavy body dropping onto one knee with a deep dull thud of armour and cloth. Two clear beats, weighty and close. No metal ring, no voice, no music.
    'StanceBreakStumble': dict(set="dec17", cls="hit", label='StanceBreakStumble', secs=0.8, infl=0.5, loop=False,
        prompt='Boots skidding coarsely on stone, then the heavy low thud of a warrior dropping to one knee, weighty and close. No metal, no voice, no music.',
        takes={'a': 'yAlM1H3Gztem3oJAKs7A', 'b': 'aWkGt2wuJCFfYVNhTm7h', 'c': 'UuTBvgJshl2bswG1E41x', 'd': 'byAX6UI5cs44Zm0j2fRC', 'e': 'uYEfBLddaLjMAKNwStHG', 'f': 'zNI41e2dw1rid9OTGzdp'}),
    # dec19: the four opening cues and the boss vocal SFX of PROMPT_SHEETS section B (creator yes, 19 Dec);
    # generated 19 Dec 2026 04:51 UTC. Voices and swells are 'swell' class, the two iron impacts 'hit'.
    'Opening_Cutscene': dict(set="dec19", cls='swell', label='Opening_Cutscene', secs=6.0, infl=0.5, loop=False,
        prompt='a very low, slow swell of a great bronze temple bell heard from far inside a mountain, soft and dark, rising gently then fading, a quiet bed under speech, no sharp strike, no melody',
        takes={'a': 'IfPyOy6NLr1k39RiwEpX', 'b': 'LmXjml2TIbBNV6U4UjI0', 'c': 'hcd8Vgb65oQKniJadJj0'}),
    'Opening_Fall': dict(set="dec19", cls='hit', label='Opening_Fall', secs=2.0, infl=0.5, loop=False,
        prompt='two bodies falling onto stone one after the other, two heavy dull thuds of cloth and weight, then one soft exhaled breath, close, no voice',
        takes={'a': 'Aj1zxVUXsOq8tVH1voez', 'b': 'E3GUawMaCzs4SOl2bV4y', 'c': 'EcvMbs0o6K4LRHRGz0Ch'}),
    'Opening_Thread': dict(set="dec19", cls='swell', label='Opening_Thread', secs=4.0, infl=0.5, loop=False,
        prompt='a thin silver shimmer slowly rising, a delicate airy glassy whisper climbing upward like a single thread of light, soft and magical, no bell, no chime strike, no melody',
        takes={'a': '6bA67QyqWonyxtS3N9mI', 'b': 'WqrUSf6uIRQeiB11TQ3X', 'c': 'aKyQDTyxDovdYDWvh5Nz'}),
    'Opening_Wake': dict(set="dec19", cls='swell', label='Opening_Wake', secs=3.0, infl=0.5, loop=False,
        prompt='soft wind through a quiet forest glade with leaves stirring, then one deep first breath in, as someone wakes, close and calm',
        takes={'a': 'SMo3bV7HBU7zTD7OXeK5', 'b': 'bNxkCnT7JsEi60lCamHj', 'c': 'kbibwwJxYgjM4eEMkd97'}),
    'Cairn_HitGroan': dict(set="dec19", cls='swell', label='Cairn_HitGroan', secs=1.2, infl=0.5, loop=False,
        prompt="grinding stone and a huge sleeper's low groan, drowsy, never a scream",
        takes={'a': 'RjLlaZnBwZOfTUZORNPM', 'b': 'kLxXeY5zRgdIVKWe6U3d', 'c': 'z2ml5SacpbbB1lDg7WUe'}),
    'Cairn_WakingBreath': dict(set="dec19", cls='swell', label='Cairn_WakingBreath', secs=2.5, infl=0.5, loop=False,
        prompt='one long, vast waking breath through stone, then a quiet settling crackle',
        takes={'a': '4o0TJJzWsjWRutALtvIj', 'b': 'd0lQ6U2Diy3sFFjSiPoX', 'c': 'ew9yjNSUhn2h6FXlm8UO'}),
    'Bulwark_HelmSnort': dict(set="dec19", cls='swell', label='Bulwark_HelmSnort', secs=1.0, infl=0.5, loop=False,
        prompt='a big snort forced through an iron helm, with a short metallic ring',
        takes={'a': '0X6eIhgEH9zkejZPSYdp', 'b': 'CNYL6e59epB4gchMPxIw', 'c': 'YV4WpEcBdRRm8plzrSHQ'}),
    'Bulwark_FurnaceOut': dict(set="dec19", cls='swell', label='Bulwark_FurnaceOut', secs=3.0, infl=0.5, loop=False,
        prompt='a long furnace breath inside an iron helm going slowly out, the roar dying to embers',
        takes={'a': 'BtXFAHudqXE6B3HmHFhM', 'b': 'Kb0UoUkmulKrjhm1iF7J', 'c': 'j879hWK90XFD7LGAUGJr'}),
    'Bulwark_ShieldBite': dict(set="dec19", cls='hit', label='Bulwark_ShieldBite', secs=0.8, infl=0.5, loop=False,
        prompt='a heavy iron shield rim slammed edge-first into stone, a grinding bite',
        takes={'a': '9hA4mPYbSf0iADC3iQAY', 'b': 'd2VpGvQRQIA0yjndC4Dz', 'c': 'zr4IRxyYtmlMASzGwkte'}),
    'Bulwark_ChainDrag': dict(set="dec19", cls='hit', label='Bulwark_ChainDrag', secs=2.0, infl=0.5, loop=False,
        prompt="a heavy maul's chain dragged once across flagstones, slow iron links",
        takes={'a': 'Gz5sQYUXwkvoAea64ZUf', 'b': 'MjLYx97BFXswWCuQUHIL', 'c': 'f9AhQeqy0Zv0iHhpK4b8'}),
    'Hester_HitBreath': dict(set="dec19", cls='swell', label='Hester_HitBreath', secs=0.6, infl=0.5, loop=False,
        prompt="a woman's sharp, short intake of breath, very close, startled and cold",
        takes={'a': 'CkU14tfbeKuoGsMytlr8', 'b': 'h6tKsIpA9vzADT54gDv2', 'c': 'sRucXIB0uxu3aenGTbH7'}),
    'Hester_HitHiss': dict(set="dec19", cls='swell', label='Hester_HitHiss', secs=1.2, infl=0.5, loop=False,
        prompt="a woman's low hiss under a crackling dark flame, close and angry",
        takes={'a': 'AAxoAOA0bwg8tJGEpz3I', 'b': 'eOWhr2hSJ0xCmDbQXxNT', 'c': 'oyTcmWDMSK75Gtg7sRl7'}),
    'Skarn_Rumble': dict(set="dec19", cls='swell', label='Skarn_Rumble', secs=2.0, infl=0.5, loop=False,
        prompt="a great beast's low throat rumble like distant thunder, no roar",
        takes={'a': 'SYTNM52msDZowyCD572U', 'b': 'YrviqGYi3fOXSbMXaZFP', 'c': 'q5PlOwbN0mBUSxpOi3gY'}),
    'Skarn_RainSteam': dict(set="dec19", cls='swell', label='Skarn_RainSteam', secs=4.0, infl=0.5, loop=False,
        prompt='heavy rain hissing into steam off a hot scaled back, a soft sizzle bed',
        takes={'a': 'EtITgGIGxXrmChwuYVE4', 'b': 'LpgdqRg8R5BUQ0EMjgES', 'c': 'phMugJPePYv7ewmJMifj'}),
    'Skarn_StormFall': dict(set="dec19", cls='swell', label='Skarn_StormFall', secs=5.0, infl=0.5, loop=False,
        prompt='storm wind rising to a howl, then dropping away to nothing, rain thinning out',
        takes={'a': '1F2KSsAiCEqYQfTVvI0s', 'b': 'HiEjLNOzsFWwF45CJpAy', 'c': 'gyI7wo98DqK4cN1LltJH'}),
    # dec19v: boss voice lines (canon BOSS_SHEETS lines; voices designed 19 Dec on eleven_ttv_v4, lines eleven_v4, 3 takes),
    # generated 19 Dec 2026 05:00-05:02 UTC. 'swell' class like the Drust voice set.
    'Voice_Anselm_Intro': dict(set="dec19v", cls='swell', label='Voice_Anselm_Intro: Six.', secs=0, infl=0, loop=False,
        prompt='Six.',
        takes={'a': '3vrjBlK2xNKlBysF108M', 'b': '9dIlC0ejr90mFYvxZXPB', 'c': 'RuExoH9IZEN76sZnhCTz'}),
    'Voice_Anselm_Phase': dict(set="dec19v", cls='swell', label='Voice_Anselm_Phase: Seventh. You crawled back.', secs=0, infl=0, loop=False,
        prompt='Seventh. You crawled back.',
        takes={'a': 'DA3sb6N9MDvqzG3EoJoS', 'b': 'gwT3CJLbdo86WVgAhFw4', 'c': 'qmyixZa2iBCkWL5cwyZD'}),
    'Voice_Anselm_Taunt1': dict(set="dec19v", cls='swell', label='Voice_Anselm_Taunt1: Kneel. The water will hold you.', secs=0, infl=0, loop=False,
        prompt='Kneel. The water will hold you.',
        takes={'a': '3ZztZolG0HbO8pfpVnRf', 'b': 'JZD5hBr5q8j5kgjnsGVz', 'c': 'jYYl6zyMbLVHqTW0ezVr'}),
    'Voice_Anselm_Taunt2': dict(set="dec19v", cls='swell', label='Voice_Anselm_Taunt2: Every vow is kept by someone.', secs=0, infl=0, loop=False,
        prompt='Every vow is kept by someone.',
        takes={'a': 'Q9OskCxsw3cBe1QMf8wF', 'b': 'dpoJTSlICz3UCyP4aQC0', 'c': 'ncdqfJxfN7yfaifvgWay'}),
    'Voice_Anselm_Taunt3': dict(set="dec19v", cls='swell', label='Voice_Anselm_Taunt3: I set the table myself.', secs=0, infl=0, loop=False,
        prompt='I set the table myself.',
        takes={'a': 'WMksHaCM3ppbNa5aMb2A', 'b': 'ZaeT1K7jebAhiqsMxUsi', 'c': 'xhJjW0Wvy7I1DtiV89IK'}),
    'Voice_Anselm_Hit': dict(set="dec19v", cls='swell', label='Voice_Anselm_Hit: No.', secs=0, infl=0, loop=False,
        prompt='No.',
        takes={'a': 'LxU6BXa4Qui9rnIVLUjk', 'b': 'OLZCa75glQt9uIw2Uyfp', 'c': 'Q7m2sNF4C9tR7S0NhAdO'}),
    'Voice_Anselm_Defeat': dict(set="dec19v", cls='swell', label='Voice_Anselm_Defeat: Who will keep them now?', secs=0, infl=0, loop=False,
        prompt='Who will keep them now?',
        takes={'a': 'ZwVEjTayHooA2mZUxGD0', 'b': 'hEEexUjfdt29O67jH0ik', 'c': 'qrQZ04yqxtPGbV5ePGHa'}),
    'Voice_Anselm_Victory': dict(set="dec19v", cls='swell', label='Voice_Anselm_Victory: Rest. I will keep it.', secs=0, infl=0, loop=False,
        prompt='Rest. I will keep it.',
        takes={'a': 'EAYjrkYt9F15lCjqJ7i6', 'b': 'LFLgR17JhAM7YQJEnYeV', 'c': 'sNW1TI7Q4ismkPoxtmHy'}),
    'Voice_Voss_Intro': dict(set="dec19v", cls='swell', label='Voice_Voss_Intro: The gate is kept.', secs=0, infl=0, loop=False,
        prompt='The gate is kept.',
        takes={'a': 'EAc1xmTs4Fu71SBID04n', 'b': 'iZKUzE97TmNF2Vs1uNkm', 'c': 'nWnqAXuyb74vHj2D6eRS'}),
    'Voice_Voss_Oath': dict(set="dec19v", cls='swell', label='Voice_Voss_Oath: The second takes it up.', secs=0, infl=0, loop=False,
        prompt='The second takes it up.',
        takes={'a': '2LRPO2rVMyhRaBVTX9OB', 'b': 'axoMhrng4BsGGa7C6rmc', 'c': 'eminZPnxHRqb24N0aFhE'}),
    'Voice_Voss_Fall': dict(set="dec19v", cls='swell', label='Voice_Voss_Fall: Bulwark. Take it up.', secs=0, infl=0, loop=False,
        prompt='Bulwark. Take it up.',
        takes={'a': 'atuGvqQLZZUs7BoTLNPT', 'b': 'lUB7lUQpu1Wd8OKBKCIz', 'c': 'wg7irokEvPQDkF3iD0Sw'}),
    'Voice_Voss_Taunt1': dict(set="dec19v", cls='swell', label='Voice_Voss_Taunt1: Stand where I can see you.', secs=0, infl=0, loop=False,
        prompt='Stand where I can see you.',
        takes={'a': 'UhkTTGwS7hEjmTlbu3n2', 'b': 'iVZh6BoPtJUjuCtYIOgS', 'c': 'pnJXeslTkcBfqY372GpX'}),
    'Voice_Voss_Taunt2': dict(set="dec19v", cls='swell', label='Voice_Voss_Taunt2: Two posts. One watch.', secs=0, infl=0, loop=False,
        prompt='Two posts. One watch.',
        takes={'a': '81ldV46qK1hn73CGHnnu', 'b': '9Kou4dswmSZdaTSLGuLy', 'c': 'GK307WGUB8OrJEDG6Bbm'}),
    'Voice_Voss_Taunt3': dict(set="dec19v", cls='swell', label='Voice_Voss_Taunt3: Bulwark. Close.', secs=0, infl=0, loop=False,
        prompt='Bulwark. Close.',
        takes={'a': 'W1gAiZpTieRJPIAJPy5G', 'b': 'ut3OBi6dIVT4jyjCQOqO', 'c': 'vXhNo37PlKk1IzEjJN8E'}),
    'Voice_Voss_Hit': dict(set="dec19v", cls='swell', label='Voice_Voss_Hit: Hah. (d-f: Ngh.)', secs=0, infl=0, loop=False,
        prompt='Hah.',
        takes={'a': '7joet7o7AHT5HUO6wqJl', 'b': 'SouULwIe3a60u9LmUhi3', 'c': 'dCOM6wxGNWu0Dmy8GxJr', 'd': 'lEfTubXDOlh3mgdTi7xW', 'e': 'E3hbrdCu5kTNWOLlp6Mk', 'f': '6UueNvpG18KHNFEs2LoH'}),
    'Voice_Voss_Victory': dict(set="dec19v", cls='swell', label='Voice_Voss_Victory: Gate stands.', secs=0, infl=0, loop=False,
        prompt='Gate stands.',
        takes={'a': 'jWZMRHZKmljz4HDXwnRx', 'b': 'kawbtizFMesv3wSLYPkr', 'c': 'ppvirupAxr51JW2bXfHq'}),
    'Voice_Bulwark_Intro': dict(set="dec19v", cls='swell', label='Voice_Bulwark_Intro: The gate is kept.', secs=0, infl=0, loop=False,
        prompt='The gate is kept.',
        takes={'a': '9t7iQYrKDyn5sSvZtgBO', 'b': 'Q1d6adrBoDNYTvKpy5IT', 'c': 'ukrQuW13ABeQL4fbbvBn'}),
    'Voice_Bulwark_Oath': dict(set="dec19v", cls='swell', label='Voice_Bulwark_Oath: Takes it up.', secs=0, infl=0, loop=False,
        prompt='Takes it up.',
        takes={'a': 'JKOiefnaU6HoMs5vTqfh', 'b': 'LkUlbnUsYc8pCIcDVRwL', 'c': 'e46jB2OwDyXZDvHuUTxF'}),
    'Voice_Hester_Intro': dict(set="dec19v", cls='swell', label='Voice_Hester_Intro: You came by no star.', secs=0, infl=0, loop=False,
        prompt='You came by no star.',
        takes={'a': 'FC61E5h9YTtgsy5oGpIY', 'b': 'hWdHQFRy6EUenOHitjlZ', 'c': 'mMC5UnTLMZSloBYrUNQv'}),
    'Voice_Hester_Phase': dict(set="dec19v", cls='swell', label='Voice_Hester_Phase: Still dark.', secs=0, infl=0, loop=False,
        prompt='Still dark.',
        takes={'a': 'F3lkb4Vhzok70tEgb8zr', 'b': 'mHrd3nrNVtpX8xhgcBC9', 'c': 'qXn7UWIKrD9dFCwdOfaO', 'd': 'iaARKqeakoxKSSt5zquP', 'e': 't5VLlUp1vqtS5vI1JKgW', 'f': 'HBusuPNkw17BAugeUm6U'}),
    'Voice_Hester_Taunt1': dict(set="dec19v", cls='swell', label='Voice_Hester_Taunt1: I hear where you will be.', secs=0, infl=0, loop=False,
        prompt='I hear where you will be.',
        takes={'a': 'ENs9jbwJ3zAAeJcTscoW', 'b': 'TxxwkmPpUnuwYqUmyfTR', 'c': 'xur0FO75oAaRhRYWajmV'}),
    'Voice_Hester_Taunt2': dict(set="dec19v", cls='swell', label='Voice_Hester_Taunt2: The dark is not empty.', secs=0, infl=0, loop=False,
        prompt='The dark is not empty.',
        takes={'a': '13Yoonq4LCJlA4qFdyDD', 'b': 'VlKfl9OtdAsaPh8nzBqW', 'c': 'ivk2WZR0C1d0oW9llh9A'}),
    'Voice_Hester_Taunt3': dict(set="dec19v", cls='swell', label='Voice_Hester_Taunt3: Count your steps. I count them.', secs=0, infl=0, loop=False,
        prompt='Count your steps. I count them.',
        takes={'a': '89RA5kpYGSi0EP2XqA6v', 'b': 'DDhmEdmryObosQryyoF5', 'c': 'TCWbyhywcaIoTJwNy7TQ'}),
    'Voice_Hester_Defeat': dict(set="dec19v", cls='swell', label='Voice_Hester_Defeat: There. Do you see them?', secs=0, infl=0, loop=False,
        prompt='There. Do you see them?',
        takes={'a': 'Ax0Y6iTAGsi9kmkvuWmM', 'b': 'dsZjZty3FAjEx4e8fFuv', 'c': 'qNI7u0Mbgk9p7dzqY9yk'}),
    'Voice_Hester_Victory': dict(set="dec19v", cls='swell', label='Voice_Hester_Victory: Another the sky forgot.', secs=0, infl=0, loop=False,
        prompt='Another the sky forgot.',
        takes={'a': 'BZNvufMAwlNg7j8mHV2n', 'b': 'QvTwz8agRd8YIUqcJ8nr', 'c': 'Z9pGJg8Tv8EhxEyDoPCo'}),
    'Voice_Cairn_Intro': dict(set="dec19v", cls='swell', label='Voice_Cairn_Intro: The bowls are set.', secs=0, infl=0, loop=False,
        prompt='The bowls are set.',
        takes={'a': '93TYzKcCiUNRJPprljNv', 'b': 'HHK5xu08JOkdOvgs7vvi', 'c': 'j42W9Vknjke3L4vGZSul'}),
    'Voice_Cairn_Kneel': dict(set="dec19v", cls='swell', label='Voice_Cairn_Kneel: Sit. Yes.', secs=0, infl=0, loop=False,
        prompt='Sit. Yes.',
        takes={'a': 'NdAs6lA28TPycWPnbktz', 'b': 'P8gY1t9Ba7yYuvdWMdMG', 'c': 'znD7LLprNLNaFCgQTqnM'}),
    'Voice_Cairn_Taunt1': dict(set="dec19v", cls='swell', label='Voice_Cairn_Taunt1: Someone is late to table.', secs=0, infl=0, loop=False,
        prompt='Someone is late to table.',
        takes={'a': 'FbymXLLTxkuV9IuXbWOw', 'b': 'KRKh7fVQaj9om6MCbtdQ', 'c': 'vRySwhrzC3cLu8UGndq9'}),
    'Voice_Cairn_Taunt2': dict(set="dec19v", cls='swell', label='Voice_Cairn_Taunt2: Quiet. The others sleep.', secs=0, infl=0, loop=False,
        prompt='Quiet. The others sleep.',
        takes={'a': '3WgjrJVpUG62TcJNWJ6c', 'b': 'KucHyyzNCvimTVLMCdTd', 'c': 'RQRsfNHkNLP4f9TWKSZg'}),
    'Voice_Cairn_Taunt3': dict(set="dec19v", cls='swell', label='Voice_Cairn_Taunt3: Eat.', secs=0, infl=0, loop=False,
        prompt='Eat.',
        takes={'a': '1ZZvW788mBYU45IykDBK', 'b': 'SQDT1E1tAFhDNX50UaV1', 'c': 'kvJnJTJ6XMYzuu3FmcCE'}),
    'Voice_Cairn_Victory': dict(set="dec19v", cls='swell', label='Voice_Cairn_Victory: Sleep, then.', secs=0, infl=0, loop=False,
        prompt='Sleep, then.',
        takes={'a': 'Tx8Wy7itGAKAcPPB21sV', 'b': 'YsQUFHk3Uay2XqPsRnIY', 'c': 'brJhz0QLqDFjqITvGXqv'}),
    # dec19hit: retakes of the live dec17 hits whose peak lands 60-264 ms in (creator, 19 Dec), generated 19 Dec 05:12 UTC,
    # eleven_text_to_sound_v3, prompt_influence 0.7; the dec17 prompt led by an instant-attack clause.
    'Hit_Jian': dict(set="dec19hit", cls="hit", label='Hit_Jian', secs=0.6, infl=0.7, loop=False,
        prompt='Instant impact, loudest in the very first instant with no build-up or lead-in: a thin straight sword slicing cloth and skin, a fast clean hiss and a light flesh tick. Close and short. No voice, no music.',
        takes={'a': 'vlx5ZzeK0ZiQlXqY1ZdQ', 'b': 'y5JmNvd0yt1UCAHOLbjh', 'c': '3JS4GMiilG9Q4g3VgKHX'}),
    'Hit_Jian_Heavy': dict(set="dec19hit", cls="hit", label='Hit_Jian_Heavy', secs=0.9, infl=0.7, loop=False,
        prompt='Instant impact, loudest in the very first instant with no build-up or lead-in: a straight sword thrust punching through padded armour, a sharp pierce and a soft wet stop. Close and short. No voice, no music.',
        takes={'a': '5hlL0XfFF362nQF1sFxn', 'b': 'USySDoG0sKy34VjZgeQC', 'c': 'gze7DwF00nBGMlxKpvwE'}),
    'Hit_Dao': dict(set="dec19hit", cls="hit", label='Hit_Dao', secs=0.6, infl=0.7, loop=False,
        prompt='Instant impact, loudest in the very first instant with no build-up or lead-in: a curved saber cutting across a body, a broad slash with a wet cloth rip. Close and short. No voice, no music.',
        takes={'a': '2CHNTTnxH7xFSEW9s8zX', 'b': 'VAV4iPsH4p0U9Q9q0kXn', 'c': 'uYmRisBCfwxLKsTrDbKI'}),
    'Hit_Guandao': dict(set="dec19hit", cls="hit", label='Hit_Guandao', secs=0.6, infl=0.7, loop=False,
        prompt='Instant impact, loudest in the very first instant with no build-up or lead-in: a long glaive blade sweeping into a body, a wide cut with a wooden haft thrum. Close and short. No voice, no music.',
        takes={'a': 'FSOf89cT6beJCipdFeHL', 'b': 'SGvWqC69meb2bFDctdtS', 'c': 'IQefzBRRLqOWf9c593yC'}),
    'Hit_Odachi': dict(set="dec19hit", cls="hit", label='Hit_Odachi', secs=0.6, infl=0.7, loop=False,
        prompt='Instant impact, loudest in the very first instant with no build-up or lead-in: a very long blade drawn through a body, a long tearing cut, smooth and heavy. Close and short. No voice, no music.',
        takes={'a': 'qC4WSrkP7piI51nBeLL6', 'b': 'umAA31fnUVRO1TFka6Pm', 'c': 'k9qbnzyYj7x6Gl04w9vZ'}),
    'Hit_TwinDaggers': dict(set="dec19hit", cls="hit", label='Hit_TwinDaggers', secs=0.6, infl=0.7, loop=False,
        prompt='Instant impact, loudest in the very first instant with no build-up or lead-in: two short blades stabbing in quick succession, two small sharp punctures. Close and short. No voice, no music.',
        takes={'a': 'Hvs6XelXBntbXt0niyRw', 'b': 'KdAWX036EhIgwCzOUIJv', 'c': 'byPPWhbREpRmHqcjcRXu'}),
    'Hit_TwinDaggers_Heavy': dict(set="dec19hit", cls="hit", label='Hit_TwinDaggers_Heavy', secs=0.9, infl=0.7, loop=False,
        prompt='Instant impact, loudest in the very first instant with no build-up or lead-in: both daggers driven in together, a doubled stab and a short twist of cloth. Close and short. No voice, no music.',
        takes={'a': 'QDHNUU4RDI3TcRLhvzT8', 'b': 'Q0Nr48i5Umbt6CjLCiyP', 'c': 'S4v84nfCcCzwQgg3gwhV'}),
    'Hit_ChainScythe': dict(set="dec19hit", cls="hit", label='Hit_ChainScythe', secs=0.6, infl=0.7, loop=False,
        prompt='Instant impact, loudest in the very first instant with no build-up or lead-in: a sickle hooking into a body with a chain rattle trailing behind. Close and short. No voice, no music.',
        takes={'a': 'Wz9HPT9Z75gJXgDA4MRI', 'b': 'O4Zp1bEHawO4CkaEfISa', 'c': '7Nb93AVm4pyyNTnogx8Z'}),
    'Hit_ChainScythe_Heavy': dict(set="dec19hit", cls="hit", label='Hit_ChainScythe_Heavy', secs=0.9, infl=0.7, loop=False,
        prompt='Instant impact, loudest in the very first instant with no build-up or lead-in: a weighted chain wrapping and the sickle biting deep, rattle into a heavy chop. Close and short. No voice, no music.',
        takes={'a': 'QH3G6reHG9fjy5hUFebO', 'b': 'HmSmqBtRNAw5unhIS7kE', 'c': 'YaYY6AjLOwWKFxdsAZQr'}),
    'Hit_Catalyst': dict(set="dec19hit", cls="hit", label='Hit_Catalyst', secs=0.6, infl=0.7, loop=False,
        prompt='Instant impact, loudest in the very first instant with no build-up or lead-in: a wooden spell staff striking a body, a solid wood knock with a faint jade hum. Close and short. No voice, no music.',
        takes={'a': 'rV4Bmil8L6IZUZDKNx3n', 'b': 'FZL1sBcyAf4vSsVaqLl9', 'c': 'blMXBx5NRt2NU4KA4fzG'}),
    'Hit_PrayerOfTheDefiled': dict(set="dec19hit", cls="hit", label='Hit_PrayerOfTheDefiled', secs=0.6, infl=0.7, loop=False,
        prompt='Instant impact, loudest in the very first instant with no build-up or lead-in: a bronze censer swung on its chain into a body, a dull bronze bonk and ash puff. Close and short. No voice, no music.',
        takes={'a': '8ivYuUs7HJ88FjZkJUa8', 'b': 'J2mMsz8ayLJChyhDnU8n', 'c': 'TBjdbCHDGnEvgjYaKS6C'}),
    'Hit_CalamityBoneCleaver_Heavy': dict(set="dec19hit", cls="hit", label='Hit_CalamityBoneCleaver_Heavy', secs=0.9, infl=0.7, loop=False,
        prompt='Instant impact, loudest in the very first instant with no build-up or lead-in: a great cleaver splitting through bone, a crunching crack and a heavy stop. Close and short. No voice, no music.',
        takes={'a': 'g5OxzuOA3ObNwtvePVUe', 'b': 'Zt61ElTmO9P56nLHlKcA', 'c': 'SQFMTybGkpMXomWOMhGG'}),
    'Hit_Unarmed_Heavy': dict(set="dec19hit", cls="hit", label='Hit_Unarmed_Heavy', secs=0.9, infl=0.7, loop=False,
        prompt='Instant impact, loudest in the very first instant with no build-up or lead-in: a palm strike driving into a chest, deep cloth thud with a short exhale of air from the body. Close and short. No voice, no music.',
        takes={'a': '8DrFkLY9XpPW3NUvB3St', 'b': 'XsGRVy5yOt3MYV5YqW0B', 'c': 'QINWYHJyVIkIHruogPMX'}),
}
# Same names as the 10 Dec wublink takes, so they replace them only when this set runs
DEC19WU = {
    # dec19wu: Hester's blink regenerated 19 Dec (Wu chat 7915fa1b, orchestrator's go), 3 takes each, flow RTnDntd0q830iTCUX94B
    "WuTeleportGather": dict(set="dec19wu", cls="tele", label="WuTeleportGather", secs=0.8, infl=0.6, loop=False,
        prompt='Soft magical gather before a sorceress teleports: a quiet rising shimmer of starlight hum, airy and volumetric, with a thin hiss of silk being pulled taut. Builds gently in volume, no impact, no whoosh hit, no music, dry, close.',
        takes={"a": "WoFARw9Gw0ESelYRIiA5", "b": "XFW1i5no0SV0coS8HMN7", "c": "Ak1kkFlU8fi1522Ze9ze"}),
    "WuVanish": dict(set="dec19wu", cls="hit", label="WuVanish", secs=0.5, infl=0.6, loop=False,
        prompt='A figure vanishes into the void: a short sharp inhale of air sucked into a vacuum that cuts off cleanly, like a candle flame snuffed, with a faint dry lacquer tick at the end. Soft, dark, not cartoonish, no music, close.',
        takes={"a": "9wRS4WSW25mCeTrQuWJC", "b": "MVP6ZQMqNnLG5l121AHi", "c": "w5BI8pvBvrjl8K4uN0X4"}),
    "WuArrive": dict(set="dec19wu", cls="hit", label="WuArrive", secs=0.6, infl=0.6, loop=False,
        prompt='A sorceress reappears out of thin air: an immediate low soft thump of displaced air pushing outward, a brief starlight shimmer, then silk robes settling. Clear and readable, volumetric, not cartoonish, no music, close.',
        takes={"a": "dh5jvaxKEGFiCeByxdlX", "b": "pbdFQ9Iu5L2vRVwYXKAO", "c": "3alg2A8ZOS8iMFCbFP6A"}),
    "WuTeleportGather_P2": dict(set="dec19wu", cls="tele", label="WuTeleportGather_P2", secs=0.8, infl=0.6, loop=False,
        prompt='Dark crimson magical gather before a demon sorceress teleports: a low rising ominous hum with small ember crackles and a strained hiss of silk pulled taut. Harsh, building, no impact, no music, dry, close.',
        takes={"a": "R7yrHokte1WlIKdhIod7", "b": "gD7sICHMH8416wHCGQUD", "c": "Twe9qle26oUEyM7A09lF"}),
    "WuVanish_P2": dict(set="dec19wu", cls="hit", label="WuVanish_P2", secs=0.5, infl=0.6, loop=False,
        prompt='A demonic figure vanishes into the void: a short harsh inhale sucked into vacuum with a wet torn ripping edge, cutting off abruptly. Dark, visceral but restrained, not cartoonish, no music, close.',
        takes={"a": "YeX9R6m6KAS3K5h2Chow", "b": "gr3c6kMsGgiok5q7Wx8L", "c": "E0WPKPBgdPCEymZoX0zx"}),
    "WuArrive_P2": dict(set="dec19wu", cls="hit", label="WuArrive_P2", secs=0.7, infl=0.6, loop=False,
        prompt='A demonic sorceress reappears out of thin air: an immediate heavy low thump of air pushed outward, then a short burning hiss like embers on silk. Dark, weighty, volumetric, not cartoonish, no music, close.',
        takes={"a": "hQLZtDg82kFexYiujZSx", "b": "ru3EH2q219PKzvnXe2c0", "c": "pgdlLpdyB2ijiV7rdPJL"}),
}
if args.set == "dec19wu":
    SOUNDS.update(DEC19WU)
# Drust's attack sounds and phase-2 hit hiss, 19 Dec (orchestrator's job), 3 takes each, flow RTnDntd0q830iTCUX94B
DEC19DRUST = {
    "Drust_MeteorPounce": dict(set="dec19drust", cls="hit", label="Drust_MeteorPounce", secs=1.3, infl=0.65, loop=False,
        prompt='A huge four-legged beast lands from a leap onto thick ice: an immediate deep heavy padded thud of massive paws at the very start, the ice cracking under it, then a burst of frost and shattering crystal shards, with a low wet growl underneath. Weighty, close, no music, no voice.',
        takes={"a": "Q9EwPqPFgMQo9VS3D3aA", "b": "kli3Qaaq588uxKRux256", "c": "AZGglhUDA1s78Trgvkwn"}),
    "Drust_FeralClaws": dict(set="dec19drust", cls="hit", label="Drust_FeralClaws", secs=0.9, infl=0.65, loop=False,
        prompt='Two fast heavy claw rakes by a giant beast with crystal claws, one right after the other: sharp swipes through the air that scrape and gouge across ice, with a glassy crystal ring on each rake. Starts immediately, close, weighty, no music, no voice.',
        takes={"a": "l8aHuow16Vj72jPTORBK", "b": "UfbcBuwxJgyyj3XkXWrl", "c": "CVjWcwZUTdpm1mV54Hym"}),
    "Drust_RidgeMaw": dict(set="dec19drust", cls="hit", label="Drust_RidgeMaw", secs=1.0, infl=0.65, loop=False,
        prompt='A massive beast lunges and bites: a low wet snarl and huge jaws snapping shut hard near the start, with a hard crystal clack of fangs and wet saliva, then a short throaty rumble. Low, wet, heavy, close, no music, no words.',
        takes={"a": "daPL7XcERDDss24r9cLd", "b": "WCb3Mls8shrCSnQlmEaD", "c": "zLWTyHWKMhp8i5CJe2B1"}),
    "Drust_HitHissP2": dict(set="dec19drust", cls="hit", label="Drust_HitHissP2", secs=0.7, infl=0.65, loop=False,
        prompt='A huge wounded beast hisses in pain when struck: a short low wet hiss through bared teeth, starting immediately, with brittle crystal crackling and splintering over it, like ice growing across its hide. Low and wet, not a cat, no music, no words.',
        takes={"a": "9S2jeyahYvpmBPzig5yW", "b": "Ddi8x0oAn7QFyaQFitR6", "c": "59kreM5pDoJZK3rqxuZO"}),
    # Titan's clip timings (19 Dec): FeralClaws is one rake, impact 0.90 s of 1.80 s; the takes above have two
    "Drust_FeralClawsOne": dict(set="dec19drust", cls="hit", label="Drust_FeralClawsOne", secs=0.7, infl=0.65, loop=False,
        prompt='One single heavy sweeping claw rake by a giant beast with crystal claws, hitting at the very start: a fast swipe that gouges and scrapes across ice with a glassy crystal ring, then a short fading scrape. Only one strike, weighty, close, no music, no voice.',
        takes={"a": "5VFQcApjreqg9DWXIFR9", "b": "C7N053SBjECDIflOcRn6", "c": "S4yICmnsANah5Q7AG06M"}),
}
if args.set == "dec19drust":
    SOUNDS.update(DEC19DRUST)
# styl-vfx bloodline look "Ashpalm" (common tier): the cast and the idle, played at the hand through SpatialAudio.at
ASHPALM20 = {
    "Bloodline_Ashpalm_Crackle": dict(set="ashpalm20", cls="hit", label="Bloodline_Ashpalm_Crackle (cast, 1.2-1.8 s)", secs=1.6, infl=0.65, loop=False,
        prompt="A small dry ember crackle released from a person's open hands, close and intimate: it opens with a soft short breath of warm air and a quick dry crackle as a fan of cinders leaves the palms, then fine tiny crackles and pops that thin out and fade as the sparks drift upward. Small, close, dry, delicate. Not a fire whoosh, not a roar, no magic shimmer, no tonal ringing, no music, no voice.",
        takes={"a": "sQaz6ZomnADTIqzXWuDA", "b": "nIMJ6z27MjufyDddpKCA", "c": "N6V2f8JG99f1buLhxLke"}),
    "Bloodline_Ashpalm_Smoulder": dict(set="ashpalm20", cls="bed", label="Bloodline_Ashpalm_Smoulder (idle loop, 4-6 s, very low)", secs=5.0, infl=0.6, loop=True,
        prompt="A very quiet, steady smoulder from glowing embers held in a person's hands: a soft low warm bed of smouldering heat with faint, sparse, irregular tiny ember ticks and pops scattered at random, never in a steady rhythm. Even level throughout, seamless loop. Close and gentle. No flames roaring, no whoosh, no wind, no tone, no music, no voice.",
        takes={"a": "LrHXbZAY0sbeFbY1wxpu", "b": "7q0DjVdjpDF7SORYc7A7", "c": "zzgZdI4JB1PS15vjyhwA"}),
}
if args.set == "ashpalm20":
    SOUNDS.update(ASHPALM20)
# agy 20 Dec: every first smoulder take rumbled, swelled or sizzled; this redo asks for sparse ticks over near-silence
ASHPALM20R = {
    "Bloodline_Ashpalm_SmoulderR": dict(set="ashpalm20r", cls="bed", label="Bloodline_Ashpalm_Smoulder redo (idle loop, very low)", secs=6.0, infl=0.7, loop=True,
        prompt="Near-silent dying embers in a still room: a faint, soft, dry warmth with no wind and no hiss, and only a few tiny sparse ember ticks and pops at uneven, random moments, several quiet gaps between them. Very gentle and close, constant level from start to end, seamless loop. No rumble, no low drone, no sizzle, no frying, no crackling fire, no whoosh, no tone, no music.",
        takes={"a": "Jo4RPPM38jzqOw89CGoJ", "b": "COhOfqbvfi66nHTf1qIF", "c": "mr2ymg2LLwAmZJUOGTRw"}),
}
if args.set == "ashpalm20r":
    SOUNDS.update(ASHPALM20R)
# Expansion court gate veil (432777be, WorldService.buildGate court branch): replaces the shared Wind stand-in on CourtVeilWind
COURTVEIL20 = {
    "CourtVeil_Hush": dict(set="courtveil20", cls="bed", label="CourtVeil_Hush (court gate veil loop, quiet)", secs=8.0, infl=0.6, loop=True,
        prompt="Standing right beside a still curtain of grey mist in an old stone courtyard: a soft, close, airy hush, like a held breath of cool air moving through fine fog, with a very faint, low, steady held tone underneath, almost felt rather than heard. Calm, even and constant from start to end, seamless loop. No gusts, no whistling, no howling wind, no rumble, no voices, no music, no rhythm.",
        takes={"a": "RV837e8bdDWDjPxRmHdT", "b": "CpgPvWAe0WsKwI6F269A", "c": "zLWjYzorClfi8W3QviIq"}),
}
if args.set == "courtveil20":
    SOUNDS.update(COURTVEIL20)
SOUNDS = {k: s for k, s in SOUNDS.items() if s.get("set", "combat") == args.set}
RULES = {"swell": (-24.0, -6.0, "I"), "hit": (-18.0, -3.0, "I"), "tele": (-18.0, -3.0, "I"), "steps": (-24.0, -3.0, "M"), "bed": (-28.0, -6.0, "I")}
MAX_GR = 3.0  # dB the limiter may take off the peaks
XF = 1.0      # s, loop crossfade
GAP = 0.25    # s of silence between steps on a sheet
HP_ONESHOT = (30.0, 2)  # Hz, Butterworth order: clears infrasonic rumble that eats headroom (boss slams carry 16-33 % under 30 Hz)
HP_STEPS = (80.0, 4)    # the snow takes carry about 70 % of their energy under 30 Hz
BANDS = [("sub", 0, 60), ("low", 60, 250), ("lowmid", 250, 1000), ("mid", 1000, 4000), ("high", 4000, 10000), ("air", 10000, 1e9)]
ROWS, TAKES = [], {}


def db(v):
    return 20 * np.log10(max(float(v), 1e-12))


def lin(d):
    return 10 ** (d / 20)


def rnd(v, n=1):
    return None if v is None or not np.isfinite(v) else round(float(v), n)


def sha256(path):
    with open(path, "rb") as f:
        return hashlib.sha256(f.read()).hexdigest()


def load(path):
    return sf.read(path, always_2d=True, dtype="float64")


_meters = {}


def meter(sr):
    if sr not in _meters:
        _meters[sr] = pn.Meter(sr)
    return _meters[sr]


def pad_block(x, sr):
    n = int(0.4 * sr) + 1
    if len(x) >= n:
        return x, False
    return np.vstack([x, np.zeros((n - len(x), x.shape[1]))]), True


def lufs_i(x, sr):
    y, padded = pad_block(x, sr)
    return float(meter(sr).integrated_loudness(y)), padded


def kweight(x, sr):
    y = x.copy()
    for stage in meter(sr)._filters.values():  # pyloudnorm 0.2.0 keeps its two K-weighting stages here
        for c in range(y.shape[1]):
            y[:, c] = stage.apply_filter(y[:, c])
    return y


def mmax(x, sr, hop=0.01):
    """Highest momentary loudness: 400 ms window, 10 ms hop, BS.1770 channel weights of 1.0."""
    y = kweight(pad_block(x, sr)[0], sr)
    w = int(0.4 * sr)
    c = np.concatenate([[0.0], np.cumsum((y ** 2).sum(axis=1))])
    s = np.arange(0, len(y) - w + 1, max(1, int(hop * sr)))
    return float(-0.691 + 10 * np.log10(max(((c[s + w] - c[s]) / w).max(), 1e-20)))


def tpeak(x):
    return db(np.abs(resample_poly(x, 4, 1, axis=0)).max())


def env_db(m, sr, win, mode="constant"):
    e = uniform_filter1d(m ** 2, size=max(1, int(win * sr)), mode=mode)
    return 10 * np.log10(np.maximum(e, 1e-24))


def fade(y, n_in, n_out):
    y = y.copy()
    if n_in > 0:
        y[:n_in] *= (0.5 - 0.5 * np.cos(np.linspace(0, np.pi, n_in)))[:, None]
    if n_out > 0:
        y[-n_out:] *= (0.5 + 0.5 * np.cos(np.linspace(0, np.pi, n_out)))[:, None]
    return y


def trim(x, sr):
    """Cut a one-shot to its sound: from 5 ms before the onset (the first point within 40 dB of the envelope peak) to 10 ms
    after the 20 ms envelope last meets -60 dB. When the tail sits on a flat noise floor, the cut moves up to floor + 6 dB.
    1-2 ms fade in over the pre-roll. Fade out: up to 60 ms, or up to 400 ms (30 % of the clip) when the sound is still
    ringing where the generator's clip ends."""
    m = x.mean(axis=1)
    e = env_db(m, sr, 0.002)
    on = int(np.argmax(e >= e.max() - 40))
    et = env_db(m, sr, 0.020)
    et = et - et.max()
    tail = et[int(0.7 * len(et)):]
    floor = float(np.percentile(tail, 10)) if len(tail) else -120.0
    flat = bool(len(tail)) and float(np.percentile(tail, 90) - np.percentile(tail, 10)) < 6.0
    thr = max(-60.0, floor + 6.0) if flat else -60.0
    above = np.where(et >= thr)[0]
    end = int(above[-1]) if len(above) else len(m) - 1
    a = max(0, on - int(0.005 * sr))
    b = min(len(m), max(end + int(0.010 * sr), a + int(0.05 * sr)))
    runs_out = b >= len(m) - int(0.020 * sr)
    n_in = max(int(0.001 * sr), min(int(0.002 * sr), on - a))  # at least 1 ms: some takes start at full level
    n_out = min(int(0.40 * sr), (b - a) * 3 // 10) if runs_out else min(int(0.060 * sr), max(1, (b - a) // 4))
    return fade(x[a:b], n_in, n_out), {"onset_ms": round(1000 * on / sr, 1), "cut_ms": [round(1000 * a / sr, 1), round(1000 * b / sr, 1)],
                                       "tail_floor_db": round(floor, 1), "tail_flat": flat, "tail_cut_db": round(thr, 1),
                                       "runs_to_clip_end": runs_out, "fade_out_ms": round(1000 * n_out / sr)}


def attacks(m, sr, rise_db=9.0, within_db=18.0, gap_ms=80):
    """Distinct attacks: 1 ms frames of a 5 ms RMS envelope that rise rise_db over the quietest of the previous 30 ms and sit
    within within_db of the loudest frame. Attacks closer than gap_ms merge. Returns times in ms."""
    hop = max(1, int(0.001 * sr))
    e = env_db(m, sr, 0.005)[::hop]
    rise = np.array([e[i] - e[max(0, i - 30):i + 1].min() for i in range(len(e))])
    peaks, _ = find_peaks(rise, height=rise_db, distance=gap_ms)
    return [int(round(p * hop * 1000 / sr)) for p in peaks if e[p] >= e.max() - within_db]


def spectrum(m, sr):
    f, p = welch(m, sr, nperseg=min(4096, len(m)))
    tot = p.sum() + 1e-30
    return float((f * p).sum() / tot), {n: float(p[(f >= lo) & (f < hi)].sum() / tot) for n, lo, hi in BANDS}


def stereo_stats(x):
    if x.shape[1] < 2:
        return 1.0, 0.0
    left, right = x[:, 0], x[:, 1]
    corr = float(np.corrcoef(left, right)[0, 1]) if left.std() > 0 and right.std() > 0 else 1.0
    mono = 0.5 * (left + right)
    both = 0.5 * ((left ** 2).mean() + (right ** 2).mean())
    return corr, float(10 * np.log10(max((mono ** 2).mean(), 1e-30) / max(both, 1e-30)))


def highpass(x, sr, hz, order):
    sos = butter(order, hz, "highpass", fs=sr, output="sos")
    return np.stack([sosfilt(sos, x[:, c]) for c in range(x.shape[1])], axis=1)


def to_mono(x):
    """(L+R)/2, unless the sum cancels more than 1.5 dB of the channels' energy; then the louder channel alone."""
    if x.shape[1] < 2:
        return x, "mono"
    if stereo_stats(x)[1] >= -1.5:
        return x.mean(axis=1, keepdims=True), "sum"
    c = int(np.argmax((x ** 2).mean(axis=0)))
    return x[:, c:c + 1], "left" if c == 0 else "right"


def limit(x, sr, ceiling_db):
    """Look-ahead peak limiter (5 ms look-ahead, 60 ms release), as in normalise.py. Returns the output and the most gain taken."""
    need = np.minimum(1.0, lin(ceiling_db) / np.maximum(np.abs(x).max(axis=1), 1e-12))
    la = max(1, int(0.005 * sr))
    g = uniform_filter1d(minimum_filter1d(need, size=2 * la + 1, mode="nearest"), size=la, mode="nearest")
    k = 1 - np.exp(-1.0 / max(1, int(0.060 * sr)))
    for i in range(1, len(g)):
        if g[i] > g[i - 1]:
            g[i] = g[i - 1] + (g[i] - g[i - 1]) * k
    g = np.minimum(g, need)
    return x * g[:, None], -db(g.min())


def level(x, sr, cls, target=None):
    """Gain to the class target (or the one given), with at most MAX_GR dB of peak limiting. When the peaks would need
    more, the gain stops short and the shortfall is reported; loudness is never won back by limiting harder."""
    t, ceiling, mode = RULES[cls]
    target = t if target is None else target
    meas = (lambda v: lufs_i(v, sr)[0]) if mode == "I" else (lambda v: mmax(v, sr))
    tp0 = tpeak(x)
    g = min(target - meas(x), ceiling + MAX_GR - tp0)
    y, gr = x * lin(g), 0.0
    if tp0 + g > ceiling:
        ceil_s = ceiling
        for _ in range(12):
            y, gr = limit(x * lin(g), sr, ceil_s)
            if tpeak(y) <= ceiling:
                break
            ceil_s -= 0.2  # inter-sample overs: tighten the sample ceiling
    return y, {"gain_db": g, "limiter_db": gr, "shortfall_lu": max(0.0, target - meas(y))}


def write_ogg(path, y, sr):
    """Gapless Ogg Vorbis, written in 16384-frame blocks: libsndfile 1.2.2's Vorbis writer overflows the stack when one
    call carries about 18 s of stereo (Windows fatal exception, no Python traceback)."""
    data = np.clip(y, -1.0, 1.0).astype(np.float32)
    try:
        f = sf.SoundFile(path, "w", sr, data.shape[1], format="OGG", subtype="VORBIS", compression_level=0.3)
    except (TypeError, RuntimeError):
        f = sf.SoundFile(path, "w", sr, data.shape[1], format="OGG", subtype="VORBIS")
    with f:
        for i in range(0, len(data), 16384):
            f.write(data[i:i + 16384])


def encode(path, y, sr, ceiling):
    """Write, decode back, and pull the level down if the codec pushed the true peak over the ceiling."""
    for _ in range(4):
        write_ogg(path, y, sr)
        back, bs = load(path)
        tp = tpeak(back)
        if tp <= ceiling + 0.05:
            break
        y = y * lin(ceiling - tp - 0.05)
    return back, bs, len(back) == len(y), y


def raw_stats(x, sr):
    corr, loss = stereo_stats(x)
    return {"seconds": len(x) / sr, "channels": x.shape[1], "sr": sr, "lufs_i": lufs_i(x, sr)[0], "mmax": mmax(x, sr),
            "tp": tpeak(x), "dc": float(np.abs(x.mean(axis=0)).max()), "clipped": int((np.abs(x) >= 0.999).sum()),
            "lr_corr": corr, "mono_loss_db": loss}


def phone(x, sr):
    """Phone-speaker simulation: 4th-order 300 Hz high-pass, then 4th-order 8 kHz low-pass."""
    sos = butter(4, 8000.0, "lowpass", fs=sr, output="sos")
    y = highpass(x, sr, 300.0, 4)
    return np.stack([sosfilt(sos, y[:, c]) for c in range(y.shape[1])], axis=1)


def out_stats(back, bs):
    """lufs_small: integrated loudness after a 4th-order 300 Hz high-pass, a rough stand-in for phone and laptop speakers."""
    li, padded = lufs_i(back, bs)
    return {"seconds": len(back) / bs, "channels": back.shape[1], "lufs_i": li, "lufs_padded": padded, "mmax": mmax(back, bs), "tp": tpeak(back),
            "lufs_small": lufs_i(highpass(back, bs, 300.0, 4), bs)[0], "lufs_phone": lufs_i(phone(back, bs), bs)[0]}


def record(sound, take, kind, name, srcs, raw, out, lv, **extra):
    s = SOUNDS[sound]
    row = {"file": name, "sound": sound, "take": take, "kind": kind, "class": s["cls"], "label": s["label"],
           "generation_id": " ".join(s["takes"][t] for t in take if t in s["takes"]),
           "source": " ".join(os.path.basename(p) for p in srcs), "source_sha256": " ".join(sha256(p) for p in srcs),
           "raw": raw, "out": out, "level": lv}
    row.update(extra)
    row["sha256"] = sha256(os.path.join(OUT, name))
    ROWS.append(row)
    return row


def one_shot(sound, take):
    cls = SOUNDS[sound]["cls"]
    src = os.path.join(RAW, f"{sound}_{take}.mp3")
    x, sr = load(src)
    raw = raw_stats(x, sr)
    if raw["dc"] > 0.002:
        x = x - x.mean(axis=0)
    mono, how = to_mono(highpass(x, sr, *HP_ONESHOT))
    y, cut = trim(mono, sr)
    hits = attacks(y[:, 0], sr)
    cen, bands = spectrum(y[:, 0], sr)
    y, lv = level(y, sr, cls)
    name = f"{sound}_{take}.ogg"
    back, bs, gapless, _ = encode(os.path.join(OUT, name), y, sr, RULES[cls][1])
    record(sound, take, "oneshot", name, [src], raw, out_stats(back, bs), lv, downmix=how, cut=cut, attacks=hits, centroid=cen,
           bands=bands, gapless=gapless)


def step_segments(m, sr):
    """Footsteps in a high-passed mono take: peaks of a 20 ms RMS envelope (5 ms hop) with 10 dB prominence, 0.3 s apart.
    Each step runs from the quietest point before its peak to the quietest point before the next peak (the last one to the
    quietest point within 0.5 s). An edge step with under 12 dB of quiet between it and the clip edge is marked partial."""
    hop = max(1, int(0.005 * sr))
    e = env_db(m, sr, 0.020, mode="nearest")[::hop]  # "nearest", so a step cut off by the clip edge does not look like it decays
    peaks, _ = find_peaks(e, prominence=10.0, distance=max(1, int(0.3 * sr / hop)))
    out = []
    for i, p in enumerate(peaks):
        lo = peaks[i - 1] if i else max(0, p - int(0.35 * sr / hop))
        a = lo + int(np.argmin(e[lo:p + 1]))
        hi = peaks[i + 1] if i + 1 < len(peaks) else min(len(e) - 1, p + int(0.5 * sr / hop))
        b = p + int(np.argmin(e[p:hi + 1]))
        partial = (i == 0 and e[p] - e[a] < 12) or (i + 1 == len(peaks) and e[p] - e[b] < 12)
        out.append((a * hop, min(len(m), max(b, p + 1) * hop), p * hop, bool(partial)))
    return out


def footstep_steps(sound, take):
    src = os.path.join(RAW, f"{sound}_{take}.mp3")
    x, sr = load(src)
    raw = raw_stats(x, sr)
    m = highpass(x - x.mean(axis=0), sr, *HP_STEPS).mean(axis=1)
    segs = step_segments(m, sr)
    steps = []
    for a, b, p, partial in segs:
        seg, cut = trim(m[a:b, None], sr)
        cen, bands = spectrum(seg[:, 0], sr)
        steps.append({"at_ms": round(1000 * a / sr), "peak_ms": round(1000 * p / sr), "partial": partial, "seg": seg, "cut": cut,
                      "mmax": mmax(seg, sr), "tp": tpeak(seg), "centroid": cen, "bands": bands, "attacks": attacks(seg[:, 0], sr),
                      "seconds": len(seg) / sr})
    full = [t for t in steps if not t["partial"]] or steps
    med_m = float(np.median([t["mmax"] for t in full])) if full else 0.0
    med_c = float(np.median([t["centroid"] for t in full])) if full else 1.0
    for t in steps:
        why = ["cut off by the clip edge"] if t["partial"] else []
        if abs(t["mmax"] - med_m) > 6:
            why.append("level %+.1f dB from the take median" % (t["mmax"] - med_m))
        if abs(t["centroid"] / med_c - 1) > 0.5:
            why.append("centroid %.0f Hz against a median of %.0f Hz" % (t["centroid"], med_c))
        if t["seconds"] < 0.15:
            why.append("shorter than 150 ms")
        t["keep"], t["why"] = not why, "; ".join(why)
    return {"sound": sound, "take": take, "src": src, "sr": sr, "raw": raw, "segs": segs, "steps": steps}


def step_level(takes):
    """One level for every footstep set, by gain alone: the loudest that every kept step of every surface reaches with its
    peaks under the ceiling. Limiting a heel click lowers its loudness as well as its peak, so a limited step would fall out
    of line, and a surface change would jump in level if each set had its own."""
    target, ceiling, _ = RULES["steps"]
    return min([target] + [t["mmax"] + ceiling - t["tp"] for info in takes for t in info["steps"] if t["keep"]])


def footstep_files(info, common):
    sound, take, src, sr, raw, segs, steps = (info[k] for k in ("sound", "take", "src", "sr", "raw", "segs", "steps"))
    kept = [t for t in steps if t["keep"]]
    sheet, regions, pos, k = [], [], 0, 0
    gap = np.zeros((int(GAP * sr), 1))
    for t in kept:
        k += 1
        y, lv = level(t["seg"], sr, "steps", target=common)
        name = f"steps/{sound}_{take}_s{k}.ogg"
        back, bs, gapless, y = encode(os.path.join(OUT, name), y, sr, RULES["steps"][1])
        record(sound, take, "step", name, [src], None, out_stats(back, bs), lv, at_ms=t["at_ms"], cut=t["cut"], attacks=t["attacks"],
               centroid=t["centroid"], bands=t["bands"], gapless=gapless)
        if sheet:
            sheet.append(gap)
            pos += len(gap)
        sheet.append(y)
        regions.append((pos / sr, (pos + len(y)) / sr))
        pos += len(y)
    name = f"{sound}_{take}_sheet.ogg"
    back, bs, gapless, _ = encode(os.path.join(OUT, name), np.vstack(sheet), sr, RULES["steps"][1])
    cen, bands = spectrum(back[:, 0], bs)
    dropped = [f"{t['at_ms']} ms: {t['why']}" for t in steps if not t["keep"]]
    record(sound, take, "sheet", name, [src], raw, out_stats(back, bs), None, regions=regions, centroid=cen, bands=bands, gapless=gapless,
           level_common=common, note=f"{k} of {len(steps)} steps kept; every footstep set shares {common:.1f} LUFS momentary max"
           + (" (dropped " + " | ".join(dropped) + ")" if dropped else ""))
    peaks = [s[2] for s in segs]
    TAKES[f"{sound}_{take}"] = {"peaks_ms": [round(1000 * p / sr) for p in peaks],
                                "mean_spacing_s": round(float(np.diff(peaks).mean() / sr), 3) if len(peaks) > 1 else None,
                                "level_common": common, "steps": [{kk: v for kk, v in t.items() if kk != "seg"} for t in steps]}


def strip_edges(x, thr=1e-5):
    a = np.abs(x).max(axis=1)
    idx = np.where(a > thr)[0]
    return x[idx[0]:idx[-1] + 1], int(idx[0]), int(len(x) - 1 - idx[-1])


def xfade(n):
    t = ((np.arange(n) + 0.5) / n * (np.pi / 2))[:, None]
    return np.cos(t), np.sin(t)


def loop_one(x, sr):
    """Equal-power loop: the last XF seconds fade into the first XF seconds, which are then dropped from the head."""
    n = int(XF * sr)
    co, si = xfade(n)
    return np.vstack([x[n:len(x) - n], x[len(x) - n:] * co + x[:n] * si])


def loop_chain(a, b, sr):
    """A then B then back to A, each joint an equal-power crossfade, so the loop period is about twice one take."""
    n = int(XF * sr)
    co, si = xfade(n)
    return np.vstack([a[n:len(a) - n], a[len(a) - n:] * co + b[:n] * si, b[n:len(b) - n], b[len(b) - n:] * co + a[:n] * si])


def seam(x, sr):
    """What the listener hears where the file wraps from its last sample to its first."""
    m = x.mean(axis=1)
    k, w, c10, pre = int(0.05 * sr), int(0.25 * sr), int(0.01 * sr), int(0.1 * sr)

    def rms(v):
        return 10 * np.log10(max((v ** 2).mean(), 1e-24))

    f, pa = welch(m[-w:], sr, nperseg=2048)
    _, pb = welch(m[:w], sr, nperseg=2048)
    sel = (f >= 50) & (f <= 12000)
    spec = float(np.corrcoef(10 * np.log10(pa[sel] + 1e-24), 10 * np.log10(pb[sel] + 1e-24))[0, 1])
    sos = butter(4, 4000, "highpass", fs=sr, output="sos")
    wrap = sosfilt(sos, np.concatenate([m[-pre:], m[:pre]]))
    e_seam = float((wrap[pre - c10 // 2:pre + c10 // 2] ** 2).mean())
    hf = sosfilt(sos, m)
    frames = hf[:len(hf) // c10 * c10].reshape(-1, c10)
    e_med = float(np.median((frames ** 2).mean(axis=1)))
    step = float(np.abs(x[-1] - x[0]).max())
    typical = float(np.median(np.abs(np.diff(m)))) + 1e-12
    return {"rms_jump_db": rnd(rms(m[:k]) - rms(m[-k:]), 2), "step": rnd(step, 4), "step_ratio": rnd(step / typical, 1),
            "spec_corr": rnd(spec, 3), "click_db": rnd(10 * np.log10(max(e_seam, 1e-30) / max(e_med, 1e-30)), 1)}


def swell(x, sr):
    e = env_db(x.mean(axis=1), sr, 0.25)
    s = int(0.25 * sr)
    e = e[s:-s] if len(e) > 3 * s else e
    return float(np.percentile(e, 95) - np.percentile(e, 5))


def lra(x, sr):
    try:
        return float(meter(sr).loudness_range(x))
    except Exception:  # pyloudnorm needs 3 s of audio
        return float("nan")


def beds(sound):
    got = {}
    for take in SOUNDS[sound]["takes"]:
        src = os.path.join(RAW, f"{sound}_{take}.mp3")
        x, sr = load(src)
        raw = raw_stats(x, sr)
        x, lead, trail = strip_edges(x)
        if raw["dc"] > 0.002:
            x = x - x.mean(axis=0)
        raw.update(lead_silence=lead, trail_silence=trail, seam=seam(x, sr), swell_db=swell(x, sr), lra=lra(x, sr))
        got[take] = (src, x, sr)
        y, lv = level(loop_one(x, sr), sr, "bed")
        name = f"{sound}_{take}_loop.ogg"
        back, bs, gapless, _ = encode(os.path.join(OUT, name), y, sr, RULES["bed"][1])
        cen, bands = spectrum(back.mean(axis=1), bs)
        record(sound, take, "loop", name, [src], raw, out_stats(back, bs), lv, seam=seam(back, bs), swell_db=swell(back, bs),
               lra=lra(back, bs), centroid=cen, bands=bands, gapless=gapless)
    (sa, a, sr), (sb, b, _) = got["a"], got["b"]
    la, lb = lufs_i(a, sr)[0], lufs_i(b, sr)[0]
    fa, pa = welch(a.mean(axis=1), sr, nperseg=4096)
    _, pb = welch(b.mean(axis=1), sr, nperseg=4096)
    sel = (fa >= 50) & (fa <= 12000)
    match = float(np.corrcoef(10 * np.log10(pa[sel] + 1e-24), 10 * np.log10(pb[sel] + 1e-24))[0, 1])
    target = RULES["bed"][0]
    y, lv = level(loop_chain(a * lin(target - la), b * lin(target - lb), sr), sr, "bed")
    name = f"{sound}_ab_loop.ogg"
    back, bs, gapless, _ = encode(os.path.join(OUT, name), y, sr, RULES["bed"][1])
    cen, bands = spectrum(back.mean(axis=1), bs)
    record(sound, "ab", "chain", name, [sa, sb], None, out_stats(back, bs), lv, seam=seam(back, bs), swell_db=swell(back, bs),
           lra=lra(back, bs), centroid=cen, bands=bands, gapless=gapless,
           note=f"takes matched to {target:.0f} LUFS first (A {la:.1f}, B {lb:.1f}); spectral match {match:.3f}")


def flat_row(row):
    raw, out, lv = row.get("raw") or {}, row["out"], row.get("level") or {}
    f = {"file": row["file"], "sound": row["sound"], "take": row["take"], "kind": row["kind"], "class": row["class"],
         "generation_id": row["generation_id"], "source": row["source"],
         "raw_seconds": rnd(raw.get("seconds"), 3), "raw_channels": raw.get("channels"), "raw_lufs_i": rnd(raw.get("lufs_i")),
         "raw_mmax": rnd(raw.get("mmax")), "raw_true_peak_dbtp": rnd(raw.get("tp")), "raw_dc": rnd(raw.get("dc"), 4),
         "raw_clipped_samples": raw.get("clipped"), "raw_lr_corr": rnd(raw.get("lr_corr"), 2), "raw_mono_loss_db": rnd(raw.get("mono_loss_db")),
         "downmix": row.get("downmix", ""),
         "gain_db": rnd(lv.get("gain_db")), "limiter_db": rnd(lv.get("limiter_db")), "shortfall_lu": rnd(lv.get("shortfall_lu")),
         "seconds": rnd(out["seconds"], 3), "channels": out["channels"], "lufs_i": rnd(out["lufs_i"]), "lufs_i_padded": out["lufs_padded"],
         "mmax": rnd(out["mmax"]), "true_peak_dbtp": rnd(out["tp"]), "lufs_small_speaker": rnd(out["lufs_small"]), "lufs_phone": rnd(out.get("lufs_phone")),
         "onset_ms": (row.get("cut") or {}).get("onset_ms"),
         "attacks_ms": " ".join(str(a) for a in row.get("attacks", [])), "centroid_hz": rnd(row.get("centroid"), 0)}
    for n, _, _ in BANDS:
        f[f"{n}_pct"] = rnd(100 * (row.get("bands") or {}).get(n, float("nan")), 1)
    sm = row.get("seam") or {}
    f.update({"seam_rms_jump_db": sm.get("rms_jump_db"), "seam_step_ratio": sm.get("step_ratio"), "seam_spec_corr": sm.get("spec_corr"),
              "seam_click_db": sm.get("click_db"), "swell_db": rnd(row.get("swell_db")), "lra_lu": rnd(row.get("lra")),
              "regions_s": " ".join(f"{a:.3f}-{b:.3f}" for a, b in row.get("regions", [])), "gapless": row.get("gapless"),
              "note": row.get("note", ""), "sha256": row["sha256"]})
    return f


def notes(row):
    out, lv, bits = row["out"], row.get("level") or {}, []
    if row["kind"] == "oneshot":
        bits.append(f"cut {row['raw']['seconds']:.2f} s to {out['seconds']:.2f} s")
        if row["cut"].get("runs_to_clip_end"):
            bits.append(f"still ringing at the clip end, {row['cut']['fade_out_ms']} ms fade")
        bits.append(("attacks at " + ", ".join(f"{a} ms" for a in row["attacks"])) if row["attacks"] else "no sharp attack")
        bits.append(f"centroid {row['centroid']:.0f} Hz")
        if row.get("downmix") in ("left", "right"):
            bits.append(f"mono from the {row['downmix']} channel (the L+R sum cancelled {-row['raw']['mono_loss_db']:.1f} dB)")
    if row["kind"] in ("loop", "chain"):
        sm = row["seam"]
        bits.append(f"seam: level jump {sm['rms_jump_db']} dB, click {sm['click_db']} dB, spectral match {sm['spec_corr']}")
        bits.append(f"swell {row['swell_db']:.1f} dB")
    if row["kind"] == "loop":
        rs = row["raw"]["seam"]
        bits.append(f"raw file seam: jump {rs['rms_jump_db']} dB, click {rs['click_db']} dB")
    if row["kind"] == "sheet":
        bits.append(f"{len(row['regions'])} regions")
    if lv.get("limiter_db"):
        bits.append(f"limiter {lv['limiter_db']:.1f} dB")
    if lv.get("shortfall_lu"):
        bits.append(f"{lv['shortfall_lu']:.1f} LU under target")
    if row.get("note"):
        bits.append(row["note"])
    return "; ".join(bits)


def page():
    esc = html.escape
    out = ['<!DOCTYPE html><html lang="en"><head><meta charset="utf-8"><title>SFX auditions, December 2026</title><style>',
           "body{font:15px/1.45 system-ui,sans-serif;max-width:1180px;margin:2rem auto;padding:0 1rem;color:#1b1b1b}",
           "table{border-collapse:collapse;width:100%;margin:.4rem 0 1.6rem}td,th{border-bottom:1px solid #ddd;padding:.35rem .5rem;",
           "text-align:left;vertical-align:middle;font-variant-numeric:tabular-nums}th{font-weight:600}audio{width:240px;height:32px}",
           ".p{color:#555;font-style:italic;margin:.2rem 0}</style></head><body>",
           "<h1>SFX auditions, December 2026</h1>",
           f"<p>ElevenLabs sound effects v3, flow {FLOW}. Every file here is trimmed, levelled and encoded as gapless Ogg Vorbis. "
           "Loops repeat on this page so the seam can be heard. The untouched downloads are in <code>../raw/</code>. "
           "Small speaker: integrated loudness after a 300 Hz high-pass, a rough stand-in for phone and laptop speakers.</p>"]
    for sound, s in SOUNDS.items():
        target, ceiling, mode = RULES[s["cls"]]
        rule = f"{target:.0f} LUFS {'integrated' if mode == 'I' else 'momentary max per step'}, true peak at or under {ceiling:.0f} dBTP"
        out.append(f"<h2>{esc(s['label'])}</h2><p class=\"p\">{esc(s['prompt'])}</p>"
                   f"<p>{s['secs']} s, prompt influence {s['infl']}{', loop on' if s['loop'] else ''}. Level: {rule}.</p>")
        out.append("<table><tr><th>File</th><th>Listen</th><th>Seconds</th><th>LUFS-I</th><th>M max</th><th>True peak</th>"
                   "<th>Small speaker</th><th>Phone</th><th>Notes</th></tr>")
        for row in ROWS:
            if row["sound"] != sound or row["kind"] == "step":
                continue
            o = row["out"]
            loop = " loop" if row["kind"] in ("loop", "chain") else ""
            out.append(f"<tr><td>{esc(row['file'])}</td><td><audio controls preload=\"none\"{loop} src=\"{esc(row['file'])}\"></audio></td>"
                       f"<td>{o['seconds']:.2f}</td><td>{o['lufs_i']:.1f}</td><td>{o['mmax']:.1f}</td><td>{o['tp']:.1f}</td>"
                       f"<td>{o['lufs_small']:.1f}</td><td>{o.get('lufs_phone', float('nan')):.1f}</td><td>{esc(notes(row))}</td></tr>")
        out.append("</table>")
    out.append("</body></html>")
    return "\n".join(out)


def jsonable(o):
    if isinstance(o, np.floating):
        return float(o)
    if isinstance(o, np.integer):
        return int(o)
    if isinstance(o, np.ndarray):
        return o.tolist()
    return str(o)


def bandpass(m, sr, lo, hi, order=2):
    sos = butter(order, [lo, hi], "bandpass", fs=sr, output="sos")
    return sosfilt(sos, m)


def env_lin(m, sr, win=0.010):
    return np.sqrt(uniform_filter1d(m ** 2, size=max(1, int(win * sr))))


def phone_db(y, sr):
    return lufs_i(phone(y, sr), sr)[0]


def fit_layer(base, layer, sr, want_phone=-27.0):
    """Mix gain for an upper layer: the lowest that lifts the levelled mix to want_phone LUFS through the phone simulation,
    and never more than 3 LU under the base's own loudness, so the sub-bass body stays the larger part."""
    lb = lufs_i(base, sr)[0]
    best = None
    for rel in np.arange(-24.0, -2.9, 0.5):  # layer loudness relative to the base, LU
        g = lin(lb + rel - lufs_i(layer, sr)[0])
        y, lv = level(base + layer * g, sr, "hit")
        best = (rel, y, lv)
        if phone_db(y, sr) >= want_phone:
            break
    return best


def oneshot_mono(src, sr_expect=None):
    x, sr = load(src)
    if raw_stats(x, sr)["dc"] > 0.002:
        x = x - x.mean(axis=0)
    mono, how = to_mono(highpass(x, sr, *HP_ONESHOT))
    y, cut = trim(mono, sr)
    return y, sr, cut


def whump_layers():
    """Phone-audible upper layers for the wing whump (orchestrator, 8 Dec: heard on phones, felt in the sub-bass).
    offline: soft saturation of the whump itself (tanh, the harmonics kept from 250 Hz to 2 kHz) plus an air push, white
    noise band-passed to 1-3 kHz and shaped by the whump's own 10 ms envelope. Fixed noise seed, so a re-run gives the
    same audio. push_X: the whump with generated wing-push take X laid on at the whump's onset."""
    rng = np.random.default_rng(20261208)
    for take in SOUNDS["skarn_whump"]["takes"]:
        src = os.path.join(RAW, f"skarn_whump_{take}.mp3")
        y, sr, cut = oneshot_mono(src)
        m = y[:, 0]
        pk = np.abs(m).max() + 1e-12
        harm = bandpass(np.tanh(4.0 * m / pk) * pk, sr, 250.0, 2000.0)
        e = env_lin(m, sr)
        air = bandpass(rng.standard_normal(len(m)), sr, 1000.0, 3000.0) * (e / (e.max() + 1e-12)) ** 1.5
        layer = (harm / (np.abs(harm).max() + 1e-12) + 0.7 * air / (np.abs(air).max() + 1e-12))[:, None]
        rel, out, lv = fit_layer(y, layer, sr)
        name = f"skarn_whump_{take}_phone.ogg"
        back, bs, gapless, _ = encode(os.path.join(OUT, name), out, sr, RULES["hit"][1])
        cen, bands = spectrum(back[:, 0], bs)
        record("skarn_whump", take, "layered", name, [src], None, out_stats(back, bs), lv, centroid=cen, bands=bands, gapless=gapless,
               note=f"offline upper layer (saturation harmonics 250 Hz-2 kHz + 1-3 kHz air push) at {rel:+.1f} LU against the whump")
    base_take = "b"  # the provisional whump pick
    src = os.path.join(RAW, f"skarn_whump_{base_take}.mp3")
    y, sr, cut = oneshot_mono(src)
    for take in SOUNDS["skarn_push"]["takes"]:
        psrc = os.path.join(RAW, f"skarn_push_{take}.mp3")
        p, psr, pcut = oneshot_mono(psrc)
        assert psr == sr
        n = max(len(y), len(p))
        a = np.zeros((n, 1)); a[:len(y)] = y
        b = np.zeros((n, 1)); b[:len(p)] = p
        rel, out, lv = fit_layer(a, b, sr)
        name = f"skarn_whump_{base_take}_push_{take}.ogg"
        back, bs, gapless, _ = encode(os.path.join(OUT, name), out, sr, RULES["hit"][1])
        cen, bands = spectrum(back[:, 0], bs)
        record("skarn_push", take, "layered", name, [src, psrc], None, out_stats(back, bs), lv, centroid=cen, bands=bands, gapless=gapless,
               note=f"whump {base_take} with generated wing push {take} at its onset, push at {rel:+.1f} LU against the whump")


def swell_oneshots():
    """The storm takes as one-shots for the cloud tell: stereo (2D), 30 Hz high-pass, the near-silent lead cut to 0.25 s
    before the envelope first comes within 20 dB of its peak, 50 ms fade in and 400 ms fade out, levelled to -24 LUFS-I."""
    for take in SOUNDS["skarn_storm"]["takes"]:
        src = os.path.join(RAW, f"skarn_storm_{take}.mp3")
        x, sr = load(src)
        raw = raw_stats(x, sr)
        x = highpass(x - x.mean(axis=0), sr, *HP_ONESHOT)
        e = env_db(x.mean(axis=1), sr, 0.250)  # 250 ms, so a single static crackle does not set the peak
        a = max(0, int(np.argmax(e >= e.max() - 20.0)) - int(0.25 * sr))
        y = fade(x[a:], int(0.050 * sr), int(0.400 * sr))
        y, lv = level(y, sr, "swell")
        name = f"skarn_storm_{take}_swell.ogg"
        back, bs, gapless, _ = encode(os.path.join(OUT, name), y, sr, RULES["swell"][1])
        hop = int(0.01 * bs)
        km = kweight(back, bs)
        w = int(0.4 * bs)
        ms = [float((km[i:i + w] ** 2).sum(axis=1).mean()) for i in range(0, max(1, len(km) - w), hop)]
        peak_s = (int(np.argmax(ms)) * hop + w / 2) / bs
        cen, bands = spectrum(back.mean(axis=1), bs)
        record("skarn_storm", take, "swell", name, [src], raw, out_stats(back, bs), lv, centroid=cen, bands=bands, gapless=gapless,
               swell_db=swell(back, bs), note=f"one-shot swell, cut {a / sr:.2f} s of lead; loudest 400 ms centred at {peak_s:.2f} s")


def steady_bed(seconds=16.0, grain=2.5, xf=0.8):
    """A steady storm bed built from the generated "steady" takes, which each came back as a single swell after about 3 s
    of near silence. Only the sustained part of each take is used: 250 ms envelope within 14 dB of that take's peak, in runs
    of at least 1 s, with both takes matched to one loudness first. Grains of 2.5 s are drawn from those runs (fixed seed)
    and chained with 0.8 s equal-power crossfades, and the result is closed into a loop like the others."""
    rng = np.random.default_rng(20261208)
    runs, srcs, sr0 = [], [], None
    for take in SOUNDS["skarn_bed"]["takes"]:
        src = os.path.join(RAW, f"skarn_bed_{take}.mp3")
        x, sr = load(src)
        sr0 = sr0 or sr
        x = highpass(x - x.mean(axis=0), sr, *HP_ONESHOT)
        x = x * lin(-28.0 - lufs_i(x, sr)[0])
        e = env_db(x.mean(axis=1), sr, 0.250)
        ok = e >= e.max() - 14.0
        edges = np.flatnonzero(np.diff(np.concatenate([[0], ok.astype(int), [0]])))
        for s, t in zip(edges[::2], edges[1::2]):
            if t - s >= int(1.0 * sr):
                runs.append(x[s:t])
        srcs.append(src)
    g, n = int(grain * sr0), int(xf * sr0)
    co, si = xfade(n)
    out = None
    while out is None or len(out) < int(seconds * sr0) + int(XF * sr0):
        r = runs[int(rng.integers(len(runs)))]
        a = int(rng.integers(0, max(1, len(r) - g)))
        piece = r[a:a + g]
        if len(piece) < 2 * n:
            continue
        out = piece if out is None else np.vstack([out[:-n], out[-n:] * co + piece[:n] * si, piece[n:]])
    y, lv = level(loop_one(out, sr0), sr0, "bed")
    name = "skarn_bed_steady_loop.ogg"
    back, bs, gapless, _ = encode(os.path.join(OUT, name), y, sr0, RULES["bed"][1])
    cen, bands = spectrum(back.mean(axis=1), bs)
    record("skarn_bed", "ab", "chain", name, srcs, None, out_stats(back, bs), lv, seam=seam(back, bs), swell_db=swell(back, bs),
           lra=lra(back, bs), centroid=cen, bands=bands, gapless=gapless,
           note=f"steady bed from the sustained parts of both takes ({len(runs)} runs), {grain} s grains, {xf} s crossfades")


STEP_TAKES = [footstep_steps(sound, take) for sound, s in SOUNDS.items() if s["cls"] == "steps" for take in s["takes"]]
STEP_LEVEL = step_level(STEP_TAKES)
if args.set == "groundsteps":  # match the live StepsStone/StepsSnow, so stepping from stone onto grass does not jump in level
    with open(os.path.join(OUT, "..", "metrics.json"), encoding="utf-8") as f:
        STEP_LEVEL = min(STEP_LEVEL, json.load(f)["footstep_level"])
for sound, s in SOUNDS.items():
    if s["cls"] in ("hit", "tele", "swell"):  # "swell" is a quiet one-shot class; only skarn2 lists sounds in it
        for take in s["takes"]:
            one_shot(sound, take)
    elif s["cls"] == "steps":
        for info in STEP_TAKES:
            if info["sound"] == sound:
                footstep_files(info, STEP_LEVEL)
    else:
        beds(sound)
def phone_layer(sound, take, seed=20261210):
    """skarn2: the whump_layers offline upper layer (saturation harmonics 250 Hz-2 kHz plus a 1-3 kHz air push on the
    sound's own envelope) for a take that is sub-bass only, so it still reads through the phone simulation. Fixed seed."""
    rng = np.random.default_rng(seed)
    src = os.path.join(RAW, f"{sound}_{take}.mp3")
    y, sr, cut = oneshot_mono(src)
    m = y[:, 0]
    pk = np.abs(m).max() + 1e-12
    harm = bandpass(np.tanh(4.0 * m / pk) * pk, sr, 250.0, 2000.0)
    e = env_lin(m, sr)
    air = bandpass(rng.standard_normal(len(m)), sr, 1000.0, 3000.0) * (e / (e.max() + 1e-12)) ** 1.5
    layer = (harm / (np.abs(harm).max() + 1e-12) + 0.7 * air / (np.abs(air).max() + 1e-12))[:, None]
    rel, out, lv = fit_layer(y, layer, sr)
    name = f"{sound}_{take}_phone.ogg"
    back, bs, gapless, _ = encode(os.path.join(OUT, name), out, sr, RULES["hit"][1])
    cen, bands = spectrum(back[:, 0], bs)
    record(sound, take, "layered", name, [src], None, out_stats(back, bs), lv, centroid=cen, bands=bands, gapless=gapless,
           note=f"offline upper layer (saturation harmonics 250 Hz-2 kHz + 1-3 kHz air push) at {rel:+.1f} LU against the take")


if args.set == "skarn":
    swell_oneshots()
    steady_bed()
    whump_layers()
if args.set == "skarn2":  # the takes under -30 LUFS through the phone simulation in the first run
    for sound, take in (("Skarn_WingBeat", "b"), ("Skarn_WingBeat", "d"), ("Skarn_TakeoffBeat", "a"),
                        ("Skarn_WingSweepWhoosh", "a"), ("Skarn_WingSweepWhoosh", "b")):
        phone_layer(sound, take)

flat = [flat_row(r) for r in ROWS]
with open(os.path.join(OUT, "manifest.csv"), "w", newline="", encoding="utf-8") as f:
    w = csv.DictWriter(f, fieldnames=list(flat[0].keys()))
    w.writeheader()
    w.writerows(flat)
meta = {"flow": FLOW, "rules": RULES, "max_limiter_db": MAX_GR, "loop_crossfade_s": XF, "sheet_gap_s": GAP, "footstep_level": STEP_LEVEL,
        "highpass": {"oneshot": HP_ONESHOT, "steps": HP_STEPS},
        "sounds": {k: {kk: v for kk, v in s.items()} for k, s in SOUNDS.items()}, "footstep_takes": TAKES, "files": ROWS}
with open(os.path.join(OUT, "metrics.json"), "w", encoding="utf-8") as f:
    json.dump(meta, f, indent=1, default=jsonable)
with open(os.path.join(OUT, "index.html"), "w", encoding="utf-8") as f:
    f.write(page())

for r in flat:
    print(f"{r['file']:34s} {r['kind']:7s} {str(r['raw_seconds']):>6s}->{r['seconds']:6.3f}s  raw {str(r['raw_lufs_i']):>6s} LUFS "
          f"{str(r['raw_true_peak_dbtp']):>5s} dBTP  out {r['lufs_i']:6.1f} LUFS M {r['mmax']:6.1f} TP {r['true_peak_dbtp']:5.1f}  "
          f"gain {str(r['gain_db']):>5s} lim {str(r['limiter_db']):>4s} short {str(r['shortfall_lu']):>4s}  "
          f"att [{r['attacks_ms']}] cen {r['centroid_hz']} corr {r['raw_lr_corr']} mix {r['downmix']} gapless {r['gapless']}")
    if r["kind"] in ("loop", "chain"):
        print("    seam", r["seam_rms_jump_db"], r["seam_step_ratio"], r["seam_spec_corr"], r["seam_click_db"], "swell", r["swell_db"], "lra", r["lra_lu"], r["note"])
    if r["kind"] == "sheet":
        print("    ", r["regions_s"], "|", r["note"])
