# World audio subsystem (RC7 revised recorded ambience)

World audio includes two actual field recordings verified CC0 1.0 via their Freesound pages:

- [Open field winds summer ambience — nickmaysoundmusic, #523374](https://freesound.org/people/nickmaysoundmusic/sounds/523374/): daytime wind, distant traffic and birds.
- [Distant Traffic.wav — anjuoh, #189862](https://freesound.org/people/anjuoh/sounds/189862/): distant traffic, outdoors.

The source is each official HQ MP3 preview (not the full-resolution original). Both source descriptions are environmental recordings with no disclosed speech/music. The assistant's direct audio-input tool does not support playback perception; ears-on content review still needs actual integrated listening. The two sources are not recordings of Bryansk.

Original preview copies remain under tests/audio/source; generated stereo WAVs are under assets/audio/world, with full page/CDN links, CC0 1.0 license, hashes, durations and levels in manifest.json. The build tool tools/build_world_recordings.py decodes through miniaudio, removes DC/edge artifacts, crossfades a 1.5-second overlap and soft-limits peaks to -3 dBFS. Final loops use 22.05 kHz signed 16-bit stereo PCM, 25.85 and 14.18 seconds, RMS about -17.6 dBFS. Independent loop durations/offsets reduce repetition.

The traffic bed is quiet at city gain -24 dB / pad -30 dB, night -7 dB and cabin -4 dB. The daytime nature recording is layered city -36 dB / pad -30 dB with separate gain, fades out at night or wet. It replaces the synthetic bird events when available. No music, rain or precipitation layer is included. Original synthesis remains a fallback when a recording is unavailable.

A six-pair voice pool (engine and tire per vehicle) selects nearest visible actual traffic actors inside 47 m, with distance fade at boundary. Selection runs 8Hz while actor positions, speeds, volumes/pitch update each frame. Vehicle speed controls engine and tire pitch/volume; stationary NPCs may idle, tire noise fades out when stationary. Wet tire loop is surface-dependent only. Pool reset on pad/city transfer. Inactive, delayed or hidden actors excluded. Cabin attenuates traffic by 6 dB. No gameplay or physics writes.

API setup(scene), update(dt), status(); uses DriveLabWorld bus if configured, otherwise Master. Headless initialization allocates no audio. Independent tests scripts/world_audio_test.gd: 6/6 headless checks, original synthetic build 16/16 actual runtime checks. Revised recording test additionally checks source assets loaded and stereo PCM. Actual integrated recording import and ears-on mix remain release verification.
