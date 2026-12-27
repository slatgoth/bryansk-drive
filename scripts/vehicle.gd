extends RigidBody3D
const ExteriorMaterials=preload("res://scripts/exterior_materials.gd")
const AudioMix=preload("res://scripts/audio_mix.gd")
const EngineAudio=preload("res://scripts/vehicle_engine_audio.gd")
const CabinAudio=preload("res://scripts/vehicle_cabin_audio.gd")
const RoadAudio=preload("res://scripts/vehicle_road_audio.gd")
const VehicleDamage=preload("res://scripts/vehicle_damage.gd")
const SuspensionVisual=preload("res://scripts/vehicle_suspension_visual.gd")
const InspectionCamera=preload("res://scripts/vehicle_inspection_camera.gd")

# Prototype: independent wheel suspension + tire forces + clutch/engine dynamics.
var spec: Dictionary
var car_name := "Granta — МКПП"
var gear: int = 0
var rpm: float = 0.0
var locked_rpm:float=0.0
var limiter_cut:=false
var omega: float = 0.0
var running := false
var stalled := false
var handbrake := true
var belt := false
var indicator: int = 0
var headlights := false
var light_mode:=0 # off, position, low, high
var wiper_mode:=0 # off, intermittent, normal, fast
var wiper_progress:=0.0
var wiper_wait:=0.0
var washer_time:=0.0
var wiper_direction:=1.0
var wiper_pivots:Array[Node3D]=[]
var wiper_parked:=true
var front_position:Array[MeshInstance3D]=[]
var front_low:Array[MeshInstance3D]=[]
var front_high:Array[MeshInstance3D]=[]
var rear_position:Array[MeshInstance3D]=[]
var reverse_lights:Array[MeshInstance3D]=[]
var cabin_lights:Dictionary={}
var cabin_fill:OmniLight3D
var daylight_cabin:=true
var gauge_backlights:Array[StandardMaterial3D]=[]
var belt_fastened:Node3D
var belt_loose:Node3D
var handbrake_lever:Node3D
var left_stalk:Node3D
var right_stalk:Node3D
var light_knob:Node3D
var hazard_button:MeshInstance3D
var hazard_on_mat:StandardMaterial3D
var hazard_off_mat:StandardMaterial3D
var blink_clock:=0.0
var blink_on:=false
var blink_click:=0.0
var last_indicator:=0
var hazard_previous:=0
var signal_turned:=false
var signal_start_yaw:=0.0
var signal_heading_accum:=0.0
var belt_beep_clock:=0.0
var belt_beep_on:=false
var orbit_yaw:=0.0
var orbit_pitch:=0.27
var orbit_distance:=6.0
var mirror_mounts:Array[Node3D]=[]
var mirror_refresh:Array[float]=[]
# All three rear cameras share one cheap Environment override, not a second world.
var mirror_environment:Environment
var mirror_environment_signature:Array=[]
var mirror_environment_timer:=0.0
const MIRROR_REFRESH_INTERVAL:=1.0/30.0
var mirrors_external_last:=true
var orbit_probe:=SphereShape3D.new()
var mirror_yaws:Array[float]=[]
var shell_model:Node3D
var damage_model:Node
var suspension:Node3D
var inspection:Node
var cabin_scale:=0.74
var cabin_y_offset:=0.01
var throttle := 0.0
var brake := 0.0
var clutch := 1.0 # 1 = pedal fully depressed
var steer := 0.0
var assist := false
var pending_shift: int=0
var pending_start:=false
var control_hint: String=""
var hint_timeout:=0.0
# Separate keyboard layouts: legacy settings survive switching profiles.
var control_profile:String="laptop"
var shift_modifier:int=0
var shift_modifier_started:int=0
var laptop_left:int=0
var laptop_right:int=0
var classic_left:int=0
var classic_right:int=0
var custom_left:int=0
var custom_right:int=0
var binding_stage:int=0
var binding_left_candidate:int=0
var steer_held:Dictionary={}
var input_left:=false
var input_right:=false
var virtual_clutch_hold := false
var camera_external := false
var wheel_radius: float = 0.289
var wheelbase: float = 2.476
var track: float = 1.43
var wheel_mounts: Array[Vector3] = []
var wheel_visuals: Array[Node3D] = []
var wheel_spin: Array[float] = [0.0, 0.0, 0.0, 0.0]
var wheel_omegas: Array[float]=[0.0,0.0,0.0,0.0]
var wheel_slips: Array[float]=[0.0,0.0,0.0,0.0]
# Angles in radians, combined utilization measured from the actual integrated contact impulses.
var wheel_slip_angles:Array[float]=[0.0,0.0,0.0,0.0]
var wheel_combined_slips:Array[float]=[0.0,0.0,0.0,0.0]
var wheel_grip_usage:Array[float]=[0.0,0.0,0.0,0.0]
var wheel_skid:Array[float]=[0.0,0.0,0.0,0.0]
var max_lateral_slip_deg:=0.0
var max_combined_slip:=0.0
var skid_intensity:=0.0
var surface_mode: String="dry"
var surface_mu_scale:=1.0
var wheel_loads: Array[float]=[0.0,0.0,0.0,0.0]
var contact_mu_scale: Array[float]=[1.0,1.0,1.0,1.0]
var axle_torques: Array[float]=[0.0,0.0]
var output_omega:=0.0
var shaft_twist:=0.0
var shaft_torque:=0.0
var oil_temp:=25.0
var shift_remaining:=0.0
var max_overrev:=0.0
var engine_net_torque:=0.0
var fuel_cut:=false
var max_slip:=0.0
var diff_mode: String="open"
var diagnostic:=false
var abs_enabled:=true
var abs_mod:Array[float]=[1.0,1.0,1.0,1.0]
var abs_active:=false
var speed_needle:Node3D
var rpm_needle:Node3D
var gear_lever:Node3D
var pedal_meshes:Array[Node3D]=[]
var torque_steer_angle:=0.0
var lash_impact:=0.0
var blink_parts: Array[MeshInstance3D] = []
var brake_lights: Array[MeshInstance3D] = []
var steering_wheel: Node3D
var lamps: Array[SpotLight3D] = []
var engine_audio:Node
var cabin_audio:Node
var road_audio:Node
var mirror_views: Array[SubViewport] = []
var mirror_cams: Array[Camera3D] = []
var mirror_offsets: Array[Vector3] = []
var camera_inside: Camera3D
var camera_outside: Camera3D
var dash_speed: Label3D
var dash_gear: Label3D
var dash_rpm: Label3D
var last_clutch_torque := 0.0
var clutch_capacity := 0.0
var clutch_slip_rpm := 0.0
var clutch_temp := 25.0
var clutch_heat_w := 0.0
var engine_load := 0.0
var engine_vibration := 0.0
# Virtual accelerator travel (throttle) is distinct from ECU torque request.
# A digital key reports down/up, not force: time-held shapes simulated travel.
var effective_throttle := 0.0
var requested_throttle:=0.0
var gas_hold_seconds:=0.0
var gas_profile:String="soft"
var idle_torque := 0.0
var stall_time := 0.0
var vibration_phase := 0.0
var uphill_force := 0.0
var wheel_drive_force := 0.0
# A real driver-seat viewpoint: forward a little and below the headliner.
# Camera framing tuned from rendered hill/course views, no body geometry hidden.
const DRIVER_EYE_DEFAULT := Vector3(-0.39,0.715,-0.08)
const DRIVER_FOV_DEFAULT:=68.0
const DRIVER_PITCH_DEFAULT:=-0.12
var camera_base := DRIVER_EYE_DEFAULT
var brake_pressure := 0.0
var parking_pressure := 1.0
var grounded := 0
var reset_pending:=false
var reset_transform:=Transform3D.IDENTITY
var control_override := false
var throttle_cmd := 0.0
var brake_cmd := 0.0
var clutch_cmd := 1.0
var steer_cmd := 0.0

func _ready() -> void:
	_load_controls()
	spec = JSON.parse_string(FileAccess.get_file_as_string("res://data/granta.json"))
	mass = float(spec.mass)
	diff_mode=str(spec.differential_mode)
	wheel_radius = float(spec.wheel_radius)
	wheelbase = float(spec.wheelbase)
	track = float(spec.front_track)
	linear_damp_mode=RigidBody3D.DAMP_MODE_REPLACE
	linear_damp = 0.0
	# Small unmodelled bushing/aero dissipation only; no yaw stabilization or drift assist.
	angular_damp_mode=RigidBody3D.DAMP_MODE_REPLACE
	angular_damp = 0.06
	can_sleep = false
	continuous_cd = true
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0, -0.07, (0.5-float(spec.front_weight_fraction))*wheelbase)
	wheel_mounts = [Vector3(-track/2.0, 0.1, -wheelbase/2.0), Vector3(track/2.0, 0.1, -wheelbase/2.0), Vector3(-float(spec.rear_track)/2.0, 0.1, wheelbase/2.0), Vector3(float(spec.rear_track)/2.0, 0.1, wheelbase/2.0)]
	var shape := CollisionShape3D.new()
	var hull := BoxShape3D.new()
	hull.size = Vector3(1.63, 0.61, 4.12)
	shape.shape = hull
	shape.position = Vector3(0, 0.20, 0)
	add_child(shape)
	_make_car()
	contact_monitor=true
	max_contacts_reported=8
	damage_model=VehicleDamage.new()
	damage_model.name="VehicleDamage"
	add_child(damage_model)
	damage_model.setup(self,shell_model)
	damage_model.damaged.connect(_on_collision_damage)
	suspension=SuspensionVisual.new()
	add_child(suspension)
	suspension.setup(self)
	inspection=InspectionCamera.new()
	inspection.name="InspectionCamera"
	add_child(inspection)
	if DisplayServer.get_name()!="headless":
		_setup_audio()

func _setup_audio()->void:
	AudioMix.ensure()
	engine_audio=EngineAudio.new()
	engine_audio.name="EngineAudio"
	add_child(engine_audio)
	engine_audio.setup(self)
	cabin_audio=CabinAudio.new()
	cabin_audio.name="CabinAudio"
	add_child(cabin_audio)
	cabin_audio.setup(self)
	road_audio=RoadAudio.new()
	road_audio.name="RoadAudio"
	add_child(road_audio)
	road_audio.setup(self)

func speed_kmh() -> float:
	return Vector2(linear_velocity.x, linear_velocity.z).length() * 3.6

func forward_speed() -> float:
	return linear_velocity.dot(-global_transform.basis.z)

func reset_at(pos: Vector3, heading: float = 0.0) -> void:
	reset_transform=Transform3D(Basis(Vector3.UP,heading),pos)
	reset_pending=true
	global_transform=reset_transform
	# Direct state write + one-shot integration prevents a moving RigidBody's
	# previous physics state from overriding a reset requested between ticks.
	PhysicsServer3D.body_set_state(get_rid(),PhysicsServer3D.BODY_STATE_TRANSFORM,reset_transform)
	PhysicsServer3D.body_set_state(get_rid(),PhysicsServer3D.BODY_STATE_LINEAR_VELOCITY,Vector3.ZERO)
	PhysicsServer3D.body_set_state(get_rid(),PhysicsServer3D.BODY_STATE_ANGULAR_VELOCITY,Vector3.ZERO)
	linear_velocity=Vector3.ZERO
	angular_velocity=Vector3.ZERO
	gear = 0
	running = false
	stalled = false
	omega = 0.0
	rpm = 0.0
	locked_rpm=0.0
	last_clutch_torque=0.0
	clutch_capacity=0.0
	clutch_slip_rpm=0.0
	clutch_temp=25.0
	clutch_heat_w=0.0
	engine_load=0.0
	engine_vibration=0.0
	effective_throttle=0.0
	requested_throttle=0.0
	gas_hold_seconds=0.0
	idle_torque=0.0
	stall_time=0.0
	brake_pressure=0.0
	parking_pressure=1.0
	uphill_force=0.0
	wheel_drive_force=0.0
	wheel_omegas.assign([0.0,0.0,0.0,0.0])
	wheel_spin.assign([0.0,0.0,0.0,0.0])
	wheel_slips.assign([0.0,0.0,0.0,0.0])
	wheel_slip_angles.assign([0.0,0.0,0.0,0.0])
	wheel_combined_slips.assign([0.0,0.0,0.0,0.0])
	wheel_grip_usage.assign([0.0,0.0,0.0,0.0])
	wheel_skid.assign([0.0,0.0,0.0,0.0])
	max_lateral_slip_deg=0.0
	max_combined_slip=0.0
	skid_intensity=0.0
	wheel_loads.assign([0.0,0.0,0.0,0.0])
	axle_torques.assign([0.0,0.0])
	output_omega=0.0
	shaft_twist=0.0
	shaft_torque=0.0
	oil_temp=25.0
	shift_remaining=0.0
	max_overrev=0.0
	max_slip=0.0
	torque_steer_angle=0.0
	lash_impact=0.0
	fuel_cut=false
	abs_mod.assign([1.0,1.0,1.0,1.0])
	abs_active=false
	handbrake = true
	clutch = 1.0
	throttle = 0.0
	brake = 0.0
	steer = 0.0
	indicator = 0
	last_indicator=0
	hazard_previous=0
	signal_turned=false
	signal_heading_accum=0.0
	blink_clock=0.0
	blink_on=false
	light_mode=0
	headlights=false
	wiper_mode=0
	wiper_progress=0.0
	wiper_direction=1.0
	wiper_wait=0.0
	washer_time=0.0
	belt=false
	pending_start=false
	pending_shift=0
	virtual_clutch_hold=false
	control_hint=""
	hint_timeout=0.0
	sleeping = false
	if panels!=null:panels.close_all(true)
	if damage_model!=null:damage_model.reset()
	if inspection!=null:inspection.reset(self)
	if road_audio!=null:road_audio.reset()
	if cabin_audio!=null and cabin_audio.has_method("reset_state"):cabin_audio.reset_state()
	if engine_audio!=null and engine_audio.has_method("reset_state"):engine_audio.reset_state()

func _integrate_forces(state:PhysicsDirectBodyState3D) -> void:
	if reset_pending:
		state.transform=reset_transform
		state.linear_velocity=Vector3.ZERO
		state.angular_velocity=Vector3.ZERO
		reset_pending=false
	elif damage_model!=null:
		damage_model.capture_contacts(state)


func _on_collision_damage(zone:String,severity:float,impulse_ns:float)->void:
	var names:Dictionary={"front":"передняя часть","rear":"задняя часть","left":"левый бок","right":"правый бок","roof":"крыша"}
	if severity>=0.18:tell("Повреждение: "+str(names.get(zone,zone))+" • %.1f кН·с"%(impulse_ns/1000.0))

func _legacy_control_test() -> bool:
	for arg in OS.get_cmdline_user_args():
		if arg.ends_with("-test") and arg!="--controls-test": return true
	return false

func _controls_path() -> String:
	return "user://controls.cfg"

func _load_controls(path:String="") -> void:
	if _legacy_control_test():
		control_profile="classic"
		return
	if "--controls-test" in OS.get_cmdline_user_args() and path.is_empty(): return
	var cfg:=ConfigFile.new()
	if cfg.load(_controls_path() if path.is_empty() else path)==OK:
		control_profile=str(cfg.get_value("controls","profile","laptop"))
		if control_profile!="classic": control_profile="laptop"
		var saved_gas:=str(cfg.get_value("controls","gas_profile","soft"))
		gas_profile=saved_gas if saved_gas in ["soft","normal","quick"] else "soft"
		classic_left=int(cfg.get_value("steering","left",0))
		classic_right=int(cfg.get_value("steering","right",0))
		laptop_left=int(cfg.get_value("laptop_steering","left",0))
		laptop_right=int(cfg.get_value("laptop_steering","right",0))
	_apply_profile_bindings()

func _apply_profile_bindings() -> void:
	shift_modifier=0
	custom_left=laptop_left if control_profile=="laptop" else classic_left
	custom_right=laptop_right if control_profile=="laptop" else classic_right
	steer_held.clear()

func _save_controls(path:String="") -> void:
	if (_legacy_control_test() or "--controls-test" in OS.get_cmdline_user_args()) and path.is_empty(): return
	var file:=_controls_path() if path.is_empty() else path
	var cfg:=ConfigFile.new()
	cfg.load(file)
	cfg.set_value("controls","profile",control_profile)
	cfg.set_value("controls","gas_profile",gas_profile)
	cfg.set_value("steering","left",classic_left)
	cfg.set_value("steering","right",classic_right)
	cfg.set_value("laptop_steering","left",laptop_left)
	cfg.set_value("laptop_steering","right",laptop_right)
	cfg.save(file)

func get_control_profile_label() -> String:
	return "Ноутбук" if control_profile=="laptop" else "Классика"

func get_steering_label() -> String:
	if custom_left!=0 and custom_right!=0:
		return OS.get_keycode_string(custom_left)+" / "+OS.get_keycode_string(custom_right)
	return "J / L" if control_profile=="laptop" else "Num4 / Num6"

func toggle_control_profile() -> void:
	if speed_kmh()>1.0:
		tell("Остановись, чтобы сменить управление.")
		return
	control_profile="classic" if control_profile=="laptop" else "laptop"
	_apply_profile_bindings()
	_save_controls()
	tell("Управление: "+get_control_profile_label()+"; руль "+get_steering_label())

func _steering_reserved(code:int) -> bool:
	var common:Array[int]=[KEY_A,KEY_S,KEY_D,KEY_Q,KEY_E,KEY_R,KEY_B,KEY_SPACE,KEY_Z,KEY_X,KEY_H,KEY_T,KEY_N,KEY_V,KEY_G,KEY_F,KEY_M,KEY_P,KEY_F1,KEY_F2,KEY_F3,KEY_F4,KEY_F5,KEY_F6,KEY_F7,KEY_F8,KEY_F9,KEY_F10,KEY_F12,KEY_TAB,KEY_BACKSPACE,KEY_1,KEY_2,KEY_3,KEY_4,KEY_5,KEY_8,KEY_9,KEY_0,KEY_7,KEY_MINUS,KEY_EQUAL,KEY_SEMICOLON,KEY_F11,KEY_PAGEUP,KEY_PAGEDOWN,KEY_HOME,KEY_END,KEY_INSERT,KEY_BRACKETLEFT,KEY_BRACKETRIGHT,KEY_CTRL,KEY_ALT]
	if code in common: return true
	if control_profile=="laptop": return code in [KEY_W,KEY_K,KEY_U,KEY_O,KEY_I,KEY_Y,KEY_C]
	return code in [KEY_L,KEY_W,KEY_J,KEY_K]

func key(code: int) -> bool:
	return Input.is_physical_key_pressed(code) or Input.is_key_pressed(code)

func _input(event: InputEvent) -> void:
	if camera_external and event is InputEventMouseMotion:
		if Input.mouse_mode==Input.MOUSE_MODE_CAPTURED or DisplayServer.get_name()=="headless":
			if inspection!=null:inspection.index=-1
			orbit_yaw=fposmod(orbit_yaw-event.relative.x*0.0038+PI,TAU)-PI
			orbit_pitch=clampf(orbit_pitch+event.relative.y*0.0038,0.04,1.30)
		return
	if camera_external and event is InputEventMouseButton and event.pressed:
		if event.button_index==MOUSE_BUTTON_WHEEL_UP: orbit_distance=maxf(3.2,orbit_distance-0.45)
		elif event.button_index==MOUSE_BUTTON_WHEEL_DOWN: orbit_distance=minf(10.0,orbit_distance+0.45)
		elif event.button_index==MOUSE_BUTTON_RIGHT or event.button_index==MOUSE_BUTTON_LEFT:
			if DisplayServer.get_name()!="headless": Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
		return
	if not event is InputEventKey: return
	var code:int=event.physical_keycode if event.physical_keycode!=0 else event.keycode
	if code==0: return
	# Shift only on standalone left Ctrl/Alt release; cancel chords and focus loss.
	if control_profile=="laptop" and binding_stage==0:
		if code==KEY_CTRL or code==KEY_ALT:
			if event.location==KEY_LOCATION_RIGHT:
				shift_modifier=0
				return
			if event.pressed and not event.echo:
				if shift_modifier!=0 or event.shift_pressed or event.meta_pressed or (code==KEY_CTRL and event.alt_pressed) or (code==KEY_ALT and event.ctrl_pressed):
					shift_modifier=0
				else:
					shift_modifier=code
					shift_modifier_started=Time.get_ticks_msec()
			elif not event.pressed:
				var direction:int=-1 if code==KEY_CTRL else 1
				var standalone:bool=shift_modifier==code and Time.get_ticks_msec()-shift_modifier_started<=850
				shift_modifier=0
				if standalone: shift(direction)
			return
		elif event.pressed and not event.echo and shift_modifier!=0: shift_modifier=0
	if event.pressed and not event.echo and code==KEY_F4:
		binding_stage=1
		binding_left_candidate=0
		steer_held.clear()
		tell("Настройка руля: нажми клавишу ВЛЕВО (Esc — отмена).")
		get_viewport().set_input_as_handled()
		return
	if binding_stage>0:
		get_viewport().set_input_as_handled()
		if not event.pressed or event.echo: return
		if code==KEY_ESCAPE:
			binding_stage=0
			tell("Настройка руля отменена.")
			return
		if _steering_reserved(code):
			tell("Клавиша уже используется. Выбери другую для руля.")
			return
		if binding_stage==1:
			binding_left_candidate=code
			binding_stage=2
			tell("Влево: "+OS.get_keycode_string(code)+" • теперь нажми ВПРАВО.")
		elif binding_stage==2:
			if code==binding_left_candidate:
				tell("Нужны разные клавиши. Нажми другую для поворота вправо.")
				return
			custom_left=binding_left_candidate
			custom_right=code
			binding_stage=0
			steer_held.clear()
			if control_profile=="laptop":
				laptop_left=custom_left
				laptop_right=custom_right
			else:
				classic_left=custom_left
				classic_right=custom_right
			_save_controls()
			tell("Руль: "+OS.get_keycode_string(custom_left)+" / "+OS.get_keycode_string(custom_right))
		return
	if event.pressed and not event.echo and event.shift_pressed and code>=KEY_0 and code<=KEY_8:
		get_viewport().set_input_as_handled()
		_mechanics_shortcut(code)
		return
	var watched: Array[int]=[KEY_KP_4,KEY_KP_6,KEY_KP_7,KEY_KP_9,KEY_LEFT,KEY_RIGHT,KEY_U,KEY_O,KEY_6,KEY_J,KEY_L,custom_left,custom_right]
	for k in [code,event.keycode,event.physical_keycode]:
		if k!=0 and k in watched:
			if event.pressed:
				steer_held[k]=true
			else:
				steer_held.erase(k)

func _notification(what:int) -> void:
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT:
		shift_modifier=0
		steer_held.clear()
		if DisplayServer.get_name()!="headless": Input.mouse_mode=Input.MOUSE_MODE_VISIBLE

func steering_pressed(code:int) -> bool:
	return code!=0 and (steer_held.has(code) or key(code))

func read_steering() -> float:
	if binding_stage>0: return 0.0
	var left_codes:Array[int]=[KEY_KP_4,KEY_LEFT,KEY_KP_7]
	var right_codes:Array[int]=[KEY_KP_6,KEY_RIGHT,KEY_KP_9,KEY_6]
	left_codes.append(KEY_J if control_profile=="laptop" else KEY_U)
	right_codes.append(KEY_L if control_profile=="laptop" else KEY_O)
	if custom_left!=0:
		right_codes.erase(custom_left)
		left_codes.append(custom_left)
	if custom_right!=0:
		left_codes.erase(custom_right)
		right_codes.append(custom_right)
	input_left=false
	input_right=false
	for k in left_codes:
		if steering_pressed(k): input_left=true
	for k in right_codes:
		if steering_pressed(k): input_right=true
	return float(int(input_right)-int(input_left))

func tell(msg: String) -> void:
	control_hint=msg
	hint_timeout=3.0

func start_engine() -> bool:
	if running: return true
	if gear != 0 and clutch < 0.78:
		return false
	running=true
	stalled=false
	omega=float(spec.idle_rpm)*TAU/60.0
	rpm=float(spec.idle_rpm)
	idle_torque=19.0+0.030*omega
	stall_time=0.0
	pending_start=false
	tell("Двигатель запущен.")
	return true

func request_start() -> void:
	if running:
		tell("Двигатель уже работает.")
		return
	if start_engine():
		return
	pending_start=true
	tell("Чтобы завести на передаче, зажми A (сцепление).")

func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	var code: int=event.physical_keycode if event.physical_keycode!=0 else event.keycode
	if code==KEY_M:
		toggle_control_profile()
		return
	if control_profile=="laptop":
		# Map the laptop-only actions into the existing physical controls.
		if code==KEY_L or code==KEY_J: return
		if code==KEY_W: code=KEY_Q
		elif code==KEY_I: code=KEY_L
		elif code==KEY_Y: code=KEY_W
	match code:
		KEY_SEMICOLON:
			if cabin_audio!=null:cabin_audio.horn()
		KEY_R: request_start()
		KEY_E: shift(1)
		KEY_Q: shift(-1)
		KEY_SPACE:
			handbrake = not handbrake
			tell("Ручник затянут." if handbrake else "Ручник отпущен.")
		KEY_B: belt = not belt
		KEY_Z: select_signal(-1)
		KEY_X: select_signal(1)
		KEY_H:
			if indicator==2: indicator=hazard_previous
			else:
				hazard_previous=indicator
				indicator=2
		KEY_L:
			light_mode=(light_mode+1)%4
			headlights=light_mode>=2
			tell(["Свет выключен","Габариты","Ближний свет","Дальний свет"][light_mode])
		KEY_W:
			wiper_mode=(wiper_mode+1)%4
			tell(["Дворники: выкл.","Дворники: интервал","Дворники: медленно","Дворники: быстро"][wiper_mode])
		KEY_T:
			washer_time=2.0
			tell("Короткий цикл очистки.")
		KEY_V:
			virtual_clutch_hold = not virtual_clutch_hold
			tell("Сцепление удерживается: A нажимает, G отпускает." if virtual_clutch_hold else "Сцепление отпускается плавно.")
		KEY_F:
			set_external_camera(not camera_external)
		KEY_PAGEUP: adjust_driver_eye(Vector3(0,0.015,0))
		KEY_PAGEDOWN: adjust_driver_eye(Vector3(0,-0.015,0))
		KEY_HOME: adjust_driver_eye(Vector3(0,0,-0.025))
		KEY_END: adjust_driver_eye(Vector3(0,0,0.025))
		KEY_INSERT:
			camera_base=DRIVER_EYE_DEFAULT
			camera_inside.fov=DRIVER_FOV_DEFAULT
			camera_inside.rotation.x=DRIVER_PITCH_DEFAULT
		KEY_BRACKETLEFT: camera_inside.fov=clampf(camera_inside.fov-3.0,61.0,86.0)
		KEY_BRACKETRIGHT: camera_inside.fov=clampf(camera_inside.fov+3.0,61.0,86.0)
		KEY_F3: diagnostic=not diagnostic
		KEY_F6:
			abs_enabled=not abs_enabled
			tell("ABS: "+("включена (модель)" if abs_enabled else "выключена"))
		KEY_F7:
			diff_mode="lsd" if diff_mode=="open" else ("spool" if diff_mode=="lsd" else "open")
			tell("Дифференциал: "+diff_mode+(" (учебный профиль)" if diff_mode!="open" else ""))
		KEY_F2:
			assist = not assist
			tell("Помощь при трогании включена." if assist else "Помощь при трогании выключена.")

func _mechanics_shortcut(code:int)->void:
	if panels==null or inspection==null:return
	if code==KEY_0:
		panels.close_all()
		tell("Все двери, капот и багажник закрываются.")
		return
	if code==KEY_7:
		inspection.cycle(self)
		return
	if code==KEY_8:
		inspection.toggle_cutaway(self)
		return
	if speed_kmh()>1.0 or not handbrake:
		tell("Остановитесь и включите ручной тормоз.")
		return
	var ids:Array[String]=["hood","trunk","front_left","front_right","rear_left","rear_right"]
	var names:Array[String]=["Капот","Багажник","Передняя левая дверь","Передняя правая дверь","Задняя левая дверь","Задняя правая дверь"]
	var n:=code-KEY_1
	if n<0 or n>=ids.size():return
	if panels.toggle(ids[n]):
		var st:Dictionary=panels.status().get(ids[n],{})
		if not camera_external:set_external_camera(true)
		tell(names[n]+(" — открывается" if absf(float(st.get("target_angle",0.0)))>0.01 else " — закрывается"))

func adjust_driver_eye(delta:Vector3) -> void:
	# Bounded eye adjustment: keep head below the real headliner, seat and glass.
	camera_base.y=clampf(camera_base.y+delta.y,0.690,0.780)
	camera_base.z=clampf(camera_base.z+delta.z,-0.135,0.145)

func select_signal(direction:int) -> void:
	if indicator==2:
		hazard_previous=0 if hazard_previous==direction else direction
	else: indicator=0 if indicator==direction else direction

func set_external_camera(external:bool,capture:bool=true) -> void:
	camera_external=external
	if not external and inspection!=null:inspection.reset(self)
	camera_inside.current=not external
	camera_outside.current=external
	if DisplayServer.get_name()!="headless":
		Input.mouse_mode=Input.MOUSE_MODE_CAPTURED if external and capture else Input.MOUSE_MODE_VISIBLE
	if external and capture: tell("Мышь — обзор, колесо — приближение, F — салон.")

func _orbit_clear_position(target:Vector3,direction:Vector3,yaw:float) -> Vector3:
	# Conservative hull limits plus a sphere around camera near plane; never shorten into the car.
	var local_dir:=direction.rotated(Vector3.UP,-yaw)
	var hull_exit:=minf(0.98/maxf(absf(local_dir.x),0.0001),minf(2.22/maxf(absf(local_dir.z),0.0001),0.78/maxf(local_dir.y,0.0001)))+0.29
	orbit_probe.radius=0.22
	var query:=PhysicsShapeQueryParameters3D.new()
	query.shape=orbit_probe
	query.transform=Transform3D(Basis.IDENTITY,target)
	query.motion=direction*orbit_distance
	query.collision_mask=1
	query.exclude=[get_rid()]
	var space:=get_world_3d().direct_space_state
	var motion:=space.cast_motion(query)
	var distance:=orbit_distance*motion[0]-0.05
	# A ray also guards against initial overlap not reported by cast_motion.
	var ray:=PhysicsRayQueryParameters3D.create(target,target+direction*orbit_distance,1,[get_rid()])
	var hit:=space.intersect_ray(ray)
	if not hit.is_empty():
		var hit_pos:Vector3=hit.position
		distance=minf(distance,target.distance_to(hit_pos)-0.25)
	if distance<hull_exit: return Vector3.INF
	return target+direction*distance

func update_orbit() -> void:
	if not camera_external: return
	if inspection!=null and inspection.update_view(self):return
	var target:=global_position+Vector3.UP*0.27
	var direction:=Vector3(sin(orbit_yaw)*cos(orbit_pitch),sin(orbit_pitch),cos(orbit_yaw)*cos(orbit_pitch))
	var heading:=global_transform.basis.z
	var yaw:=atan2(heading.x,heading.z)
	direction=direction.rotated(Vector3.UP,yaw)
	# If the preferred angle is blocked, try steeper and oblique views before falling back to cabin.
	for candidate in [direction,(direction+Vector3.UP*0.8).normalized(),(direction.rotated(Vector3.UP,0.65)+Vector3.UP*0.55).normalized(),(direction.rotated(Vector3.UP,-0.65)+Vector3.UP*0.55).normalized(),(direction*0.15+Vector3.UP).normalized()]:
		var desired:=_orbit_clear_position(target,candidate,yaw)
		if desired!=Vector3.INF:
			camera_outside.global_position=desired
			camera_outside.look_at(target,Vector3.UP)
			return
	camera_outside.global_transform=camera_inside.global_transform


func shift(direction: int) -> void:
	if shift_remaining>0.0: return
	if clutch < 0.78:
		pending_shift=direction
		tell("Зажми A: передача включится, когда выжмешь сцепление.")
		return
	var candidate: int = clampi(gear + direction, -1, 5)
	if candidate == -1 and speed_kmh() > 2.0:
		tell("Остановись перед включением задней передачи.")
		return
	if candidate!=gear: shift_remaining=float(spec.shift_delay_s)
	gear = candidate
	pending_shift=0
	var g: String="R" if gear==-1 else ("N" if gear==0 else str(gear))
	tell("Передача: "+g)

func engine_torque_at(revs:float) -> float:
	var curve:Array=spec.torque_curve_nm
	if revs<=float(curve[0][0]): return float(curve[0][1])
	for i in range(1,curve.size()):
		var low:Array=curve[i-1]
		var high:Array=curve[i]
		if revs<=float(high[0]):
			return lerpf(float(low[1]),float(high[1]),inverse_lerp(float(low[0]),float(high[0]),revs))
	return float(curve[-1][1])

## Optional keyboard travel sensitivities. The physical torque-request curve,
## C fine pedal, and release/brake response are identical in all profiles.
func set_gas_profile(profile:String,persist:=false)->bool:
	if profile not in ["soft","normal","quick"]:return false
	gas_profile=profile
	if persist:_save_controls()
	return true

func gas_profile_label()->String:
	return "мягкий" if gas_profile=="soft" else ("обычный" if gas_profile=="normal" else "быстрый")

## Digital keys emulate an accelerator's travel, not a sensor for actual key force.
## Short taps barely move the virtual pedal; a sustained hold presses it decisively.
func _keyboard_accelerator(dt:float,full:bool,gentle:bool)->void:
	gas_hold_seconds=gas_hold_seconds+dt if full else 0.0
	var target:=1.0 if full else (float(spec.get("keyboard_gentle_cap",0.28)) if gentle else 0.0)
	var rate:float
	if target>throttle:
		if full:
			var progression:=smoothstep(float(spec.get("keyboard_gas_ramp_begin_s",0.16)),float(spec.get("keyboard_gas_ramp_end_s",0.66)),gas_hold_seconds)
			var sensitivity:=1.0 if gas_profile=="soft" else (1.35 if gas_profile=="normal" else 1.85)
			rate=lerpf(float(spec.get("keyboard_gas_initial_rate",0.45)),float(spec.get("keyboard_gas_full_rate",1.85)),progression)*sensitivity
		else:rate=float(spec.get("keyboard_gentle_rate",0.52))
	else:rate=float(spec.get("keyboard_gas_release_rate",3.6))
	throttle=move_toward(throttle,target,dt*rate)

## Estimated drive-by-wire training map, deliberately not a measured Granta calibration.
## 0% still means zero driver request (idle regulator remains independent), 100%
## still means full engine curve. Partial travel is progressive, not a speed limit.
func driver_torque_request(pedal:float)->float:
	var p:=clampf(pedal,0.0,1.0)
	var linear_weight:=float(spec.get("driver_request_linear_weight",0.62))
	return linear_weight*p+(1.0-linear_weight)*pow(p,float(spec.get("driver_request_exponent",1.8)))

func _physics_process(dt: float) -> void:
	hint_timeout=maxf(0.0,hint_timeout-dt)
	if control_override:
		throttle = clampf(throttle_cmd,0.0,1.0)
		gas_hold_seconds=0.0
		brake = brake_cmd
		clutch = clutch_cmd
		steer = steer_cmd
	else:
		# D is progressive full-travel input; C is still the separate gentle-pedal
		# option on the laptop layout. Neither is a speed governor or auto-clutch.
		_keyboard_accelerator(dt,key(KEY_D),control_profile=="laptop" and key(KEY_C))
		var stop := 1.0 if key(KEY_S) else 0.0
		brake = move_toward(brake, stop, dt * (5.5 if stop>brake else 10.0))
		var d := read_steering()
		steer = move_toward(steer, d, dt * (2.1 if d != 0.0 else 3.1))
		if key(KEY_A):
			clutch = move_toward(clutch, 1.0, dt * 6.0)
		elif key(KEY_G) or (control_profile=="laptop" and key(KEY_K)):
			clutch = move_toward(clutch, 0.0, dt * (0.18 if clutch<0.82 and clutch>0.13 else 0.85))
		elif not virtual_clutch_hold:
			# Keyboard release: faster in free travel, slow through the bite zone.
			var rate: float=(0.20 if brake>0.2 or handbrake else 0.30) if gear!=0 and speed_kmh()<8.0 and clutch>0.14 and clutch<0.82 else (2.65 if speed_kmh()>=8.0 else 1.35)
			clutch = move_toward(clutch, 0.0, dt * rate)
		var look := float(int(key(KEY_U))-int(key(KEY_O))) if control_profile=="laptop" else float(int(key(KEY_K))-int(key(KEY_J)))
		camera_inside.rotation.y = move_toward(camera_inside.rotation.y, look * 1.35, dt * 3.0)
	if pending_start and (gear==0 or clutch>=0.78):
		start_engine()
	if pending_shift!=0 and clutch>=0.78:
		shift(pending_shift)
	# Independent pedal position, hydraulic response and combustion/throttle response.
	brake_pressure=move_toward(brake_pressure,brake,dt*(14.0 if brake>brake_pressure else 22.0))
	parking_pressure=move_toward(parking_pressure,1.0 if handbrake else 0.0,dt*10.0)
	requested_throttle=driver_torque_request(throttle)
	var response:=float(spec.get("throttle_apply_seconds",spec.throttle_response_seconds)) if requested_throttle>effective_throttle else float(spec.get("throttle_release_seconds",0.065))
	effective_throttle=lerpf(effective_throttle,requested_throttle,1.0-exp(-dt/maxf(0.01,response)))
	shift_remaining=maxf(0.0,shift_remaining-dt)
	var ratio:float=0.0 if shift_remaining>0.0 else float(spec.gear_ratios[gear+1])*float(spec.final_drive)
	var engage:=pow(clampf((float(spec.bite_start)-clutch)/(float(spec.bite_start)-float(spec.bite_end)),0.0,1.0),1.6)
	var idle:=float(spec.idle_rpm)*TAU/60.0
	var r:=omega*60.0/TAU
	var engine_net:=0.0
	if running:
		if r>=float(spec.redline_rpm): limiter_cut=true
		elif r<=float(spec.redline_rpm)-180.0: limiter_cut=false
		var pedal:float=0.0 if limiter_cut else effective_throttle
		var pumping:float=19.0+0.030*omega
		var request:float=clampf(pumping+(idle-omega)*3.25,0.0,float(spec.idle_governor_limit_nm))
		idle_torque=lerpf(idle_torque,request,1.0-exp(-dt/float(spec.idle_response_seconds)))
		fuel_cut=ratio!=0.0 and engage>0.6 and pedal<0.035 and r>1500.0
		var idle_air:float=0.0 if fuel_cut else idle_torque
		var quality:float=smoothstep(400.0,700.0,r)
		engine_net=(pedal*engine_torque_at(r)+(1.0-pedal)*idle_air)*quality-(1.0-pedal)*pumping
		if assist and ratio!=0.0 and speed_kmh()<8.0 and clutch>0.12 and clutch<0.85 and not handbrake: engine_net=maxf(engine_net,40.0)
	else:
		limiter_cut=false
		fuel_cut=false
		idle_torque=0.0
		engine_net=-minf(32.0,omega*0.8)
	engine_net_torque=engine_net
	clutch_capacity=float(spec.clutch_capacity_nm)*engage*lerpf(1.0,0.68,smoothstep(180.0,360.0,clutch_temp))
	var old_engine_speed:=omega
	var old_shaft_torque:=shaft_torque
	_solve_drivetrain(dt,ratio,engine_net)
	if running:
		stall_time=stall_time+dt if omega<float(spec.stall_rpm)*TAU/60.0 else maxf(0.0,stall_time-dt*3.0)
		if stall_time>=0.075:
			running=false
			stalled=true
			tell("Заглох. Выжми A, затем R — завести снова.")
	# Small steering-rack asymmetry approximation for the transverse FWD driveline.
	var tug:=clampf((shaft_torque-old_shaft_torque)*0.0000035+(axle_torques[0]-axle_torques[1])*0.000004,-0.018,0.018)
	torque_steer_angle=lerpf(torque_steer_angle,tug,1.0-exp(-dt*12.0))
	# The physical shaft force already acts on the body. Add only sensory feedback.
	lash_impact=maxf(lash_impact*exp(-dt*9.0),clampf(absf(shaft_torque-old_shaft_torque)/1700.0,0.0,1.0))
	rpm=omega*60.0/TAU
	max_overrev=maxf(max_overrev,rpm)
	locked_rpm=absf(output_omega*ratio)*60.0/TAU
	clutch_slip_rpm=absf(omega-output_omega*ratio)*60.0/TAU if ratio!=0.0 else 0.0
	clutch_temp=clampf(clutch_temp+(clutch_heat_w/float(spec.clutch_thermal_mass_j_per_c)-(clutch_temp-25.0)/170.0)*dt,25.0,480.0)
	engine_load=clampf(absf(last_clutch_torque)/maxf(30.0,engine_torque_at(maxf(rpm,650.0))),0.0,1.0)
	var lug:=clampf((1100.0-rpm)/480.0,0.0,1.0)*engine_load
	var coupling:=clampf(absf(last_clutch_torque)/34.0,0.0,1.0)*clampf(clutch_slip_rpm/500.0,0.0,1.0)
	var torsion_shake:=clampf(absf(shaft_torque)/1300.0,0.0,1.0)*0.18
	engine_vibration=lerpf(engine_vibration,clampf(lug*0.85+coupling*0.36+torsion_shake,0.0,1.0) if running else 0.0,1.0-exp(-dt*12.0))
	# Transverse crank reaction: only rotational acceleration of engine internals.
	apply_torque(global_transform.basis.x*(-float(spec.engine_inertia_kgm2)*(omega-old_engine_speed)/dt*0.35))
	var horizontal:=Vector3(linear_velocity.x,0,linear_velocity.z)
	apply_central_force(-horizontal*horizontal.length()*float(spec.aerodynamic_drag))
	steering_wheel.rotation.z = steer * 4.2
	_update_accessories(dt)
	if panels!=null:
		if speed_kmh()>2.0 or not handbrake:panels.close_all()
		panels.update(dt)
	if suspension!=null:suspension.update_visuals()
	if cabin_audio!=null:cabin_audio.update(dt)
	if road_audio!=null:road_audio.update(dt)
	update_orbit()
	dash_speed.text = "%02d" % roundi(speed_kmh())
	dash_rpm.text = "%d" % roundi(rpm)
	dash_gear.text = "…" if shift_remaining>0.0 else ("R" if gear == -1 else ("N" if gear == 0 else str(gear)))
	if speed_needle!=null: speed_needle.rotation.z=deg_to_rad(132.0-264.0*clampf(speed_kmh()/200.0,0.0,1.0))
	if rpm_needle!=null: rpm_needle.rotation.z=deg_to_rad(132.0-264.0*clampf(rpm/8000.0,0.0,1.0))
	if gear_lever!=null:
		gear_lever.rotation.x=lerpf(gear_lever.rotation.x,0.27 if gear in [1,3,5] else (-0.27 if gear in [-1,2,4] else 0.0),dt*16.0)
		gear_lever.rotation.z=lerpf(gear_lever.rotation.z,0.22 if gear in [1,2] else (-0.22 if gear in [5,-1] else 0.0),dt*16.0)
	if pedal_meshes.size()==3:
		for i in range(3): pedal_meshes[i].rotation.x=-0.30-0.42*[clutch,brake,throttle][i]

func _update_accessories(dt:float) -> void:
	if indicator!=last_indicator:
		blink_clock=0.0
		signal_turned=false
		signal_heading_accum=0.0
		last_indicator=indicator
	if indicator in [-1,1] and speed_kmh()>3.0:
		if steer*float(indicator)>0.34: signal_turned=true
		signal_heading_accum+=maxf(0.0,-angular_velocity.y*float(indicator))*dt
		if signal_turned and signal_heading_accum>0.17 and absf(steer)<0.10:
			indicator=0
	blink_clock=fposmod(blink_clock+dt,0.84) if indicator!=0 else 0.0
	var new_blink:bool=indicator!=0 and blink_clock<0.42
	if new_blink!=blink_on: blink_click=1.0
	blink_on=new_blink
	blink_click*=exp(-dt*18.0)
	for i in range(blink_parts.size()):
		blink_parts[i].visible=blink_on and (indicator==2 or (indicator==-1 and i%2==0) or (indicator==1 and i%2==1))
	for node in front_position: node.visible=light_mode>=1
	for node in rear_position: node.visible=light_mode>=1
	for node in front_low: node.visible=light_mode>=2
	for node in front_high: node.visible=light_mode==3
	for node in reverse_lights: node.visible=gear==-1 and running
	for lamp in lamps:
		lamp.visible=light_mode>=2
		lamp.rotation_degrees.x=-4.5 if light_mode==2 else -0.4
		lamp.spot_range=46.0 if light_mode==2 else 95.0
		lamp.spot_angle=30.0 if light_mode==2 else 22.0
		lamp.light_energy=11.0 if light_mode==2 else 15.0
	for node in brake_lights: node.visible=brake_pressure>0.10
	# Collision damage persists when electrical controls are toggled.
	for group in [front_position,front_low,front_high,rear_position,reverse_lights,brake_lights,blink_parts]:
		for node in group:
			if bool(node.get_meta("collision_broken",false)):node.visible=false
	for i in range(lamps.size()):
		if light_mode==2 and i<front_low.size() and bool(front_low[i].get_meta("collision_broken",false)):lamps[i].visible=false
		if light_mode==3 and i<front_high.size() and bool(front_high[i].get_meta("collision_broken",false)):lamps[i].visible=false
	washer_time=maxf(0.0,washer_time-dt)
	var wiping:bool=wiper_mode>0 or washer_time>0.0
	if wiper_wait>0.0: wiper_wait=maxf(0.0,wiper_wait-dt)
	if wiper_progress>0.0 or (wiping and wiper_wait<=0.0):
		var rate:float=1.85 if wiper_mode==3 else (1.15 if wiper_mode==2 or washer_time>0.0 else 0.95)
		wiper_progress+=wiper_direction*rate*dt
		if wiper_progress>=1.0:
			wiper_progress=1.0
			wiper_direction=-1.0
		elif wiper_progress<=0.0:
			wiper_progress=0.0
			wiper_direction=1.0
			if wiper_mode==0: washer_time=0.0
			wiper_wait=2.1 if wiper_mode==1 and washer_time<=0.0 else 0.0
	wiper_parked=wiper_progress==0.0
	for i in range(wiper_pivots.size()): wiper_pivots[i].rotation.z=deg_to_rad(3.0+smoothstep(0.0,1.0,wiper_progress)*(83.0 if i==0 else 76.0))
	if belt_fastened!=null: belt_fastened.visible=belt
	if belt_loose!=null: belt_loose.visible=not belt
	if handbrake_lever!=null: handbrake_lever.rotation.x=lerpf(handbrake_lever.rotation.x,-0.48 if handbrake else -0.06,dt*12.0)
	if left_stalk!=null: left_stalk.rotation.z=lerpf(left_stalk.rotation.z,0.18*float(indicator if indicator in [-1,1] else hazard_previous),dt*16.0)
	if right_stalk!=null: right_stalk.rotation.z=lerpf(right_stalk.rotation.z,-0.07*float(wiper_mode),dt*16.0)
	if light_knob!=null: light_knob.rotation.z=-0.65*float(light_mode)
	if hazard_button!=null: hazard_button.material_override=hazard_on_mat if indicator==2 and blink_on else hazard_off_mat
	if not cabin_lights.is_empty():
		cabin_lights.left.visible=blink_on and indicator in [-1,2]
		cabin_lights.right.visible=blink_on and indicator in [1,2]
		cabin_lights.belt.visible=not belt
		cabin_lights.park.visible=handbrake
		cabin_lights.low.visible=light_mode==1 or light_mode==2
		cabin_lights.high.visible=light_mode==3
		cabin_lights.engine.visible=not running
		cabin_lights.abs.visible=abs_active or not abs_enabled
	for mat in gauge_backlights: mat.emission_energy_multiplier=0.75 if light_mode>=1 else 0.12
	if cabin_fill!=null:
		cabin_fill.visible=daylight_cabin or light_mode>=1
		cabin_fill.light_energy=0.19 if daylight_cabin else 0.27
	belt_beep_clock=fposmod(belt_beep_clock+dt,0.9) if not belt and speed_kmh()>8.0 else 0.0
	belt_beep_on=not belt and speed_kmh()>8.0 and belt_beep_clock<0.15


# Pacejka-style normalized friction, with an implicit impulse solve at each contact.
func tire_curve(slip:float) -> float:
	var x:=float(spec.tire_B)*slip
	return sin(float(spec.tire_C)*atan(x-float(spec.tire_E)*(x-atan(x))))

## Dry/wet/snow/ice presets are approximate grip multipliers, not measured tire data.
## Independent contact_mu_scale[] remains available for split-mu tests.
func set_surface_mode(mode:String)->bool:
	var values:Dictionary={"dry":1.0,"wet":0.72,"snow":0.38,"ice":0.16}
	if not values.has(mode):return false
	surface_mode=mode
	surface_mu_scale=float(values[mode])
	return true

## Slip angle response: peak near 9 degrees; beyond peak, the contact patch
## progressively transitions from adhesion to sliding. This is a bounded
## educational curve, not tire test data. Unlike tanh, grip falls after peak.
func lateral_tire_curve(tangent_slip:float)->float:
	var v:=absf(tangent_slip)/tan(deg_to_rad(float(spec.get("tire_lateral_peak_deg",9.0))))
	var response:=sin(PI*0.5*v) if v<=1.0 else lerpf(1.0,float(spec.get("tire_lateral_slide_fraction",0.74)),smoothstep(1.0,5.5,v))
	return signf(tangent_slip)*response

func _contact_impulse(old_j:float, relative:float, inv_mass:float, limit:float, divisor:float, lateral:bool=false, static_contact:bool=false)->float:
	if limit<=0.000001:return 0.0
	var free_rel:=relative+old_j*inv_mass
	# The same contact constraint holds a stationary car on a slope. Static
	# contact is enabled by actual tangential speed, not wheelspin alone.
	if static_contact:return clampf(free_rel/inv_mass,-limit,limit)
	var low:float=-limit
	var high:float=limit
	var den:=maxf(divisor,1.6)
	for n in range(10):
		var candidate:float=(low+high)*0.5
		var slip:float=(free_rel-candidate*inv_mass)/den
		var demand:float=limit*(lateral_tire_curve(slip) if lateral else tire_curve(slip))
		if candidate>demand:high=candidate
		else:low=candidate
	return (low+high)*0.5

## Project the simultaneous longitudinal/lateral request onto a friction circle.
## Normalized combined slip moves the shared peak toward kinetic grip so sliding
## tires do not magically regain cornering force merely because throttle changes.
func _combined_impulse(request:Vector2,peak:float,slip_ratio:float,tangent_slip:float,static_contact:bool)->Vector2:
	var combined:=Vector2(slip_ratio/0.16,tangent_slip/tan(deg_to_rad(float(spec.get("tire_lateral_peak_deg",9.0))))).length()
	var kinetic:=1.0 if static_contact else lerpf(1.0,float(spec.get("tire_combined_slide_fraction",0.78)),smoothstep(1.0,6.0,combined))
	var limit:=peak*kinetic
	return request.limit_length(limit)

func _solve_drivetrain(dt:float,ratio:float,engine_net:float) -> void:
	var up:=global_transform.basis.y
	var fwd:=-global_transform.basis.z
	var com:=global_transform.basis*center_of_mass
	var inv_tensor:=get_inverse_inertia_tensor()
	var space:=get_world_3d().direct_space_state
	var inv_body:=1.0/mass
	var wi:=float(spec.wheel_inertia_kgm2)
	var ei:=float(spec.engine_inertia_kgm2)
	var oi:=float(spec.output_inertia_kgm2)
	var eff:=float(spec.drivetrain_efficiency)
	var ns:=int(spec.drivetrain_substeps)
	var ni:=int(spec.solver_iterations)
	var h:=dt/float(ns)
	var angle:float=-steer*lerpf(0.56,0.12,clampf(speed_kmh()/95.0,0.0,1.0))+torque_steer_angle
	var offsets:Array[Vector3]=[]
	var arms:Array[Vector3]=[]
	var fwds:Array[Vector3]=[]
	var sides:Array[Vector3]=[]
	var peaks:Array[float]=[]
	var kxs:Array[float]=[]
	var kys:Array[float]=[]
	var brake_caps:Array[float]=[]
	var impulses:Array[Vector3]=[Vector3.ZERO,Vector3.ZERO,Vector3.ZERO,Vector3.ZERO]
	var total_normal:=Vector3.ZERO
	var normal_torque:=Vector3.ZERO
	grounded=0
	uphill_force=0.0
	abs_active=false
	for i in range(4):
		var mount:=to_global(wheel_mounts[i])
		var query:=PhysicsRayQueryParameters3D.create(mount,mount-up*1.02,1,[get_rid()])
		var hit:=space.intersect_ray(query)
		var travel:=0.50
		# Ackermann steering: inner wheel turns tighter than outside wheel.
		var turn_angle:=0.0
		if i<2 and absf(angle)>0.001:
			var rad:=wheelbase/tan(absf(angle))
			var inner:bool=(angle>0.0 and i==0) or (angle<0.0 and i==1)
			turn_angle=signf(angle)*atan(wheelbase/maxf(0.75,rad+(-track*0.5 if inner else track*0.5)))
		var normal:=Vector3.UP
		var offset:=mount-global_position-up*(travel+wheel_radius)
		var load:=0.0
		if not hit.is_empty():
			var contact:Vector3=hit.position
			normal=hit.normal
			travel=clampf(mount.distance_to(contact)-wheel_radius,0.10,0.56)
			offset=contact-global_position
			var compression:=0.50-travel
			if compression>0.0:
				grounded+=1
				var vel:=linear_velocity+angular_velocity.cross(offset-com)
				var spring:float=float(spec.front_spring_rate if i<2 else spec.rear_spring_rate)
				var damping:float=float(spec.front_damper if i<2 else spec.rear_damper)
				load=clampf(compression*spring-vel.dot(normal)*damping,0.0,15000.0)
				var normal_force:=normal*load
				apply_force(normal_force,offset)
				total_normal+=normal_force
				normal_torque+=(offset-com).cross(normal_force)
		var direction:=fwd.rotated(up,turn_angle).slide(normal).normalized()
		var side:=direction.cross(normal).normalized()
		var arm:=offset-com
		var rx:=arm.cross(direction)
		var ry:=arm.cross(side)
		offsets.append(offset)
		arms.append(arm)
		fwds.append(direction)
		sides.append(side)
		wheel_loads[i]=load
		# Mild load sensitivity of friction coefficient; independent test surface per wheel.
		peaks.append(load*float(spec.tire_mu)*surface_mu_scale*contact_mu_scale[i]*clampf(pow(maxf(load,100.0)/(mass*9.81/4.0),-0.045),0.88,1.10))
		kxs.append(inv_body+rx.dot(inv_tensor*rx)+wheel_radius*wheel_radius/wi)
		kys.append(inv_body+ry.dot(inv_tensor*ry))
		var signed_slip:=wheel_slips[i]*(1.0 if forward_speed()>=0.0 else -1.0)
		if abs_enabled and speed_kmh()>7.0 and brake_pressure>0.12:
			abs_mod[i]=move_toward(abs_mod[i],0.05 if signed_slip< -0.19 else 1.0,dt*(18.0 if signed_slip< -0.19 else 3.8))
			abs_active=abs_active or abs_mod[i]<0.97
		else: abs_mod[i]=1.0
		var cap:float=brake_pressure*abs_mod[i]*float(spec.brake_front_force_n if i<2 else spec.brake_rear_force_n)
		if i>=2: cap=maxf(cap,parking_pressure*float(spec.parking_brake_force_n))
		brake_caps.append(cap*wheel_radius*h)
		if load>0.0: uphill_force-=Vector3.DOWN.dot(direction)*mass*9.81/4.0
		wheel_visuals[i].position=wheel_mounts[i]-Vector3.UP*travel
		wheel_visuals[i].rotation.y=turn_angle
	var pv:=linear_velocity
	var pw:=angular_velocity
	var total_clutch:=0.0
	var total_shaft:=0.0
	var total_heat:=0.0
	var total_oil_heat:=0.0
	var left_torque:=0.0
	var right_torque:=0.0
	for sub in range(ns):
		pv+=(Vector3.DOWN*9.81+total_normal*inv_body)*h
		pw+=inv_tensor*normal_torque*h
		omega=maxf(0.0,omega+engine_net/ei*h)
		var oil_drag:=lerpf(float(spec.oil_viscous_cold),float(spec.oil_viscous_warm),clampf((oil_temp-25.0)/60.0,0.0,1.0))*output_omega
		var drag_imp:float=clampf(oil_drag*h,-absf(output_omega)*oi,absf(output_omega)*oi)
		output_omega-=drag_imp/oi
		total_oil_heat+=absf(oil_drag*output_omega)*h
		for i in range(4):
			var rr:=wheel_loads[i]*float(spec.rolling_resistance)*wheel_radius*tanh(wheel_omegas[i]*wheel_radius/0.55)
			wheel_omegas[i]-=clampf(rr*h,-absf(wheel_omegas[i])*wi,absf(wheel_omegas[i])*wi)/wi
		var jx:Array[float]=[0.0,0.0,0.0,0.0]
		var jy:Array[float]=[0.0,0.0,0.0,0.0]
		var jb:Array[float]=[0.0,0.0,0.0,0.0]
		var jc:=0.0
		var js:=0.0
		var jd:=0.0
		var initial_slip:=omega-output_omega*ratio
		for iteration in range(ni):
			# Friction clutch. Engine and transmission exchange equal/opposite angular impulse.
			if ratio!=0.0 and clutch_capacity>0.001:
				var error:=omega-output_omega*ratio
				var gain:=ratio*(eff if error>=0.0 else 1.0/eff)
				var cj:=clampf(jc+error/(1.0/ei+ratio*gain/oi),-clutch_capacity*h,clutch_capacity*h)
				var delta:=cj-jc
				# Prevent an impossible negative crank speed from a hard launch.
				delta=minf(delta,omega*ei)
				jc+=delta
				omega-=delta/ei
				output_omega+=delta*gain/oi
			# Implicit spring-damper with gear lash; open differential carrier sees mean wheel speed.
			var shaft_inv:=1.0/oi+0.5/wi
			var rel:=output_omega-0.5*(wheel_omegas[0]+wheel_omegas[1])+js*shaft_inv
			var predicted:=shaft_twist+rel*h
			var gap:=float(spec.shaft_backlash_rad)
			var deformation:=signf(predicted)*maxf(0.0,absf(predicted)-gap)
			var stiffness:=float(spec.shaft_stiffness_nm_rad)
			var damping:=float(spec.shaft_damping_nm_s_rad)
			var next_js:=0.0
			if absf(deformation)>0.0:
				next_js=h*(stiffness*deformation+damping*rel)/(1.0+h*(damping+h*stiffness)*shaft_inv)
				# Backlash contact can push in its engaged direction, not pull across the gap.
				next_js=signf(deformation)*clampf(next_js*signf(deformation),0.0,3800.0*h)
			var ds:=next_js-js
			js=next_js
			output_omega-=ds/oi
			wheel_omegas[0]+=ds/(2.0*wi)
			wheel_omegas[1]+=ds/(2.0*wi)
			# Optional LSD/spool, not active on the stock training Granta profile.
			if diff_mode!="open":
				var limit:float=10000.0*h if diff_mode=="spool" else float(spec.lsd_capacity_nm)*h
				var target_j:=clampf(jd+(wheel_omegas[0]-wheel_omegas[1])*wi*0.5,-limit,limit)
				var dd:=target_j-jd
				jd=target_j
				wheel_omegas[0]-=dd/wi
				wheel_omegas[1]+=dd/wi
			for i in range(4):
				# Brake torque impulse can arrest a rotating wheel independently of the body.
				var bj:=clampf(jb[i]-wheel_omegas[i]*wi,-brake_caps[i],brake_caps[i])
				wheel_omegas[i]+=(bj-jb[i])/wi
				jb[i]=bj
				if peaks[i]<=0.0: continue
				var local_vel:=pv+pw.cross(arms[i])
				var lon:=local_vel.dot(fwds[i])
				var lat:=local_vel.dot(sides[i])
				var roll_speed:=maxf(absf(lon),absf(wheel_omegas[i]*wheel_radius))
				var static_contact:=maxf(roll_speed,absf(lat))<1.6
				var max_j:=peaks[i]*h
				# Side slip uses chassis/contact forward speed, NOT spinning wheel speed.
				# This avoids granting an accelerating/spinning front axle artificial grip.
				var long_rel:=wheel_omegas[i]*wheel_radius-lon
				var nx:=_contact_impulse(jx[i],long_rel,kxs[i],max_j,roll_speed,false,static_contact)
				var ny:=_contact_impulse(jy[i],-lat,kys[i],max_j,absf(lon),true,static_contact)
				var request:=_combined_impulse(Vector2(nx,ny),max_j,long_rel/maxf(roll_speed,1.6),lat/maxf(absf(lon),1.6),static_contact)
				var dx:=request.x-jx[i]
				var dy:=request.y-jy[i]
				jx[i]=request.x
				jy[i]=request.y
				# Both components exchange one contact impulse with the chassis; friction
				# budget is shared rather than awarding longitudinal force first.
				wheel_omegas[i]-=dx*wheel_radius/wi
				var contact_impulse:=fwds[i]*dx+sides[i]*dy
				pv+=contact_impulse*inv_body
				pw+=inv_tensor*arms[i].cross(contact_impulse)
		shaft_twist=clampf(shaft_twist+(output_omega-0.5*(wheel_omegas[0]+wheel_omegas[1]))*h,-0.65,0.65)
		total_clutch+=jc
		total_shaft+=js
		left_torque+=js*0.5-jd
		right_torque+=js*0.5+jd
		total_heat+=absf(jc*0.5*(initial_slip+omega-output_omega*ratio))
		for i in range(4):
			impulses[i]+=fwds[i]*jx[i]+sides[i]*jy[i]
			wheel_spin[i]-=wheel_omegas[i]*h
		omega=clampf(omega,0.0,11000.0*TAU/60.0)
	last_clutch_torque=total_clutch/dt
	shaft_torque=total_shaft/dt
	axle_torques[0]=left_torque/dt
	axle_torques[1]=right_torque/dt
	wheel_drive_force=last_clutch_torque*ratio*(eff if last_clutch_torque>=0.0 else 1.0/eff)/wheel_radius
	clutch_heat_w=total_heat/dt
	oil_temp=clampf(oil_temp+(total_oil_heat/12000.0+(25.0-oil_temp)*dt/300.0),25.0,160.0)
	max_slip=0.0
	max_lateral_slip_deg=0.0
	max_combined_slip=0.0
	skid_intensity=0.0
	for i in range(4):
		apply_force(impulses[i]/dt,offsets[i])
		var local_vel:=pv+pw.cross(arms[i])
		var v:float=local_vel.dot(fwds[i])
		var lateral:float=local_vel.dot(sides[i])
		wheel_slips[i]=(wheel_omegas[i]*wheel_radius-v)/maxf(1.0,maxf(absf(v),absf(wheel_omegas[i]*wheel_radius)))
		# Suppress angle telemetry only at walking-speed resting contacts; lateral slip
		# in a sideways slide remains visible even if wheel longitudinal speed is zero.
		wheel_slip_angles[i]=atan2(lateral,maxf(absf(v),1.6)) if wheel_loads[i]>0.0 else 0.0
		wheel_combined_slips[i]=Vector2(wheel_slips[i]/0.16,tan(wheel_slip_angles[i])/tan(deg_to_rad(float(spec.get("tire_lateral_peak_deg",9.0))))).length() if wheel_loads[i]>0.0 else 0.0
		wheel_grip_usage[i]=impulses[i].length()/maxf(0.001,peaks[i]*dt) if wheel_loads[i]>0.0 else 0.0
		var slide_target:=smoothstep(1.0,5.0,wheel_combined_slips[i])*smoothstep(0.8,3.0,maxf(local_vel.length(),absf(wheel_omegas[i]*wheel_radius))) if wheel_loads[i]>0.0 else 0.0
		# This filtered value is purely diagnostic/audio/visual feedback; it does not
		# affect contact forces or provide a hidden stability controller.
		wheel_skid[i]=lerpf(wheel_skid[i],slide_target,1.0-exp(-dt*(18.0 if slide_target>wheel_skid[i] else 7.0)))
		max_slip=maxf(max_slip,absf(wheel_slips[i]))
		max_lateral_slip_deg=maxf(max_lateral_slip_deg,absf(rad_to_deg(wheel_slip_angles[i])))
		max_combined_slip=maxf(max_combined_slip,wheel_combined_slips[i])
		skid_intensity=maxf(skid_intensity,wheel_skid[i])
		wheel_visuals[i].get_child(0).rotation.x=wheel_spin[i]


func material(color: Color, roughness: float = 0.5, metallic: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	m.metallic = metallic
	return m

func mesh(parent: Node3D, model: Mesh, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = model
	mi.material_override = mat
	mi.position = pos
	mi.layers=2
	parent.add_child(mi)
	return mi

func box(parent: Node3D, pos: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size=size
	return mesh(parent,b,pos,mat)

func cylinder(parent: Node3D, pos: Vector3, radius: float, length: float, mat: Material) -> MeshInstance3D:
	var b := CylinderMesh.new()
	b.top_radius=radius
	b.bottom_radius=radius
	b.height=length
	b.radial_segments=32
	var m:=mesh(parent,b,pos,mat)
	m.rotation.z=PI/2.0
	return m

func label3(parent: Node3D, pos: Vector3, text: String, size: float) -> Label3D:
	var l:=Label3D.new()
	l.text=text
	l.font_size=42
	l.pixel_size=size
	l.modulate=Color(0.57,0.87,1.0)
	l.outline_size=3
	l.no_depth_test=false
	l.layers=2
	parent.add_child(l)
	l.position=pos
	return l

func poly(parent:Node3D, points:Array[Vector3], mat:Material) -> MeshInstance3D:
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(1,points.size()-1):
		for v in [points[0],points[i],points[i+1]]: st.add_vertex(v)
	st.generate_normals()
	return mesh(parent,st.commit(),Vector3.ZERO,mat)

func beam(parent:Node3D,a:Vector3,b:Vector3,width:float,depth:float,mat:Material) -> MeshInstance3D:
	var part:=box(parent,(a+b)*0.5,Vector3(width,a.distance_to(b),depth),mat)
	part.quaternion=Quaternion(Vector3.UP,(b-a).normalized())
	return part

func tire_mesh(parent:Node3D,mat:Material) -> void:
	# Round 175/65 tyre: bead, bulged sidewall, rolled shoulder, three shallow
	# circumferential grooves. The outside diameter is still the physics radius.
	var r:=wheel_radius
	var profile:Array[Vector2]=[
		Vector2(-0.080,0.178),Vector2(-0.085,0.194),Vector2(-0.088,0.218),
		Vector2(-0.0878,0.242),Vector2(-0.085,0.260),Vector2(-0.080,0.272),
		Vector2(-0.070,0.282),Vector2(-0.057,r-0.001),Vector2(-0.045,r),
		Vector2(-0.035,r),Vector2(-0.032,r-0.0026),Vector2(-0.026,r-0.0026),Vector2(-0.023,r),
		Vector2(-0.006,r),Vector2(-0.003,r-0.0028),Vector2(0.003,r-0.0028),Vector2(0.006,r),
		Vector2(0.023,r),Vector2(0.026,r-0.0026),Vector2(0.032,r-0.0026),Vector2(0.035,r),
		Vector2(0.045,r),Vector2(0.057,r-0.001),Vector2(0.070,0.282),Vector2(0.080,0.272),
		Vector2(0.085,0.260),Vector2(0.0878,0.242),Vector2(0.088,0.218),Vector2(0.085,0.194),Vector2(0.080,0.178)]
	# Preserve atlas's sidewall (.0-.35 and .65-1) vs tread (.35-.65) mapping.
	var uv_profile:Array[float]=[0.0,0.07,0.14,0.21,0.25,0.29,0.35,0.39,0.41,0.43,0.437,0.447,0.454,0.48,0.493,0.507,0.52,0.546,0.553,0.563,0.57,0.59,0.61,0.65,0.71,0.75,0.79,0.86,0.93,1.0]
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const SEGMENTS:=128
	for j in range(profile.size()-1):
		for k in range(SEGMENTS):
			var indices:Array[Vector2i]=[Vector2i(j,k),Vector2i(j+1,k),Vector2i(j+1,k+1),Vector2i(j,k),Vector2i(j+1,k+1),Vector2i(j,k+1)]
			for idx in indices:
				var q:=profile[idx.x]
				var a:=TAU*float(idx.y)/SEGMENTS
				var tangent:Vector2=(profile[mini(idx.x+1,profile.size()-1)]-profile[maxi(idx.x-1,0)]).normalized()
				var normal:=Vector3(-tangent.y,tangent.x*cos(a),tangent.x*sin(a)).normalized()
				st.set_normal(normal)
				st.set_uv(Vector2(float(idx.y)/SEGMENTS,uv_profile[idx.x]))
				st.add_vertex(Vector3(q.x,cos(a)*q.y,sin(a)*q.y))
	st.generate_tangents()
	var m:=mat.duplicate() as StandardMaterial3D
	m.cull_mode=BaseMaterial3D.CULL_DISABLED
	var tire:=mesh(parent,st.commit(),Vector3.ZERO,m)
	tire.name="RC8_RoundedTire"

func gauge(parent:Node3D,pos:Vector3,diam:float,count:int,caption:String,mat:Material) -> Node3D:
	var dial:=CylinderMesh.new()
	dial.top_radius=diam*0.5
	dial.bottom_radius=diam*0.50
	dial.height=0.014
	dial.radial_segments=96
	var face:=mesh(parent,dial,pos,mat)
	face.rotation.x=PI*0.5
	var ring:=TorusMesh.new()
	ring.inner_radius=diam*0.47
	ring.outer_radius=diam*0.51
	ring.rings=96
	ring.ring_segments=24
	var bezel:=mesh(parent,ring,pos+Vector3(0,0,0.008),preload("res://scripts/cabin_materials.gd").solid("Dial satin-painted ABS",Color("#73767a"),0.38))
	bezel.rotation.x=PI*0.5
	var ink:=glowing(Color("#e3e7e8"),0.12)
	gauge_backlights.append(ink)
	var danger:=glowing(Color("#cc5248"),0.16)
	gauge_backlights.append(danger)
	for i in range(count+1):
		var ang:=deg_to_rad(132.0-264.0*float(i)/count)
		var dir:=Vector3(-sin(ang),cos(ang),0)
		var len:float=diam*(0.085 if i%2==0 else 0.045)
		var tick:=box(parent,pos+Vector3(0,0,0.014)+dir*(diam*0.415-len*0.5),Vector3(0.0025,len,0.002),danger if caption=="x1000" and i>=12 else ink)
		tick.rotation.z=ang
		if i%4==0:
			var number:=str(roundi(float(i)*200.0/count)) if caption=="km/h" else str(roundi(float(i)*8.0/count))
			var mark:=label3(parent,pos+Vector3(0,0,0.016)+dir*(diam*0.31),number,0.00032)
			mark.modulate=Color("#dce4e7")
	var text:=label3(parent,pos+Vector3(0,-diam*0.23,0.018),caption,0.00039)
	text.modulate=Color("#b7c8d4")
	var needle:=Node3D.new()
	parent.add_child(needle)
	needle.position=pos+Vector3(0,0,0.021)
	var needle_light:=glowing(Color("#ff593b"),0.12)
	needle_light.resource_name="Gauge needle backlight"
	gauge_backlights.append(needle_light)
	box(needle,Vector3(0,diam*0.17,0),Vector3(0.004,diam*0.42,0.003),needle_light)
	var center:=SphereMesh.new()
	center.radius=0.009
	center.height=0.012
	center.radial_segments=32
	center.rings=16
	mesh(needle,center,Vector3.ZERO,mat)
	return needle

# Rounded cuboid tessellated in model space. Smooth normals produce proper trim highlights.
func rounded_box(parent:Node3D,pos:Vector3,size:Vector3,radius:float,mat:Material) -> MeshInstance3D:
	var half:=size*0.5
	var r:=clampf(radius,0.0005,minf(half.x,minf(half.y,half.z))*0.98)
	var inner:=half-Vector3.ONE*r
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var normals:Array[Vector3]=[Vector3.RIGHT,Vector3.LEFT,Vector3.UP,Vector3.DOWN,Vector3.BACK,Vector3.FORWARD]
	var subdivisions:=6
	for normal in normals:
		var u:=Vector3.UP if absf(normal.y)<0.5 else Vector3.RIGHT
		var v:=normal.cross(u).normalized()
		for j in range(subdivisions):
			for k in range(subdivisions):
				var coords:Array[Vector2]=[Vector2(k,j),Vector2(k,j+1),Vector2(k+1,j+1),Vector2(k,j),Vector2(k+1,j+1),Vector2(k+1,j)]
				for q in coords:
					var uv:=q/float(subdivisions)
					var raw:Vector3=(normal+u*(uv.x*2.0-1.0)+v*(uv.y*2.0-1.0))*half
					var base:=raw.clamp(-inner,inner)
					var n:Vector3=(raw-base).normalized()
					st.set_normal(n)
					st.set_uv(uv)
					st.add_vertex(base+n*r)
	return mesh(parent,st.commit(),pos,mat)

func glowing(color:Color,energy:float=1.0) -> StandardMaterial3D:
	var m:=material(color,0.33,0.0)
	m.emission_enabled=true
	m.emission=color
	m.emission_energy_multiplier=energy
	m.cull_mode=BaseMaterial3D.CULL_DISABLED
	return m

func disc(parent:Node3D,pos:Vector3,radius:float,depth:float,mat:Material) -> MeshInstance3D:
	var c:=CylinderMesh.new()
	c.top_radius=radius
	c.bottom_radius=radius
	c.height=depth
	c.radial_segments=40
	var m:=mesh(parent,c,pos,mat)
	m.rotation.x=PI/2.0
	return m


# Original, reference-based Granta FL shell. Coordinates are in the shell's local
# units, with cabin_scale supplying the existing visual Y calibration. The wheel
# and physics nodes remain in unscaled car coordinates.
# RC8: body profiling in metres; four samples per contour span, continuous longitudinal stations.
const FL_RING_SUBDIV:=4
const FL_ARCH_RADIUS_Z:=0.405
func _fl_section(z:float) -> Vector4:
	var sections:Array[Vector4]=[
		Vector4(-2.134,0.790,-0.340,0.335),Vector4(-2.02,0.817,-0.400,0.368),
		Vector4(-1.76,0.840,-0.430,0.407),Vector4(-1.24,0.850,-0.430,0.448),
		Vector4(-0.88,0.844,-0.430,0.481),Vector4(-0.48,0.845,-0.430,0.494),
		Vector4(0.10,0.842,-0.430,0.501),Vector4(0.76,0.848,-0.430,0.502),
		Vector4(1.23,0.850,-0.430,0.472),Vector4(1.77,0.824,-0.416,0.422),
		Vector4(2.04,0.792,-0.390,0.374),Vector4(2.134,0.752,-0.337,0.348)]
	for j in range(1,sections.size()):
		if z<=sections[j].x:
			var a:=sections[j-1]
			var b:=sections[j]
			var prev:=sections[maxi(j-2,0)]
			var nxt:=sections[mini(j+1,sections.size()-1)]
			var span:=b.x-a.x
			var t:=clampf((z-a.x)/span,0.0,1.0)
			var m0:Vector4=(b-prev)*span/maxf(b.x-prev.x,0.001)
			var m1:Vector4=(nxt-a)*span/maxf(nxt.x-a.x,0.001)
			var q:Vector4=a*(2*t*t*t-3*t*t+1)+m0*(t*t*t-2*t*t+t)+b*(-2*t*t*t+3*t*t)+m1*(t*t*t-t*t)
			return Vector4(z,minf(q.y,0.850),clampf(q.z,-0.431,-0.335),q.w)
	return sections[-1]

func _fl_arch_bottom(z:float,base:float) -> float:
	var dz:=minf(absf(z+wheelbase/2.0),absf(z-wheelbase/2.0))
	if dz>=FL_ARCH_RADIUS_Z:return base
	var ratio:=dz/FL_ARCH_RADIUS_Z
	return maxf(base,-0.425+0.535*sqrt(maxf(0.0,1.0-ratio*ratio)))

func _fl_depth(z:float,x:float,y:float=0.0) -> float:
	var nose:=clampf((-z-1.72)/0.414,0.0,1.0)
	var rear:=clampf((z-1.77)/0.364,0.0,1.0)
	var xcurve:=pow(absf(x)/0.85,2.0)
	# Curved bumper vertically as well as across the face; entire shell, fascia
	# and all optical zones share this parametric surface.
	var ycurve:=pow(clampf(absf(y)/0.46,0.0,1.2),2.0)
	return z+(0.138*nose*nose-0.100*rear*rear)*xcurve+(0.037*nose*nose-0.026*rear*rear)*ycurve

func _fl_profile(z:float)->Array[Vector2]:
	var q:=_fl_section(z)
	var w:=q.y
	var lo:=_fl_arch_bottom(z,q.z)
	var hi:=q.w
	var hood:=1.0-smoothstep(-1.20,-0.91,z)
	var deck:=smoothstep(1.12,1.48,z)
	var crown:=0.023+0.009*hood+0.004*deck
	# Rocker tucked under, rounded lower shoulder, pressed-in door flank,
	# pronounced belt shoulder and gently crowned hood/deck.
	return [
		Vector2(-w*0.73,lo),Vector2(-w*0.91,lo+0.012),Vector2(-w*0.976,lo+0.040),
		Vector2(-w,hi-0.145),Vector2(-w*0.985,hi-0.078),Vector2(-w*0.943,hi-0.031),
		Vector2(-w*0.79,hi+0.005),Vector2(-w*0.40,hi+crown*0.74),Vector2(0,hi+crown),
		Vector2(w*0.40,hi+crown*0.74),Vector2(w*0.79,hi+0.005),Vector2(w*0.943,hi-0.031),
		Vector2(w*0.985,hi-0.078),Vector2(w,hi-0.145),Vector2(w*0.976,lo+0.040),
		Vector2(w*0.91,lo+0.012),Vector2(w*0.73,lo)]

func _fl_ring(z:float) -> PackedVector3Array:
	var pts:=_fl_profile(z)
	var out:=PackedVector3Array()
	for i in range(pts.size()-1):
		var a:=pts[i]
		var b:=pts[i+1]
		var pre:=pts[maxi(0,i-1)]
		var post:=pts[mini(i+2,pts.size()-1)]
		for k in range(FL_RING_SUBDIV):
			var t:=float(k)/FL_RING_SUBDIV
			var pt:=a.cubic_interpolate(b,pre,post,t)
			# Preserve monotonic rail spans and nominal width; no folded sections.
			pt=pt.clamp(Vector2(minf(a.x,b.x),minf(a.y,b.y)),Vector2(maxf(a.x,b.x),maxf(a.y,b.y)))
			out.append(Vector3(pt.x,pt.y,_fl_depth(z,pt.x,pt.y)))
	var last:Vector2=pts[-1]
	out.append(Vector3(last.x,last.y,_fl_depth(z,last.x,last.y)))
	return out

func _fl_top_y(z:float,x:float)->float:
	var ring:=_fl_ring(z)
	for j in range(6*FL_RING_SUBDIV+1,10*FL_RING_SUBDIV+1):
		if x<=ring[j].x:
			return lerpf(ring[j-1].y,ring[j].y,clampf(inverse_lerp(ring[j-1].x,ring[j].x,x),0.0,1.0))
	return ring[10*FL_RING_SUBDIV].y

func _fl_face_pos(pt:Vector2,end:int,offset:float) -> Vector3:
	return Vector3(pt.x,pt.y,_fl_depth(float(end)*2.134,pt.x,pt.y)+float(end)*offset)

func _fl_face_tri(st:SurfaceTool,a:Vector2,b:Vector2,c:Vector2,end:int,offset:float,steps:int) -> void:
	for i in range(steps):
		for j in range(steps-i):
			var p0:=a+(b-a)*float(i)/steps+(c-a)*float(j)/steps
			var p1:=a+(b-a)*float(i+1)/steps+(c-a)*float(j)/steps
			var p2:=a+(b-a)*float(i)/steps+(c-a)*float(j+1)/steps
			var parts:Array[Vector2]=[p0,p1,p2]
			if i+j<steps-1:
				var p3:=a+(b-a)*float(i+1)/steps+(c-a)*float(j+1)/steps
				parts.append_array([p1,p3,p2])
			for v:Vector2 in parts:
				var derivative:float=(0.276 if end<0 else -0.20)*v.x/(0.85*0.85)
				var dy:float=(0.074 if end<0 else -0.052)*v.y/(0.46*0.46)
				st.set_normal(Vector3(-float(end)*derivative,-float(end)*dy,float(end)).normalized())
				st.add_vertex(_fl_face_pos(v,end,offset))

func _fl_face(shell:Node3D,points:Array[Vector2],end:int,offset:float,mat:Material,steps:int=12) -> MeshInstance3D:
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var face_pts:=points.duplicate()
	if offset>=0.006 and points.size()>=4:
		var centre:=Vector2.ZERO
		for p:Vector2 in points: centre+=p
		centre/=float(points.size())
		for j in range(points.size()):
			var inward:Vector2=(centre-points[j]).limit_length(0.0014)
			face_pts[j]=points[j]+inward
		for j in range(points.size()):
			var k:=(j+1)%points.size()
			var count:=maxi(2,ceili(points[j].distance_to(points[k])/0.025))
			for n in range(count):
				var t0:=float(n)/count
				var t1:=float(n+1)/count
				var a:=_fl_face_pos(points[j].lerp(points[k],t0),end,offset-0.0015)
				var b:=_fl_face_pos(points[j].lerp(points[k],t1),end,offset-0.0015)
				var c:=_fl_face_pos(face_pts[j].lerp(face_pts[k],t1),end,offset)
				var d:=_fl_face_pos(face_pts[j].lerp(face_pts[k],t0),end,offset)
				var normal:Vector3=(b-a).cross(d-a).normalized()
				if normal.z*end<0.0: normal=-normal
				for v:Vector3 in [a,b,c,a,c,d]:
					st.set_normal(normal)
					st.add_vertex(v)
	var indices:=Geometry2D.triangulate_polygon(PackedVector2Array(face_pts))
	# Concave fascia trim must be ear-clipped, not triangulated as an overlapping fan.
	for i in range(0,indices.size(),3):
		_fl_face_tri(st,face_pts[indices[i]],face_pts[indices[i+1]],face_pts[indices[i+2]],end,offset,steps)
	var double_sided:=mat.duplicate() as StandardMaterial3D
	double_sided.cull_mode=BaseMaterial3D.CULL_DISABLED
	var instance:=mesh(shell,st.commit(),Vector3.ZERO,double_sided)
	# Thin light/trim overlays are coplanar to the same curved surface. Their tiny
	# self shadows were producing moire-pattern shadow acne on the bumper.
	if offset>0.0: instance.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return instance

func _fl_shape(shell:Node3D,points:Array[Vector2],side:float,end:int,offset:float,mat:Material) -> MeshInstance3D:
	var shaped:Array[Vector2]=[]
	for pt:Vector2 in points: shaped.append(Vector2(pt.x*side,pt.y))
	return _fl_face(shell,shaped,end,offset,mat)

func _fl_rect(shell:Node3D,c:Vector2,w:float,h:float,end:int,offset:float,mat:Material) -> MeshInstance3D:
	return _fl_face(shell,[c+Vector2(-w/2,-h/2),c+Vector2(w/2,-h/2),c+Vector2(w/2,h/2),c+Vector2(-w/2,h/2)],end,offset,mat)

func _fl_side_x(z:float,y:float) -> float:
	var ring:=_fl_ring(z)
	for i in range(1,6*FL_RING_SUBDIV+1):
		if y<=ring[i].y:
			return absf(lerpf(ring[i-1].x,ring[i].x,clampf(inverse_lerp(ring[i-1].y,ring[i].y,y),0.0,1.0)))
	return absf(ring[6*FL_RING_SUBDIV].x)

func _fl_side_pt(pt:Vector2,side:float,offset:float=0.004) -> Vector3:
	var x:=side*(_fl_side_x(pt.x,pt.y)+offset)
	return Vector3(x,pt.y,_fl_depth(pt.x,x,pt.y))

func _fl_seam(shell:Node3D,pts:Array[Vector2],side:float,width:float,mat:Material,offset:float=0.006) -> void:
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in range(pts.size()-1):
		var a:=pts[j]
		var b:=pts[j+1]
		var tangent:=(b-a).normalized()
		var d:=Vector2(-tangent.y,tangent.x)*width*0.5
		var n:=maxi(1,ceili(a.distance_to(b)/0.035))
		for i in range(n):
			var p:=a.lerp(b,float(i)/float(n))
			var q:=a.lerp(b,float(i+1)/float(n))
			for v:Vector2 in [p+d,p-d,q-d,p+d,q-d,q+d]:
				st.set_normal(Vector3(side,0,0))
				st.add_vertex(_fl_side_pt(v,side,offset))
	var dm:=mat.duplicate() as StandardMaterial3D
	dm.cull_mode=BaseMaterial3D.CULL_DISABLED
	mesh(shell,st.commit(),Vector3.ZERO,dm)

func _fl_wheel_face(parent:Node3D,side:float,lo:float,hi:float,x:float,mat:Material) -> void:
	# A rolled annular lip with rounded edge and shallow relief, not a flat disk.
	var thick:=minf((hi-lo)*0.25,0.0038)
	var profile:Array[Vector2]=[Vector2(lo,x-thick*0.65),Vector2(lo+thick*0.30,x+thick*0.18),Vector2(lo+thick,x+thick*0.7),Vector2(hi-thick,x+thick*0.7),Vector2(hi-thick*0.30,x+thick*0.18),Vector2(hi,x-thick*0.65)]
	_fl_axial_profile(parent,side,profile,mat,"RC8_RimLip")

func _fl_axial_profile(parent:Node3D,side:float,profile:Array[Vector2],mat:Material,label:String) -> MeshInstance3D:
	# Profile coordinates = radius and outward axial position.
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const SEGMENTS:=96
	for j in range(profile.size()-1):
		for k in range(SEGMENTS):
			var indices:Array[Vector2i]=[Vector2i(j,k),Vector2i(j+1,k),Vector2i(j+1,k+1),Vector2i(j,k),Vector2i(j+1,k+1),Vector2i(j,k+1)]
			for idx in indices:
				var p:=profile[idx.x]
				var a:=TAU*float(idx.y)/SEGMENTS
				var tangent:Vector2=(profile[mini(idx.x+1,profile.size()-1)]-profile[maxi(idx.x-1,0)]).normalized()
				st.set_normal(Vector3(side*tangent.x,-tangent.y*cos(a),-tangent.y*sin(a)).normalized())
				st.set_uv(Vector2(0.5+cos(a)*p.x*2.7,0.5+sin(a)*p.x*2.7))
				st.add_vertex(Vector3(side*p.y,cos(a)*p.x,sin(a)*p.x))
	st.generate_tangents()
	var dm:=mat.duplicate() as StandardMaterial3D
	dm.cull_mode=BaseMaterial3D.CULL_DISABLED
	var part:=mesh(parent,st.commit(),Vector3.ZERO,dm)
	part.name=label
	return part

func _fl_wheel_cylinder(parent:Node3D,pos:Vector3,radius:float,length:float,mat:Material) -> MeshInstance3D:
	var model:=CylinderMesh.new()
	model.top_radius=radius
	model.bottom_radius=radius
	model.height=length
	model.radial_segments=96 if radius>0.04 else 32
	var part:=mesh(parent,model,pos,mat)
	part.rotation.z=PI/2.0
	return part

func _fl_wheel_spokes(parent:Node3D,side:float,mat:Material) -> void:
	# Eight moulded wheel-cover spokes, curved inwards at the hub and arched
	# towards the outer rim. Each 3D spoke has a bevel and a physical thickness.
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var radii:Array[float]=[0.041,0.053,0.073,0.096,0.120,0.140,0.157,0.166]
	var widths:Array[float]=[0.013,0.018,0.019,0.018,0.018,0.019,0.016,0.012]
	for k in range(8):
		var a:=TAU*float(k)/8.0
		var forward:=Vector2(cos(a),sin(a))
		var tangent:=Vector2(-forward.y,forward.x)
		var rings:Array[PackedVector3Array]=[]
		for j in radii.size():
			var u:=float(j)/float(radii.size()-1)
			var centre:=forward*radii[j]+tangent*(0.0035*sin(PI*u))
			var axial:=lerpf(0.080,0.091,u)+sin(PI*u)*0.003
			var ring:=PackedVector3Array()
			for q in range(12):
				var t:=TAU*float(q)/12.0
				var point:=centre+tangent*(cos(t)*widths[j])
				ring.append(Vector3(side*(axial+sin(t)*0.005),point.x,point.y))
			rings.append(ring)
		for j in range(rings.size()-1):
			for q in range(12):
				var n:=(q+1)%12
				for point:Vector3 in [rings[j][q],rings[j+1][q],rings[j+1][n],rings[j][q],rings[j+1][n],rings[j][n]]:
					st.set_uv(Vector2(point.y*3.0+0.5,point.z*3.0+0.5))
					st.add_vertex(point)
	st.generate_normals()
	st.generate_tangents()
	var dm:=mat.duplicate() as StandardMaterial3D
	dm.cull_mode=BaseMaterial3D.CULL_DISABLED
	var spokes:=mesh(parent,st.commit(),Vector3.ZERO,dm)
	spokes.name="RC8_SculptedWheelSpokes"

func _fl_wheel_detail(carrier:Node3D,pivot:Node3D,side:float,index:int,wheel_silver:Material,wheel_dark:Material,trim:Material) -> void:
	# Hollow wheel barrel allows actual brake geometry to show through spokes.
	_fl_axial_profile(pivot,side,[Vector2(0.174,-0.080),Vector2(0.170,-0.075),Vector2(0.167,0.059),Vector2(0.171,0.078),Vector2(0.176,0.086)],wheel_dark,"RC8_WheelBarrel")
	var steel:=material(Color(0.34,0.35,0.36),0.48,0.70)
	var black_steel:=material(Color(0.14,0.15,0.16),0.75,0.25)
	if index<2:
		_fl_wheel_cylinder(pivot,Vector3(side*0.028,0,0),0.127,0.022,steel)
		_fl_axial_profile(pivot,side,[Vector2(0.070,0.040),Vector2(0.073,0.041),Vector2(0.124,0.041),Vector2(0.127,0.039)],steel,"RC8_BrakeRotorSweptFace")
		# Caliper on steering carrier, not rotating with wheel.
		var caliper:=rounded_box(carrier,Vector3(side*0.028,0.111,0.031),Vector3(0.062,0.052,0.067),0.011,black_steel)
		caliper.name="RC8_FrontBrakeCaliper"
		caliper.rotation.x=-0.26
	else:
		# Rear drum, appropriate to the Granta; no fictitious rear-disc caliper.
		_fl_wheel_cylinder(pivot,Vector3(side*0.023,0,0),0.104,0.060,black_steel)
		_fl_wheel_face(pivot,side,0.094,0.104,0.054,steel)
	_fl_wheel_face(pivot,side,0.158,0.177,0.089,wheel_silver)
	_fl_wheel_spokes(pivot,side,wheel_silver)
	_fl_wheel_cylinder(pivot,Vector3(side*0.078,0,0),0.062,0.027,wheel_silver)
	_fl_wheel_face(pivot,side,0.035,0.060,0.092,wheel_silver)
	_fl_wheel_cylinder(pivot,Vector3(side*0.095,0,0),0.027,0.009,wheel_dark)
	for j in range(4):
		var a:=TAU*float(j)/4.0
		var pos:=Vector3(side*0.096,0.045*cos(a),0.045*sin(a))
		_fl_wheel_cylinder(pivot,pos,0.009,0.008,trim)
	# Fitted valve stem; tiny detail only, no tire collider change.
	var valve:=rounded_box(pivot,Vector3(side*0.090,0.150,0.073),Vector3(0.012,0.023,0.013),0.003,trim)
	valve.rotation.x=-0.45


func _fl_glass_frit(shell:Node3D,a:Vector3,b:Vector3,c:Vector3,d:Vector3,bow:Vector3,mat:Material)->void:
	# Continuous ceramic edge bands, on the outside of the same glass patch.
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for edge in range(4):
		var n:=36
		for k in range(n):
			var t0:=float(k)/n
			var t1:=float(k+1)/n
			var uv0:Vector2
			var uv1:Vector2
			var uv2:Vector2
			var uv3:Vector2
			match edge:
				0:uv0=Vector2(t0,0);uv1=Vector2(t1,0);uv2=Vector2(t1,0.028);uv3=Vector2(t0,0.028)
				1:uv0=Vector2(t0,0.966);uv1=Vector2(t1,0.966);uv2=Vector2(t1,1);uv3=Vector2(t0,1)
				2:uv0=Vector2(0,t0);uv1=Vector2(0.020,t0);uv2=Vector2(0.020,t1);uv3=Vector2(0,t1)
				_:uv0=Vector2(0.98,t0);uv1=Vector2(1,t0);uv2=Vector2(1,t1);uv3=Vector2(0.98,t1)
			for uv:Vector2 in [uv0,uv1,uv2,uv0,uv2,uv3]:
				var pos:=a.lerp(b,uv.x).lerp(d.lerp(c,uv.x),uv.y)+bow*sin(PI*uv.x)*sin(PI*uv.y)
				pos.z+=signf(bow.z)*0.0015
				st.add_vertex(pos)
	st.generate_normals()
	var dm:=mat.duplicate() as StandardMaterial3D
	dm.cull_mode=BaseMaterial3D.CULL_DISABLED
	var out:=mesh(shell,st.commit(),Vector3.ZERO,dm)
	out.name="V10_WindshieldCeramicEdge"
	out.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _fl_fascia_rib(shell:Node3D,a:Vector2,b:Vector2,width:float,base:float,top:float,end:int,mat:Material,part_name:String)->void:
	# Swept rounded extruded rib; three different axial depths make reflections
	# follow true slat geometry instead of a printed stripe.
	var points:=PackedVector3Array()
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var axis:Vector2=(b-a).normalized()
	var cross_axis:=Vector2(-axis.y,axis.x)
	const N:=40
	const M:=10
	for j in range(N+1):
		var u:=float(j)/N
		var p:=a.lerp(b,u)
		var taper:=0.45+0.55*minf(1.0,minf(u*12.0,(1.0-u)*12.0))
		for k in range(M):
			var q:=TAU*float(k)/M
			var pt:=p+cross_axis*cos(q)*width*0.5*taper
			var depth:=lerpf(base,top,(sin(q)+1.0)*0.5)
			points.append(_fl_face_pos(pt,end,depth))
	for j in range(N):
		for k in range(M):
			var n:=(k+1)%M
			for i in [j*M+k,(j+1)*M+k,(j+1)*M+n,j*M+k,(j+1)*M+n,j*M+n]:
				st.add_vertex(points[i])
	st.generate_normals()
	var dm:=mat.duplicate() as StandardMaterial3D
	dm.cull_mode=BaseMaterial3D.CULL_DISABLED
	var part:=mesh(shell,st.commit(),Vector3.ZERO,dm)
	part.name=part_name
	part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _fl_badge(shell:Node3D,chrome:Material,dark:Material)->void:
	# Original oval chrome outline and stylized sail silhouette in relief.
	var outline:Array[Vector2]=[]
	for k in range(64):
		var a:=TAU*float(k)/64.0
		outline.append(Vector2(0.044*cos(a),0.195+0.031*sin(a)))
	_fl_face(shell,outline,-1,0.024,dark,1).name="V10_BadgeBase"
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in range(64):
		var a:=TAU*float(k)/64.0
		var b:=TAU*float(k+1)/64.0
		for v:Vector2 in [Vector2(0.040*cos(a),0.195+0.027*sin(a)),Vector2(0.044*cos(a),0.195+0.031*sin(a)),Vector2(0.044*cos(b),0.195+0.031*sin(b)),Vector2(0.040*cos(a),0.195+0.027*sin(a)),Vector2(0.044*cos(b),0.195+0.031*sin(b)),Vector2(0.040*cos(b),0.195+0.027*sin(b))]:
			st.set_normal(Vector3.FORWARD)
			st.add_vertex(_fl_face_pos(v,-1,0.029))
	var dm:=chrome.duplicate() as StandardMaterial3D
	dm.cull_mode=BaseMaterial3D.CULL_DISABLED
	var part:=mesh(shell,st.commit(),Vector3.ZERO,dm)
	part.name="V10_BadgeOval"
	part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_fl_face(shell,[Vector2(-0.031,0.189),Vector2(-0.014,0.181),Vector2(0.026,0.183),Vector2(0.034,0.197),Vector2(0.020,0.192),Vector2(-0.015,0.192)],-1,0.030,chrome,1)
	_fl_face(shell,[Vector2(-0.009,0.196),Vector2(0.010,0.217),Vector2(0.023,0.215),Vector2(0.008,0.199)],-1,0.030,chrome,1)

func _fl_optical_bowl(shell:Node3D,centre:Vector2,rad:Vector2,mat:Material,secondary:Material)->void:
	# Reflector housing: concentric annular stepped parabolic relief, subtly
	# different facet colors and inner lamp socket. No extra light sources.
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const N:=48
	const R:=8
	for j in range(R):
		for k in range(N):
			var indices:Array[Vector2i]=[Vector2i(j,k),Vector2i(j+1,k),Vector2i(j+1,k+1)]
			if j>0:indices.append_array([Vector2i(j,k),Vector2i(j+1,k+1),Vector2i(j,k+1)])
			for idx in indices:
				var u:=float(idx.x)/R
				var a:=TAU*float(idx.y)/N
				var pt:=centre+rad*Vector2(cos(a),sin(a))*u
				var ruffle:=0.0014*absf(sin(a*12.0))*u
				var depth:=0.013+0.014*u*u+ruffle
				st.add_vertex(_fl_face_pos(pt,-1,depth))
	st.generate_normals()
	var dm:=mat.duplicate() as StandardMaterial3D
	dm.cull_mode=BaseMaterial3D.CULL_DISABLED
	var part:=mesh(shell,st.commit(),Vector3.ZERO,dm)
	part.name="V10_OpticalReflectorBowl"
	part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ring:Array[Vector2]=[]
	for k in range(24):
		var a:=TAU*float(k)/24.0
		ring.append(centre+Vector2(0.010*cos(a),0.008*sin(a)))
	_fl_face(shell,ring,-1,0.0165,secondary,1).name="V10_LampSocket"

func _fl_clear_lens(shell:Node3D,outline:Array[Vector2],mat:Material)->void:
	# Continuous gently domed plastic lens, with real surface normal curvature.
	var perimeter:Array[Vector2]=[]
	var center:=Vector2.ZERO
	for pt in outline:center+=pt
	center/=outline.size()
	for j in range(outline.size()):
		var a:=outline[j]
		var b:=outline[(j+1)%outline.size()]
		for k in range(10):perimeter.append(a.lerp(b,float(k)/10.0))
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const N:=10
	for j in range(N):
		for k in range(perimeter.size()):
			var n:=(k+1)%perimeter.size()
			var ids:Array[Vector2i]=[Vector2i(j,k),Vector2i(j+1,k),Vector2i(j+1,n)]
			if j>0:ids.append_array([Vector2i(j,k),Vector2i(j+1,n),Vector2i(j,n)])
			for idx in ids:
				var u:=float(idx.x)/N
				var pt:=center.lerp(perimeter[idx.y],u)
				st.add_vertex(_fl_face_pos(pt,-1,0.029+0.008*(1-u*u)))
	st.generate_normals()
	var lens:=mesh(shell,st.commit(),Vector3.ZERO,mat)
	lens.name="V10_TransparentLensDome"
	lens.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _fl_side_crease(shell:Node3D,pts:Array[Vector2],side:float,width:float,height:float,mat:Material)->void:
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in range(pts.size()-1):
		var a:=pts[j]
		var b:=pts[j+1]
		var cross:=Vector2(-(b-a).y,(b-a).x).normalized()
		for q in range(32):
			for k in range(8):
				for idx:Vector2i in [Vector2i(q,k),Vector2i(q+1,k),Vector2i(q+1,k+1),Vector2i(q,k),Vector2i(q+1,k+1),Vector2i(q,k+1)]:
					var v:=float(idx.y)/8.0
					var p:=a.lerp(b,float(idx.x)/32.0)+cross*(v-0.5)*width
					st.add_vertex(_fl_side_pt(p,side,0.003+height*sin(PI*v)))
	st.generate_normals()
	var dm:=mat.duplicate() as StandardMaterial3D
	dm.cull_mode=BaseMaterial3D.CULL_DISABLED
	var m:=mesh(shell,st.commit(),Vector3.ZERO,dm)
	m.name="V10_PressedSideCrease"
	m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _fl_side_handle(shell:Node3D,z:float,side:float,mat:Material)->void:
	# Pull handle thickens at the ends and arcs away from the pocket at centre.
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const N:=24
	const M:=12
	for j in range(N):
		for k in range(M):
			for idx:Vector2i in [Vector2i(j,k),Vector2i(j+1,k),Vector2i(j+1,k+1),Vector2i(j,k),Vector2i(j+1,k+1),Vector2i(j,k+1)]:
				var u:=float(idx.x)/N
				var a:=TAU*float(idx.y)/M
				var w:=0.004+0.006*sin(PI*u)
				var pt:=Vector2(z+(u-0.5)*0.143,0.289+0.004*sin(PI*u)+sin(a)*w)
				var depth:=0.011+0.011*sin(PI*u)+cos(a)*0.006
				st.add_vertex(_fl_side_pt(pt,side,depth))
	st.generate_normals()
	var dm:=mat.duplicate() as StandardMaterial3D
	dm.cull_mode=BaseMaterial3D.CULL_DISABLED
	var handle:=mesh(shell,st.commit(),Vector3.ZERO,dm)
	handle.name="V10_PullHandle"

func _fl_trim_line(shell:Node3D,pts:Array[Vector3],radius:float,mat:Material)->void:
	# Continuous small round trim tube, not separate disconnected boxes.
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const N:=8
	for j in range(pts.size()-1):
		for k in range(N):
			for idx:Vector2i in [Vector2i(j,k),Vector2i(j+1,k),Vector2i(j+1,k+1),Vector2i(j,k),Vector2i(j+1,k+1),Vector2i(j,k+1)]:
				var axis:Vector3=(pts[mini(idx.x+1,pts.size()-1)]-pts[maxi(idx.x-1,0)]).normalized()
				var across:=axis.cross(Vector3.UP).normalized()
				var normal:=across.cross(axis).normalized()
				var a:=TAU*float(idx.y)/N
				var radial:=across*cos(a)+normal*sin(a)
				st.set_normal(radial)
				st.add_vertex(pts[idx.x]+radial*radius)
	var dm:=mat.duplicate() as StandardMaterial3D
	dm.cull_mode=BaseMaterial3D.CULL_DISABLED
	var line:=mesh(shell,st.commit(),Vector3.ZERO,dm)
	line.name="V10_HoodShutline"
	line.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _build_exterior_details(shell:Node3D,paint:Material,black:Material,metal:Material) -> void:
	var graphite:=ExteriorMaterials.trim(Color(0.82,0.85,0.87))
	var chrome:=ExteriorMaterials.metal(Color("#bdc5cc"))
	var lens:=ExteriorMaterials.lens(Color("#9faab1"),0.24,0.0)
	var reflector:=ExteriorMaterials.reflector(Color("#e8ebed"))
	var seal:=ExteriorMaterials.rubber()
	var tail_off:=ExteriorMaterials.lens(Color("#922d34"),0.25,0.0)
	var amber_off:=ExteriorMaterials.lens(Color("#a8742b"),0.27,0.0)
	var amber:=ExteriorMaterials.emitter(Color("#ffb326"),1.75)
	var front_glow:=ExteriorMaterials.emitter(Color("#fff0ce"),1.5)
	var high_glow:=ExteriorMaterials.emitter(Color("#e9f4ff"),2.3)
	var tail_glow:=ExteriorMaterials.emitter(Color("#e42a32"),1.0)
	var stop_glow:=ExteriorMaterials.emitter(Color("#ff3039"),2.5)
	var reverse_glow:=ExteriorMaterials.emitter(Color("#f5f8ff"),1.6)
	# All of the fascia pieces are surface patches on the exact nose cap curve.
	_fl_face(shell,[Vector2(-0.365,0.280),Vector2(0.365,0.280),Vector2(0.407,0.124),Vector2(-0.407,0.124)],-1,0.006,graphite)
	for y in [0.151,0.195,0.24]:
		_fl_fascia_rib(shell,Vector2(-0.365,y),Vector2(0.365,y),0.022,0.008,0.017,-1,black,"V10_UpperGrilleSlat")
		if y==0.195:
			_fl_fascia_rib(shell,Vector2(-0.36,y+0.006),Vector2(0.36,y+0.006),0.007,0.017,0.021,-1,chrome,"V10_GrilleBrightEdge")
	_fl_badge(shell,chrome,graphite)
	_fl_face(shell,[Vector2(-0.62,-0.101),Vector2(0.62,-0.101),Vector2(0.66,-0.246),Vector2(0.54,-0.305),Vector2(-0.54,-0.305),Vector2(-0.66,-0.246)],-1,0.007,graphite)
	for y in [-0.275,-0.235,-0.190,-0.145]:
		_fl_fascia_rib(shell,Vector2(-0.52,y),Vector2(0.52,y),0.016,0.008,0.017,-1,black,"V10_LowerGrilleSlat")
	for x in [-0.36,-0.18,0.18,0.36]:
		_fl_fascia_rib(shell,Vector2(x,-0.266),Vector2(x,-0.135),0.011,0.008,0.014,-1,black,"V10_GrilleSupport")
	for side in [-1.0,1.0]:
		# Wide swept-back lens and molded dark perimeter, with separate optical zones.
		_fl_shape(shell,[Vector2(0.355,0.269),Vector2(0.56,0.309),Vector2(0.734,0.295),Vector2(0.775,0.195),Vector2(0.676,0.144),Vector2(0.406,0.124)],side,-1,0.007,graphite)
		_fl_shape(shell,[Vector2(0.372,0.258),Vector2(0.56,0.296),Vector2(0.720,0.282),Vector2(0.757,0.202),Vector2(0.668,0.157),Vector2(0.413,0.137)],side,-1,0.010,lens)
		_fl_shape(shell,[Vector2(0.420,0.241),Vector2(0.53,0.266),Vector2(0.585,0.227),Vector2(0.542,0.166),Vector2(0.440,0.166)],side,-1,0.012,reflector)
		_fl_shape(shell,[Vector2(0.590,0.274),Vector2(0.699,0.265),Vector2(0.728,0.210),Vector2(0.651,0.173),Vector2(0.585,0.206)],side,-1,0.012,reflector)
		var pos:=_fl_shape(shell,[Vector2(0.565,0.286),Vector2(0.702,0.274),Vector2(0.709,0.265),Vector2(0.569,0.272)],side,-1,0.015,front_glow)
		front_position.append(pos)
		front_low.append(_fl_shape(shell,[Vector2(0.601,0.261),Vector2(0.688,0.254),Vector2(0.711,0.212),Vector2(0.651,0.182),Vector2(0.603,0.212)],side,-1,0.015,front_glow))
		front_high.append(_fl_shape(shell,[Vector2(0.435,0.233),Vector2(0.521,0.252),Vector2(0.564,0.225),Vector2(0.530,0.182),Vector2(0.449,0.180)],side,-1,0.015,high_glow))
		# Shallow sculpted reflector bowls and real faceted optical housings.
		var optical:=material(Color("#c4cbd0"),0.31,0.36)
		var optical_shadow:=material(Color("#737f88"),0.37,0.32)
		_fl_optical_bowl(shell,Vector2(side*0.497,0.215),Vector2(0.055,0.039),optical,optical_shadow)
		_fl_optical_bowl(shell,Vector2(side*0.654,0.225),Vector2(0.044,0.037),optical,optical_shadow)
		var turn:Array[Vector2]=[Vector2(0.412,0.153),Vector2(0.519,0.157),Vector2(0.495,0.130),Vector2(0.422,0.132)]
		_fl_shape(shell,turn,side,-1,0.013,amber_off)
		blink_parts.append(_fl_shape(shell,turn,side,-1,0.016,amber))
		# Thin clear outer cover has continuous curvature and transparent dielectric,
		# all existing emissive zones remain behind it and are toggled as before.
		var cover:=material(Color(0.83,0.91,0.98,0.18),0.15,0.0)
		cover.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		cover.cull_mode=BaseMaterial3D.CULL_DISABLED
		_fl_clear_lens(shell,[Vector2(side*0.372,0.258),Vector2(side*0.56,0.296),Vector2(side*0.720,0.282),Vector2(side*0.757,0.202),Vector2(side*0.668,0.157),Vector2(side*0.413,0.137)],cover)
		# The X-theme silver trim hugs the bumper instead of sticking out on beams.
		_fl_shape(shell,[Vector2(0.738,0.131),Vector2(0.755,0.090),Vector2(0.460,-0.025),Vector2(0.482,-0.131),Vector2(0.684,-0.153),Vector2(0.671,-0.181),Vector2(0.453,-0.159),Vector2(0.415,-0.005)],side,-1,0.012,chrome)
		_fl_shape(shell,[Vector2(0.580,-0.143),Vector2(0.698,-0.165),Vector2(0.690,-0.245),Vector2(0.585,-0.265)],side,-1,0.008,graphite)
		# Real door shutlines are generated by the separated panels.
		_fl_seam(shell,[Vector2(-1.91,0.116),Vector2(-1.79,0.079),Vector2(-1.68,0.010)],side,0.0045,seal,0.007)
		_fl_seam(shell,[Vector2(1.94,0.08),Vector2(1.79,0.067),Vector2(1.65,0.015)],side,0.0045,seal,0.007)
		if side>0.0:
			# Right-rear fuel door, with rounded corners and a small notch.
			var flap:Array[Vector2]=[]
			for j in range(4):
				var corner:=Vector2(1.52+(0.067 if j in [0,3] else -0.067),0.285+(0.064 if j in [0,1] else -0.064))
				for k in range(7):
					var a:=float(j)*PI/2.0+float(k)*PI/12.0
					flap.append(corner+Vector2(cos(a),sin(a))*0.016)
			flap.append(flap[0])
			_fl_seam(shell,flap,side,0.004,seal,0.008)
		for z in [-0.17,0.66]:
			var door:Node3D=panels.door_parent(side,z<0.0)
			var hand_pt:=_fl_side_pt(Vector2(z,0.286),side,0.004)
			# Black pocket, shaped pull handle and subtle key insert on driver's door.
			rounded_box(door,hand_pt,Vector3(0.018,0.042,0.176),0.009,graphite)
			_fl_side_handle(door,z,side,paint)
			if side<0.0 and z<0.0:
				rounded_box(door,hand_pt+Vector3(side*0.018,0.005,0.066),Vector3(0.008,0.015,0.018),0.004,chrome)
	# Rear lamps, joined to the curved rear panel, in the same L/R order as front lights.
	for side in [-1.0,1.0]:
		_fl_shape(shell,[Vector2(0.51,0.293),Vector2(0.67,0.307),Vector2(0.727,0.244),Vector2(0.715,-0.066),Vector2(0.555,-0.084),Vector2(0.51,0.040)],side,1,0.007,graphite)
		_fl_shape(shell,[Vector2(0.527,0.284),Vector2(0.66,0.290),Vector2(0.713,0.237),Vector2(0.700,-0.053),Vector2(0.574,-0.068),Vector2(0.527,0.046)],side,1,0.010,tail_off)
		rear_position.append(_fl_shape(shell,[Vector2(0.538,0.270),Vector2(0.656,0.276),Vector2(0.696,0.233),Vector2(0.689,0.177),Vector2(0.541,0.173)],side,1,0.014,tail_glow))
		brake_lights.append(_fl_shape(shell,[Vector2(0.539,0.160),Vector2(0.690,0.162),Vector2(0.688,0.093),Vector2(0.541,0.09)],side,1,0.014,stop_glow))
		var rear_turn:Array[Vector2]=[Vector2(0.544,0.076),Vector2(0.687,0.078),Vector2(0.685,0.029),Vector2(0.553,0.026)]
		_fl_shape(shell,rear_turn,side,1,0.013,amber_off)
		blink_parts.append(_fl_shape(shell,rear_turn,side,1,0.017,amber))
		var rev:Array[Vector2]=[Vector2(0.561,0.014),Vector2(0.686,0.017),Vector2(0.685,-0.035),Vector2(0.584,-0.049)]
		_fl_shape(shell,rev,side,1,0.013,lens)
		reverse_lights.append(_fl_shape(shell,rev,side,1,0.017,reverse_glow))
		_fl_rect(shell,Vector2(side*0.53,-0.240),0.15,0.023,1,0.009,tail_off)
	_fl_rect(shell,Vector2(0,-0.250),0.80,0.055,1,0.007,graphite)
	# Flush plate recesses and plates, within one centimetre of nominal body length.
	var plate_mat:=material(Color("#dbdfdf"),0.64,0.0)
	for end in [-1,1]:
		var cy:float= -0.034 if end<0 else 0.105
		var plate_parent:Node3D=shell if end<0 else panels.lid_parent("trunk")
		_fl_rect(plate_parent,Vector2(0,cy),0.420,0.114,end,0.011,graphite)
		_fl_rect(plate_parent,Vector2(0,cy),0.393,0.089,end,0.014,plate_mat)
		var mark:=label3(plate_parent,Vector3(0,cy,float(end)*2.151),"УЧЕБНЫЙ",0.00072)
		mark.modulate=Color("#151c23")
		if end<0: mark.rotation.y=PI
	# Factory-inspired badge is now a relief mesh on the upper grille.
	# Boot lettering remains restrained.
	var rear_mark:=label3(panels.lid_parent("trunk"),Vector3(0,0.243,2.149),"L A D A",0.00082)
	rear_mark.modulate=Color("#d0d5da")
	var model_mark:=label3(panels.lid_parent("trunk"),Vector3(-0.32,0.205,2.132),"GRANTA",0.00047)
	model_mark.modulate=Color("#c8d0d6")
	# Bonnet and deck shutlines now follow actual moving panels.
	rounded_box(shell,Vector3(0,1.198,0.31),Vector3(0.085,0.030,0.10),0.012,graphite)
	beam(shell,Vector3(0,1.210,0.32),Vector3(0,1.42,0.49),0.006,0.006,graphite)
	for light in front_position+front_low+front_high+rear_position+reverse_lights+blink_parts+brake_lights: light.visible=false

func _build_wipers(shell:Node3D,black:Material) -> void:
	# Local X along glass width, Y along its rake, negative Z off the exterior.
	var metal_arm:=material(Color("#303337"),0.54,0.23)
	var rubber:=material(Color("#121417"),0.96)
	for i in range(2):
		var carrier:=Node3D.new()
		shell.add_child(carrier)
		carrier.position=Vector3(-0.49+0.55*float(i),0.559,-0.934)
		carrier.rotation.x=atan2(0.45,0.60)
		var pivot:=Node3D.new()
		carrier.add_child(pivot)
		wiper_pivots.append(pivot)
		pivot.rotation.z=deg_to_rad(3.0)
		var length:float=0.33 if i==0 else 0.30
		var blade:float=0.39 if i==0 else 0.35
		var arm_points:Array[Vector3]=[Vector3(0,0,-0.012),Vector3(length*0.16,0,-0.018),Vector3(length*0.39,0.001,-0.017),Vector3(length*0.65,0.006,-0.012),Vector3(length*0.86,0.012,-0.008),Vector3(length,0.017,-0.005)]
		_acc_wiper_sweep(pivot,arm_points,[0.012,0.012,0.010,0.007,0.005,0.004],[0.009,0.008,0.007,0.005,0.004,0.004],metal_arm,"RC8_WiperArm")
		rounded_box(pivot,Vector3(length+0.005,0.017,-0.006),Vector3(0.037,0.022,0.019),0.006,black)
		var blade_pts:Array[Vector3]=[]
		var widths:Array[float]=[]
		var depths:Array[float]=[]
		for k in range(13):
			var u:=float(k)/12.0
			blade_pts.append(Vector3(length+0.005+blade*(u-0.5),0.017+0.003*sin(PI*u),0.001+0.004*cos(PI*(u-0.5))))
			widths.append(lerpf(0.003,0.009,sin(PI*u)))
			depths.append(lerpf(0.003,0.006,sin(PI*u)))
		_acc_wiper_sweep(pivot,blade_pts,widths,depths,black,"RC8_CurvedWiperSpoiler")
		for j in blade_pts.size():blade_pts[j]+=Vector3(0,0,0.007)
		for j in widths.size():widths[j]*=0.48;depths[j]*=0.60
		_acc_wiper_sweep(pivot,blade_pts,widths,depths,rubber,"RC8_WiperRubber")
		disc(carrier,Vector3(0,0,-0.011),0.020,0.024,metal_arm)

func _acc_wiper_sweep(parent:Node3D,points:Array[Vector3],widths:Array,depths:Array,mat:Material,label:String) -> void:
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const SEGMENTS:=12
	for j in range(points.size()-1):
		for k in range(SEGMENTS):
			var pairs:Array[Vector2i]=[Vector2i(j,k),Vector2i(j+1,k),Vector2i(j+1,k+1),Vector2i(j,k),Vector2i(j+1,k+1),Vector2i(j,k+1)]
			for q in pairs:
				var a:=TAU*float(q.y)/SEGMENTS
				st.set_normal(Vector3(0,cos(a),sin(a)))
				st.add_vertex(points[q.x]+Vector3(0,cos(a)*float(widths[q.x]),sin(a)*float(depths[q.x])))
	# Closed rounded end faces; avoid hollow geometry at blade tips.
	for end in [0,points.size()-1]:
		for k in range(SEGMENTS):
			var a:=TAU*float(k)/SEGMENTS
			var b:=TAU*float(k+1)/SEGMENTS
			for point:Vector3 in [points[end],points[end]+Vector3(0,cos(a)*float(widths[end]),sin(a)*float(depths[end])),points[end]+Vector3(0,cos(b)*float(widths[end]),sin(b)*float(depths[end]))]:
				st.set_normal(Vector3.LEFT if end==0 else Vector3.RIGHT)
				st.add_vertex(point)
	var dm:=mat.duplicate() as StandardMaterial3D
	dm.cull_mode=BaseMaterial3D.CULL_DISABLED
	var part:=mesh(parent,st.commit(),Vector3.ZERO,dm)
	part.name=label

var _cabin_geometry_cache:Dictionary={}

func _cabin_bevel_coords(half:float,r:float)->PackedFloat32Array:
	var result:=PackedFloat32Array()
	# Fine geometry where the bevel reads on screen; tiny seams/switch edges
	# still retain real curved chamfers but need fewer invisible intervals.
	var steps:=6 if r>=0.012 else (4 if r>=0.004 else 2)
	for i in range(steps+1):
		result.append(-half+r*float(i)/float(steps))
	if half-r>0.00001: result.append(0.0)
	for i in range(steps+1):
		result.append(half-r+r*float(i)/float(steps))
	return result

func _cabin_bevel(parent:Node3D,pos:Vector3,size:Vector3,radius:float,mat:Material)->MeshInstance3D:
	var half:=size*0.5
	var r:=clampf(radius,0.0002,minf(half.x,minf(half.y,half.z))*0.98)
	var key:Vector4=Vector4(size.x,size.y,size.z,r)
	if not _cabin_geometry_cache.has(key):
		var inner:=half-Vector3.ONE*r
		var st:=SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var normals:Array[Vector3]=[Vector3.RIGHT,Vector3.LEFT,Vector3.UP,Vector3.DOWN,Vector3.BACK,Vector3.FORWARD]
		for normal in normals:
			var u:=Vector3.UP if absf(normal.y)<0.5 else Vector3.RIGHT
			var v:=normal.cross(u).normalized()
			var hu:float=absf(u.dot(half))
			var hv:float=absf(v.dot(half))
			var hn:float=absf(normal.dot(half))
			var us:=_cabin_bevel_coords(hu,r)
			var vs:=_cabin_bevel_coords(hv,r)
			for j in range(vs.size()-1):
				for k in range(us.size()-1):
					var coords:Array[Vector2]=[Vector2(us[k],vs[j]),Vector2(us[k],vs[j+1]),Vector2(us[k+1],vs[j+1]),Vector2(us[k],vs[j]),Vector2(us[k+1],vs[j+1]),Vector2(us[k+1],vs[j])]
					for q in coords:
						var raw:=normal*hn+u*q.x+v*q.y
						var base:=raw.clamp(-inner,inner)
						var n:Vector3=(raw-base).normalized()
						st.set_normal(n)
						st.set_uv(Vector2(q.x/hu,q.y/hv)*0.5+Vector2(0.5,0.5))
						st.add_vertex(base+n*r)
		st.index()
		_cabin_geometry_cache[key]=st.commit()
	return mesh(parent,_cabin_geometry_cache[key],pos,mat)

func _cabin_disc(parent:Node3D,pos:Vector3,radius:float,depth:float,mat:Material)->MeshInstance3D:
	# A revolved rounded edge, not a sharp cylinder. Surface normals follow the profile.
	var bevel:=minf(radius*0.24,depth*0.34)
	var profile:Array[Vector2]=[Vector2(0,-depth*0.5),Vector2(radius-bevel,-depth*0.5)]
	for i in range(1,7):
		var angle:float=-PI/2.0+PI/2.0*float(i)/6.0
		profile.append(Vector2(radius-bevel+bevel*cos(angle),-depth*0.5+bevel+bevel*sin(angle)))
	profile.append(Vector2(radius,depth*0.5-bevel))
	for i in range(1,7):
		var angle:float=PI/2.0*float(i)/6.0
		profile.append(Vector2(radius-bevel+bevel*cos(angle),depth*0.5-bevel+bevel*sin(angle)))
	profile.append(Vector2(0,depth*0.5))
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in range(profile.size()-1):
		for k in range(64):
			var a:=TAU*float(k)/64.0
			var b:=TAU*float(k+1)/64.0
			var q:=profile[j]
			var r:=profile[j+1]
			var v0:=Vector3(cos(a)*q.x,sin(a)*q.x,q.y)
			var v1:=Vector3(cos(b)*q.x,sin(b)*q.x,q.y)
			var v2:=Vector3(cos(b)*r.x,sin(b)*r.x,r.y)
			var v3:=Vector3(cos(a)*r.x,sin(a)*r.x,r.y)
			for vv:Vector3 in [v0,v2,v1,v0,v3,v2]:
				st.add_vertex(vv)
	st.generate_normals()
	st.index()
	var out:=mesh(parent,st.commit(),pos,mat)
	# Preserve existing disc() local axes / caller scaling convention.
	out.rotation.x=PI*0.5
	# Mesh was generated in XY, so rotate mesh back in local coordinates.
	var arr:Array=out.mesh.surface_get_arrays(0)
	var vertices:PackedVector3Array=arr[Mesh.ARRAY_VERTEX]
	var normals:PackedVector3Array=arr[Mesh.ARRAY_NORMAL]
	for i in range(vertices.size()):
		vertices[i]=vertices[i].rotated(Vector3.RIGHT,-PI*0.5)
		normals[i]=normals[i].rotated(Vector3.RIGHT,-PI*0.5)
	arr[Mesh.ARRAY_VERTEX]=vertices
	arr[Mesh.ARRAY_NORMAL]=normals
	var rotated:=ArrayMesh.new()
	rotated.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr)
	out.mesh=rotated
	return out

func _cabin_shift_boot(parent:Node3D,pos:Vector3,mat:Material)->void:
	# A continuous tapered, softly squared vinyl gaiter with restrained folds.
	# Longitudinal pleats stay aligned instead of spiralling into isolated bumps.
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows:Array[PackedVector3Array]=[]
	for i in range(33):
		var t:float=float(i)/32.0
		var rr:=PackedVector3Array()
		for j in range(64):
			var a:float=TAU*float(j)/64.0
			var square:float=1.0/pow(pow(absf(cos(a)),4.0)+pow(absf(sin(a)),4.0),0.25)
			var envelope:float=sin(PI*t)
			var longitudinal:float=cos(a*4.0)*0.0016*envelope
			var circumferential:float=cos(t*TAU*3.4+0.20*cos(a*4.0))*0.0015*envelope
			var radius:float=lerpf(0.076,0.0305,pow(t,0.83))*lerpf(square,1.0,t)+longitudinal+circumferential
			rr.append(Vector3(cos(a)*radius,-0.048+0.096*t,sin(a)*radius))
		rows.append(rr)
	for i in range(32):
		for j in range(64):
			var k:=(j+1)%64
			for vv:Vector3 in [rows[i][j],rows[i+1][k],rows[i+1][j],rows[i][j],rows[i][k],rows[i+1][k]]:
				st.add_vertex(vv)
	st.generate_normals()
	st.index()
	mesh(parent,st.commit(),pos,mat)
	var collar:=TorusMesh.new()
	collar.inner_radius=0.018
	collar.outer_radius=0.032
	collar.rings=64
	collar.ring_segments=16
	mesh(parent,collar,pos+Vector3(0,0.048,0),material(Color("#1b1c1d"),0.84))

func _cabin_pad(parent:Node3D,pos:Vector3,size:Vector3,mat:Material) -> MeshInstance3D:
	var sphere:=SphereMesh.new()
	sphere.radius=0.5
	sphere.height=1.0
	sphere.radial_segments=72
	sphere.rings=36
	var out:=mesh(parent,sphere,pos,mat)
	out.scale=size
	return out

func _cabin_dash(parent:Node3D,top:Material,lower:Material) -> void:
	# Rounded cross-section extends to the actual A-pillars, with a continuous
	# sculpted seam and an inset lower fascia rather than a stack of boxes.
	var rows:Array[Vector3]=[]
	var profiles:Array[Vector2]=[
		Vector2(0.535,-0.885),Vector2(0.596,-0.826),Vector2(0.614,-0.722),
		Vector2(0.607,-0.612),Vector2(0.57,-0.485),Vector2(0.505,-0.398),
		Vector2(0.440,-0.362),Vector2(0.389,-0.395),Vector2(0.345,-0.435),
		Vector2(0.310,-0.52),Vector2(0.30,-0.75),Vector2(0.335,-0.865)]
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for iteration in range(2):
		var refined:Array[Vector2]=[]
		for j in range(profiles.size()):
			var q:=profiles[j]
			var r:=profiles[(j+1)%profiles.size()]
			refined.append(q.lerp(r,0.22))
			refined.append(q.lerp(r,0.78))
		profiles.assign(refined)
	for i in range(49):
		var x:float=lerpf(-0.735,0.735,float(i)/48.0)
		var edge:float=pow(absf(x)/0.735,3.7)
		for yz in profiles:
			rows.append(Vector3(x,yz.x-edge*0.055,yz.y-edge*0.038))
	var n:int=profiles.size()
	for i in range(48):
		for j in range(n):
			var k:int=(j+1)%n
			for vv in [rows[i*n+j],rows[(i+1)*n+j],rows[(i+1)*n+k],rows[i*n+j],rows[(i+1)*n+k],rows[i*n+k]]:
				st.add_vertex(vv)
	for i in [0,48]:
		for j in range(1,n-1):
			for vv in [rows[i*n],rows[i*n+j],rows[i*n+j+1]]: st.add_vertex(vv)
	st.generate_normals()
	var m:=top.duplicate() as StandardMaterial3D
	m.cull_mode=BaseMaterial3D.CULL_DISABLED
	m.normal_enabled=m.normal_texture!=null
	mesh(parent,st.commit(),Vector3.ZERO,m)
	# Lower pad under the curved dash, extends toward both doors.
	_cabin_bevel(parent,Vector3(0,0.316,-0.552),Vector3(1.45,0.24,0.28),0.053,lower)

func _cabin_hub(parent:Node3D,mat:Material)->void:
	var outline:Array[Vector2]=[Vector2(-0.084,0.052),Vector2(-0.064,0.069),Vector2(0,0.073),Vector2(0.064,0.069),Vector2(0.084,0.052),Vector2(0.082,0.014),Vector2(0.066,-0.033),Vector2(0.037,-0.072),Vector2(0,-0.087),Vector2(-0.037,-0.072),Vector2(-0.066,-0.033),Vector2(-0.082,0.014)]
	for iteration in range(3):
		var smooth_outline:Array[Vector2]=[]
		for i in range(outline.size()):
			var q:=outline[i]
			var r:=outline[(i+1)%outline.size()]
			smooth_outline.append(q.lerp(r,0.25))
			smooth_outline.append(q.lerp(r,0.75))
		outline.assign(smooth_outline)
	var verts:Array[PackedVector3Array]=[]
	for level in [Vector2(0.84,-0.019),Vector2(0.92,-0.012),Vector2(0.98,-0.002),Vector2(1.0,0.009),Vector2(0.99,0.016),Vector2(0.97,0.022),Vector2(0.94,0.027),Vector2(0.88,0.031),Vector2(0.80,0.033)]:
		var rr:=PackedVector3Array()
		for point in outline: rr.append(Vector3(point.x*level.x,point.y*level.x,level.y))
		verts.append(rr)
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r in range(verts.size()-1):
		for j in range(outline.size()):
			var k:int=(j+1)%outline.size()
			for v in [verts[r][j],verts[r+1][j],verts[r+1][k],verts[r][j],verts[r+1][k],verts[r][k]]: st.add_vertex(v)
	for j in range(outline.size()):
		var k:int=(j+1)%outline.size()
		for v in [Vector3(0,0,0.034),verts[verts.size()-1][j],verts[verts.size()-1][k]]: st.add_vertex(v)
	st.generate_normals()
	var mm:=mat.duplicate() as StandardMaterial3D
	mm.cull_mode=BaseMaterial3D.CULL_DISABLED
	mm.normal_enabled=false
	mesh(parent,st.commit(),Vector3.ZERO,mm)

func _build_cockpit(shell:Node3D,black:Material,trim:Material,fabric:Material,metal:Material) -> void:
	# Separate dielectric cabin materials; shiny painted ABS is not bare metal.
	var mats=preload("res://scripts/cabin_materials.gd")
	var soft:StandardMaterial3D=mats.make("Cabin moulded dash",Color("#454849"),0.81,"plastic",6.5,0.22)
	var lower:StandardMaterial3D=mats.make("Cabin door/fascia plastic",Color("#4a4b4d"),0.81,"plastic",7.5,0.18)
	var silver:StandardMaterial3D=mats.solid("Cabin satin-painted ABS",Color("#8d9499"),0.42)
	var gloss:StandardMaterial3D=mats.make("Cabin satin console plastic",Color("#24272a"),0.48,"plastic",9.0,0.09,false)
	var stitch:StandardMaterial3D=mats.solid("Seat thread",Color("#626367"),0.96)
	black=mats.solid("Cabin black trim",Color("#161c22"),0.80)
	metal=mats.solid("Cabin steel shaft/rails",Color("#afb3b6"),0.42,1.0)
	var dial_face:StandardMaterial3D=mats.solid("Instrument face matte ink",Color("#12191e"),0.89)
	fabric=mats.make("Seat upholstery",Color("#4e5156"),0.94,"fabric",4.0,0.25)
	var carpet:StandardMaterial3D=mats.make("Cabin carpet",Color("#35383b"),0.94,"fabric",7.5,0.26)
	var rubber_mat:StandardMaterial3D=mats.make("Rubber mats and pedal faces",Color("#2f3236"),0.86,"rubber",3.5,0.22)
	var rubber_rib:StandardMaterial3D=mats.solid("Pedal grip rubber ribs",Color("#4c4e51"),0.92)
	var vinyl:StandardMaterial3D=mats.make("Gear lever boot vinyl",Color("#333537"),0.78,"leather",4.8,0.23)
	# The sculpted upper pad, lower fascia and instrument cowl follow the reference.
	# 0.8 cockpit audit: curved, joined surfaces rather than several tall blocks.
	_cabin_dash(shell,soft,lower)
	_cabin_pad(shell,Vector3(-0.40,0.655,-0.617),Vector3(0.56,0.30,0.28),soft)
	var cluster_rim:=_cabin_disc(shell,Vector3(-0.40,0.66,-0.472),0.137,0.034,gloss)
	cluster_rim.scale=Vector3(1.86,1,1.10)
	var cluster_inset:=_cabin_disc(shell,Vector3(-0.40,0.66,-0.452),0.129,0.017,black)
	cluster_inset.scale=Vector3(1.88,1,1.08)
	# passenger glovebox is embedded low in the fascia; separate seam and handle
	_cabin_bevel(shell,Vector3(0.46,0.33,-0.391),Vector3(0.45,0.155,0.025),0.012,lower)
	beam(shell,Vector3(0.26,0.397,-0.376),Vector3(0.66,0.397,-0.376),0.003,0.004,black)
	_cabin_bevel(shell,Vector3(0.47,0.375,-0.368),Vector3(0.078,0.019,0.012),0.005,gloss)
	var dial_parent:=Node3D.new()
	shell.add_child(dial_parent)
	dial_parent.position=Vector3(-0.40,0.673,-0.431)
	dial_parent.scale.y=1.0/cabin_scale
	rpm_needle=gauge(dial_parent,Vector3(-0.118,0,0),0.170,16,"x1000",dial_face)
	speed_needle=gauge(dial_parent,Vector3(0.118,0,0),0.170,20,"km/h",dial_face)
	var lcd:=glowing(Color("#263236"),0.07)
	lcd.resource_name="Instrument display diffuser"
	lcd.roughness=0.58
	_cabin_bevel(dial_parent,Vector3(0,0.0,0.009),Vector3(0.080,0.112,0.015),0.006,lcd)
	dash_speed=label3(dial_parent,Vector3(0,0.026,0.021),"00",0.00064)
	dash_rpm=label3(dial_parent,Vector3(0,-0.025,0.021),"0",0.00041)
	dash_gear=label3(dial_parent,Vector3(0,-0.005,0.021),"N",0.00065)
	for display in [dash_speed,dash_rpm,dash_gear]:display.shaded=false
	# Physical telltales sit above and below the LCD, all tied to controls.
	var icons:Dictionary={"left":["◀",Color("#60e88b"),Vector3(-0.047,0.077,0.024)],"right":["▶",Color("#60e88b"),Vector3(0.047,0.077,0.024)],"belt":["BELT",Color("#fe4c45"),Vector3(-0.057,0.043,0.025)],"park":["(P)",Color("#fe4c45"),Vector3(0.0,0.068,0.025)],"low":["LIGHT",Color("#60e88b"),Vector3(-0.055,0.022,0.025)],"high":["HIGH",Color("#65acff"),Vector3(0.055,0.022,0.025)],"engine":["ENG",Color("#ffb85b"),Vector3(0.058,0.043,0.025)],"abs":["ABS",Color("#ffcf62"),Vector3(0,-0.041,0.025)]}
	for key_name in icons:
		var item:Array=icons[key_name]
		var icon:=label3(dial_parent,item[2],item[0],0.00037)
		icon.modulate=item[1]
		icon.shaded=false
		icon.outline_size=0
		icon.visible=false
		cabin_lights[key_name]=icon
	# Side circular vents. Silver rim, five internal slats.
	for x in [-0.72,0.68]:
		var vent:=Node3D.new()
		shell.add_child(vent)
		vent.position=Vector3(x,0.54,-0.405)
		vent.scale.y=1.0/cabin_scale
		_cabin_disc(vent,Vector3.ZERO,0.061,0.022,silver)
		_cabin_disc(vent,Vector3(0,0,0.013),0.052,0.015,black)
		for j in range(5):
			var yy:float=-0.032+float(j)*0.016
			var width:float=2.0*sqrt(maxf(0.0,0.048*0.048-yy*yy))
			var slat:=_cabin_bevel(vent,Vector3(0,yy,0.022),Vector3(width,0.005,0.016),0.0023,lower)
			slat.rotation.x=-0.16
		_cabin_bevel(vent,Vector3(0,0,0.032),Vector3(0.026,0.009,0.008),0.003,silver)
	# Two high central vents, silver surround and central hazard triangle.
	var console:=Node3D.new()
	shell.add_child(console)
	console.position=Vector3(0.14,0.470,-0.475)
	# 0.8 refined center stack
	console.scale.x=0.78
	console.rotation.x=-0.12
	_cabin_bevel(console,Vector3(0,0.010,-0.025),Vector3(0.51,0.49,0.17),0.046,soft)
	_cabin_bevel(console,Vector3(0,0.010,0.062),Vector3(0.48,0.47,0.027),0.013,gloss)
	_cabin_bevel(console,Vector3(0,0.195,0.079),Vector3(0.46,0.138,0.020),0.008,silver)
	for x in [-0.118,0.118]:
		_cabin_bevel(console,Vector3(x,0.195,0.091),Vector3(0.173,0.107,0.018),0.008,black)
		for j in range(5):
			var slat:=_cabin_bevel(console,Vector3(x,0.153+float(j)*0.021,0.105),Vector3(0.151,0.007,0.017),0.003,lower)
			slat.rotation.x=-0.17
		_cabin_bevel(console,Vector3(x,0.185,0.117),Vector3(0.03,0.020,0.008),0.003,silver)
	hazard_off_mat=material(Color("#6d2428"),0.45)
	hazard_on_mat=glowing(Color("#ff3239"),1.2)
	hazard_button=_cabin_bevel(console,Vector3(0,0.198,0.113),Vector3(0.037,0.040,0.015),0.005,hazard_off_mat)
	var hz:=label3(console,Vector3(0,0.198,0.126),"△",0.00057)
	hz.modulate=Color("#ffdddd")
	# Original infotainment display and rotary controls, styled after reference.
	_cabin_bevel(console,Vector3(0,0.047,0.080),Vector3(0.438,0.152,0.028),0.012,black)
	var radio_screen:=glowing(Color("#172631"),0.18)
	radio_screen.resource_name="Infotainment screen anti-glare"
	radio_screen.roughness=0.48
	_cabin_bevel(console,Vector3(0,0.054,0.098),Vector3(0.404,0.128,0.013),0.006,radio_screen)
	var title:=label3(console,Vector3(-0.11,0.092,0.109),"FM 1",0.00040)
	title.modulate=Color("#9db2be")
	var clock_label:=label3(console,Vector3(0.114,0.092,0.109),"12:00",0.00036)
	clock_label.modulate=Color("#a3bbc5")
	var radio:=label3(console,Vector3(0,0.058,0.110),"90.0 MHz",0.00079)
	radio.modulate=Color("#c1d3d7")
	var line:=label3(console,Vector3(0,0.017,0.109),"‹   FM   ›",0.00043)
	line.modulate=Color("#91aab8")
	beam(console,Vector3(-0.18,0.033,0.110),Vector3(0.18,0.033,0.110),0.002,0.002,glowing(Color("#58727f"),0.18))
	_cabin_disc(console,Vector3(0,-0.027,0.108),0.014,0.018,silver)
	for x in [-0.13,-0.077,0.077,0.13]: _cabin_bevel(console,Vector3(x,-0.027,0.108),Vector3(0.037,0.019,0.008),0.004,lower)
	for j in range(3):
		var x:float=-0.132+float(j)*0.132
		_cabin_disc(console,Vector3(x,-0.088,0.095),0.045,0.024,silver)
		_cabin_disc(console,Vector3(x,-0.088,0.111),0.037,0.026,black)
		box(console,Vector3(x,-0.066,0.128),Vector3(0.005,0.015,0.004),silver)
		var caption:=label3(console,Vector3(x,-0.090,0.136),["FAN","AIR","TEMP"][j],0.00036)
		caption.modulate=Color("#bfc8d0")
		if j==2:
			for n in range(11):
				var angle:=deg_to_rad(-135+270.0*float(n)/10.0)
				var col:=Color("#4b8ce8") if n<5 else Color("#dc615a")
				_cabin_disc(console,Vector3(x+sin(angle)*0.041,-0.088+cos(angle)*0.041,0.119),0.003,0.003,material(col))
	for x in [-0.14,-0.07,0.0,0.07,0.14]: _cabin_bevel(console,Vector3(x,-0.147,0.095),Vector3(0.059,0.020,0.010),0.006,lower)
	# Sculpted lower row and socket recess add physical depth to the center stack.
	_cabin_bevel(console,Vector3(0,-0.188,0.086),Vector3(0.30,0.044,0.018),0.009,black)
	_cabin_disc(console,Vector3(0.105,-0.188,0.098),0.013,0.012,silver)
	_cabin_disc(console,Vector3(0.105,-0.188,0.105),0.009,0.006,black)
	_cabin_bevel(console,Vector3(-0.08,-0.188,0.102),Vector3(0.038,0.012,0.008),0.003,gloss)
	# Switch for exterior lights at left of steering column.
	light_knob=Node3D.new()
	shell.add_child(light_knob)
	light_knob.position=Vector3(-0.71,0.385,-0.37)
	_cabin_disc(light_knob,Vector3.ZERO,0.035,0.023,gloss)
	box(light_knob,Vector3(0,0.014,0.016),Vector3(0.006,0.024,0.005),silver)
	# Center tunnel, cup holders, storage well, gear lever and handbrake.
	_cabin_bevel(shell,Vector3(0.10,0.20,0.04),Vector3(0.30,0.28,1.04),0.062,lower)
	_cabin_bevel(shell,Vector3(0.10,0.346,-0.12),Vector3(0.195,0.027,0.22),0.012,gloss)
	_cabin_bevel(shell,Vector3(0.10,0.351,-0.41),Vector3(0.20,0.018,0.16),0.008,black)
	for z in [0.14,0.31]:
		var cup_rim:=TorusMesh.new()
		cup_rim.inner_radius=0.044
		cup_rim.outer_radius=0.057
		cup_rim.rings=64
		cup_rim.ring_segments=20
		mesh(shell,cup_rim,Vector3(0.10,0.348,z),gloss)
		var cup:=CylinderMesh.new()
		cup.top_radius=0.048
		cup.bottom_radius=0.041
		cup.height=0.009
		mesh(shell,cup,Vector3(0.10,0.343,z),black)
	_cabin_shift_boot(shell,Vector3(0.10,0.395,-0.12),vinyl)
	gear_lever=Node3D.new()
	shell.add_child(gear_lever)
	gear_lever.position=Vector3(0.10,0.352,-0.12)
	var stick:=CylinderMesh.new()
	stick.top_radius=0.014
	stick.bottom_radius=0.021
	stick.height=0.14
	stick.radial_segments=48
	mesh(gear_lever,stick,Vector3(0,0.09,0),metal)
	_cabin_bevel(gear_lever,Vector3(0,0.176,0),Vector3(0.067,0.069,0.064),0.025,gloss)
	var pattern:=label3(gear_lever,Vector3(0,0.203,0.025),"1 3 5
2 4 R",0.00038)
	pattern.rotation.x=-0.75
	pattern.modulate=Color("#f0f0f0")
	handbrake_lever=Node3D.new()
	shell.add_child(handbrake_lever)
	handbrake_lever.position=Vector3(0.095,0.356,0.52)
	_cabin_bevel(handbrake_lever,Vector3(0,0,-0.14),Vector3(0.055,0.055,0.28),0.024,black)
	_cabin_bevel(handbrake_lever,Vector3(0,0,-0.285),Vector3(0.04,0.04,0.03),0.013,silver)
	# Seats and rail bases, fitted to the actual cabin. Keep rear headrests
	# forward of the sloping backlight rather than floating in the trunk glass.
	var cloth_insert:StandardMaterial3D=mats.make("Seat fabric inserts",Color("#5b5e63"),0.94,"fabric",5.6,0.28)
	for x in [-0.38,0.38]:
		_cabin_bevel(shell,Vector3(x,0.097,0.21),Vector3(0.39,0.09,0.50),0.025,black)
		for xx in [-0.16,0.16]: beam(shell,Vector3(x+xx,0.065,-0.07),Vector3(x+xx,0.065,0.49),0.025,0.025,metal)
		_cabin_bevel(shell,Vector3(x,0.20,0.23),Vector3(0.51,0.20,0.57),0.080,fabric)
		_cabin_bevel(shell,Vector3(x,0.294,0.23),Vector3(0.34,0.066,0.48),0.026,cloth_insert)
		for side in [-1.0,1.0]:
			_cabin_bevel(shell,Vector3(x+side*0.203,0.282,0.235),Vector3(0.11,0.13,0.48),0.048,fabric)
			beam(shell,Vector3(x+side*0.144,0.328,0.005),Vector3(x+side*0.144,0.328,0.45),0.003,0.004,stitch)
		var back:=Node3D.new()
		shell.add_child(back)
		back.position=Vector3(x,0.555,0.50)
		back.rotation.x=0.16
		_cabin_bevel(back,Vector3.ZERO,Vector3(0.49,0.60,0.16),0.073,fabric)
		_cabin_bevel(back,Vector3(0,-0.005,-0.075),Vector3(0.33,0.45,0.054),0.024,cloth_insert)
		for side in [-1.0,1.0]:
			_cabin_bevel(back,Vector3(side*0.182,-0.015,-0.073),Vector3(0.11,0.49,0.13),0.052,fabric)
			beam(back,Vector3(side*0.128,-0.185,-0.112),Vector3(side*0.128,0.185,-0.112),0.003,0.004,stitch)
			beam(back,Vector3(side*0.06,0.26,0),Vector3(side*0.06,0.37,0),0.010,0.010,metal)
		for j in range(3):
			_cabin_bevel(back,Vector3(0,-0.130+float(j)*0.125,-0.104),Vector3(0.235,0.003,0.003),0.0014,stitch)
		_cabin_bevel(back,Vector3(0,0.39,0.004),Vector3(0.23,0.16,0.14),0.055,fabric)
	# Rear bench, seat back and headrests are fully within the cabin.
	_cabin_bevel(shell,Vector3(0,0.20,0.87),Vector3(1.34,0.19,0.42),0.060,fabric)
	_cabin_bevel(shell,Vector3(0,0.288,0.84),Vector3(1.21,0.057,0.33),0.026,cloth_insert)
	var rear_back:=Node3D.new()
	shell.add_child(rear_back)
	rear_back.position=Vector3(0,0.488,0.96)
	rear_back.rotation.x=-0.20
	_cabin_bevel(rear_back,Vector3.ZERO,Vector3(1.31,0.47,0.14),0.055,fabric)
	for x in [-0.43,0.0,0.43]:
		_cabin_bevel(rear_back,Vector3(x,0,-0.072),Vector3(0.37,0.35,0.048),0.025,cloth_insert)
	for x in [-0.43,0.43]:
		_cabin_bevel(shell,Vector3(x,0.77,0.80),Vector3(0.24,0.16,0.13),0.045,fabric)
	# Door cards with continuous dark upper rail, silver handle and recessed controls.
	for side in [-1.0,1.0]:
		var front_card:Node3D=panels.door_parent(side,true)
		var rear_card:Node3D=panels.door_parent(side,false)
		var front_first:=front_card.get_child_count()
		var rear_first:=rear_card.get_child_count()
		_cabin_bevel(front_card,Vector3(side*0.717,0.270,-0.36),Vector3(0.082,0.52,0.80),0.035,lower)
		_cabin_bevel(front_card,Vector3(side*0.696,0.472,-0.36),Vector3(0.087,0.080,0.80),0.022,soft)
		_cabin_bevel(front_card,Vector3(side*0.674,0.327,-0.20),Vector3(0.12,0.080,0.48),0.032,soft)
		_cabin_bevel(front_card,Vector3(side*0.680,0.414,-0.41),Vector3(0.032,0.060,0.155),0.015,gloss)
		_cabin_bevel(front_card,Vector3(side*0.659,0.418,-0.41),Vector3(0.029,0.022,0.105),0.008,silver)
		for z in [-0.17,-0.10]: _cabin_bevel(front_card,Vector3(side*0.665,0.371,z),Vector3(0.041,0.013,0.043),0.004,gloss)
		_cabin_bevel(front_card,Vector3(side*0.688,0.145,-0.16),Vector3(0.072,0.13,0.45),0.027,soft)
		_cabin_bevel(front_card,Vector3(side*0.662,0.194,-0.16),Vector3(0.038,0.031,0.36),0.014,black)
		var speaker:=_cabin_disc(front_card,Vector3(side*0.667,0.155,-0.35),0.064,0.012,black)
		speaker.rotation.y=-side*PI/2.0
		var grille:=_cabin_disc(front_card,Vector3(side*0.659,0.155,-0.35),0.055,0.006,lower)
		grille.rotation.y=-side*PI/2.0
		for j in range(7):
			var yy:float=0.155+(float(j)-3.0)*0.011
			var width:float=2.0*sqrt(maxf(0.0,0.047*0.047-pow(yy-0.155,2.0)))
			_cabin_bevel(front_card,Vector3(side*0.655,yy,-0.35),Vector3(0.003,0.003,width),0.001,black)
		# Rear door skin stays flush with the body instead of duplicating front armrest.
		_cabin_bevel(rear_card,Vector3(side*0.713,0.275,0.52),Vector3(0.075,0.52,0.70),0.028,lower)
		_cabin_bevel(rear_card,Vector3(side*0.696,0.472,0.52),Vector3(0.087,0.080,0.70),0.022,soft)
		_cabin_bevel(rear_card,Vector3(side*0.673,0.327,0.48),Vector3(0.11,0.075,0.38),0.030,soft)
		_cabin_bevel(rear_card,Vector3(side*0.680,0.414,0.28),Vector3(0.032,0.055,0.124),0.013,gloss)
		_cabin_bevel(rear_card,Vector3(side*0.659,0.418,0.28),Vector3(0.029,0.022,0.088),0.008,silver)
		_cabin_bevel(rear_card,Vector3(side*0.67,0.367,0.47),Vector3(0.036,0.013,0.043),0.004,gloss)
		for j in range(front_first,front_card.get_child_count()):_cabin_disable_shadow(front_card.get_child(j))
		for j in range(rear_first,rear_card.get_child_count()):_cabin_disable_shadow(rear_card.get_child(j))
	# Carpet footwells and inset mats under pedals, kept below the pedal mechanism.
	for x in [-0.38,0.38]:
		_cabin_bevel(shell,Vector3(x,0.004,-0.31),Vector3(0.49,0.035,0.57),0.014,carpet)
		_cabin_bevel(shell,Vector3(x,0.025,-0.31),Vector3(0.40,0.014,0.48),0.006,rubber_mat)
		for n in range(10):
			box(shell,Vector3(x,0.034,-0.52+float(n)*0.046),Vector3(0.36,0.004,0.006),rubber_mat)
	# Two belt states and red receiver; no driver avatar obstructs view.
	var belt_mat:StandardMaterial3D=mats.make("Seatbelt webbing",Color("#292c30"),0.94,"fabric",8.0,0.18)
	belt_fastened=Node3D.new()
	belt_loose=Node3D.new()
	shell.add_child(belt_fastened)
	shell.add_child(belt_loose)
	beam(belt_fastened,Vector3(-0.725,0.92,0.24),Vector3(-0.19,0.28,0.39),0.047,0.009,belt_mat)
	beam(belt_fastened,Vector3(-0.69,0.22,0.42),Vector3(-0.19,0.28,0.39),0.047,0.009,belt_mat)
	beam(belt_loose,Vector3(-0.725,0.92,0.24),Vector3(-0.725,0.21,0.39),0.047,0.009,belt_mat)
	_cabin_bevel(shell,Vector3(-0.18,0.30,0.39),Vector3(0.054,0.09,0.067),0.014,black)
	_cabin_bevel(shell,Vector3(-0.18,0.348,0.39),Vector3(0.045,0.014,0.049),0.005,material(Color("#e84843")))
	belt_fastened.visible=false
	for i in range(3):
		var pedal:=Node3D.new()
		shell.add_child(pedal)
		pedal.position=Vector3(-0.58+0.13*float(i),0.03,-0.49)
		_cabin_bevel(pedal,Vector3(0,0.06,0),Vector3(0.057 if i==2 else 0.075,0.12,0.018),0.007,rubber_mat)
		_cabin_bevel(pedal,Vector3(0,0.065,-0.017),Vector3(0.024,0.12,0.020),0.007,metal)
		for j in range(6): _cabin_bevel(pedal,Vector3(0,0.018+float(j)*0.017,0.012),Vector3(0.046,0.005,0.004),0.0018,rubber_rib)
		pedal_meshes.append(pedal)
	# Circular wheel on the unscaled chassis, not the height-scaled shell.
	# This avoids oval distortion when the physical steering angle changes.
	steering_wheel=Node3D.new()
	add_child(steering_wheel)
	steering_wheel.position=Vector3(-0.40,0.605*cabin_scale+cabin_y_offset-0.032,-0.245)
	var leather:StandardMaterial3D=mats.make("Wheel grip leather/vinyl",Color("#363839"),0.78,"leather",6.0,0.25)
	var wheel_torus:=TorusMesh.new()
	wheel_torus.inner_radius=0.153
	wheel_torus.outer_radius=0.183
	wheel_torus.rings=96
	wheel_torus.ring_segments=36
	var ring:=mesh(steering_wheel,wheel_torus,Vector3.ZERO,leather)
	ring.rotation.x=PI/2.0
	for side in [-1.0,1.0]:
		var spoke:=_cabin_bevel(steering_wheel,Vector3(side*0.111,0.010,-0.003),Vector3(0.115,0.038,0.031),0.013,soft)
		spoke.rotation.z=side*0.12
		var lower_spoke:=_cabin_bevel(steering_wheel,Vector3(side*0.041,-0.109,-0.005),Vector3(0.038,0.106,0.027),0.011,gloss)
		lower_spoke.rotation.z=side*0.40
	# Three-spoke Granta-style soft triangular airbag module with a subtle emblem.
	_cabin_hub(steering_wheel,soft)
	var emblem:=_cabin_disc(steering_wheel,Vector3(0,0.015,0.036),0.020,0.008,silver)
	emblem.scale.x=1.52
	var emblem_inset:=_cabin_disc(steering_wheel,Vector3(0,0.015,0.041),0.017,0.005,gloss)
	emblem_inset.scale.x=1.52
	var logo:=label3(steering_wheel,Vector3(0,0.015,0.046),"LADA",0.00029)
	logo.modulate=Color("#bdc6cc")
	logo.outline_size=0
	var airbag:=label3(steering_wheel,Vector3(0,-0.043,0.038),"AIRBAG",0.00022)
	airbag.modulate=Color("#8f969b")
	airbag.outline_size=0
	# Stalks behind wheel: moving actual lever visible in cockpit.
	left_stalk=Node3D.new()
	right_stalk=Node3D.new()
	for side in [-1,1]:
		var stalk:=left_stalk if side==-1 else right_stalk
		shell.add_child(stalk)
		stalk.position=Vector3(-0.40+float(side)*0.06,0.60,-0.41)
		beam(stalk,Vector3.ZERO,Vector3(float(side)*0.14,0.01,0.02),0.021,0.023,black)
		_cabin_bevel(stalk,Vector3(float(side)*0.13,0.01,0.02),Vector3(0.066,0.028,0.031),0.009,lower)

# Continuous curved glazing retains the existing four corner anchors.
# Windshield remains its original plane so deployed wipers never clip.
func _fl_glass_quad(shell:Node3D,a:Vector3,b:Vector3,c:Vector3,d:Vector3,bow:Vector3,mat:Material)->void:
	var rows:Array[PackedVector3Array]=[]
	for j in range(13):
		var v:=float(j)/12.0
		var row:=PackedVector3Array()
		for i in range(17):
			var u:=float(i)/16.0
			row.append(a.lerp(b,u).lerp(d.lerp(c,u),v)+bow*sin(PI*u)*sin(PI*v))
		rows.append(row)
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in range(12):
		for i in range(16):
			for p:Vector3 in [rows[j][i],rows[j+1][i],rows[j+1][i+1],rows[j][i],rows[j+1][i+1],rows[j][i+1]]:
				st.add_vertex(p)
	st.generate_normals()
	mesh(shell,st.commit(),Vector3.ZERO,mat)

func _fl_frame(shell:Node3D,a:Vector3,b:Vector3,width:float,depth:float,mat:Material)->MeshInstance3D:
	# Round full cross-section, with overlapping enclosed ends at connected pillars.
	var part:=rounded_box(shell,(a+b)*0.5,Vector3(width,a.distance_to(b)+0.014,depth),minf(width,depth)*0.43,mat)
	part.quaternion=Quaternion(Vector3.UP,(b-a).normalized())
	return part

var panels:Node

func _make_car() -> void:
	var paint := ExteriorMaterials.paint(Color("#53606c"))
	var exterior_black:=ExteriorMaterials.trim()
	var black := material(Color("#161c22"),0.78)
	var trim := material(Color("#282f33"),0.43)
	var fabric := material(Color("#454952"),0.95)
	var metal := material(Color("#8d949b"),0.34,0.8)
	var glass := ExteriorMaterials.window(Color(0.53,0.69,0.73,0.085))
	glass.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	var side_glass:=glass.duplicate() as StandardMaterial3D
	side_glass.albedo_color=Color(0.46,0.60,0.65,0.23)
	side_glass.cull_mode=BaseMaterial3D.CULL_DISABLED
	var shell := Node3D.new()
	add_child(shell)
	shell_model=shell
	shell.scale.y=cabin_scale
	shell.position.y=cabin_y_offset
	panels=preload("res://scripts/vehicle_openable_panels.gd").new()
	add_child(panels)
	panels.setup(self,shell,paint,exterior_black,metal)
	# The outside skin is continuous, with true openings for cabin and wheel wells.
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var floor_st:=SurfaceTool.new()
	floor_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings:Array[PackedVector3Array]=[]
	var zs:Array[float]=[]
	for n in range(193): zs.append(lerpf(-2.134,2.134,float(n)/192.0))
	# Angle-sampled arch openings: high curvature near sill without staircase edges.
	for axle:float in [-wheelbase/2.0,wheelbase/2.0]:
		for i in range(49): zs.append(axle+FL_ARCH_RADIUS_Z*cos(PI*float(i)/48.0))
	for anchor in [-wheelbase/2.0-0.405,-wheelbase/2.0+0.405,wheelbase/2.0-0.405,wheelbase/2.0+0.405,-0.90,1.11,-1.99,-0.92,1.20,-0.865,0.12,0.947]: zs.append(anchor)
	zs.sort()
	for z:float in zs: rings.append(_fl_ring(z))
	for n in range(rings.size()-1):
		if zs[n+1]-zs[n]<0.00001: continue
		for j in range(rings[n].size()):
			# Keep the central cabin open; retain shoulders and the black inner floor.
			if j>=6*FL_RING_SUBDIV and j<10*FL_RING_SUBDIV and zs[n]>=-0.9001 and zs[n+1]<=1.1101: continue
			var k:=(j+1)%rings[n].size()
			if panels.add_skin_quad(zs[n],zs[n+1],j,FL_RING_SUBDIV,[rings[n][j],rings[n+1][j],rings[n+1][k],rings[n][k]]):continue
			var surf:=floor_st if j==rings[n].size()-1 else st
			for v:Vector3 in [rings[n][j],rings[n+1][j],rings[n+1][k],rings[n][j],rings[n+1][k],rings[n][k]]: surf.add_vertex(v)
	st.generate_normals()
	floor_st.generate_normals()
	var carmat:=paint.duplicate() as StandardMaterial3D
	carmat.cull_mode=BaseMaterial3D.CULL_DISABLED
	var body_mesh:=mesh(shell,st.commit(),Vector3.ZERO,carmat)
	body_mesh.layers=6
	panels.finish_skin()
	var floor_mat:=exterior_black.duplicate() as StandardMaterial3D
	floor_mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	mesh(shell,floor_st.commit(),Vector3.ZERO,floor_mat)
	for end in [-1,1]:
		var cap:Array[Vector2]=[]
		for v:Vector3 in _fl_ring(float(end)*2.134): cap.append(Vector2(v.x,v.y))
		if end>0:
			panels.rear_cap(cap,carmat)
		else:
			var cap_mesh:=_fl_face(shell,cap,end,0.0,carmat,6)
			cap_mesh.layers=6
	# The real chassis blocks views from one wheel arch to the opposite wheel.
	# Inboard walls are well inside tire travel, and the low pan is visual only.
	var liner:=ExteriorMaterials.rubber()
	box(shell,Vector3(0,-0.396,0),Vector3(0.86,0.064,3.98),liner)
	for side in [-1.0,1.0]:
		for z in [-wheelbase/2.0,wheelbase/2.0]:
			box(shell,Vector3(side*0.430,-0.140,z),Vector3(0.035,0.54,0.79),liner)
			var lip_pts:Array[Vector2]=[]
			for j in range(49):
				var zlip:float=z-FL_ARCH_RADIUS_Z*cos(PI*float(j)/48.0)
				var q:=_fl_section(zlip)
				lip_pts.append(Vector2(zlip,_fl_arch_bottom(zlip,q.z)+0.029))
			_fl_seam(shell,lip_pts,side,0.018,liner,0.0045)
	# Sloped glazing, real frame, roof with three transverse curves.
	glass.cull_mode=BaseMaterial3D.CULL_DISABLED
	var roofmat:=paint.duplicate() as StandardMaterial3D
	roofmat.cull_mode=BaseMaterial3D.CULL_DISABLED
	var al:=Vector3(-0.68,0.55,-0.91)
	var ar:=Vector3(0.68,0.55,-0.91)
	var bl:=Vector3(-0.55,1.15,-0.46)
	var br:=Vector3(0.55,1.15,-0.46)
	var cl:=Vector3(-0.54,1.14,0.63)
	var cr:=Vector3(0.54,1.14,0.63)
	var dl:=Vector3(-0.70,0.505,1.12)
	var dr:=Vector3(0.70,0.505,1.12)
	_fl_glass_quad(shell,al,ar,br,bl,Vector3(0,0.004,-0.009),glass)
	_fl_glass_frit(shell,al,ar,br,bl,Vector3(0,0.004,-0.010),ExteriorMaterials.trim())
	_fl_glass_quad(shell,dl,cl,cr,dr,Vector3(0,0.008,0.016),side_glass)
	_fl_glass_frit(shell,dl,cl,cr,dr,Vector3(0,0.008,0.018),ExteriorMaterials.trim())
	var mid_l:=Vector3(-0.56,1.16,0.08)
	var mid_r:=Vector3(0.56,1.16,0.08)
	# Roof crown: curved full-width sheet with separate headliner, not a flat top.
	var roof_points:Array[PackedVector3Array]=[]
	for j in range(33):
		var t:=float(j)/32.0
		var left:=bl.lerp(mid_l,t*2.0) if t<=0.5 else mid_l.lerp(cl,(t-0.5)*2.0)
		var right:=br.lerp(mid_r,t*2.0) if t<=0.5 else mid_r.lerp(cr,(t-0.5)*2.0)
		var row:=PackedVector3Array()
		for k in range(25):
			var u:=float(k)/24.0
			var p:=left.lerp(right,u)
			p.y+=sin(PI*u)*(0.012+sin(PI*t)*0.030)
			row.append(p)
		roof_points.append(row)
	var roof_st:=SurfaceTool.new()
	roof_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var inner_st:=SurfaceTool.new()
	inner_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in range(32):
		for k in range(24):
			for v:Vector3 in [roof_points[j][k],roof_points[j+1][k],roof_points[j+1][k+1],roof_points[j][k],roof_points[j+1][k+1],roof_points[j][k+1]]:
				roof_st.add_vertex(v)
				inner_st.add_vertex(v-Vector3(0,0.025,0))
	# Rounded brow is an actual closed fascia, not a floating extra bar.
	for j in [0,32]:
		for k in range(24):
			var a:Vector3=roof_points[j][k]
			var b:Vector3=roof_points[j][k+1]
			var c:=b-Vector3(0,maxf(0.008,0.018*sin(PI*float(k+1)/24.0)),0)
			var d:=a-Vector3(0,maxf(0.008,0.018*sin(PI*float(k)/24.0)),0)
			for p:Vector3 in [a,b,c,a,c,d]:roof_st.add_vertex(p)
	roof_st.generate_normals()
	inner_st.generate_normals()
	mesh(shell,roof_st.commit(),Vector3.ZERO,roofmat)
	var lining:StandardMaterial3D=preload("res://scripts/cabin_materials.gd").make("Woven headliner",Color("#777975"),0.93,"headliner",3.8,0.18)
	lining.cull_mode=BaseMaterial3D.CULL_DISABLED
	mesh(shell,inner_st.commit(),Vector3.ZERO,lining)
	# Paint surrounds connect roof, windshield and beltline continuously.
	poly(shell,[Vector3(-0.79,0.496,-0.94),al,ar,Vector3(0.79,0.496,-0.94)],roofmat)
	poly(shell,[dl,dr,Vector3(0.74,0.476,1.20),Vector3(-0.74,0.476,1.20)],roofmat)
	box(shell,Vector3(0,-0.025,0.08),Vector3(1.46,0.045,1.98),exterior_black)
	for side_sign in [-1.0,1.0]:
		var front_door:Node3D=panels.door_parent(side_sign,true)
		var rear_door:Node3D=panels.door_parent(side_sign,false)
		var bottom_a:=Vector3(side_sign*0.72,0.505,-0.85)
		var bottom_b:=Vector3(side_sign*0.75,0.520,0.12)
		var bottom_c:=Vector3(side_sign*0.72,0.520,0.91)
		var top_a:=Vector3(side_sign*0.55,1.15,-0.46)
		var top_b:=Vector3(side_sign*0.56,1.16,0.08)
		var top_c:=Vector3(side_sign*0.54,1.14,0.63)
		_fl_glass_quad(front_door,bottom_a,bottom_b,top_b,top_a,Vector3(side_sign*0.013,0,0),side_glass)
		_fl_glass_quad(rear_door,bottom_b,bottom_c,top_c,top_b,Vector3(side_sign*0.014,0,0),side_glass)
		var c_outer:=Vector3(side_sign*0.70,0.505,1.12)
		# Broad painted C pillar and shaped sill join body instead of skeletal beams.
		poly(shell,[bottom_c,c_outer,top_c],roofmat)
		poly(front_door,[Vector3(side_sign*0.79,0.462,-0.86),bottom_a,bottom_b,Vector3(side_sign*0.80,0.474,0.12)],roofmat)
		poly(rear_door,[Vector3(side_sign*0.80,0.474,0.12),bottom_b,bottom_c,Vector3(side_sign*0.795,0.46,0.947)],roofmat)
		poly(shell,[bottom_c,c_outer,Vector3(side_sign*0.795,0.46,1.12),Vector3(side_sign*0.795,0.46,0.947)],roofmat)
		for pair in [[bottom_a,top_a],[top_a,top_b],[bottom_a,bottom_b]]:
			_fl_frame(front_door,pair[0],pair[1],0.056,0.040,paint)
		for pair in [[bottom_c,top_c],[top_b,top_c],[bottom_b,bottom_c]]:
			_fl_frame(rear_door,pair[0],pair[1],0.056,0.040,paint)
		_fl_frame(front_door,bottom_b-Vector3(0,0,0.015),top_b-Vector3(0,0,0.015),0.026,0.027,exterior_black)
		_fl_frame(rear_door,bottom_b+Vector3(0,0,0.015),top_b+Vector3(0,0,0.015),0.026,0.027,exterior_black)
		_fl_frame(shell,bottom_b,top_b,0.064,0.039,exterior_black)
		# Fine window rubbers overlap the frame, avoiding transparent cracks.
		for pair in [[bottom_a,top_a],[bottom_a,bottom_b]]:
			beam(front_door,pair[0]+Vector3(side_sign*0.009,0,0),pair[1]+Vector3(side_sign*0.009,0,0),0.012,0.012,ExteriorMaterials.rubber())
		for pair in [[bottom_c,top_c],[bottom_b,bottom_c]]:
			beam(rear_door,pair[0]+Vector3(side_sign*0.009,0,0),pair[1]+Vector3(side_sign*0.009,0,0),0.012,0.012,ExteriorMaterials.rubber())
		# Mirror shell and glass are built together below, on a door-mounted support.
		var mirror_base:=rounded_box(front_door,Vector3(side_sign*0.768,0.585,-0.70),Vector3(0.10,0.135,0.18),0.025,ExteriorMaterials.gloss_trim())
		mirror_base.layers=2
		beam(front_door,Vector3(side_sign*0.77,0.575,-0.70),Vector3(side_sign*0.88,0.625,-0.70),0.068,0.083,ExteriorMaterials.gloss_trim())
	for pair in [[al,bl],[ar,br],[cl,dl],[cr,dr],[bl,br],[cl,cr],[al,ar],[dl,dr]]:
		_fl_frame(shell,pair[0],pair[1],0.067,0.052,paint)
	for x in [-0.58,0.58]:
		var lamp:=SpotLight3D.new()
		lamp.position=Vector3(x,0.25*cabin_scale+cabin_y_offset,-2.16)
		lamp.rotation_degrees.x=-3.8
		lamp.light_color=Color("#fff0d6")
		lamp.light_energy=7.0
		lamp.spot_attenuation=0.68
		lamp.light_cull_mask=1
		lamp.spot_range=42.0
		lamp.spot_angle=32.0
		lamp.visible=false
		add_child(lamp)
		lamps.append(lamp)
	_build_exterior_details(shell,paint,exterior_black,metal)
	_build_wipers(shell,exterior_black)
	var first_cabin_child:=shell.get_child_count()
	shell.set_meta("damage_exterior_count",first_cabin_child)
	_build_cockpit(shell,black,trim,fabric,metal)
	# Interior is enclosed by the shell/roof, which already casts shadows. Avoid
	# layered trim/panel self-shadow acne and redundant tiny cabin shadow draws.
	for i in range(first_cabin_child,shell.get_child_count()):
		_cabin_disable_shadow(shell.get_child(i))
	if steering_wheel!=null: _cabin_disable_shadow(steering_wheel)
	cabin_fill=OmniLight3D.new()
	cabin_fill.position=Vector3(0,0.79,0.02)
	cabin_fill.light_color=Color("#b9d1ec")
	cabin_fill.light_energy=0.27
	cabin_fill.omni_range=1.6
	cabin_fill.light_cull_mask=2
	cabin_fill.light_bake_mode=Light3D.BAKE_DISABLED
	cabin_fill.visible=daylight_cabin
	add_child(cabin_fill)
	for i in range(4):
		var carrier:=Node3D.new()
		add_child(carrier)
		var pivot:=Node3D.new()
		carrier.add_child(pivot)
		var rubber:=ExteriorMaterials.tire()
		var wheel_silver:=ExteriorMaterials.wheel_finish(Color("#c4cbd0"))
		var wheel_dark:=ExteriorMaterials.wheel_finish(Color("#414850"))
		var outer_side:float=-1.0 if i%2==0 else 1.0
		tire_mesh(pivot,rubber)
		_fl_wheel_detail(carrier,pivot,outer_side,i,wheel_silver,wheel_dark,trim)
		wheel_visuals.append(carrier)
	camera_inside=Camera3D.new()
	camera_inside.position=camera_base
	camera_inside.fov=DRIVER_FOV_DEFAULT
	camera_inside.rotation.x=DRIVER_PITCH_DEFAULT
	camera_inside.near=0.035
	add_child(camera_inside)
	camera_inside.current=true
	camera_outside=Camera3D.new()
	camera_outside.position=Vector3(0,2.9,5.6)
	camera_outside.rotation_degrees.x=-14.0
	camera_outside.fov=70
	add_child(camera_outside)
	_add_mirror(panels.door_parent(-1.0,true),Vector3(-0.925,0.64,-0.66),Vector2(0.218,0.127),Vector3(-1.01,0.65,-0.58),-0.16,ExteriorMaterials.gloss_trim())
	_add_mirror(panels.door_parent(1.0,true),Vector3(0.925,0.64,-0.66),Vector2(0.218,0.127),Vector3(1.01,0.65,-0.58),0.16,ExteriorMaterials.gloss_trim())
	beam(shell,Vector3(0,1.145,-0.47),Vector3(0,1.095,-0.48),0.022,0.021,black)
	_add_mirror(shell,Vector3(0.0,1.035,-0.38),Vector2(0.27,0.095),Vector3(0,1.03,1.16),0.0,black)


func _cabin_disable_shadow(node:Node) -> void:
	if node is MeshInstance3D: node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for child in node.get_children(): _cabin_disable_shadow(child)


func sync_mirror_environment(force:bool=false) -> void:
	# Keep the real World3D and live NPCs. Camera-specific Environment overrides
	# prevent three additional SDFGI cascades/screen-space post-process pipelines.
	var source:Environment=get_world_3d().environment
	if source==null:return
	# Resource setters do not all emit a changed signal consistently. Poll only
	# once per 0.15s, comparing the finite set of lighting properties we retain.
	var signature:Array=[source.get_instance_id(),source.background_mode,source.background_color,source.background_energy_multiplier,source.sky,source.sky_rotation,source.ambient_light_source,source.ambient_light_color,source.ambient_light_energy,source.ambient_light_sky_contribution,source.reflected_light_source,source.tonemap_mode,source.tonemap_exposure,source.tonemap_white,source.fog_enabled,source.fog_light_color,source.fog_density,source.fog_sky_affect,source.fog_height,source.fog_height_density,source.adjustment_enabled,source.adjustment_brightness,source.adjustment_contrast,source.adjustment_saturation]
	if not force and mirror_environment!=null and signature==mirror_environment_signature:return
	mirror_environment_signature=signature
	# Shallow copy shares the exact Sky/HDR asset, no duplicated panorama/radiance.
	mirror_environment=source.duplicate(false) as Environment
	mirror_environment.resource_name="Live mirrors lightweight lighting"
	mirror_environment.sdfgi_enabled=false
	mirror_environment.ssr_enabled=false
	mirror_environment.ssao_enabled=false
	mirror_environment.ssil_enabled=false
	mirror_environment.volumetric_fog_enabled=false
	mirror_environment.glow_enabled=false
	for cam in mirror_cams:cam.environment=mirror_environment

func _process(dt: float) -> void:
	if DisplayServer.get_name()=="headless": return
	vibration_phase=fmod(vibration_phase+TAU*lerpf(7.0,12.0,clampf(rpm/1100.0,0.0,1.0))*dt,TAU)
	# Subtle cabin vibration gives keyboard users a perceptible substitute for pedal feel.
	camera_inside.position=camera_base+Vector3(sin(vibration_phase)*0.0045,cos(vibration_phase*1.17)*0.006,0.0)*engine_vibration+Vector3(0,0,sin(vibration_phase)*0.003)*lash_impact
	# Keep all mirrors live in cabin, at a staggered 30 Hz cap. No extra
	# renders from invisible mirrors in orbit view. Refresh immediately on entry.
	mirror_environment_timer-=dt
	if not camera_external and (mirrors_external_last or mirror_environment_timer<=0.0):
		sync_mirror_environment()
		mirror_environment_timer=0.15
	for i in range(mirror_cams.size()):
		if camera_external:
			if not mirrors_external_last:mirror_views[i].render_target_update_mode=SubViewport.UPDATE_DISABLED
			continue
		var yaw:float=PI+mirror_yaws[i]
		var view_transform:=global_transform*Transform3D(Basis(Vector3.UP,yaw),mirror_offsets[i])
		if i<2 and panels!=null:
			var door:Node3D=panels.door_parent(-1.0 if i==0 else 1.0,true)
			# The closed anchor has shell's transform. Apply hinge motion to the
			# reflection camera as well as the mirror housing itself.
			view_transform=(door.global_transform*shell_model.global_transform.affine_inverse())*view_transform
		mirror_cams[i].global_transform=view_transform
		mirror_refresh[i]-=dt
		if mirrors_external_last or mirror_refresh[i]<=0.0:
			mirror_views[i].render_target_update_mode=SubViewport.UPDATE_ONCE
			mirror_refresh[i]=MIRROR_REFRESH_INTERVAL+float(i)*(MIRROR_REFRESH_INTERVAL/3.0) if mirrors_external_last else fposmod(mirror_refresh[i],MIRROR_REFRESH_INTERVAL)
	mirrors_external_last=camera_external
	if engine_audio!=null:engine_audio.update(dt)


func _acc_mirror_outline(dims:Vector2,side:float) -> PackedVector2Array:
	var pts:=PackedVector2Array()
	var half:=dims*0.5
	var corner:=minf(half.y*0.48,0.027)
	for j in range(4):
		var centre:=Vector2((half.x-corner)*(1.0 if j in [0,3] else -1.0),(half.y-corner)*(1.0 if j in [0,1] else -1.0))
		for k in range(13):
			var a:=float(j)*PI/2.0+float(k)*PI/24.0
			var pt:=centre+Vector2(cos(a),sin(a))*corner
			# Side mirror has slightly downturned outboard edge, unlike centre mirror.
			var outboard:=pt.x/maxf(half.x,0.001)*side
			pt.y=pt.y*(1.0-0.11*outboard)-0.005*outboard
			pts.append(pt)
	return pts

func _acc_mirror_loft(mount:Node3D,rings:Array[Vector3],side:float,mat:Material,label:String,cap:bool=false) -> void:
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var contours:Array[PackedVector2Array]=[]
	for ring in rings:contours.append(_acc_mirror_outline(Vector2(ring.x,ring.y),side))
	for j in range(rings.size()-1):
		for k in range(contours[j].size()):
			var n:=(k+1)%contours[j].size()
			for idx:Vector2i in [Vector2i(j,k),Vector2i(j+1,k),Vector2i(j+1,n),Vector2i(j,k),Vector2i(j+1,n),Vector2i(j,n)]:
				var pt:=contours[idx.x][idx.y]
				st.set_uv(Vector2(0.5+pt.x*4.0,0.5-pt.y*7.0))
				st.add_vertex(Vector3(pt.x,pt.y,rings[idx.x].z))
	if cap:
		var c:=contours[0]
		for k in range(c.size()):
			for pt:Vector2 in [Vector2.ZERO,c[k],c[(k+1)%c.size()]]:
				st.set_uv(Vector2(0.5+pt.x*4.0,0.5-pt.y*7.0))
				st.add_vertex(Vector3(pt.x,pt.y,rings[0].z))
	st.generate_normals()
	st.generate_tangents()
	var dm:=mat.duplicate() as StandardMaterial3D
	dm.cull_mode=BaseMaterial3D.CULL_DISABLED
	var part:=mesh(mount,st.commit(),Vector3.ZERO,dm)
	part.name=label

func _mirror_glass(mount:Node3D,dims:Vector2,mat:Material) -> void:
	# Slight geometric curvature, retaining original viewport UV mapping and
	# rear-facing imagery. Multiple radial rings keep reflection from appearing flat.
	var side:=signf(mount.position.x)
	var perimeter:=_acc_mirror_outline(dims,side)
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const RINGS:=6
	for j in range(RINGS):
		for k in range(perimeter.size()):
			var n:=(k+1)%perimeter.size()
			var indices:Array[Vector2i]=[Vector2i(j,k),Vector2i(j+1,n),Vector2i(j+1,k)]
			if j>0:indices.append_array([Vector2i(j,k),Vector2i(j,n),Vector2i(j+1,n)])
			for idx in indices:
				var rad:=float(idx.x)/RINGS
				var pt:=perimeter[idx.y]*rad
				var z:=0.020+0.0018*(1.0-rad*rad)
				st.set_normal(Vector3(0.0036*pt.x/(dims.x*dims.x*0.25),0.0036*pt.y/(dims.y*dims.y*0.25),1).normalized())
				st.set_uv(Vector2(0.5-pt.x/dims.x,0.5-pt.y/dims.y))
				st.add_vertex(Vector3(pt.x,pt.y,z))
	var glass:=mesh(mount,st.commit(),Vector3.ZERO,mat)
	glass.name="RC8_CurvedLiveMirror"
	glass.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _add_mirror(shell:Node3D,pos:Vector3,dims:Vector2,offset:Vector3,yaw:float,black:Material) -> void:
	var mount:=Node3D.new()
	shell.add_child(mount)
	mount.position=pos
	mount.rotation.y=-yaw*0.55
	mirror_mounts.append(mount)
	var is_centre:=mirror_mounts.size()==3
	var rim:=material(Color("#34373a"),0.50,0.05)
	var side:=signf(pos.x)
	var depth:=0.085 if not is_centre else 0.053
	_acc_mirror_loft(mount,[Vector3(dims.x*0.62,dims.y*0.65,-depth),Vector3(dims.x*0.86,dims.y*0.86,-depth*0.91),Vector3(dims.x+0.005,dims.y+0.007,-depth*0.65),Vector3(dims.x+0.029,dims.y+0.025,-depth*0.25),Vector3(dims.x+0.030,dims.y+0.024,0.005),Vector3(dims.x+0.023,dims.y+0.019,0.017)],side,black,"RC8_MirrorHousing",true)
	_acc_mirror_loft(mount,[Vector3(dims.x+0.023,dims.y+0.019,0.017),Vector3(dims.x+0.017,dims.y+0.014,0.024),Vector3(dims.x+0.003,dims.y+0.003,0.024),Vector3(dims.x,dims.y,0.020)],side,rim,"RC8_MirrorRecessedLip")
	# The centre mirror is suspended ahead of its back shell; support never covers glass.
	if is_centre:
		beam(mount,Vector3(0,0.050,-0.036),Vector3(0,0.110,-0.094),0.015,0.021,black)
	var vp:=SubViewport.new()
	vp.size=Vector2i(320,130) if is_centre else Vector2i(256,150)
	vp.render_target_update_mode=SubViewport.UPDATE_ONCE
	# Native tiny buffers; no independent expensive AA/upscaling or positional shadows.
	vp.msaa_3d=Viewport.MSAA_DISABLED
	vp.screen_space_aa=Viewport.SCREEN_SPACE_AA_DISABLED
	vp.use_taa=false
	vp.use_debanding=false
	vp.scaling_3d_mode=Viewport.SCALING_3D_MODE_BILINEAR
	vp.scaling_3d_scale=1.0
	vp.positional_shadow_atlas_size=0
	vp.world_3d=get_world_3d()
	add_child(vp)
	var cam:=Camera3D.new()
	# Excludes car and mirror surfaces, preventing recursion and interior occlusion.
	cam.cull_mask=1|8 # static world and moving traffic; excludes player layers 2/4
	cam.fov=59.0 if is_centre else 65.0
	cam.near=0.08
	vp.add_child(cam)
	cam.current=true
	mirror_views.append(vp)
	mirror_cams.append(cam)
	if mirror_environment==null:sync_mirror_environment()
	cam.environment=mirror_environment
	mirror_refresh.append(float(mirror_refresh.size())/90.0)
	mirror_offsets.append(Vector3(offset.x,offset.y*cabin_scale+cabin_y_offset,offset.z))
	mirror_yaws.append(yaw)
	var mat:=StandardMaterial3D.new()
	mat.albedo_texture=vp.get_texture()
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	_mirror_glass(mount,dims,mat)
