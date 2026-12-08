# Hero move sound layers (VFX rule 15)

Sound for styl-vfx's three hero moves: the ink X slash, the jade dash and the crimson ultimate (Ascend). Every layer is a VFX audio batch 4C take (`../batch4c/`, ElevenLabs SFX v3). Each sits on a beat of the move's timeline in `outputs/research/styl-vfx/prototype/shared/HeroTimeline.luau`.

`hero_mix.py` reads a beats file that names the move, the time each firing starts in the video, and any timeline overrides. A new video, or a retimed timeline, needs only a new beats file:

```
python -I hero_mix.py --libs LIBS --raw ../batch4c --beats hero_x_v6.beats.json --length 5.76 --out hero_x_v6.wav
```

`measure.py` prints each take's onset, peak, active length and spectral centroid. The offsets below come from its readings, so each take's transient or peak lands on its beat.

## Ink X slash (Hero.X: slash at 0, the X lands at CrossAt 0.06 s)

| Layer | Take | Placed | Gain | Job |
|---|---|---|---|---|
| slash | F01_jian_zip_shear_a_b | start | -4 dB | crescent wipe; take peak 5 ms in |
| cross | F04_counter_hit_sting_a | CrossAt | -2 dB | the X lands: steel sting, crunch under it; the loudest layer |
| ink_tear | E04_paper_tear_void_rift_a | onset on CrossAt | -10 dB | the core thins and slides apart; peak about +0.24 s |
| jade_rim | E05_jade_wind_shimmer_b | CrossAt | -13 dB | the jade rim outlives the core |

## Jade dash (Hero.Dash: start at 0, arrival at Travel 0.22 s)

| Layer | Take | Placed | Gain | Job |
|---|---|---|---|---|
| push | F12_dash_cloth_whip_b | start - 0.05 | -8 dB | boot scuff and cloth whip |
| tunnel | F12_wind_blink_tunnel_b | start | -4 dB | hollow crack on the start burst, air rush over the travel |
| rings | E05_jade_wind_shimmer_a | peak on Travel | -12 dB | the rings bunch at the arrival |
| arrive | F12_gravel_skid_stomp_b | Travel | -11 dB | the plant on the end burst |

## Crimson ultimate (Hero.Ult: charge from 0, eruption at Charge 1.2 s, collapse at 3.0 s for 0.6 s)

| Layer | Take | Placed | Gain | Job |
|---|---|---|---|---|
| charge_swirl | F02_cyclone_double_whoosh_a | peak just before Charge | -12 dB | the ribbons spiral in; 0.3 s fade in |
| seal_snap | E06_crimson_seal_snap_c | snap on Charge | -4 dB | the seal's tension rises under the swirl and snaps on the eruption |
| erupt_boom | F06_qi_palm_air_cannon_c | Charge | 0 dB | the burst and shock ring |
| strands | F01_jian_whistle_flurry_b | Charge + 0.03 | -11 dB | blade strands in the pillar |
| roar | F09_tectonic_wave_ridge_loop_b | Charge + 0.1 to Collapse + 0.3 | -15 dB | the steady bed under the pillar |
| churn_a, churn_b | E06_bowed_metal_hit_accent_a, _b | Charge + 0.45, + 1.15 | -14, -15 dB | dark bowed metal churning |
| collapse | E06_bowed_metal_hit_accent_c | Collapse | -8 dB | a dissonant scrape that falls away as the pillar thins |
| residue | E01_ember_crackle_cool_a | Collapse + 0.2 | -15 dB | ember ticks as the dim lifts |

## Readings (first firing, RMS per window)

- **X:**
  - slash: -14.1 dB;
  - cross: -12.9 dB (the hit lands harder than the wipe);
  - tail: -23.1 dB.
- **Dash:**
  - travel: -12.5 dB;
  - arrival: -18.1 dB;
  - tail: -24.3 dB.
- **Ultimate:**
  - charge: -26.9 dB, rising to -21.0 dB in its last 0.4 s;
  - eruption: -16.0 dB, with the loudest 10 ms at 1.73 s against the eruption at 1.74 s;
  - roar: -24.1 dB;
  - collapse: -23.4 dB;
  - silent 0.6 s after the collapse.

## Test mixes and what is still open

The test mixes are on styl-vfx's v6 hero videos, as `work/vfx-audio/hero/hero_{x,dash,ult}_v6_sound.mp4`. v7 hero videos were not recorded.

The v6 captures run at about 7 frames a second, so the firing times in the v6 beats files are estimates, good to about 0.15 s:
- X: 0.48, 2.20 and 3.60 s;
- dash: 0.25, 2.05 and 3.62 s;
- ultimate: 0.54 s, from the eruption flash at 1.74 s.

**v8 (9 Dec 01:25).** The mixes are rerun on styl-vfx's measured v8 beats (`hero_{x,dash,ult}_v8.beats.json`). The first firing is good to one frame, and the gaps between firings come from the client clock. Muxed as `work/vfx-audio/hero/hero_{x,dash,ult}_v8_sound.mp4`. Sync, measured on the muxed files:
- X: sound starts at 0.49 s, loudest at 0.56 s (CrossAt).
- Dash: loudest at 0.71 s (arrival 0.72 s).
- Ultimate: loudest at 1.69 s, inside the eruption frame shown from 1.666 s.

In-game cue names are in `SoundCues.luau`: InkX_Slash, InkX_Hit, Dash_Start, Dash_Arrive, Ult_Charge, Ult_Erupt, Ult_Collapse. Each cue's upload is that cue's layers bounced from one firing. Nothing is uploaded before the creator's gate. Music is not started until the slam gate passes.
