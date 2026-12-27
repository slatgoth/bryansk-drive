extends Node
## Deterministic keyboard/accelerator QA, callable by the main game's --throttle-test
## and standalone test harness. Does not write the user's controls.cfg.
const Car=preload("res://scripts/vehicle.gd")
var car:Car
func push(code:int,pressed:bool)->void:
	var e:=InputEventKey.new();e.physical_keycode=code;e.keycode=code;e.pressed=pressed
	Input.parse_input_event(e);Input.flush_buffered_events()
func ticks(n:int)->void:
	for i:int in range(n):await get_tree().physics_frame
func release_all()->void:
	for k:int in [KEY_A,KEY_S,KEY_D,KEY_C,KEY_G]:push(k,false)
func prepare(speed:=0.0)->void:
	release_all()
	car.reset_at(Vector3(2000,0.66,0))
	car.control_override=false;car.control_profile="laptop";car.set_gas_profile("soft")
	car.set_surface_mode("dry")
	await ticks(90)
	car.running=true;car.omega=850.0*TAU/60.0;car.stall_time=0.0
	if speed>0.0:
		car.gear=1;car.clutch=0.0;car.virtual_clutch_hold=true;car.handbrake=false;car.parking_pressure=0.0
		car.linear_velocity=Vector3(0,0,-speed/3.6)
		PhysicsServer3D.body_set_state(car.get_rid(),PhysicsServer3D.BODY_STATE_LINEAR_VELOCITY,car.linear_velocity)
		for i:int in range(4):car.wheel_omegas[i]=speed/3.6/car.wheel_radius
		car.output_omega=car.wheel_omegas[0]
		car.omega=car.output_omega*float(car.spec.gear_ratios[2])*float(car.spec.final_drive)
	await ticks(8)
func tap_sample(n:int,profile:="soft",keycode:=KEY_D)->Dictionary:
	await prepare()
	car.set_gas_profile(profile)
	var idle:=car.rpm
	push(keycode,true)
	await ticks(n)
	var result:Dictionary={"pedal":car.throttle,"request":car.requested_throttle,"filtered":car.effective_throttle,"rpm_delta":car.rpm-idle}
	push(keycode,false)
	await ticks(42)
	result["release_pedal"]=car.throttle;result["release_request"]=car.effective_throttle
	return result
func low_speed_sample(keycode:int,n:int)->Dictionary:
	await prepare(7.0)
	var initial:=car.speed_kmh();var start:=car.global_position
	push(keycode,true);await ticks(n)
	var result:Dictionary={"pedal":car.throttle,"request":car.requested_throttle,"speed_delta":car.speed_kmh()-initial,"advance":car.global_position.distance_to(start),"running":car.running}
	push(keycode,false);await ticks(36)
	return result
func run(existing_car:Car)->void:
	car=existing_car
	var floor:=StaticBody3D.new();get_tree().root.add_child(floor);floor.position=Vector3(2000,-0.1,0)
	var shape:=CollisionShape3D.new();var b:=BoxShape3D.new();b.size=Vector3(250,0.2,250);shape.shape=b;floor.add_child(shape)
	var tap:=await tap_sample(12)
	var medium:=await tap_sample(30)
	var long_press:=await tap_sample(150)
	var gentle:=await tap_sample(120,"soft",KEY_C)
	var normal:=await tap_sample(30,"normal")
	var quick:=await tap_sample(30,"quick")
	var creep:=await low_speed_sample(KEY_C,70)
	var low_tap:=await low_speed_sample(KEY_D,12)
	var low_full:=await low_speed_sample(KEY_D,150)
	await prepare(20.0);push(KEY_S,true);await ticks(36)
	var brake_ok:=car.brake>0.96 and car.brake_pressure>0.96
	push(KEY_S,false);release_all()
	print("THROTTLE_TAP_100MS ",tap," 250MS ",medium," 1250MS ",long_press)
	print("THROTTLE_FINE ",gentle," NORMAL ",normal," QUICK ",quick)
	print("THROTTLE_LOW_SPEED tap=",low_tap," C=",creep," full=",low_full," brake=",brake_ok)
	var ok:=float(tap.pedal)>0.025 and float(tap.pedal)<0.075 and float(medium.pedal)>float(tap.pedal)*1.8 and float(long_press.pedal)>0.98 and float(long_press.request)>0.98 and float(gentle.pedal)>0.26 and float(gentle.pedal)<0.29 and float(gentle.request)<0.24 and float(long_press.release_pedal)<0.015 and float(long_press.release_request)<0.12 and float(quick.pedal)>float(normal.pedal) and float(normal.pedal)>float(medium.pedal) and bool(creep.running) and bool(low_full.running) and float(low_full.speed_delta)>float(creep.speed_delta)+3.0 and absf(float(low_tap.speed_delta))<1.5 and brake_ok
	print("THROTTLE_RESULT pass=",ok)
	get_tree().quit(0 if ok else 1)
