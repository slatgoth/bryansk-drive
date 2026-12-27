extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func key(code:int, pressed:bool, echo:bool=false, location:int=KEY_LOCATION_LEFT)->void:
	var e:=InputEventKey.new()
	e.physical_keycode=code
	e.keycode=code
	e.pressed=pressed
	e.echo=echo
	e.location=location
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func tap(code:int)->void:
	key(code,true)
	await process_frame
	key(code,false)
	await process_frame

func pause(sec:float)->void:
	await create_timer(sec).timeout

func _run()->void:
	var scene=load("res://main.tscn").instantiate()
	root.add_child(scene)
	await pause(0.7)
	var car=scene.car
	var results:Dictionary={}
	results.default_laptop=car.control_profile=="laptop" and car.get_steering_label()=="J / L"
	key(KEY_A,true)
	key(KEY_S,true)
	await pause(0.25)
	results.pedals=car.clutch>0.95 and car.brake>0.95
	await tap(KEY_R)
	await tap(KEY_W)
	await pause(0.35)
	results.reverse=car.running and car.gear==-1 and car.wiper_mode==0
	await tap(KEY_E)
	await pause(0.35)
	results.neutral=car.gear==0
	key(KEY_CTRL,true)
	# A was held before Ctrl, and OS auto-repeat sends further A key events.
	key(KEY_A,true,true)
	await process_frame
	key(KEY_CTRL,false)
	await pause(0.35)
	results.ctrl_reverse=car.gear==-1 and car.clutch>0.95
	key(KEY_ALT,true)
	key(KEY_A,true,true)
	await process_frame
	key(KEY_ALT,false)
	await pause(0.35)
	results.alt_neutral=car.gear==0 and car.clutch>0.95
	key(KEY_ALT,true)
	await pause(0.28)
	key(KEY_ALT,true,true)
	await pause(0.28)
	results.no_repeat=car.gear==0
	key(KEY_ALT,false)
	await pause(0.35)
	results.release_once=car.gear==1
	key(KEY_CTRL,true)
	await tap(KEY_J)
	key(KEY_CTRL,false)
	await pause(0.35)
	results.chord_cancel=car.gear==1
	key(KEY_CTRL,true,false,KEY_LOCATION_RIGHT)
	key(KEY_CTRL,false,false,KEY_LOCATION_RIGHT)
	await pause(0.35)
	results.right_modifier_ignored=car.gear==1
	await tap(KEY_CTRL)
	await pause(0.35)
	key(KEY_C,true)
	await pause(0.55)
	results.fine_gas=absf(car.throttle-0.28)<0.02 and car.rpm>float(car.spec.idle_rpm)
	key(KEY_C,false)
	key(KEY_D,true)
	await pause(0.85)
	results.full_gas=car.throttle>0.90
	key(KEY_D,false)
	key(KEY_J,true)
	await pause(0.25)
	results.left=car.steer< -0.3 and absf(car.camera_inside.rotation.y)<0.05
	key(KEY_J,false)
	await pause(0.30)
	key(KEY_L,true)
	await pause(0.25)
	results.right=car.steer>0.3 and car.light_mode==0
	key(KEY_L,false)
	await pause(0.35)
	key(KEY_U,true)
	await pause(0.30)
	results.look_left=car.camera_inside.rotation.y>0.45 and absf(car.steer)<0.05
	key(KEY_U,false)
	await pause(0.55)
	key(KEY_O,true)
	await pause(0.3)
	results.look_right=car.camera_inside.rotation.y< -0.45 and absf(car.steer)<0.05
	key(KEY_O,false)
	await tap(KEY_I)
	await tap(KEY_Y)
	results.accessories=car.light_mode==1 and car.wiper_mode==1
	await tap(KEY_V)
	key(KEY_A,false)
	key(KEY_K,true)
	await pause(0.65)
	key(KEY_K,false)
	var clutch_held:float=car.clutch
	await pause(0.55)
	results.precision=car.virtual_clutch_hold and clutch_held<0.92 and clutch_held>0.10 and absf(clutch_held-car.clutch)<0.02
	await tap(KEY_F4)
	await tap(KEY_COMMA)
	await tap(KEY_PERIOD)
	results.remap=car.custom_left==KEY_COMMA and car.custom_right==KEY_PERIOD
	await tap(KEY_M)
	results.swap_classic=car.control_profile=="classic" and car.custom_left==0 and car.get_steering_label()=="Num4 / Num6"
	key(KEY_KP_6,true)
	await pause(0.25)
	results.old_num=car.steer>0.3
	key(KEY_KP_6,false)
	await tap(KEY_L)
	results.old_light=car.light_mode==2
	await tap(KEY_M)
	results.return_remap=car.control_profile=="laptop" and car.custom_left==KEY_COMMA and car.custom_right==KEY_PERIOD
	car._save_controls("user://drivelab-controls-test.cfg")
	car.control_profile="classic"
	car.laptop_left=0
	car.laptop_right=0
	car._load_controls("user://drivelab-controls-test.cfg")
	results.persistence=car.control_profile=="laptop" and car.custom_left==KEY_COMMA and car.custom_right==KEY_PERIOD
	key(KEY_S,false)
	var ok:=true
	for value in results.values(): ok=ok and bool(value)
	print("LAPTOP CONTROLS "+str(results))
	quit(0 if ok else 1)
