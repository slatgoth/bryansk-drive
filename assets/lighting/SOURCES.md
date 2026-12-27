# Lighting asset provenance
- Poly Haven [Kloppenheim 03 (Pure Sky)](https://polyhaven.com/a/kloppenheim_03_puresky), authors Greg Zaal (original), Jarod Guest (sky edits), all assets [CC0](https://polyhaven.com/license).
- Downloaded official Radiance 2K map: https://dl.polyhaven.org/file/ph-assets/HDRIs/hdr/2k/kloppenheim_03_puresky_2k.hdr
- Source metadata: https://api.polyhaven.com/files/kloppenheim_03_puresky and https://api.polyhaven.com/info/kloppenheim_03_puresky
- 5,324,445 bytes; MD5 06abf490739e537e9339d619a2a3c941 validated. 2048×1024, linear HDR; Godot import hdr_as_srgb=false, hdr_clamp_exposure=true, mipmaps, no lossy HDR compression.
- Radiance peak sampled at pixel 1229,178; u=.60010, v=.17383, elevation 58.71°. Godot's panorama mapping atan2(x,-z), acos(y) gives aligned directional-light yaw about -36°. Intensity/tonemap are artistic game calibration, not measured illuminance at a Bryansk site. Night uses original procedural sky rather than leaking shared daylight HDRI.
