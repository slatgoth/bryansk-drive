# Vehicle interior PBR texture provenance

All fifteen texture maps in `assets/textures/vehicle_interior` derive from ambientCG, licensed **Creative Commons CC0 1.0 Universal**. License: https://docs.ambientcg.com/license/ and https://creativecommons.org/publicdomain/zero/1.0/. Downloaded as official 1K JPG packages (`https://ambientcg.com/get?file=<asset>_1K-JPG.zip`). No paid or restricted asset.

| Asset | Original source | Used on |
|---|---|---|
| Plastic012B | https://ambientcg.com/a/Plastic012B | dashboard, lower fascia and door cards, center console trim |
| Leather026 | https://ambientcg.com/a/Leather026 | steering wheel grip, gearshift boot (textured synthetic leather appearance) |
| Fabric063 | https://ambientcg.com/a/Fabric063 | seat upholstery and inserts, carpet, seatbelt webbing (visual approximation) |
| Rubber004 | https://ambientcg.com/a/Rubber004 | footwell mats and pedal faces |
| Fabric001 | https://ambientcg.com/a/Fabric001 | interior headliner |

For each source: Color, Roughness and OpenGL Normal (+Y) maps only. 1024×1024, except Fabric001 original aspect 724×1024. The project keeps the source map pattern; Color is converted to neutral intensity around 210 for consistent tinting with existing cabin charcoal hues, Roughness is remapped to the matte range (0.65–1.0), and some JPEGs are recompressed with high quality to limit download/build size. NormalGL images remain +Y. No copyrighted vehicle textures. No displacement, changes to collision, or geometry. `scripts/cabin_materials.gd` applies object-local metre-scale triplanar projections, mipmap and anisotropic filtering; plastic uses ~6.5–9 repeats/m, leather ~4.8–6, seat cloth ~4–5.6, carpet/webbing ~7.5–8, rubber ~3.5, headliner ~3.8. The maps are visual approximations, not measured OEM upholstery samples. Dial labels/telltales/display screen materials remain untextured for readability. Existing material color fallback remains if texture resources are unavailable.

Official ambientCG metadata reports Fabric063 source repeat dimensions 40 x 40 cm and Rubber004 75 x 75 cm. The smaller in-game tiles are intentional remapping to vehicle upholstery and mat-scale detail; the other three asset entries do not provide measured repeat dimensions. 15 source-derived JPEG files, 7,739,528 bytes total, all verified decodable.
