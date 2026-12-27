# RC8 world geometry

Original shared meshes in scripts/world_geometry.gd. City geometry uses batched MultiMeshes grouped by existing spatial chunks; road and building collision geometry, course dimensions, route graph and NPC collision shapes are unchanged.

- 600 existing roadside tree positions: two deterministic crown variants, irregular radial perturbation, 360 actual folded leaf blades per crown, vertex-color shading and a generated seamless leaf/midrib microtexture. Each crown is 3,120 triangles (up from the initial RC8 2,880-triangle lobe crown), within the original nominal diameter, instanced and culled at 550 m as previously. 1.872 million nominal canopy triangles city-wide; this does not equal simultaneously visible triangles. Added 1,800 branch instances, 24-segment tapered trunks and poles. Existing 160 pole positions retained.
- 2,469 projected window sills and 262 roof cornices near the existing spawn area, matching the tiled facade module; no additional collision. More distant facades use their existing textured module. No arbitrary tessellation of flat roads/walls.
- A generic sedan silhouette shared by city and training NPCs, with 304 body triangles, 10 glass triangles, rounded 32-segment tires and rims, actual wheel arch profile and sloped windshield. This is a training traffic proxy, not a measured model of a named commercial vehicle. NPC collision dimensions remain 1.72 × 1.45 × 4.0 m in city, and existing pad collider remains untouched.
- Rounded wayfinding sign posts; original training marker locations and exercise boundaries preserved.

All graphics are original procedural geometry/material texture, built without third-party model assets. Tree leaves are sparse silhouette/detail geometry over a textured core, not a complete botanical reconstruction, and no new wind animation or leaf-level shadows are claimed. Geometry count is nominal source triangle inventory; rendering performance and visibility require actual viewport measurement.

Independent scripts/world_geometry_qa.gd headless full city build **8/8 PASS**: shared crown variants and vertex shading, diameter bounds, sedan dimensions, valid glass/poles, full city scene construction, original tree and pole counts, actual NPC mesh and unchanged NPC collision shape.
