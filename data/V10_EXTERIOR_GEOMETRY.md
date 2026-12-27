# DriveLab 1.0: exterior geometry refinements

Reference: user-supplied photographs of LADA Granta FL sedan. This remains
a reference-based procedural model, not an exact manufacturer CAD model.
The previous RC8 body, wheel/suspension layout, physics, cabin, sound,
controls, mirror cameras and viewport updates are preserved.

## Changes
- Upper and lower grille bars have round cross-sections, taper and shallow
  axial relief on the curved fascia; there is a separate silver central edge.
  Central oval chrome badge has an original stylized sail silhouette in relief.
- Headlamp assemblies have four shallow stepped/faceted reflector bowls and
  lamp sockets, and two continuously domed transparent outer lenses. No new
  emitters or SpotLight nodes; original operational high/low/position,
  indicators, rear lights, brake and reverse arrays are unchanged.
- Lightly bowed windshield and rear-window ceramic edges, wider curved window
  rails/pillars; the windshield bow remains only 9 mm maximum. Original
  camera and wiper pivot positions preserved.
- Side sill pressed relief, actual curved pull handles above recessed pockets,
  driver handle key insert, right-side fuel-door seam and front/rear bumper
  shutlines, transverse hood closure and restrained boot shutline. New detail
  adheres to existing curved surface rather than adding free-floating blocks.
- RC8 bevelled wheel, tread, brake-disc and mirror/wiper geometry unchanged.

The patch adds visible contour and shape details rather than more triangles
on flat body surfaces. The 34 named new meshes alone contain 23,070 triangles.
Actual full headless vehicle construction: 0 degenerate triangles,
0 nonfinite vertices in those named meshes. All existing controls and
physical parameters are untouched.

Regression:
```
Godot --headless --path . --script res://scripts/vehicle.gd --check-only
Godot --headless --path . --script res://tests/v10_detail_test.gd
```
Both passed during development. Full construction verifies headlamp arrays
[2,2,2,4,2,2,2] for low, high, position, indicator, brake, rear position and
reverse respectively; three mirrors, two wiper pivots, four wheel carriers.
Actual daylight/night rendering and performance measured in the final
integrated 1.0 audit; geometry counts alone are not a visual fidelity claim.
