# Frostmere ossuary bell review (WIN-134)

Both files: 44.1 kHz mono Vorbis. Measured with ffmpeg ebur128 and numpy.

| Metric | Great bell | Mourning bell |
|---|---|---|
| Duration | 14.46 s | 3.20 s |
| Loudness | -18.4 LUFS | -18.5 LUFS |
| True peak | -1.2 dBTP | -3.6 dBTP |
| Onset (to -30 dB) | 19 ms | 10 ms |
| Time to -20 / -40 dB | 3.5 s / 11.3 s | 0.8 s / 2.0 s |
| Tail (last 200 ms) | -59.9 dBFS | -60.7 dBFS |
| Fundamental | about 105 Hz | about 154 Hz |
| Main partials | 139-144, 283, 501-520 Hz | 201-209, 410, 754-759 Hz |

Clipping, clicks and DC: none. Both end in silence, not looped or reversed.

**Folder comparison.** Strike sfx sit at -18.0 to -19.0 LUFS, so both bells fit. Draught loops sit at -28 LUFS and are not comparable. The great bell's peak-to-loudness gap is 17.2 dB, against 13.6 to 15.3 dB for the strikes.

**Duplicates.** No. Waveform correlation is 0.000 and decays differ. The partial ratios match (about 1.33x, 2.67x, 4.9x), so they share one sound family.

## Verdicts

**Mourning bell: KEEP.** About six semitones above the great bell, with a quick decay. It reads smaller and brighter, with a clean attack. Its mournful quality is modest, since two seconds reads more like a tap than a toll.

**Great bell: NORMALISE.** The 105 Hz fundamental and 11 s bloom suit a large bronze bell. Two issues: the true peak is 2 to 5 dB hotter than the other strikes, and the energy peaks about 0.5 s in, so the strike reads as a swell. The 52 Hz hum is weak (-23 dB). Command, on a copy (not run):

`ffmpeg -i ossuary_great_bell.ogg -af "alimiter=limit=0.708:attack=5:release=60,loudnorm=I=-18.4:TP=-3:LRA=20" -ar 44100 -ac 1 -c:a libvorbis -q:a 5 work/win-134/ossuary_great_bell_norm.ogg`

Regeneration is optional. For a harder, deeper strike, use: "Large cast bronze belfry bell, one hard immediate strike, deep hum near 60 Hz, slow shimmering decay about 12 seconds, no swell, dry mono." Duration 12 s.

## Handoff Block

FILES_MODIFIED: work/win-134/bell_sound_review.md

VERIFICATION:
- `ffmpeg -i` stream info on both bells (pass)
- `ffmpeg -af ebur128=peak=true -f null -` on both bells and 14 other normalised sfx (pass)
- numpy PCM analysis via `python -I` in a scratch folder (pass)

BLOCKERS: none. ffmpeg was not on PATH, so I used the binary bundled with imageio-ffmpeg in a scratch venv. The normalise command is not run.

## v2 (loudness and peak fix)

Output: `ossuary_great_bell_v2.ogg`. The original is untouched (sha256 unchanged). Attack shaping was not kept: onset-to-peak got slightly longer (486 to 490 ms), so the swell remains.

| Metric | Original | v2 |
|---|---|---|
| Integrated loudness | -18.4 LUFS | -18.5 LUFS |
| True peak | -1.2 dBTP | -3.1 dBTP |
| Duration | 14.46 s | 14.46 s |
| Onset to envelope peak | 486 ms | 490 ms |
| Time to -40 dB | 11.32 s | 11.66 s |
| Size / nominal rate | 99.6 kB, 86 kb/s | 108.8 kB, 96 kb/s |

Commands (ffmpeg from imageio-ffmpeg, scratch venv, `<s>` = scratch folder):
- `ffmpeg -i ossuary_great_bell.ogg -af "volume=1.4dB,alimiter=limit=0.6683:attack=5:release=60:level=disabled" -ac 1 -ar 44100 -c:a libvorbis -q:a 5 ossuary_great_bell_v2.ogg`
- `ffmpeg -i ossuary_great_bell_v2.ogg -af ebur128=peak=true -f null -`
- `python -I <s>/bell_v2_measure.py <ffmpeg> ossuary_great_bell.ogg ossuary_great_bell_v2.ogg`
