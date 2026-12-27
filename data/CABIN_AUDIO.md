# RC7 original cabin / interaction audio

All 18 WAV clips in `assets/audio/cabin` are **original procedural non-music sound effects**, synthesized deterministically by `tools/generate_cabin_sfx.py` (stdlib wave + NumPy). There are no external recordings, samples, music, or third-party licenses. Each clip is mono PCM16 at 44,100 Hz. WAV sizes total less than 700 kB; no looped music or unnecessary long recordings. Original raw normalized peak 0.59–0.80, no clipping. Mechanical noises use bandlimited noise bursts, damped resonances, separate contact transients and envelopes; horn and warning buzzer use short nonmusical resonances. Wipers combine textured rubber/glass/water noise, motor gearing and reversal contact, with separate dry/wet and outbound/return designs. They are simulation-oriented approximations, not measured OEM Granta recordings.

## Integration

`VehicleCabinAudio` (`scripts/vehicle_cabin_audio.gd`) is a Node3D child of the player vehicle. Call `setup(car)` once after creation and `update(dt)` once per frame or physics tick after accessory state changes. `reset_state()` stops current clips and re-baselines state after a reset/teleport (no synthetic gear/release events). `horn()` produces a short one-shot two-resonance automotive horn; call on non-repeat keyboard press. `status()` provides clip count, missing assets, emitter count, triggered event counts and current perspective.

- Turn relay: tick/tock tied to `blink_on` transitions, 0.42 s per state from vehicle logic; stalk click on indicator change/cancel.
- Belt: latch/release from actual fastening; buzzer starts on `belt_beep_on` rising edge (no loop or frame repetition), stops when belt fastened.
- Gear shift: distinct neutral/linkage clips from accepted `gear` state (failed shift request does not trigger a sound). Engine start/cranking handled separately by engine audio module, not duplicated here.
- Handbrake uses ratchet pull vs release, switch click for light/wiper controls. Washer pump/spray triggers on actual timer start.
- Wiper half-cycle sound follows physical sweep progress/direction; clip pitch scales with actual model speed (fast 1.628, normal 1.012, intermittent .836). Wet road or washer uses alternate wet rub. Silent while parked between intermittent cycles.
- Drivetrain clunk only on a real `lash_impact` rising above .48, re-arms <.20 and has .23 s refractory period — no continuous artificial tone.
- Ten spatial emitters mounted near each actual component with inverse-distance attenuation and finite range; outside-view attenuation -8 dB for cabin mechanisms, horn +3 outside / -5 inside. All use `DriveLabCabin` audio bus if available, Master otherwise. Root integration removes old inline sine-wave click/beep/clunk so no duplicate sound.

Regression: `Godot_v4.8-stable_win64_console.exe --headless --path . --script res://scripts/cabin_audio_test.gd` PASS exit 0. This drives actual state edge logic with all 18 imported WAV streams, asserts event counts, no duplicate warning/gear/lash/horn, fast sweep pitch, external attenuation and reset suppression. `tests/cabin_audio_preview.wav` contains a 12.1 s original clip montage for listening; peak/RMS measured for every source, no clipping. It is not a recorded game mix; integrated live mix is verified separately by root.
