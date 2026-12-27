# RC5 cabin PBR calibration

The existing procedural geometry is unchanged. The ordinary Godot `StandardMaterial3D` dielectric/metal model is sufficient; custom shaders, clearcoat and parallax are not required for this cabin. See [Godot BaseMaterial3D](https://docs.godotengine.org/en/stable/classes/class_basematerial3d.html) and [Godot StandardMaterial3D PBR guide](https://docs.godotengine.org/en/stable/tutorials/3d/standard_material_3d.html). This is a plausible visual calibration, not OEM reflectometer measurement.

## Material assignments

- Moulded dash/cowl and fascia/door plastics: black/charcoal dielectric, metallic 0; roughness source derivative 0.77–1.00 (mean 0.81), normal scale 0.22/0.18. Original plastic pattern in triplanar texture.
- Satin center console/switches and shift knob: dielectric, uniform roughness 0.48 with colour/normal from Plastic012B and **no** roughness texture (intentional satin treatment). Painted silver ABS vent surrounds and controls are nonmetallic satin, roughness 0.42. Dial bezel: similarly painted ABS roughness 0.38, metallic 0.
- Gear shift shaft, seat rails, headrest support rods: actual metal, metallic 1, roughness 0.42, neutral steel colour. No arbitrary fractional metallic parameter. Handbrake/grips/controls are plastic, not metal.
- Wheel grip / shift boot leather or vinyl: dielectric with absolute map 0.75–0.81 (mean 0.78), normal scale 0.25/0.23. Seat fabric, inserts, carpet, seatbelt textile: metallic 0, absolute map 0.89–0.98 (mean 0.94), normal 0.18–0.28. Mat and pedal face rubber: metallic 0, absolute map 0.78–0.95 (mean 0.86); tread ribs matte rubber, not bright chrome.
- Headliner woven textile: normal strength 0.18, metallic 0, absolute roughness 0.91–0.96 (mean 0.93), muted neutral fabric colour.
- Instrument face black matte ink (roughness 0.89) to avoid glare. Physical needles use existing circuit-switched backlight with no new world lights. LCD diffuser and infotainment screen have restrained emission and roughness 0.58/0.48; display readouts and telltales are unshaded labels to remain legible day/night. All indicator logic and mirror render path remain unchanged.

All mapped roughness uses `roughness=1.0` and the texture's red channel, because the material multiplier would otherwise double-apply roughness remapping. Constant roughness applies only when no roughness texture is attached. Source texture statistics are for the existing RC4 derivatives; no original image was modified in RC5. Normal maps are OpenGL +Y with moderate strengths and anisotropic mipmap filtering. Explicit neutral dielectric Fresnel baseline uses metallic_specular=0.5. Material resources are named for audit. Material references and CC0 license: assets/textures/vehicle_interior/SOURCES.md.
