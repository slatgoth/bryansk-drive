# DriveLab 1.1 — visible suspension mechanics

Module: `scripts/vehicle_suspension_visual.gd`, a visual-only child of the
player car. It never writes the drivetrain or raycast/tire forces, adds no
colliders or rigid bodies and never changes the wheel carrier transforms.
It reads the four actual wheel carrier positions and front yaw, including
Ackermann steering calculated by the driving model.

## Architecture / geometry

Front: McPherson-inspired upright/knuckle, telescopic damper body and steel
piston, concentric helical spring plus seats, body top mount, dust bellows,
lower triangular arm with bushings/ball joint, stabilizer bar/drop link,
steering rack and tie rods, CV driveshafts with rubber boots.

Rear: semi-independent twist beam with longitudinal trailing arms connecting
chassis bushings to rear hub carriers, pressed cross member whose endpoints
track both rear corners, telescopic dampers and concentric springs with seats.
Rear spring is around the damper rather than beside it: the Granta design
uses a spring lower seat on the damper body and upper seat against body.

Reference: AVTOVAZ Granta 2190/2191 parts catalogue, rear suspension:
https://www.lada24.sk/image/catalog/KND/Parts%20Catalogue%202191.pdf#page=161
Technical corroboration:
https://autoinstruction.ru/AvtoVAZ/Granta/2190/chassis/rsusp/200016

All dimensions are procedural visual approximations, not factory CAD.
The nominal raycast travel range of the existing model (~0.10–0.56 m) is wider
than nominal real vehicle suspension travel, so the extreme visual coil
extension likewise exceeds an exact stock component. The arm and beam
motion follows the available simulation positions; this is not a new
multi-body suspension solver.

The helical meshes have 160 axial segments and 8 segments around wire,
a fixed radial dimension and animated axial pitch. Body and piston ends
update every frame using local-space link transforms. Front rack tie rod and
CV shaft follow yaw + travel; rear beam follows unequal rear travel.
82 mesh parts; no per-frame mesh allocation. Standard metallic/paint/rubber
materials. Player-only layer (2), same as wheel meshes; no mirror recursion.

## Integration API

```gdscript
var suspension=preload("res://scripts/vehicle_suspension_visual.gd").new()
add_child(suspension)
suspension.setup(self) # after _make_car
suspension.update_visuals() # after wheel carrier transforms have been set
var telemetry=suspension.status() # initialized/corners/rear_beam_length
```

Corners report actual travel, steering yaw, shock length, spring length and
hub position. Independent isolated test:
`Godot --headless --path . --script res://tests/suspension_visual_test.gd`.

18 checks passed: all corners, front shafts vs rear beam, full bump/droop
movement, monotonic damper and coil compression, steering tie motion,
rear asymmetric crossbeam endpoints, finite transforms. Full solver range:
front shock 0.277–0.720m, coil 0.128–0.566m; rear shock 0.273–0.723m, coil
0.129–0.574m. No claim that these are stock Granta service limits.
Final actual in-game underbody/wheel-well visual and performance audit is
performed by integration owner.
