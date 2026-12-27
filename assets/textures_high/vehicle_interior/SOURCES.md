# Max-quality native cabin texture tier

Official native ambientCG 4K JPG sources, Creative Commons CC0 1.0; see https://docs.ambientcg.com/license/ and https://creativecommons.org/publicdomain/zero/1.0/. The exact lower-tier material assignments and texture names are preserved. No existing source assets or calibrated material scripts altered by this asset preparation.

| Target prefix | Official asset | Surface |
|---|---|---|
| plastic | [Plastic012B](https://ambientcg.com/a/Plastic012B) | Dashboard, centre console, door/fascia moulded plastics |
| leather | [Leather026](https://ambientcg.com/a/Leather026) | Steering-wheel grip and shift gaiter vinyl |
| fabric | [Fabric063](https://ambientcg.com/a/Fabric063) | Seat cloth, inserts, carpet, belt webbing |
| rubber | [Rubber004](https://ambientcg.com/a/Rubber004) | Pedal grip and floor mat rubber |
| headliner | [Fabric001](https://ambientcg.com/a/Fabric001) | Woven roof lining |

Each required Color / Roughness / NormalGL map is taken directly from its official 4K archive via verified HTTP Range responses and zip CRC validation. No upscaled 1K maps. Color is converted to neutral intensity matching the lower-tier grayscale mean and contrast; roughness remains linear grayscale matching the existing matte calibration. NormalGL remains OpenGL +Y RGB, JPEG high quality without chroma subsampling. Geometry, collision, physics and original calibrated material parameters unchanged. Solid-color instrument faces, polished metal, markings and screen are intentionally untextured as before; no AO or metallic maps fabricated or newly assigned for materials which previously did not use them.

See manifest.json for exact verified native dimensions, ZIP member names, archive URL, source and final SHA256 and output byte counts for successfully completed maps. Source derivative generator: tools/download_cabin_4k.py. Incomplete/missing files should fall back to lower tier rather than being presented as verified 4K.

## Final freeze
12 verified native-resolution maps, 46465693 bytes; 7 native source maps and 5 color-derived estimates. Derived maps provide approximations based on actual native 4K color, not measured PBR. Source hash available only for completed archive manifests; final output SHA256 for every map. Final complete inventory: final_inventory.json. Missing and using original lower-tier fallback: rubber_color.jpg, rubber_roughness.jpg, rubber_normalgl.jpg.
