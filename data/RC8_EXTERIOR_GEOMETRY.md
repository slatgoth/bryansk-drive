# DriveLab RC8 exterior geometry

Scope: original procedural Granta FL-inspired body, not manufacturer CAD or scanned mesh. Reference dimensions and wheelbase unchanged; no physics/collision/vehicle-control changes; independent wheel, mirror and wiper work excluded.

- Continuous Hermite longitudinal stations, 65-point curved transverse profile versus 17 points, clamped to 1.700 m nominal overall body width. Existing cabin openings preserved at identical contour segments; longer hood/deck crowns and rounded shoulders.
- Circular-angle sampling along the existing elliptical fender openings (49 positions per arch) supplements the regular longitudinal mesh, giving better curvature at sill endings. Existing inner liners remain; visual confirmation required at full lock and suspension compression.
- Front/rear fascia and lamps share body curvature in two dimensions rather than layering on a planar cap. Molded trim/lens edge strips have actual 1.4 mm bevels and surface normals, and remain within prior lamp state logic. PBR materials untouched. Hood shutline follows actual profile rather than estimated surface height.
- Roof 33 x 25 curved grid (previously 17 x 13), maintaining perimeter, glass and interior clearance. No camera edits.
- Offline geometry construction test: 8,372 -> 38,656 triangles for body/pan/caps; shell subtree 124,468 -> 161,078 triangles, same direct mesh/node count (290), prior to integration of other RC8 work. This is measured in the isolated patched source, not a count for the final combined release.
- Test: private tests/audit/rc8_exterior/geometry_check.gd ran real procedural construction via headless Godot with no errors. Root's integrated visual validation is separate. Apply script: tools/rc8_exterior_patch.py (once, to original RC7 vehicle.gd).
