extends SceneTree
# Independent real-key-event pedal QA; no permanent control settings modified.
var failures:int=0
var c
var scene

func _initialize()->void:_run.call_deferred()

func check(ok:bool,label:String)->void:
	print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1

func key(code:int,pressed:bool)->void:
	var e:=InputEventKey.new()
	e.physical_keycode=code
	e.keycode=code
	e.pressed=pressed
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func frames(n:int)->void:
	for i in range(n):await physics_frame

func _run()->void:
	scene=load("res://main.tscn").instantiate()
	root.add_child(scene)
	await frames(24)
	c=scene.car
	c.control_profile="laptop"
	c._apply_profile_bindings()
	c.control_override=false
	c.start_engine()
	c.gear=0
	await frames(90)
	var rpm_idle:float=c.rpm
	key(KEY_D,true)
	await frames(8)
	var tap_early:float=c.throttle
	var output_early:float=c.effective_throttle
	await frames(16)
	var tap_late:float=c.throttle
	check(tap_early>0.01 and tap_early<0.7 and tap_late>tap_early and tap_late<1.0,"D short vs longer press yields continuous pedal travel %.3f -> %.3f"%[tap_early,tap_late])
	check(output_early<tap_early and output_early>=0.0,"Engine throttle lags pedal position %.3f vs %.3f"%[output_early,tap_early])
	await frames(180)
	check(c.throttle>0.98 and c.effective_throttle>0.95 and c.rpm>rpm_idle+500,"Hold D reaches full pedal and real RPM response")
	var pedal_full:float=c.pedal_meshes[2].rotation.x
	key(KEY_D,false)
	await frames(8)
	var release_early:float=c.throttle
	var release_angle:float=c.pedal_meshes[2].rotation.x
	await frames(180)
	check(release_early>0.01 and release_early<0.99 and c.throttle<0.01 and c.effective_throttle<0.02,"Pedal smoothly springs back, not binary release %.3f"%release_early)
	check(absf(pedal_full-release_angle)>0.015 and absf(pedal_full-c.pedal_meshes[2].rotation.x)>0.2,"Physical pedal mesh tracks actual analog-simulated pedal")
	key(KEY_C,true)
	await frames(180)
	check(c.throttle>0.12 and c.throttle<0.45,"C fine gas stabilizes at partial travel %.3f"%c.throttle)
	check(c.effective_throttle>0.12 and c.effective_throttle<0.45,"C fine gas affects physical engine throttle")
	key(KEY_D,true)
	await frames(65)
	check(c.throttle>0.45,"Full gas supersedes gentle gas")
	key(KEY_D,false)
	await frames(180)
	check(c.throttle>0.12 and c.throttle<0.45,"Releasing D while C held returns to partial gas")
	key(KEY_C,false)
	await frames(180)
	# Brake pedal travel and hydraulic pressure separate; after full press pressure follows.
	key(KEY_S,true)
	await frames(4)
	var brake_initial:float=c.brake
	var pressure_initial:float=c.brake_pressure
	await frames(60)
	check(brake_initial>0.0 and brake_initial<0.95 and c.brake>0.98 and c.brake_pressure>0.98,"Brake ramps from %.3f (pressure %.3f) to full"%[brake_initial,pressure_initial])
	key(KEY_S,false)
	await frames(60)
	check(c.brake<0.02 and c.brake_pressure<0.02,"Brake release removes hydraulic pressure")
	# Explicit control override remains suitable for deterministic drivetrain tests.
	c.control_override=true
	c.throttle_cmd=0.37
	await frames(45)
	var mapped:float=0.62*0.37+0.38*pow(0.37,1.8)
	check(absf(c.throttle-0.37)<0.001 and absf(c.requested_throttle-mapped)<0.001 and absf(c.effective_throttle-mapped)<0.025,"Exact analog override retains pedal travel and mapped engine request")
	print("PEDAL QA failures=",failures)
	quit(1 if failures>0 else 0)

