# RC7 — engine audio (real recorded revision)

Implementation: `scripts/vehicle_engine_audio.gd`. The user rejected the first
procedural model as sounding like a moped. The normal runtime path now uses
five recorded petrol-engine loops under CC0, with actual engine character
rather than a sinusoid/harmonic pulse synthesizer. This is an audible proxy
for the Granta 11182; the recordings are not of a Granta.

## Recording provenance

All source pages explicitly identify Creative Commons CC0 1.0:
https://creativecommons.org/publicdomain/zero/1.0/
The public compressed previews were obtained directly from the site's exposed
CDN URLs, not from account-restricted originals or commercial sample packs.

| Source (author; title) | Public preview source and SHA-256 | Loop |
|---|---|---|
| [seth-m; car idle](https://freesound.org/people/seth-m/sounds/269771/) — 2002 Mini Cooper 1.6 inline-four at warm idle | https://cdn.freesound.org/previews/269/269771_3366749-lq.mp3 ; 585e810305bb3ad7721278f8a663152ba5d0441a2547828833b65a72edf7f445 | idle_880, 0.22–1.90 s |
| [microman502; Elantra Engine Idle and Rev](https://freesound.org/people/microman502/sounds/865228/) — 2004 Hyundai Elantra idle/held revs | https://cdn.freesound.org/previews/865/865228_13610145-lq.mp3 ; 62e46af32b2eb10d881cf6fe3d8a112bd6657e6013ea5bdb31d7738e5a816010 | low_1530, 10.9–14.4 s; mid_2440, 21.2–24.4 s |
| [TheLittleCrow; Car Engine Contact Recording-Mini Cooper S 2019](https://freesound.org/people/TheLittleCrow/sounds/669618/) — real contact microphones on chassis/engine block | https://cdn.freesound.org/previews/669/669618_5672786-hq.mp3 ; 5f487dd82d5c4a75e44e651dcaa9c48617d36c0e475cb167987ebc57dba9f07d | upper_3720, 54–58.4 s; high_4320, 29.7–33.6 s |

Estimated native RPMs are based on measured dominant firing frequencies
29–30 Hz, 51 Hz, 81 Hz, 124 Hz and 144 Hz times 30 for a four-stroke inline
four-cylinder engine. Not actual logged tachometer readings.

`tools/build_engine_loops.py` reproduces the five WAVs: mono mix, 24 kHz
resampling, mild 23–5200 Hz bandpass, phase-aligned loop-end search, continuous
80 ms end-to-start overlap, gentle saturation/RMS conditioning (no repeated
silence fade). The exact input previews are held in ignored
`tests/audio/source`; URLs above allow reacquisition. All five outputs
reproduced byte-identically on the development machine.

The source files' license is CC0; no original copyrighted music or commercial
protected SFX are included. Preview fidelity and different vehicle models
limit realism, particularly the high-RPM contact-mic layer.

## Runtime
Five native RPM loops crossfade adjacent layers using equal-power gains and
continuous per-layer phase. Pitch is proportional to actual simulation RPM
over each recording's estimated native RPM; the upper layer only stretches
to about 1.5x at Granta rev limit. The original source forms the audible
engine; quiet synthesized noisy transients only provide cranking, stalling
and engine-mount rumble. Smoothing avoids pitch/load stepping. Fuel cut
attenuates combustion while retaining the engine's rotating sound. Load and
throttle modulate gain, vibration modifies mount rumble, cabin attenuation
reduces high frequencies. No dashboard/road cues in this module.

Runtime: 24 kHz mono source presented by spatialized AudioStreamPlayer3D,
120 ms generator buffer primed immediately, five WAVs decoded once before
playback. PCM16 uncompressed import metadata required for direct PCM reads.
DriveLabEngine bus when available, otherwise Master. If assets are missing
or malformed, original procedural fallback remains explicit in logs and
status (`recorded=false`); normal build must pass the recorded-path test.

The simulation starts instantly, so audible 220ms cranking is sound-only.
No physics changes.

## Regression
```
Godot --headless --path . --script res://tests/engine_audio_test.gd
```
15 checks passed including 5/5 actual loaded recorded samples, silence,
idle, RPM readback, pulse period, load, overrun, exterior, lugging,
stall, restart, high RPM layer selection and peak. RMS: idle 0.1363,
loaded 0.2834, fuel cutoff 0.0639, exterior 0.3202. Peak 0.5851.
Preview `tests/audio/engine_preview.wav`: eight one-second segments (idle/
start, loaded, overrun, exterior, lug, stall, restart, high RPM). Subjective
comparison with actual Granta recordings and hardware playback need user
review; this revision is not claimed to be an exact sound match.
