extends Node3D
const Car = preload("res://scripts/vehicle.gd")
const AudioMix=preload("res://scripts/audio_mix.gd")
const WorldAudio=preload("res://scripts/world_audio.gd")
const WorldMaterials=preload("res://scripts/world_materials.gd")
const WorldGeometry=preload("res://scripts/world_geometry.gd")
const PbrLighting=preload("res://scripts/pbr_lighting.gd")
const DynamicGI=preload("res://scripts/dynamic_gi.gd")
const TextureQuality=preload("res://scripts/texture_quality.gd")
const SceneReflections=preload("res://scripts/scene_reflections.gd")
const TrafficCar = preload("res://scripts/traffic_car.gd")
const PadAssessment = preload("res://scripts/pad_assessment.gd")
const PadSignals=preload("res://scripts/pad_signal_assessment.gd")
const PadCourse = preload("res://scripts/pad_course.gd")
var pad_assessment := PadAssessment.new()
var pad_signals:=PadSignals.new()
var pad_signal_serial:=0
var pad_signal_feedback:=""
var exam_transit_retry:=false
var city:Node3D
var examination:RefCounted
var exam_active:=false
var exam_transit:=false
var exam_target_stage:=-1
var exam_waypoints:Array[Vector3]=[]
var exam_waypoint_index:=0
var exam_gate_marker:Node3D
var exam_gate_label:Label3D
var exam_transfer_count:=0
var city_active:=false
var city_route:Array=[]
var city_route_index:=0
var city_previous_position:=Vector3.ZERO
var city_previous_road:Dictionary={}
var city_sample:Dictionary={}
var exam_ui:Panel
var exam_label:Label
var exam_log:Label
var exam_visible:=false
var help_text:Label
var collision_previous:=false
var exam_elapsed:=0.0
var exam_suppress:=0.0
var road_limit:=0.0
var city_travel:=0.0
var observation_interval:=0.0
var stage_failed:=false
var car: Car
var hud: CanvasLayer
var speed_text: Label
var speed_limit_text: Label
var state_text: Label
var gear_text: Label
var engine_text: Label
var handbrake_text: Label
var belt_text: Label
var signal_text: Label
var clutch_value: Label
var bite_text: Label
var diagnostic_panel:Panel
var diagnostic_text:Label
var brake_value: Label
var throttle_value: Label
var coach_text: Label
var hud_root: Control
var coach_panel: Panel
var help_panel: Panel
var mode_text: Label
var message_text: Label
var clutch_bar: ProgressBar
var throttle_bar: ProgressBar
var brake_bar: ProgressBar
var mode := 1
var limiter := false
var speeding := false
var hill_started := false
var hill_stopped := false
var hill_done := false
var rollback := 0.0
var max_hill_z := 0.0
var stop_timer := 0.0
var parking_timer := 0.0
var parking_done := false
var last_message := "F8 — Брянск · F9 — экзамен · P — справочник ПДД."
var events: Array[String] = []
var car_previous_z := 20.0
var sign_passed := false
var sim_time := 0.0
var npc_paths: Array[TrafficCar] = []
var signal_lights: Array[MeshInstance3D] = []
var main_phase: int=0
var red_error:=false
var npc_offsets: Array[float] = []
var rng := RandomNumberGenerator.new()
var asphalt: StandardMaterial3D
var white: StandardMaterial3D
var yellow: StandardMaterial3D
var concrete: StandardMaterial3D
var grass: StandardMaterial3D
var metal: StandardMaterial3D
var ambient_env:Environment
var sun_node:DirectionalLight3D
var night_mode:=false
var graphics_profile:String="high"
var texture_profile_applied:String=""
var texture_status:Dictionary={}
var scene_reflections
var gi_world_status:Dictionary={}
var gi_city_status:Dictionary={}
var accessory_status:Label
var world_audio:Node

func _ready() -> void:
	AudioMix.ensure()
	rng.seed = 42026
	_setup_environment()
	_build_map()
	_spawn_traffic()
	car=Car.new()
	car.name="PlayerCar"
	car.contact_monitor=true
	car.max_contacts_reported=8
	add_child(car)
	car.reset_at(Vector3(1.7,0.64,24))
	WorldMaterials.set_surface_appearance(car.surface_mode)
	gi_world_status=DynamicGI.prepare_world(self)
	scene_reflections=SceneReflections.new()
	scene_reflections.name="SceneReflections"
	add_child(scene_reflections)
	set_graphics_profile(_load_graphics_profile())
	_build_hud()
	if DisplayServer.get_name()!="headless":
		world_audio=WorldAudio.new()
		world_audio.name="WorldAudio"
		add_child(world_audio)
		world_audio.setup(self)
	if "--mechanics-test" in OS.get_cmdline_user_args():
		var mechanics_test:=preload("res://scripts/mechanics_regression.gd").new()
		add_child(mechanics_test)
		mechanics_test.run.call_deferred(car)
	if "--hires-test" in OS.get_cmdline_user_args():
		var hires_test:=preload("res://scripts/hires_regression.gd").new()
		add_child(hires_test)
		hires_test.run.call_deferred(self)
	if "--geometry-test" in OS.get_cmdline_user_args():
		var geometry_test:=preload("res://scripts/geometry_regression.gd").new()
		add_child(geometry_test)
		geometry_test.run.call_deferred(self)
	if "--audio-test" in OS.get_cmdline_user_args():
		var audio_test:=preload("res://scripts/audio_regression.gd").new()
		add_child(audio_test)
		audio_test.run.call_deferred(self)
	if "--gi-test" in OS.get_cmdline_user_args():
		var gi_test:=preload("res://scripts/gi_regression.gd").new()
		add_child(gi_test)
		gi_test.run.call_deferred(self)
	if "--pbr-test" in OS.get_cmdline_user_args():
		var pbr_test:=preload("res://scripts/pbr_regression.gd").new()
		add_child(pbr_test)
		pbr_test.run.call_deferred(self)
	if "--throttle-test" in OS.get_cmdline_user_args():
		var throttle_test:=preload("res://scripts/throttle_regression.gd").new()
		add_child(throttle_test)
		throttle_test.run.call_deferred(car)
	if "--skid-test" in OS.get_cmdline_user_args():
		var skid_test:=preload("res://scripts/skid_regression.gd").new()
		add_child(skid_test)
		skid_test.run.call_deferred(car)
	if "--city-test" in OS.get_cmdline_user_args():
		_city_test.call_deferred()
	if "--pad-assessment-test" in OS.get_cmdline_user_args():
		_pad_assessment_test.call_deferred()
	if "--exam-progression-test" in OS.get_cmdline_user_args():
		_exam_progression_test.call_deferred()
	if "--city-transfer-test" in OS.get_cmdline_user_args():
		_city_transfer_test.call_deferred()
	if "--visual-regression-test" in OS.get_cmdline_user_args():
		_visual_regression_test.call_deferred()
	if "--accessory-test" in OS.get_cmdline_user_args():
		_accessory_test.call_deferred()
	if "--wheel-test" in OS.get_cmdline_user_args():
		_wheel_test.call_deferred()
	if "--bite-test" in OS.get_cmdline_user_args():
		_bite_test.call_deferred()
	if "--performance-test" in OS.get_cmdline_user_args():
		_performance_test.call_deferred()
	if "--drivetrain-test" in OS.get_cmdline_user_args():
		_drivetrain_test.call_deferred()
	if "--keyboard-test" in OS.get_cmdline_user_args():
		_keyboard_test.call_deferred()
	if "--visual-test" in OS.get_cmdline_user_args():
		_visual_test.call_deferred()
	if "--clutch-test" in OS.get_cmdline_user_args():
		car.control_override=true
		_clutch_test.call_deferred()
	if "--hill-test" in OS.get_cmdline_user_args():
		car.control_override=true
		_hill_test.call_deferred()
	if "--smoke" in OS.get_cmdline_user_args():
		car.control_override=true
		car.belt=true
		_run_smoke.call_deferred()

func _setup_environment() -> void:
	var world := WorldEnvironment.new()
	var env:=Environment.new()
	world.environment=env
	ambient_env=env
	add_child(world)
	var sun:=DirectionalLight3D.new()
	sun.rotation_degrees=Vector3(-44,-33,0)
	sun.light_energy=0.80
	sun.shadow_enabled=true
	sun.directional_shadow_max_distance=120.0
	add_child(sun)
	sun_node=sun
	PbrLighting.configure(env,sun,false)
	asphalt=WorldMaterials.road(Color(1.05,1.055,1.06))
	white=WorldMaterials.marking(Color("#e1e4e0"))
	yellow=WorldMaterials.marking(Color("#efbd2d"))
	concrete=WorldMaterials.concrete()
	grass=WorldMaterials.ground()
	metal=WorldMaterials.metal_pole(Color("#a2a9ab"))

func material(c: Color, rough:=0.9, met:=0.0) -> StandardMaterial3D:
	var m:=StandardMaterial3D.new()
	m.albedo_color=c
	m.roughness=rough
	m.metallic=met
	return m

func box(pos: Vector3,size: Vector3,m: Material,collide:=false,rot:=Vector3.ZERO,parent: Node3D=null) -> MeshInstance3D:
	var b:=BoxMesh.new()
	b.size=size
	var mi:=MeshInstance3D.new()
	mi.mesh=b
	mi.material_override=m
	if parent == null: parent=self
	parent.add_child(mi)
	mi.position=pos
	mi.rotation=rot
	if collide:
		var body:=StaticBody3D.new()
		mi.add_child(body)
		var shape:=CollisionShape3D.new()
		var bs:=BoxShape3D.new()
		bs.size=size
		shape.shape=bs
		body.add_child(shape)
	return mi

func strip(x:float,z:float,width:float,length:float,color:Material=null) -> void:
	box(Vector3(x,0.009,z),Vector3(width,0.014,length),white if color==null else color)

func line3(pos:Vector3,txt:String,sz:=0.007) -> Label3D:
	var l:=Label3D.new()
	l.text=txt
	l.font_size=42
	l.pixel_size=sz
	l.outline_size=5
	l.modulate=Color.WHITE
	add_child(l)
	l.position=pos
	return l

func cone(x:float,z:float) -> void:
	var root:=Node3D.new()
	add_child(root)
	root.position=Vector3(x,0,z)
	var orange:=material(Color("#f06c23"))
	var foot:=box(Vector3(0,0.026,0),Vector3(0.35,0.052,0.35),material(Color("#242b2d")),true,Vector3.ZERO,root)
	var cone_mesh:=CylinderMesh.new()
	cone_mesh.top_radius=0.045
	cone_mesh.bottom_radius=0.145
	cone_mesh.height=0.46
	cone_mesh.radial_segments=40
	var mi:=MeshInstance3D.new()
	mi.mesh=cone_mesh
	mi.material_override=orange
	root.add_child(mi)
	mi.position.y=0.27
	var cap:=CylinderMesh.new()
	cap.top_radius=0.078
	cap.bottom_radius=0.105
	cap.height=0.11
	cap.radial_segments=40
	cap.rings=1
	var c:=MeshInstance3D.new()
	c.mesh=cap
	c.material_override=white
	root.add_child(c)
	c.position.y=0.35

func ramp(x:float,z:float,length:float,height:float,up:bool) -> void:
	var ang:=atan2(height,length)
	if not up: ang=-ang
	var real_length:=sqrt(length*length+height*height)
	box(Vector3(x,height/2.0-0.10,z),Vector3(4.2,0.20,real_length),asphalt,true,Vector3(ang,0,0))
	for side in [-1,1]:
		box(Vector3(x+float(side)*1.98,height/2.0+0.009,z),Vector3(0.11,0.025,real_length),white,false,Vector3(ang,0,0))

func speed_sign(x:float,z:float) -> void:
	box(Vector3(x,1.20,z),Vector3(0.065,2.4,0.065),metal,true)
	var colors=[material(Color("#cd1826"),0.5),material(Color.WHITE,0.55)]
	for i in range(2):
		var cyl:=CylinderMesh.new()
		cyl.top_radius=0.39 if i==0 else 0.317
		cyl.bottom_radius=cyl.top_radius
		cyl.height=0.055 if i==0 else 0.06
		cyl.radial_segments=64
		var m:=MeshInstance3D.new()
		m.mesh=cyl
		m.material_override=colors[i]
		add_child(m)
		m.position=Vector3(x,2.3,z+float(i)*0.035)
		m.rotation.x=PI/2
	var l:=line3(Vector3(x,2.3,z+0.076),"20",0.0105)
	l.modulate=Color("#15181c")
	l.outline_size=0

func _build_map() -> void:
	box(Vector3(0,-0.23,0),Vector3(220,0.35,220),grass,true)
	box(Vector3(0,-0.07,0),Vector3(66,0.14,102),asphalt,true)
	for x in [-33.0,33.0]:
		box(Vector3(x,0.08,0),Vector3(0.22,0.16,102),concrete,true)
	for z in [-51.0,51.0]:
		box(Vector3(0,0.08,z),Vector3(66,0.16,0.22),concrete,true)
	# Straight road with limit sign, raised strip and intersection.
	for x in [-3.6,3.6]:
		strip(x,0,0.11,96)
		box(Vector3(x+signf(x)*0.16,0.09,17),Vector3(0.20,0.18,13),concrete,true)
	for z in range(-46,49,6):
		if z < -40 or z > -32:
			strip(0,z,0.13,3.0)
	for x in range(-30,31,5):
		strip(x,-36,2.3,0.13)
	strip(0,-40,64,0.12)
	speed_sign(4.2,8.0)
	box(Vector3(0,0.045,1.5),Vector3(7.0,0.09,1.30),material(Color("#303238")),true)
	for i in range(7):
		box(Vector3(-3.0+i,0.10,1.5),Vector3(0.50,0.015,1.26),yellow)
	# Crosswalk and traffic signal.
	for i in range(8):
		strip(-3.15+i*0.9,-32.2,0.52,2.8)
	strip(1.8,-29.6,3.5,0.14)
	for x in [-4.3,4.3]:
		box(Vector3(x,1.55,-33),Vector3(0.10,3.1,0.1),metal,true)
		box(Vector3(x,3.0,-32.95),Vector3(0.32,0.85,0.20),material(Color("#21272d")))
		for j in range(3):
			var c: Color=[Color("#6f1119"),Color("#86600c"),Color("#36dc78")][j]
			signal_lights.append(box(Vector3(x,3.28-j*0.27,-32.82),Vector3(0.18,0.18,0.06),material(c)))
			signal_lights.back().set_meta("gi_exclude",true)
			signal_lights.back().gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	# Connected closed training course, dimensions shared with pad assessment.
	preload("res://scripts/pad_course.gd").build(self)
	# Town backdrop — original simple modular meshes with facade detail.
	var wall_colors := [Color("#acaa9d"),Color("#b9b2a1"),Color("#9fa8af"),Color("#b7aaa3")]
	var window_mat:=WorldMaterials.glass(Color("#344f65"),false)
	var roof_mat:=WorldMaterials.asphalt(true)
	var wall_mats:Array[StandardMaterial3D]=[]
	for c in wall_colors:wall_mats.append(WorldMaterials.plain_wall(c.lightened(0.38)))
	for side in [-1,1]:
		for i in range(7):
			var x:=float(side)*(41.0+rng.randf_range(0,7))
			var z:=float(i*16-46)
			var width:=rng.randf_range(7,11)
			var h:=rng.randf_range(7,15)
			var depth:=rng.randf_range(8,12)
			box(Vector3(x,h/2,z),Vector3(width,h,depth),wall_mats[rng.randi_range(0,3)],true)
			box(Vector3(x,h+0.10,z),Vector3(width+0.3,0.22,depth+0.3),roof_mat)
			for floor_id in range(1,int(h/2.7)+1):
				for j in range(3):
					var wx:=x-float(side)*(width/2.0+0.025)
					box(Vector3(wx,float(floor_id)*2.5-0.8,z+(j-1)*depth/3.5),Vector3(0.06,1.3,1.6),window_mat)
	var tree_bark:=WorldMaterials.bark()
	for i in range(18):
		var x:float=(-36.0 if i%2==0 else 36.0)
		var z:=float(i/2)*10-45
		WorldGeometry.visual(self,WorldGeometry.cylinder(24,.40,.5),tree_bark,Vector3(x,1.9,z),Vector3(.23,3.8,.23))
		WorldGeometry.visual(self,WorldGeometry.canopy(),WorldMaterials.foliage(Color("#526e4a")),Vector3(x,4.1,z),Vector3(3,3,3))
		for j in range(3):
			var yaw:=TAU*float(j)/3.0+float(i)*.45
			var from:=Vector3(x,2.4,z)
			var to:=from+Vector3(cos(yaw)*.68,1.2,sin(yaw)*.68)
			var branch:=WorldGeometry.visual(self,WorldGeometry.cylinder(18,.30,.5),tree_bark,Vector3.ZERO)
			branch.transform=WorldGeometry.branch_transform(from,to,.105)


func _build_hud() -> void:
	hud=CanvasLayer.new()
	add_child(hud)
	var base:=Control.new()
	base.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	base.mouse_filter=Control.MOUSE_FILTER_IGNORE
	hud.add_child(base)
	hud_root=base
	base.scale=Vector2(1.2,1.2)
	var header:=panel(Vector2(16,16),Vector2(420,109),base)
	header.scale=Vector2(0.84,0.84)
	label("BRYANSK DRIVE 1.1",14,Color("#8dbde7"),header,Vector2(12,7))
	mode_text=label("Свободная езда",22,Color.WHITE,header,Vector2(12,25))
	message_text=label(last_message,15,Color("#ccd8e1"),header,Vector2(12,57))
	message_text.size=Vector2(395,49)
	message_text.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	var help_button:=panel(Vector2(1270,18),Vector2(312,37),base)
	label("F1 Справка  •  0 Графика  •  P ПДД",15,Color("#dce8f1"),help_button,Vector2(12,7))
	help_panel=panel(Vector2(1060,100),Vector2(535,575),base)
	label("РУЛЬ И ОРГАНЫ УПРАВЛЕНИЯ",17,Color("#8dbde7"),help_panel,Vector2(18,10))
	help_text=label("J/L — руль;  F4 — настройка\nA/S/D педали  |  Q/E передачи  |  R стартер  |  Space ручник\nB ремень  |  Z/X поворотники  |  H аварийка\nL габариты/ближний/дальний  |  N день/ночь\nW дворники  |  T короткий цикл  |  F камера\nМышь — вращение внешней камеры, колесо — зум  |  J/K обзор\n1 свободно • 2 подъём • 3 парковка • 4 знак • 5 на склоне\nF5 параллельная • F12 разворот • F8 Брянск\nF9 учебный экзамен • F10 доклад парковки/лист\nV фиксирует педаль  |  A выжимает  |  G отпускает\nF3 физика  |  F6 ABS  |  F7 дифференциал\n7 звук • -/= громкость • ; клаксон\nBackspace сброс  |  F2 помощь  |  Tab HUD  |  F11 экран",16,Color("#d9e3eb"),help_panel,Vector2(18,39))
	help_panel.visible=false
	diagnostic_panel=panel(Vector2(1115,105),Vector2(466,285),base)
	diagnostic_text=label("",15,Color("#dce8f1"),diagnostic_panel,Vector2(12,9))
	diagnostic_panel.visible=false
	var dash:=panel(Vector2(16,785),Vector2(475,128),base)
	dash.scale=Vector2(0.78,0.78)
	speed_text=label("00",48,Color.WHITE,dash,Vector2(12,6))
	label("км/ч",13,Color("#94a6b8"),dash,Vector2(19,63))
	speed_limit_text=label("ЛИМИТ —",13,Color("#f3c65e"),dash,Vector2(12,96))
	label("ПЕРЕДАЧА",12,Color("#94a6b8"),dash,Vector2(110,9))
	gear_text=label("N",37,Color.WHITE,dash,Vector2(123,29))
	state_text=label("0 об/мин",14,Color("#d9e3eb"),dash,Vector2(110,83))
	engine_text=label("● ДВИГАТЕЛЬ ВЫКЛ.",16,Color("#f3c65e"),dash,Vector2(222,9))
	handbrake_text=label("● РУЧНИК ВКЛЮЧЁН",17,Color("#ff8581"),dash,Vector2(222,35))
	belt_text=label("Ремень не застёгнут",14,Color("#f3c65e"),dash,Vector2(222,62))
	signal_text=label("Поворотники выкл.",13,Color("#a8b8c5"),dash,Vector2(222,90))
	var pedals:=panel(Vector2(1300,800),Vector2(382,114),base)
	pedals.scale=Vector2(0.73,0.73)
	label("A",23,Color("#98c1ff"),pedals,Vector2(52,6))
	label("S",23,Color("#ff8e88"),pedals,Vector2(178,6))
	label("D",23,Color("#8adbb4"),pedals,Vector2(304,6))
	label("СЦЕПЛЕНИЕ",12,Color("#b6c8d6"),pedals,Vector2(19,39))
	label("ТОРМОЗ",12,Color("#b6c8d6"),pedals,Vector2(161,39))
	label("ГАЗ",12,Color("#b6c8d6"),pedals,Vector2(301,39))
	clutch_bar=bar(Vector2(11,60),pedals,Color("#79a8ed"))
	brake_bar=bar(Vector2(137,60),pedals,Color("#eb7871"))
	throttle_bar=bar(Vector2(263,60),pedals,Color("#70c798"))
	clutch_value=label("0%",16,Color.WHITE,pedals,Vector2(46,79))
	var bite_panel:=panel(Vector2(1300,765),Vector2(382,39),base)
	bite_panel.scale=Vector2(0.73,0.73)
	bite_text=label("V: точное сцепление",14,Color("#dce8f1"),bite_panel,Vector2(11,8))
	brake_value=label("0%",16,Color.WHITE,pedals,Vector2(172,79))
	throttle_value=label("0%",16,Color.WHITE,pedals,Vector2(298,79))
	var accessories:=panel(Vector2(1300,65),Vector2(382,39),base)
	accessories.scale=Vector2(0.73,0.73)
	accessory_status=label("Свет выкл. • дворники выкл.",13,Color("#dce8f1"),accessories,Vector2(11,8))
	coach_panel=panel(Vector2(16,729),Vector2(595,63),base)
	coach_panel.scale=Vector2(0.82,0.82)
	coach_text=label("",16,Color("#eaf3fb"),coach_panel,Vector2(12,9))
	coach_text.size=Vector2(571,52)
	coach_text.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	exam_ui=panel(Vector2(17,114),Vector2(410,210),base)
	exam_ui.scale=Vector2(0.84,0.84)
	exam_label=label("",15,Color("#dce8f1"),exam_ui,Vector2(11,8))
	exam_label.size=Vector2(388,96)
	exam_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	exam_log=label("",13,Color("#f3c65e"),exam_ui,Vector2(11,105))
	exam_log.size=Vector2(388,95)
	exam_log.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	exam_ui.hide()
	var pad_map=load("res://scripts/pad_minimap.gd").new()
	pad_map.scene=self
	pad_map.position=Vector2(1377,535)
	pad_map.size=Vector2(205,216)
	base.add_child(pad_map)
	pad_map.hide()

func panel(pos:Vector2,s:Vector2,parent:Control) -> Panel:
	var p:=Panel.new()
	p.position=pos
	p.size=s
	p.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var style:=StyleBoxFlat.new()
	style.bg_color=Color(0.035,0.052,0.078,0.86)
	style.border_color=Color(0.26,0.37,0.48,0.9)
	style.set_border_width_all(1)
	style.set_corner_radius_all(13)
	p.add_theme_stylebox_override("panel",style)
	parent.add_child(p)
	return p

func label(txt:String,fs:int,col:Color,parent:Control,pos:Vector2) -> Label:
	var l:=Label.new()
	l.text=txt
	l.add_theme_font_size_override("font_size",fs)
	l.add_theme_color_override("font_color",col)
	l.position=pos
	l.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l

func bar(pos:Vector2,parent:Control,color:Color) -> ProgressBar:
	var b:=ProgressBar.new()
	b.position=pos
	b.size=Vector2(108,11)
	b.max_value=1.0
	b.show_percentage=false
	b.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var fill:=StyleBoxFlat.new()
	fill.bg_color=color
	fill.set_corner_radius_all(5)
	var bg:=StyleBoxFlat.new()
	bg.bg_color=Color("#263440")
	bg.set_corner_radius_all(5)
	b.add_theme_stylebox_override("fill",fill)
	b.add_theme_stylebox_override("background",bg)
	parent.add_child(b)
	return b

func change_mode(n:int) -> void:
	pad_signals.begin("","")
	pad_signal_feedback=""
	exam_transit_retry=false
	PadCourse.set_reference_visible(self,false)
	exam_transit=false
	exam_target_stage=-1
	exam_waypoints.clear()
	_hide_exam_marker()
	_set_pad_traffic_active(true)
	exam_active=false
	exam_visible=false
	pad_assessment.active=false
	if city_active and city!=null: city.set_active(false)
	if minimap!=null:minimap.hide()
	city_active=false
	_sync_reflection_zone()
	road_limit=0.0
	mode=n
	limiter=false
	speeding=false
	sign_passed=false
	hill_started=false
	hill_stopped=false
	hill_done=false
	parking_done=false
	rollback=0.0
	stop_timer=0.0
	parking_timer=0.0
	events.clear()
	red_error=false
	match mode:
		1:
			car.reset_at(Vector3(1.7,0.67,25))
			last_message="Свободная тренировка. Следуй подсказкам снизу."
		2:
			car.reset_at(Vector3(-19,0.67,1))
			last_message="Подъём: въедь на склон, остановись, затем тронься."
		3:
			car.reset_at(Vector3(13.5,0.67,-3.9),-PI/2.0)
			last_message="Включи заднюю передачу и заедь в центральный бокс."
		4:
			car.reset_at(Vector3(1.7,0.67,20))
			last_message="Знак 20 действует и после неровности. Следи за скоростью."
	car_previous_z=car.global_position.z
	car.belt=false

func _unhandled_key_input(event:InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.alt_pressed or event.ctrl_pressed:return # preserve system shortcuts
	match event.physical_keycode:
		KEY_1: change_mode(1)
		KEY_2: _start_pad(0,false)
		KEY_3: _start_pad(2,false)
		KEY_4: change_mode(4)
		KEY_5:
			_start_pad(0,false,true)
			car.reset_at(Vector3(-19,1.40,-16.0))
			car.virtual_clutch_hold=true
			last_message="Тренировка на склоне. Ручной режим: A выжимает, G отпускает."
		KEY_8:
			if not exam_active and car.speed_kmh()<0.5:
				var surfaces:=["dry","wet","snow","ice"]
				var surface_names:=["Асфальт сухой","Асфальт мокрый","Снег","Лёд"]
				var next_surface: int=(surfaces.find(car.surface_mode)+1)%surfaces.size()
				car.set_surface_mode(surfaces[next_surface])
				WorldMaterials.set_surface_appearance(car.surface_mode)
				last_message="Сцепление шин: "+surface_names[next_surface]+". Учебная модель."
			else:
				last_message="Покрытие меняется только на стоянке, до экзамена."
		KEY_9:
			if not exam_active and car.speed_kmh()<0.5:
				var profiles:=["soft","normal","quick"]
				var next_profile:int=(profiles.find(car.gas_profile)+1)%profiles.size()
				car.set_gas_profile(profiles[next_profile],true)
				last_message="Газ: "+car.gas_profile_label()+" • D удержание, C малый газ."
			else:
				last_message="Чувствительность газа меняется на стоянке, до экзамена."
		KEY_7:
			AudioMix.toggle_mute()
			last_message="Звук: "+AudioMix.label()
		KEY_MINUS:
			AudioMix.set_volume(AudioMix.volume-0.10)
			last_message="Громкость: "+AudioMix.label()
		KEY_EQUAL:
			AudioMix.set_volume(AudioMix.volume+0.10)
			last_message="Громкость: "+AudioMix.label()
		KEY_0:
			if car.speed_kmh()<0.5 and not exam_active:
				var profiles:=["fast","balanced","high","ultra"]
				var idx:int=(profiles.find(graphics_profile)+1)%profiles.size()
				set_graphics_profile(profiles[idx],true)
				last_message="Графика: "+graphics_label()
			else:
				last_message="Графика меняется на стоянке, до экзамена."
		KEY_P: _toggle_pdd()
		KEY_F5: _start_pad(3,false)
		KEY_F12: _start_pad(1,false)
		KEY_F8: _enter_city(false)
		KEY_F9: _start_exam()
		KEY_F10: _confirm_exam()
		KEY_BACKSPACE:
			if exam_active: _start_exam()
			elif city_active: _enter_city(false)
			elif pad_assessment.active: _start_pad(pad_assessment.stage,false)
			else: change_mode(mode)
		KEY_F11:
			if DisplayServer.window_get_mode()==DisplayServer.WINDOW_MODE_FULLSCREEN:
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			else:
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		KEY_N: set_night(not night_mode)
		KEY_F1: help_panel.visible=not help_panel.visible
		KEY_TAB: hud_root.visible=not hud_root.visible
		KEY_ESCAPE:
			if car.camera_external and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:
				Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
			else: get_tree().quit()

func _load_graphics_profile()->String:
	var cfg:=ConfigFile.new()
	if cfg.load("user://graphics.cfg")==OK:
		var stored:String=str(cfg.get_value("graphics","profile","high"))
		# Final release defaults to native 4K; later explicit choices are retained.
		if int(cfg.get_value("graphics","detail_revision",0))>=9 and stored in ["fast","balanced","high","ultra"]:return stored
	return "high"

func graphics_label()->String:
	var label:String={"fast":"Быстрый / 1K","balanced":"Баланс / 1K","high":"Высокий / 4K","ultra":"Ультра / 4K + 8K"}.get(graphics_profile,"Высокий / 4K")
	if not DynamicGI.supported():return label+" (Compatibility)"
	return label

func _sync_reflection_zone()->void:
	if scene_reflections==null:return
	scene_reflections.set_zone(city_active,city.global_position if city_active and city!=null else Vector3.ZERO)

func set_graphics_profile(profile:String,persist:bool=false)->bool:
	if profile not in ["fast","balanced","high","ultra"]:return false
	graphics_profile=profile
	var level:int={"fast":DynamicGI.FAST,"balanced":DynamicGI.BALANCED,"high":DynamicGI.HIGH,"ultra":DynamicGI.HIGH}[profile]
	DynamicGI.configure(ambient_env,level,night_mode)
	# High profile resolves small geometric details, crisp edges and oblique road markings.
	var rich:bool=profile in ["high","ultra"] and DynamicGI.supported()
	if DisplayServer.get_name()!="headless":
		get_viewport().msaa_3d=Viewport.MSAA_4X if rich else Viewport.MSAA_2X
		get_viewport().anisotropic_filtering_level=Viewport.ANISOTROPY_16X if rich else (Viewport.ANISOTROPY_8X if profile=="balanced" else Viewport.ANISOTROPY_4X)
	ambient_env.ssao_enabled=rich
	ambient_env.ssao_radius=0.48
	ambient_env.ssao_intensity=0.65
	ambient_env.ssao_power=1.15
	ambient_env.ssao_detail=0.5
	ambient_env.ssao_light_affect=0.0
	if scene_reflections!=null:
		scene_reflections.configure(ambient_env,"high" if profile=="ultra" else profile)
		_sync_reflection_zone()
		scene_reflections.set_night(night_mode)
	if car!=null:
		car.daylight_cabin=not night_mode
		car.sync_mirror_environment(true)
	if DisplayServer.get_name()!="headless" and texture_profile_applied!=profile:
		texture_status=TextureQuality.apply(self,profile)
		texture_profile_applied=profile
	if persist:
		var cfg:=ConfigFile.new()
		cfg.set_value("graphics","profile",profile)
		cfg.set_value("graphics","detail_revision",9)
		cfg.save("user://graphics.cfg")
	return true

func set_night(enabled:bool) -> void:
	night_mode=enabled
	PbrLighting.configure(ambient_env,sun_node,enabled)
	set_graphics_profile(graphics_profile)


func _process(dt:float) -> void:
	sim_time+=dt
	_update_traffic()
	if world_audio!=null:world_audio.update(dt)
	_update_training(dt)
	var z:float=car.global_position.z
	var x:float=car.global_position.x
	var k:float=car.speed_kmh()
	if not city_active and not exam_active and not pad_assessment.active and mode in [1,4] and x > -3.60 and x < 3.60 and car_previous_z > 8.0 and z <= 8.0:
		limiter=true
		sign_passed=true
		last_message="Знак 20: ограничение активно до перекрёстка."
	if not city_active and not exam_active and not pad_assessment.active and mode in [1,4] and x>0 and x<3.6 and car_previous_z > -29.6 and z<=-29.6 and main_phase==2 and not red_error:
		red_error=true
		events.append("Проезд стоп-линии на запрещающий сигнал")
		last_message="Ошибка: проезд стоп-линии на красный сигнал."
	if limiter and z < -36.0:
		limiter=false
		last_message="Перекрёсток: ограничение завершено."
	if limiter and k > 20.05 and not speeding:
		speeding=true
		events.append("Превышение установленной скорости")
		last_message="Ошибка: скорость превышена. На экзамене это критично."
	if mode==2 and not hill_done:
		if absf(x+19)<2.1 and z < -11.0 and z > -21.0:
			hill_started=true
			if k < 0.45:
				stop_timer += dt
				if stop_timer > 0.5 and not hill_stopped:
					hill_stopped=true
					max_hill_z=z
					last_message="Остановка зафиксирована. Тронься без отката."
			else:
				stop_timer=0.0
		if hill_stopped:
			max_hill_z=minf(max_hill_z,z)
			rollback=maxf(rollback,z-max_hill_z)
			if z < -23.2:
				hill_done=true
				last_message="Подъём пройден. Откат: %.2f м."%rollback
	if mode==3 and not parking_done:
		var b:Basis=car.global_transform.basis
		var in_box:=true
		for cx in [-0.85,0.85]:
			for cz in [-2.134,2.134]:
				var c:Vector3=car.global_position+b*Vector3(cx,0,cz)
				if c.x<17.5 or c.x>20.0 or c.z < -12.0 or c.z > -7.0:
					in_box=false
		if in_box and k<0.35:
			parking_timer+=dt
			if parking_timer>1.0:
				parking_done=true
				last_message="Парковка завершена. Все углы кузова внутри!"
		else:
			parking_timer=0.0
	if car.global_position.y < -8:
		if city_active: _enter_city(false)
		elif exam_active: _start_exam()
		else: change_mode(mode)
	car_previous_z=z
	speed_text.text="%02d"%roundi(k)
	var displayed_limit:float=road_limit if city_active else (20.0 if limiter else 0.0)
	speed_text.modulate=Color("#ff716e") if (displayed_limit>0 and k>displayed_limit) else Color.WHITE
	speed_limit_text.text="ЛИМИТ %d"%roundi(displayed_limit) if displayed_limit>0 else "ЛИМИТ —"
	var gear_s: String="R" if car.gear==-1 else ("N" if car.gear==0 else str(car.gear))
	gear_text.text="…" if car.shift_remaining>0.0 else gear_s
	state_text.text="%d об/мин"%roundi(car.rpm)
	engine_text.text="● ДВИГАТЕЛЬ РАБОТАЕТ" if car.running else ("● ДВИГАТЕЛЬ ЗАГЛОХ" if car.stalled else "● ДВИГАТЕЛЬ ВЫКЛ.")
	engine_text.add_theme_color_override("font_color",Color("#72dca4") if car.running else Color("#ffb274"))
	handbrake_text.text="● РУЧНИК ВКЛЮЧЁН" if car.handbrake else "○ РУЧНИК ОТПУЩЕН"
	handbrake_text.modulate=Color.WHITE
	handbrake_text.add_theme_color_override("font_color",Color("#ff8581") if car.handbrake else Color("#72dca4"))
	belt_text.text="Ремень застёгнут" if car.belt else "Ремень не застёгнут"
	belt_text.add_theme_color_override("font_color",Color("#72dca4") if car.belt else Color("#f3c65e"))
	signal_text.text="◀ Левый" if car.indicator==-1 else ("Правый ▶" if car.indicator==1 else ("◀ Аварийка ▶" if car.indicator==2 else "Поворотники выкл."))
	signal_text.modulate=Color("#72dca4") if car.blink_on else Color.WHITE
	accessory_status.text=["Свет выкл.","Габариты","Ближний","Дальний"][car.light_mode]+" • "+["Дворники выкл.","Интервал","Медленно","Быстро"][car.wiper_mode]+" • "+{"dry":"Сухо","wet":"Мокро","snow":"Снег","ice":"Лёд"}.get(car.surface_mode,"?")
	if car.indicator==0 and car.input_left and car.input_right:
		signal_text.text="Руль: обе клавиши"
	elif car.indicator==0 and car.input_left:
		signal_text.text="Руль ← влево"
	elif car.indicator==0 and car.input_right:
		signal_text.text="Руль вправо →"
	diagnostic_panel.visible=car.diagnostic and not help_panel.visible
	if car.diagnostic:
		diagnostic_text.text="ТРАНСМИССИЯ: %s  ABS %s\nДвигатель %d Нм   сцепление %d Нм\nПолуоси %d / %d Нм   люфт %.3f°\nКолёса: %+.1f / %+.1f / %+.1f / %+.1f об/с\nSlip: %+.2f / %+.2f / %+.2f / %+.2f\nСцепление %.0f°C  масло КПП %.0f°C"%[car.diff_mode,"активна" if car.abs_active else ("вкл" if car.abs_enabled else "выкл"),roundi(car.engine_net_torque),roundi(car.last_clutch_torque),roundi(car.axle_torques[0]),roundi(car.axle_torques[1]),rad_to_deg(car.shaft_twist),car.wheel_omegas[0]/TAU,car.wheel_omegas[1]/TAU,car.wheel_omegas[2]/TAU,car.wheel_omegas[3]/TAU,car.wheel_slips[0],car.wheel_slips[1],car.wheel_slips[2],car.wheel_slips[3],car.clutch_temp,car.oil_temp]
		diagnostic_text.text+="\nУгол скольжения %.1f° • занос %.0f%% • %s"%[car.max_lateral_slip_deg,100.0*car.skid_intensity,{"dry":"сухо","wet":"мокро","snow":"снег","ice":"лёд"}.get(car.surface_mode,"?")]
		diagnostic_text.text+="\nГаз: педаль %.0f%% · запрос %.0f%% · отклик %.0f%%"%[100.0*car.throttle,100.0*car.requested_throttle,100.0*car.effective_throttle]
		diagnostic_text.text+="\nЧувствительность: "+car.gas_profile_label()+" (9, на месте)"
		if car.damage_model!=null:
			var ds:Dictionary=car.damage_model.status()
			diagnostic_text.text+="\nКузов: %d ударов · смятие до %.0f мм"%[int(ds.get("impact_count",0)),1000.0*float(ds.get("peak_displacement_m",0))]
	clutch_bar.value=car.clutch
	throttle_bar.value=car.throttle
	brake_bar.value=car.brake
	clutch_value.text="%d%%"%roundi(car.clutch*100.0)
	brake_value.text="%d%%"%roundi(car.brake*100.0)
	throttle_value.text="%d%%"%roundi(car.throttle*100.0)
	var advice: String=""
	var grip:=car.running and car.gear!=0 and car.clutch_slip_rpm>160.0 and absf(car.last_clutch_torque)>8.0
	var load_ready:=car.wheel_drive_force>maxf(car.uphill_force+100.0,250.0)
	var manual: String="V: ручной режим" if car.virtual_clutch_hold else "V: авто → ручной"
	if grip:
		bite_text.text=("ТЯГА ЕСТЬ" if load_ready else "СХВАТЫВАЕТ") + (" • вибрация" if car.engine_vibration>0.15 else "") + (" • G" if car.virtual_clutch_hold else "")
		bite_text.modulate=Color("#86e4a8") if load_ready else Color("#ffcf70")
	elif car.clutch_temp>180.0:
		bite_text.text="Сцепление перегревается"
		bite_text.modulate=Color("#ff8581")
	else:
		bite_text.text=manual
		bite_text.modulate=Color.WHITE
	if car.stalled:
		advice="ЗАГЛОХ: зажми A, нажми R. Двигатель заведётся даже на передаче."
	elif not car.running:
		advice="Нажми R, чтобы запустить двигатель."
	elif car.gear==0:
		advice="Зажми A (сцепление), нажми E — первая передача."
	elif (mode==2 or (pad_assessment.active and pad_assessment.stage==0)) and car.speed_kmh()<3.0 and not car.virtual_clutch_hold:
		advice="Для точного подъёма нажми V. A — выжать, G — отпускать, отпусти G — удержать педаль."
	elif car.virtual_clutch_hold and (car.brake>0.15 or car.handbrake) and car.speed_kmh()<2.0:
		if load_ready and grip:
			advice="Тяга есть. Отпусти G, " + ("сними ручник Space" if car.handbrake else "перенеси ногу с S на D") + "; затем плавно G."
		elif car.rpm<570.0:
			advice="Обороты падают: немного выжми A, не бросай сцепление."
		else:
			advice="Удерживай тормоз; понемногу G до изменения звука и вибрации."
	elif car.handbrake:
		advice="Передача включена. SPACE — отпустить ручник."
	elif car.virtual_clutch_hold and car.speed_kmh()<3.0 and car.clutch>0.15:
		advice="Добавь D; G плавно отпускает сцепление, отпусти G — точная фиксация."
	elif car.speed_kmh()<2.0 and car.clutch>0.15:
		advice="Зажми D (газ) и плавно отпусти A. V — точная фиксация педали."
	elif car.gear>1 and car.rpm<1150.0 and car.clutch<0.2 and car.throttle>0.25:
		advice="Обороты низкие: для тяги выбери более низкую передачу."
	elif car.speed_kmh()<2.0 and car.throttle<0.15:
		advice="Зажми A и D, затем отпускай A. Если нужно — F2 помощь."
	else:
		advice="Руль — "+car.get_steering_label()+". S тормоз, A сцепление."
	coach_text.text=advice
	coach_panel.visible=not exam_active and (car.speed_kmh()<3.0 or car.stalled or not car.running or (car.gear>1 and car.rpm<1150.0 and car.clutch<0.2 and car.throttle>0.25))
	if help_panel.visible:
		help_text.text="Профиль: "+car.get_control_profile_label()+" • M — переключить (на месте)\nРуль: "+car.get_steering_label()+" • F4 — переназначить\nA/S/D — сцепление/тормоз/газ • C — малый газ (ноутбук)\n"+("Ctrl/Alt — передачи (тап), W/E запасные, K/G сцепление\nU/O — обзор • I свет • Y дворники" if car.control_profile=="laptop" else "Q/E — передачи, G — сцепление\nJ/K — обзор • L свет • W дворники")+"\nR стартер • Space ручник • B ремень • Z/X поворотники\nH аварийка • N день/ночь • T короткий взмах • F камера\nPageUp/Down, Home/End — сиденье; [ ] угол обзора; Insert сброс\n1 свободно • 2 подъём • 3 парковка • 4 знак • 5 на склоне\nF5 параллельная • F12 разворот • F8 Брянск\nF9 учебный экзамен • F10 доклад парковки/лист • P справочник\nV удержание сцепления • F3 физика • F6 ABS • F7 дифф.\n8 — покрытие шин • 9 — чувствительность газа (на месте, до экзамена)\n0 — графика: "+graphics_label()+" (на месте)\n7 звук • -/= громкость • ; клаксон\nBackspace сброс • F2 помощь • Tab HUD • F11 экран"
		help_text.text+="\nShift+1/2 — капот/багажник; Shift+3–6 — двери\nShift+0 — закрыть всё; Shift+7 — осмотр; Shift+8 — кузов"
	if car.binding_stage>0 or (car.hint_timeout>0 and car.control_hint!="" and not car.stalled):
		message_text.text=car.control_hint
	else:
		message_text.text=last_message
	mode_text.text="Брянск · Фокинский район" if city_active else (PadAssessment.NAMES[pad_assessment.stage] if pad_assessment.active else ["Свободная езда","Трогание на подъёме","Парковка задним ходом","Ограничение скорости"][mode-1])
	if exam_active: mode_text.text="Экзамен · "+mode_text.text
	exam_ui.visible=exam_visible


func _run_smoke() -> void:
	# Automated start, drive and stop; reports physical observations.
	await get_tree().create_timer(1.0).timeout
	car.running=true
	car.omega=850.0*TAU/60.0
	car.gear=1
	car.handbrake=false
	car.clutch_cmd=0.40
	car.throttle_cmd=0.38
	await get_tree().create_timer(2.0).timeout
	var s1:float=car.speed_kmh()
	var r1:float=car.rpm
	car.clutch_cmd=0.0
	await get_tree().create_timer(2.0).timeout
	var s2:float=car.speed_kmh()
	car.clutch_cmd=1.0
	car.throttle_cmd=0.0
	car.brake_cmd=1.0
	await get_tree().create_timer(2.0).timeout
	var s3:float=car.speed_kmh()
	print("SMOKE drive initial=%.2f later=%.2f stopped=%.2f rpm=%.1f grounded=%d position=%s"%[s1,s2,s3,r1,car.grounded,car.global_position])
	var ok:bool=s2>3.0 and s3<1.5 and car.grounded>=3
	get_tree().quit(0 if ok else 1)




func _visual_test() -> void:
	await get_tree().create_timer(1.0).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://tests/cockpit.png")
	car.set_external_camera(true,false)
	car.orbit_yaw=2.2
	await get_tree().create_timer(0.35).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://tests/external.png")
	car.set_external_camera(false,false)
	set_night(true)
	car.light_mode=2
	car.indicator=2
	car.wiper_mode=2
	await get_tree().create_timer(0.3).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://tests/night.png")
	print("VISUAL screenshots saved, window="+str(DisplayServer.window_get_size())+" viewport="+str(get_viewport().get_texture().get_size()))
	get_tree().quit()


func _hill_test() -> void:
	mode=2
	car.reset_at(Vector3(-19,1.40,-16.0))
	car.control_override=true
	car.clutch_cmd=1.0
	await get_tree().create_timer(1.0).timeout
	var z0:float=car.global_position.z
	await get_tree().create_timer(1.0).timeout
	var z1:float=car.global_position.z
	car.start_engine()
	car.gear=1
	car.throttle_cmd=0.0
	car.clutch_cmd=0.609
	await get_tree().create_timer(0.70).timeout
	var bite_ok:bool=car.running and car.rpm<815.0 and car.last_clutch_torque>30.0
	car.throttle_cmd=0.55
	await get_tree().create_timer(0.18).timeout
	car.handbrake=false
	for i in range(120):
		await get_tree().physics_frame
	print("HILL transfer: v=%.2f rpm=%.0f running=%s bite=%.2f"%[car.speed_kmh(),car.rpm,str(car.running),car.clutch])
	car.throttle_cmd=0.85
	for i in range(410):
		car.clutch_cmd=move_toward(car.clutch_cmd,0.0,0.0015)
		await get_tree().physics_frame
	await get_tree().create_timer(0.5).timeout
	var z2:float=car.global_position.z
	print("HILL rest motion %.3f m; start z %.3f -> %.3f; speed %.2f; rpm %.1f; engine running %s"%[absf(z1-z0),z1,z2,car.speed_kmh(),car.rpm,str(car.running)])
	get_tree().quit(0 if absf(z1-z0)<0.20 and z2<z1-2.0 and car.running and bite_ok else 1)

func _spawn_traffic() -> void:
	for i in range(3):
		var n:=TrafficCar.new()
		add_child(n)
		if i==0: n.setup(1.0,-38.2,-28.0,Color("#a8b8bf"))
		elif i==1: n.setup(-1.0,-34.2,25.0,Color("#7f3338"))
		else: n.setup(1.0,-38.2,-14.0,Color("#374f69"))
		npc_paths.append(n)

func _update_traffic() -> void:
	var cycle:=fmod(sim_time,27.0)
	var phase:=0 if cycle<11.0 else (1 if cycle<13.0 else (2 if cycle<25.0 else 3))
	if phase != main_phase or sim_time<0.2:
		main_phase=phase
		for i in range(signal_lights.size()):
			var idx:int=i%3
			var lit:bool=(idx==0 and phase in [2,3]) or (idx==1 and phase in [1,3]) or (idx==2 and phase==0)
			var mat:=signal_lights[i].material_override as StandardMaterial3D
			var active:Color=[Color("#ff3030"),Color("#ffc344"),Color("#36ed78")][idx]
			mat.albedo_color=active if lit else active.darkened(0.78)
			mat.emission_enabled=lit
			mat.emission=active
			mat.emission_energy_multiplier=0.8
	var cross_open:=cycle>14.0 and cycle<23.0
	for n in npc_paths:
		n.green=cross_open

func _clutch_test() -> void:
	await get_tree().create_timer(0.7).timeout
	car.running=true
	car.omega=850.0*TAU/60.0
	car.handbrake=true
	car.gear=1
	car.throttle_cmd=0.0
	car.clutch_cmd=0.0
	await get_tree().create_timer(0.8).timeout
	var stalled_ok:bool=car.stalled and not car.running
	print("CLUTCH abrupt release with parking brake: stalled=%s"%str(stalled_ok))
	car.reset_at(Vector3(-19,1.40,-16.0))
	car.handbrake=false
	car.brake_cmd=1.0
	car.clutch_cmd=1.0
	await get_tree().create_timer(1.0).timeout
	var z0:float=car.global_position.z
	car.start_engine()
	car.gear=1
	car.throttle_cmd=0.0
	car.clutch_cmd=0.609
	await get_tree().create_timer(0.70).timeout
	var foot_bite_ok:bool=car.running and car.rpm<815.0 and car.last_clutch_torque>30.0
	car.throttle_cmd=0.55
	await get_tree().create_timer(0.18).timeout
	car.brake_cmd=0.0
	for i in range(120):
		await get_tree().physics_frame
	print("HILL transfer: v=%.2f rpm=%.0f running=%s bite=%.2f"%[car.speed_kmh(),car.rpm,str(car.running),car.clutch])
	car.throttle_cmd=0.85
	for i in range(410):
		car.clutch_cmd=move_toward(car.clutch_cmd,0.0,0.0015)
		await get_tree().physics_frame
	await get_tree().create_timer(0.5).timeout
	var z2:float=car.global_position.z
	var foot_ok:bool=z2<z0-2.0 and car.running and foot_bite_ok
	print("HILL foot brake: z %.3f -> %.3f; speed %.2f; running=%s; result=%s"%[z0,z2,car.speed_kmh(),str(car.running),str(foot_ok)])
	get_tree().quit(0 if stalled_ok and foot_ok else 1)
func push_key(code:int, pressed:bool) -> void:
	var event:=InputEventKey.new()
	event.physical_keycode=code
	event.keycode=code
	event.pressed=pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func tap_key(code:int) -> void:
	push_key(code,true)
	await get_tree().process_frame
	push_key(code,false)
	await get_tree().process_frame

func _keyboard_test() -> void:
	await get_tree().create_timer(0.9).timeout
	await tap_key(KEY_F1)
	var help_ok:bool=help_panel.visible
	await tap_key(KEY_F1)
	help_ok=help_ok and not help_panel.visible
	await tap_key(KEY_TAB)
	var hud_ok:bool=not hud_root.visible
	await tap_key(KEY_TAB)
	hud_ok=hud_ok and hud_root.visible
	await tap_key(KEY_R)
	var engine_ok:bool=car.running
	push_key(KEY_A,true)
	await tap_key(KEY_E)
	await get_tree().create_timer(0.40).timeout
	var gear_ok:bool=car.gear==1 and car.clutch>0.8
	await tap_key(KEY_SPACE)
	var brake_off:bool=not car.handbrake
	push_key(KEY_D,true)
	await get_tree().create_timer(0.36).timeout
	push_key(KEY_A,false)
	await get_tree().create_timer(2.6).timeout
	var speed:float=car.speed_kmh()
	var drove:bool=speed>3.0 and car.running
	push_key(KEY_KP_4,true)
	await get_tree().create_timer(0.17).timeout
	var left_ok:bool=car.steer< -0.15
	push_key(KEY_KP_4,false)
	await get_tree().create_timer(0.25).timeout
	push_key(KEY_KP_6,true)
	await get_tree().create_timer(0.17).timeout
	var right_ok:bool=car.steer>0.15
	push_key(KEY_KP_6,false)
	await get_tree().create_timer(0.25).timeout
	push_key(KEY_KP_9,true)
	await get_tree().create_timer(0.17).timeout
	var fallback_ok:bool=car.input_right and car.steer>0.15
	push_key(KEY_KP_9,false)
	push_key(KEY_D,false)
	push_key(KEY_S,true)
	push_key(KEY_A,true)
	await get_tree().create_timer(2).timeout
	var stop_ok:bool=car.speed_kmh()<1.0
	push_key(KEY_S,false)
	push_key(KEY_A,false)
	car.control_override=true
	car.throttle_cmd=0.0
	car.clutch_cmd=0.0
	car.handbrake=true
	car.brake_cmd=1.0
	await get_tree().create_timer(1.1).timeout
	print("KEYBOARD stall rpm=%.0f speed=%.2f gear=%d clutch=%.2f wheel speeds=%s"%[car.rpm,car.speed_kmh(),car.gear,car.clutch,str(car.wheel_omegas)])
	var stall_ok:bool=car.stalled and not car.running
	car.control_override=false
	await tap_key(KEY_R)
	push_key(KEY_A,true)
	await get_tree().create_timer(0.6).timeout
	var restart_ok:bool=car.running and not car.stalled
	push_key(KEY_A,false)
	await tap_key(KEY_F4)
	await tap_key(KEY_U)
	await tap_key(KEY_O)
	var rebind_ok:bool=car.custom_left==KEY_U and car.custom_right==KEY_O and car.binding_stage==0
	print("KEYBOARD TEST engine=%s gear=%s handbrake_off=%s drove=%s speed=%.2f stopped=%s stalled=%s restarted=%s numpad_left=%s numpad_right=%s help=%s hud=%s fallback_right=%s rebind=%s"%[str(engine_ok),str(gear_ok),str(brake_off),str(drove),speed,str(stop_ok),str(stall_ok),str(restart_ok),str(left_ok),str(right_ok),str(help_ok),str(hud_ok),str(fallback_ok),str(rebind_ok)])
	get_tree().quit(0 if engine_ok and gear_ok and brake_off and drove and stop_ok and stall_ok and restart_ok and left_ok and right_ok and help_ok and hud_ok and fallback_ok and rebind_ok else 1)





func _drivetrain_test() -> void:
	box(Vector3(1000,-0.07,0),Vector3(24,0.14,500),asphalt,true)
	car.reset_at(Vector3(1000,0.66,220))
	car.control_override=true
	car.clutch_cmd=1.0
	car.handbrake=true
	await get_tree().create_timer(0.7).timeout
	car.running=true
	car.omega=1500.0*TAU/60.0
	car.gear=1
	car.handbrake=false
	car.throttle_cmd=0.8
	car.clutch_cmd=0.47
	await get_tree().create_timer(0.65).timeout
	car.clutch_cmd=0.0
	car.throttle_cmd=1.0
	for i in range(1200):
		await get_tree().physics_frame
		if car.speed_kmh()>=28.0: break
	var first_speed:float=car.speed_kmh()
	var first_rpm:float=car.rpm
	var first_expected:float=absf(car.forward_speed()/car.wheel_radius*float(car.spec.gear_ratios[2])*float(car.spec.final_drive))*60.0/TAU
	car.throttle_cmd=0.0
	car.clutch_cmd=1.0
	await get_tree().create_timer(0.20).timeout
	car.shift(1)
	await get_tree().create_timer(0.14).timeout
	car.clutch_cmd=0.0
	car.throttle_cmd=0.72
	await get_tree().create_timer(0.65).timeout
	var second_speed:float=car.speed_kmh()
	var second_rpm:float=car.rpm
	var second_expected:float=absf(car.forward_speed()/car.wheel_radius*float(car.spec.gear_ratios[3])*float(car.spec.final_drive))*60.0/TAU
	await get_tree().create_timer(2.5).timeout
	var later_speed:float=car.speed_kmh()
	var later_rpm:float=car.rpm
	var later_expected:float=absf(car.forward_speed()/car.wheel_radius*float(car.spec.gear_ratios[3])*float(car.spec.final_drive))*60.0/TAU
	print("GEAR1: speed=%.2f rpm=%.0f locked_rpm=%.0f | GEAR2: speed=%.2f rpm=%.0f locked_rpm=%.0f | AFTER 2.5s: speed=%.2f rpm=%.0f locked_rpm=%.0f | gear=%d running=%s"%[first_speed,first_rpm,first_expected,second_speed,second_rpm,second_expected,later_speed,later_rpm,later_expected,car.gear,str(car.running)])
	get_tree().quit(0 if first_speed>=25.0 and car.gear==2 and car.running and later_speed>second_speed+4.0 and absf(later_rpm-later_expected)<160.0 else 1)

func _performance_test() -> void:
	box(Vector3(1000,-0.07,0),Vector3(24,0.14,600),asphalt,true)
	car.reset_at(Vector3(1000,0.66,260))
	car.control_override=true
	car.clutch_cmd=1.0
	await get_tree().create_timer(0.7).timeout
	car.running=true
	car.omega=2100.0*TAU/60.0
	car.gear=1
	car.handbrake=false
	car.throttle_cmd=1.0
	var elapsed:=0.0
	var shift_ticks:=0
	var sixty:=0.0
	var reached:=false
	for i in range(3000):
		await get_tree().physics_frame
		elapsed+=1.0/120.0
		if car.speed_kmh()>=60.0 and sixty==0.0: sixty=elapsed
		if car.speed_kmh()>=100.0:
			reached=true
			break
		if elapsed<0.7:
			car.clutch_cmd=lerpf(0.53,0.0,elapsed/0.7)
		elif shift_ticks>0:
			shift_ticks-=1
			if shift_ticks==20: car.shift(1)
			if shift_ticks==0:
				car.clutch_cmd=0.0
				car.throttle_cmd=1.0
		elif car.rpm>=5600.0 and car.gear<4:
			car.clutch_cmd=1.0
			car.throttle_cmd=0.0
			shift_ticks=44
		if not car.running: break
	var z0:float=car.global_position.z
	var entry:float=car.speed_kmh()
	var g:int=car.gear
	car.clutch_cmd=1.0
	car.throttle_cmd=0.0
	car.brake_cmd=1.0
	var tstop:=0.0
	for i in range(1000):
		await get_tree().physics_frame
		tstop+=1.0/120.0
		if car.speed_kmh()<0.5: break
	var dist:float=absf(car.global_position.z-z0)
	print("PERFORMANCE 0-60=%.2fs 0-100=%.2fs reached=%s gear=%d entry=%.2f brake_distance=%.2fm brake_time=%.2fs final_speed=%.2f"%[sixty,elapsed,str(reached),g,entry,dist,tstop,car.speed_kmh()])
	get_tree().quit(0 if reached and elapsed>=9.0 and elapsed<=15.0 and dist>=30.0 and dist<=60.0 else 1)



# Reproduce the user's exact sequence using real keyboard events, not direct commands.
func _bite_test() -> void:
	mode=2
	car.reset_at(Vector3(-19,1.40,-16.0))
	await get_tree().create_timer(0.8).timeout
	push_key(KEY_A,true)
	push_key(KEY_S,true)
	await get_tree().create_timer(0.3).timeout
	await tap_key(KEY_R)
	await tap_key(KEY_E)
	await tap_key(KEY_SPACE)
	await tap_key(KEY_V)
	await get_tree().create_timer(0.7).timeout
	push_key(KEY_A,false)
	var start_z:float=car.global_position.z
	var idle:float=car.rpm
	push_key(KEY_G,true)
	for i in range(600):
		await get_tree().physics_frame
		if car.last_clutch_torque>=31.5: break
	push_key(KEY_G,false)
	await get_tree().create_timer(0.65).timeout
	var held_z:float=car.global_position.z
	var held_clutch:float=car.clutch
	var bite_rpm:float=car.rpm
	var vibration:float=car.engine_vibration
	var bite_torque:float=car.last_clutch_torque
	var held_ok:bool=car.running and absf(held_z-start_z)<0.12 and idle-bite_rpm>45.0 and bite_rpm>500.0 and vibration>0.15
	push_key(KEY_S,false)
	await get_tree().create_timer(0.12).timeout
	push_key(KEY_D,true)
	var max_back:float=0.0
	for i in range(105):
		await get_tree().physics_frame
		max_back=maxf(max_back,car.global_position.z-held_z)
	var stable:bool=absf(car.clutch-held_clutch)<0.015
	push_key(KEY_G,true)
	for i in range(255):
		await get_tree().physics_frame
		max_back=maxf(max_back,car.global_position.z-held_z)
	push_key(KEY_G,false)
	push_key(KEY_D,false)
	var advanced:float=held_z-car.global_position.z
	var foot_ok:bool=held_ok and stable and max_back<0.25 and advanced>2.0 and car.running
	print("BITE brake hold drift=%.3fm; pedal=%.3f torque=%.1fNm idle=%.0f loaded=%.0f vibration=%.2f; rollback=%.3fm advance=%.2fm stable=%s running=%s RESULT=%s"%[absf(held_z-start_z),held_clutch,bite_torque,idle,bite_rpm,vibration,max_back,advanced,str(stable),str(car.running),str(foot_ok)])
	# Negative control: no clutch traction with released brakes must roll backwards.
	car.reset_at(Vector3(-19,1.40,-16.0))
	car.control_override=true
	car.clutch_cmd=1.0
	car.brake_cmd=1.0
	car.handbrake=false
	await get_tree().create_timer(0.8).timeout
	var z0:float=car.global_position.z
	car.brake_cmd=0.0
	await get_tree().create_timer(0.9).timeout
	var retreat:float=car.global_position.z-z0
	var roll_ok:bool=retreat>0.18
	print("BITE negative control rollback with clutch open=%.3fm result=%s"%[retreat,str(roll_ok)])
	get_tree().quit(0 if foot_ok and roll_ok else 1)

func _wheel_launch(split:bool, differential:String) -> Vector4:
	car.reset_at(Vector3(1000,0.66,220))
	car.control_override=true
	car.contact_mu_scale.assign([0.025 if split else 1.0,1.0,1.0,1.0])
	car.diff_mode=differential
	car.clutch_cmd=1.0
	car.throttle_cmd=0.0
	car.brake_cmd=0.0
	await get_tree().create_timer(0.7).timeout
	car.start_engine()
	car.gear=1
	car.handbrake=false
	car.throttle_cmd=1.0
	car.clutch_cmd=0.49
	await get_tree().create_timer(0.8).timeout
	car.clutch_cmd=0.0
	var max_delta:=0.0
	var max_axle_delta:=0.0
	var max_spin:=0.0
	for i in range(240):
		await get_tree().physics_frame
		max_delta=maxf(max_delta,absf(car.wheel_omegas[0]-car.wheel_omegas[1]))
		max_axle_delta=maxf(max_axle_delta,absf(car.axle_torques[0]-car.axle_torques[1]))
		max_spin=maxf(max_spin,absf(car.wheel_slips[0]))
	return Vector4(car.speed_kmh(),max_delta,max_axle_delta,max_spin)

func _wheel_test() -> void:
	box(Vector3(1000,-0.07,0),Vector3(24,0.14,600),asphalt,true)
	var even:Vector4=await _wheel_launch(false,"open")
	var split:Vector4=await _wheel_launch(true,"open")
	var locked:Vector4=await _wheel_launch(true,"spool")
	var diff_ok:bool=split.x<even.x*0.75 and split.y>10.0 and split.z<1.0 and split.w>0.45 and locked.x>split.x+3.0
	print("WHEELS speed, max omega difference, axle torque difference, slip: normal=%s split=%s spool=%s diff_ok=%s"%[str(even),str(split),str(locked),str(diff_ok)])
	car.contact_mu_scale.assign([1.0,1.0,1.0,1.0])
	car.diff_mode="open"
	car.abs_enabled=false
	car.reset_at(Vector3(1000,0.66,200))
	car.control_override=true
	car.handbrake=false
	car.clutch_cmd=1.0
	car.brake_cmd=0.0
	car.throttle_cmd=0.0
	await get_tree().create_timer(0.7).timeout
	car.linear_velocity=Vector3(0,0,-15.0)
	car.wheel_omegas.assign([15.0/car.wheel_radius,15.0/car.wheel_radius,15.0/car.wheel_radius,15.0/car.wheel_radius])
	car.output_omega=15.0/car.wheel_radius
	car.brake_cmd=1.0
	await get_tree().create_timer(0.38).timeout
	var max_omega:=0.0
	for w in car.wheel_omegas: max_omega=maxf(max_omega,absf(w))
	var lock_ok:bool=car.speed_kmh()>20.0 and max_omega<8.0 and car.max_slip>0.75
	print("BRAKE LOCK speed=%.2f wheel omega max=%.2f slip=%.2f ok=%s"%[car.speed_kmh(),max_omega,car.max_slip,str(lock_ok)])
	car.reset_at(Vector3(1000,0.66,160))
	car.control_override=true
	car.handbrake=false
	car.brake_cmd=0.0
	car.clutch_cmd=1.0
	await get_tree().create_timer(0.7).timeout
	car.start_engine()
	car.gear=3
	car.linear_velocity=Vector3(0,0,-15.0)
	car.wheel_omegas.assign([15.0/car.wheel_radius,15.0/car.wheel_radius,15.0/car.wheel_radius,15.0/car.wheel_radius])
	car.output_omega=15.0/car.wheel_radius
	car.omega=15.0/car.wheel_radius*float(car.spec.gear_ratios[4])*float(car.spec.final_drive)
	car.clutch_cmd=0.0
	await get_tree().create_timer(0.8).timeout
	var engine_brake:bool=car.last_clutch_torque< -5.0 and car.speed_kmh()<53.0
	print("ENGINE BRAKE speed=%.2f torque=%.2f fuelcut=%s ok=%s"%[car.speed_kmh(),car.last_clutch_torque,str(car.fuel_cut),str(engine_brake)])
	car.clutch_cmd=1.0
	await get_tree().create_timer(0.05).timeout
	car.shift(-1)
	car.clutch_cmd=0.0
	await get_tree().create_timer(0.06).timeout
	var shift_ok:bool=car.shift_remaining>0.0 and absf(car.last_clutch_torque)<0.01
	print("SHIFT gap gear=%d remain=%.3f moment=%.3f clutch=%.2f"%[car.gear,car.shift_remaining,car.last_clutch_torque,car.clutch])
	car.throttle_cmd=0.65
	await get_tree().create_timer(0.5).timeout
	shift_ok=shift_ok and car.shift_remaining==0.0 and absf(car.last_clutch_torque)>1.0
	print("SHIFT torque interruption=%s residual=%.3f gear=%d clutch=%.2f torque=%.3f rpm=%.0f"%[str(shift_ok),car.shift_remaining,car.gear,car.clutch,car.last_clutch_torque,car.rpm])
	# Forced low-gear downshift: no rev matching, drive wheels backdrive crank.
	car.reset_at(Vector3(1000,0.66,140))
	car.control_override=true
	car.handbrake=false
	car.brake_cmd=0.0
	car.throttle_cmd=0.0
	car.clutch_cmd=1.0
	await get_tree().create_timer(0.7).timeout
	car.start_engine()
	car.gear=2
	car.linear_velocity=Vector3(0,0,-22.0)
	car.wheel_omegas.assign([22.0/car.wheel_radius,22.0/car.wheel_radius,22.0/car.wheel_radius,22.0/car.wheel_radius])
	car.output_omega=22.0/car.wheel_radius
	car.omega=car.output_omega*float(car.spec.gear_ratios[3])*float(car.spec.final_drive)
	car.shift(-1)
	car.clutch_cmd=0.0
	var worst_slip:=0.0
	var peak_rev:=0.0
	for i in range(120):
		await get_tree().physics_frame
		worst_slip=minf(worst_slip,car.wheel_slips[0])
		peak_rev=maxf(peak_rev,car.rpm)
	var downshift_ok:=peak_rev>6500.0 and worst_slip< -0.08
	print("DOWNSHIFT peak_rpm=%.0f braking_slip=%.2f ok=%s"%[peak_rev,worst_slip,str(downshift_ok)])
	get_tree().quit(0 if diff_ok and lock_ok and engine_brake and shift_ok and downshift_ok else 1)

func _accessory_test() -> void:
	await get_tree().create_timer(0.65).timeout
	var mount_ok:bool=car.mirror_mounts.size()==3 and car.mirror_cams.size()==3
	# Front mirrors now follow the door hinge, not the fixed shell. Verify
	# their closed world positions are unchanged and both move with the doors.
	var closed_mirrors:Array[Vector3]=[]
	for i in range(2):
		var mount:Node3D=car.mirror_mounts[i]
		var pos:Vector3=car.shell_model.to_local(mount.global_position)
		var parent:Node3D=car.panels.door_parent(-1.0 if i==0 else 1.0,true)
		mount_ok=mount_ok and absf(pos.x)<1.0 and absf(pos.z+0.66)<0.04 and mount.get_parent()==parent
		closed_mirrors.append(mount.global_position)
	car.panels.set_open("front_left",true)
	car.panels.set_open("front_right",true)
	for i in range(30):car.panels.update(0.05)
	for i in range(2):
		mount_ok=mount_ok and car.mirror_mounts[i].global_position.distance_to(closed_mirrors[i])>0.08
	car.panels.close_all(true)
	for i in range(2):
		mount_ok=mount_ok and car.mirror_mounts[i].global_position.distance_to(closed_mirrors[i])<0.004
	await tap_key(KEY_B)
	await get_tree().create_timer(0.06).timeout
	var belt_ok:bool=car.belt and car.belt_fastened.visible and not car.belt_loose.visible and not car.cabin_lights.belt.visible
	await tap_key(KEY_B)
	await get_tree().create_timer(0.06).timeout
	belt_ok=belt_ok and not car.belt and car.belt_loose.visible and car.cabin_lights.belt.visible
	await tap_key(KEY_L)
	await get_tree().create_timer(0.06).timeout
	var lights_ok:bool=car.light_mode==1 and car.front_position[0].visible and car.rear_position[0].visible and not car.lamps[0].visible
	await tap_key(KEY_L)
	await get_tree().create_timer(0.06).timeout
	lights_ok=lights_ok and car.light_mode==2 and car.lamps[0].visible and car.cabin_lights.low.visible and not car.cabin_lights.high.visible
	await tap_key(KEY_L)
	await get_tree().create_timer(0.06).timeout
	lights_ok=lights_ok and car.light_mode==3 and car.front_high[0].visible and car.cabin_lights.high.visible and car.lamps[0].spot_range>80.0
	await tap_key(KEY_L)
	await get_tree().create_timer(0.06).timeout
	lights_ok=lights_ok and car.light_mode==0 and not car.lamps[0].visible and not car.rear_position[0].visible
	await tap_key(KEY_Z)
	await get_tree().create_timer(0.07).timeout
	var signal_ok:bool=car.indicator==-1 and car.blink_parts[0].visible and car.blink_parts[2].visible and not car.blink_parts[1].visible and car.cabin_lights.left.visible
	await get_tree().create_timer(0.43).timeout
	signal_ok=signal_ok and not car.blink_parts[0].visible
	await tap_key(KEY_H)
	await get_tree().create_timer(0.06).timeout
	signal_ok=signal_ok and car.indicator==2 and car.blink_parts[0].visible and car.blink_parts[1].visible and car.cabin_lights.left.visible and car.cabin_lights.right.visible
	await tap_key(KEY_H)
	await get_tree().create_timer(0.05).timeout
	signal_ok=signal_ok and car.indicator==-1
	await tap_key(KEY_X)
	await get_tree().create_timer(0.06).timeout
	signal_ok=signal_ok and car.indicator==1 and car.blink_parts[1].visible and not car.blink_parts[0].visible
	await tap_key(KEY_W)
	await get_tree().create_timer(0.35).timeout
	var mid:float=car.wiper_progress
	var wiper_ok:bool=mid>0.15 and car.wiper_pivots[0].rotation.z>0.10
	await tap_key(KEY_W)
	await tap_key(KEY_W)
	await tap_key(KEY_W)
	await get_tree().create_timer(2.4).timeout
	wiper_ok=wiper_ok and car.wiper_mode==0 and car.wiper_parked and absf(car.wiper_pivots[0].rotation.z-deg_to_rad(3.0))<0.03
	await tap_key(KEY_T)
	await get_tree().create_timer(0.35).timeout
	wiper_ok=wiper_ok and car.wiper_progress>0.10
	await tap_key(KEY_F)
	await get_tree().create_timer(0.10).timeout
	var before:Vector3=car.camera_outside.global_position
	var move:=InputEventMouseMotion.new()
	move.relative=Vector2(300,120)
	Input.parse_input_event(move)
	Input.flush_buffered_events()
	await get_tree().create_timer(0.10).timeout
	var orbit_ok:bool=car.camera_external and car.camera_outside.current and before.distance_to(car.camera_outside.global_position)>1.0 and absf(car.orbit_yaw)>0.5
	var scroll:=InputEventMouseButton.new()
	scroll.pressed=true
	scroll.button_index=MOUSE_BUTTON_WHEEL_UP
	var distance:float=car.orbit_distance
	Input.parse_input_event(scroll)
	Input.flush_buffered_events()
	await get_tree().process_frame
	orbit_ok=orbit_ok and car.orbit_distance<distance
	await tap_key(KEY_F)
	orbit_ok=orbit_ok and car.camera_inside.current and not car.camera_external
	await tap_key(KEY_N)
	var night_ok:bool=night_mode and sun_node.light_energy<0.1
	await tap_key(KEY_N)
	night_ok=night_ok and not night_mode
	# Factory model size against actual static suspension ride height.
	var height:float=car.global_position.y+1.19*car.cabin_scale+car.cabin_y_offset
	var front_load:float=(car.wheel_loads[0]+car.wheel_loads[1])/maxf(1.0,car.wheel_loads[0]+car.wheel_loads[1]+car.wheel_loads[2]+car.wheel_loads[3])
	var dimensions_ok:bool=absf(height-float(car.spec.height))<0.06 and absf(front_load-float(car.spec.front_weight_fraction))<0.04
	print("ACCESSORIES mirrors=%s belt=%s lights=%s signals=%s wipers=%s orbit=%s night=%s geometry=%s height=%.3f front_load=%.3f sweep=%.3f"%[str(mount_ok),str(belt_ok),str(lights_ok),str(signal_ok),str(wiper_ok),str(orbit_ok),str(night_ok),str(dimensions_ok),height,front_load,mid])
	get_tree().quit(0 if mount_ok and belt_ok and lights_ok and signal_ok and wiper_ok and orbit_ok and night_ok and dimensions_ok else 1)

# Integration verification: actual input, moving RigidBody, visible lamp nodes and camera collision.
func _visual_regression_test() -> void:
	await get_tree().create_timer(0.7).timeout
	await tap_key(KEY_R)
	push_key(KEY_A,true)
	push_key(KEY_S,true)
	await get_tree().create_timer(0.20).timeout
	await tap_key(KEY_Q)
	await get_tree().create_timer(0.30).timeout
	var reverse_ok:bool=car.running and car.gear==-1 and car.reverse_lights.size()>0
	for lamp in car.reverse_lights: reverse_ok=reverse_ok and lamp.visible
	var brake_ok:bool=car.brake_lights.size()>0
	for lamp in car.brake_lights: brake_ok=brake_ok and lamp.visible
	push_key(KEY_S,false)
	await get_tree().create_timer(0.20).timeout
	for lamp in car.brake_lights: brake_ok=brake_ok and not lamp.visible
	for lamp in car.reverse_lights: reverse_ok=reverse_ok and lamp.visible
	await tap_key(KEY_E)
	await get_tree().create_timer(0.25).timeout
	for lamp in car.reverse_lights: reverse_ok=reverse_ok and not lamp.visible
	push_key(KEY_A,false)
	# Place vehicle on wide flat test road, then use real wheel dynamics.
	box(Vector3(1000,-0.07,0),Vector3(80,0.14,250),asphalt,true)
	car.reset_at(Vector3(1000,0.66,35))
	car.control_override=true
	car.clutch_cmd=1.0
	car.brake_cmd=0.0
	car.throttle_cmd=0.0
	car.steer_cmd=0.0
	await get_tree().create_timer(0.6).timeout
	car.start_engine()
	car.omega=1500.0*TAU/60.0
	car.gear=1
	car.handbrake=false
	car.throttle_cmd=0.80
	car.clutch_cmd=0.47
	await get_tree().create_timer(0.65).timeout
	car.clutch_cmd=0.0
	car.throttle_cmd=0.60
	await get_tree().create_timer(1.0).timeout
	var before:Array[float]=car.wheel_spin.duplicate()
	await get_tree().create_timer(0.30).timeout
	var spin_ok:bool=car.speed_kmh()>5.0
	var delta_total:=0.0
	for i in range(4):
		var delta:float=absf(car.wheel_spin[i]-before[i])
		delta_total+=delta
		var diff:float=absf(wrapf(car.wheel_spin[i]-car.wheel_visuals[i].get_child(0).rotation.x,-PI,PI))
		spin_ok=spin_ok and delta>0.15 and diff<0.015
	car.indicator=1
	car.steer_cmd=0.75
	await get_tree().create_timer(1.0).timeout
	var turned:bool=car.signal_turned and car.signal_heading_accum>0.17
	car.steer_cmd=0.0
	await get_tree().create_timer(0.30).timeout
	var cancel_ok:bool=turned and car.indicator==0
	# Orbit against a wall placed behind car at known clearance.
	car.reset_at(Vector3(1000,0.66,5))
	car.control_override=true
	car.clutch_cmd=1.0
	car.throttle_cmd=0.0
	car.brake_cmd=1.0
	box(Vector3(1000,1.3,9.0),Vector3(5,2.6,0.25),concrete,true)
	await get_tree().create_timer(0.55).timeout
	car.orbit_yaw=0.0
	car.orbit_pitch=0.22
	car.orbit_distance=7.0
	car.set_external_camera(true,false)
	await get_tree().create_timer(0.20).timeout
	var dz:float=car.camera_outside.global_position.z-car.global_position.z
	var reset_ok:bool=absf(car.global_position.x-1000.0)<0.2 and absf(car.global_position.z-5.0)<0.2 and car.speed_kmh()<0.3
	var camera_ok:bool=dz>2.05 and dz<3.87 and car.camera_outside.current
	car.set_external_camera(false,false)
	print("VISUAL REGRESSION reverse=%s brake=%s wheel_spin=%s delta=%.2f auto_cancel=%s camera_collision=%s reset=%s dz=%.3f"%[str(reverse_ok),str(brake_ok),str(spin_ok),delta_total,str(cancel_ok),str(camera_ok),str(reset_ok),dz])
	get_tree().quit(0 if reverse_ok and brake_ok and spin_ok and cancel_ok and camera_ok and reset_ok else 1)
const RouteGuide = preload("res://scripts/route_guide.gd")
const RouteMinimap = preload("res://scripts/route_minimap.gd")
const ExamController = preload("res://scripts/exam_controller.gd")
var guide := RouteGuide.new()
var minimap:Control
var city_evidence:Dictionary={}
var turn_left_seen:=false
var turn_right_seen:=false
var last_heading:=Vector2.ZERO
var last_road_name:=""
var last_indicator_seen:=0
var indicator_age:=99.0
var previous_speed:=0.0
var brake_from:=0.0
var high_stop:=false
var low_stop:=false
var speed_hold:=0.0
var city_route_complete:=false
var old_road_sample:Dictionary={}
var last_journal_count:=0
var exam_end_saved:=false
var pdd_browser:Control
var city_error_event:=0
var last_city_event:=""
var city_approach:Dictionary={}
var last_turn_time:=-99.0
var moving_previous:=false
var guide_passed_count:=0
var road_stop_time:=0.0
var city_stop_allowed:=false

func _set_pad_traffic_active(enabled:bool)->void:
	for npc in npc_paths:
		npc.visible=enabled
		npc.set_physics_process(enabled)
		npc.collision_layer=1 if enabled else 0

func _hide_exam_marker()->void:
	if exam_gate_marker!=null:exam_gate_marker.hide()

func _show_exam_marker(target:Vector3,label:String)->void:
	if exam_gate_marker==null:
		exam_gate_marker=Node3D.new()
		exam_gate_marker.name="ExamWaypoint"
		exam_gate_marker.set_meta("gi_exclude",true)
		add_child(exam_gate_marker)
		var ring:=MeshInstance3D.new()
		var torus:=TorusMesh.new()
		torus.inner_radius=0.82
		torus.outer_radius=1.0
		torus.rings=24
		torus.ring_segments=12
		ring.mesh=torus
		ring.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
		var m:=StandardMaterial3D.new()
		m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color=Color("#62e2c3")
		m.emission_enabled=true
		m.emission=Color("#32a992")
		ring.material_override=m
		exam_gate_marker.add_child(ring)
		exam_gate_label=Label3D.new()
		exam_gate_label.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
		exam_gate_label.billboard=BaseMaterial3D.BILLBOARD_ENABLED
		exam_gate_label.position.y=1.7
		exam_gate_label.pixel_size=0.009
		exam_gate_label.font_size=42
		exam_gate_label.outline_size=8
		exam_gate_label.modulate=Color("#c1fff1")
		exam_gate_marker.add_child(exam_gate_label)
	exam_gate_marker.position=Vector3(target.x,0.12,target.z)
	exam_gate_label.text=label
	exam_gate_marker.show()

func _start_pad(index:int,for_exam:bool,precision:=false)->void:
	# A standalone practice or beginning of a NEW exam may spawn. Subsequent
	# tasks never call this function; navigator arms them in-place.
	if not for_exam:
		change_mode(1)
	else:
		if city_active and city!=null:city.set_active(false)
		city_active=false
		road_limit=0.0
		mode=1
		limiter=false
		speeding=false
		red_error=false
		pad_assessment.active=false
	exam_transit=false
	exam_target_stage=-1
	exam_waypoints.clear()
	_hide_exam_marker()
	_set_pad_traffic_active(false)
	_sync_reflection_zone()
	PadCourse.set_reference_visible(self,index==2 and not for_exam)
	pad_assessment.begin(index)
	pad_signals.begin("","")
	pad_signal_feedback=""
	exam_transit_retry=false
	car.reset_at(PadAssessment.STARTS[index],PadAssessment.HEADINGS[index])
	if precision:car.virtual_clutch_hold=true
	car_previous_z=car.global_position.z
	exam_visible=true
	exam_suppress=0.55
	collision_previous=false
	moving_previous=false
	last_message=PadAssessment.NAMES[index]+". Выполните упражнение."
	if minimap!=null:minimap.hide()

func _begin_exam_transit(target:int,retry:=false)->void:
	# No calls to reset_at, direct pose writes or gear updates are permitted here.
	pad_assessment.active=false
	exam_transit=true
	exam_transit_retry=retry
	exam_target_stage=target
	exam_waypoint_index=0
	exam_waypoints.clear()
	if retry:
		match target:
			0:
				if car.global_position.z<-11:
					exam_waypoints.assign([Vector3(-19,0,-38),Vector3(-27,0,-38),Vector3(-27,0,1)])
			1: exam_waypoints.assign([Vector3(-22,0,-44),Vector3(-18,0,-42.5)])
			2: exam_waypoints.assign([Vector3(24.5,0,-3.9)])
			3: exam_waypoints.assign([Vector3(28,0,20)])
	else:
		# Use the route painted on the course. Skip the first already-completed
		# position for hill/turn, but retain the first exit point for parking.
		var path:Array=PadCourse.ROUTES[target-1]
		var first:int=1 if target in [1,2] else 0
		for i in range(first,path.size()-1):
			exam_waypoints.append(Vector3(float(path[i][0]),0.0,float(path[i][1])))
	if target<4:
		exam_waypoints.append(PadAssessment.STARTS[target])
	else:
		exam_waypoints.append(PadAssessment.EXIT_POINT)
	last_message=("Повтор: " if retry else "Задание зачтено. Следуйте к ") + (PadAssessment.NAMES[target] if target<4 else "выезду в город")
	if not retry and target==3:last_message="Выезжайте из бокса. Перед поворотом налево подайте левый сигнал."
	if not retry and target==4:last_message="Выезжайте из параллельного места по команде. Перед выездом влево подайте левый сигнал."
	_show_exam_marker(exam_waypoints[0],"К следующему заданию")

func _update_exam_transit(_dt:float)->void:
	if not exam_transit or exam_waypoints.is_empty():return
	if exam_active and examination!=null and examination.status!="running":
		exam_transit=false
		_hide_exam_marker()
		return
	var current:=Vector2(car.global_position.x,car.global_position.z)
	var target:Vector3=exam_waypoints[exam_waypoint_index]
	var delta:=Vector2(target.x,target.z)-current
	var final:=exam_waypoint_index==exam_waypoints.size()-1
	var f:Vector3=-car.global_transform.basis.z
	var alignment:=Vector2(f.x,f.z).normalized()
	var goal_name:String=PadAssessment.NAMES[exam_target_stage] if exam_target_stage<4 else "Выезд в город"
	if not final and delta.length()<4.5:
		exam_waypoint_index+=1
		target=exam_waypoints[exam_waypoint_index]
		delta=Vector2(target.x,target.z)-current
		final=exam_waypoint_index==exam_waypoints.size()-1
	var heading_ok:=true
	if final and exam_target_stage<4:
		var expected3:=Vector3.FORWARD.rotated(Vector3.UP,PadAssessment.HEADINGS[exam_target_stage])
		heading_ok=alignment.dot(Vector2(expected3.x,expected3.z))>0.82
		if exam_target_stage==1:
			# Start the turn in the right lane, with wheels inside both road edges.
			heading_ok=heading_ok and current.y>=-44.0 and current.y<=-41.70
		if delta.length()<2.3 and heading_ok and car.gear!=-1:
			var next_stage:int=exam_target_stage
			exam_transit=false
			exam_target_stage=-1
			_hide_exam_marker()
			# Preserve physical and mechanical state; only reset the assessment accumulator.
			pad_assessment.begin(next_stage,car.gear)
			last_message=PadAssessment.NAMES[next_stage]+". Выполните команду."
			return
	elif final and exam_target_stage==4 and delta.length()<2.8 and car.speed_kmh()<0.45 and (car.brake>0.15 or car.handbrake):
		if not _ensure_city():
			last_message="Карта города недоступна. Выезд достигнут, состояние автомобиля сохранено."
			return
		_apply_pad_signal_events(pad_signals.finish())
		if examination!=null and examination.status!="running":return
		last_message="Выезд достигнут. Переход на отдельную карту города без сброса органов управления."
		_hide_exam_marker()
		exam_transit=false
		exam_target_stage=-1
		_enter_city(true)
		return
	var relative:=alignment.angle_to(delta.normalized()) if delta.length()>0.05 else 0.0
	var direction:="прямо"
	if absf(relative)>2.0:direction="точка позади — развернитесь безопасно"
	elif relative>0.30:direction="правее"
	elif relative< -0.30:direction="левее"
	var instruction:="Следуйте к метке: %s"%direction
	if not exam_transit_retry and exam_target_stage in [3,4] and exam_waypoint_index==0:
		instruction="Перед выездом влево подайте левый сигнал, затем следуйте к метке."
	if final and exam_target_stage<4 and not heading_ok and delta.length()<6.0:
		instruction="Займите исходное положение по разметке и нужному направлению."
	if final and exam_target_stage==4:
		instruction="Остановитесь у выезда и удерживайте тормоз. Далее отдельная городская карта."
	exam_label.text="%s • переезд своим ходом
%s
До метки %.1f м • %d/%d"%[goal_name,instruction,delta.length(),exam_waypoint_index+1,exam_waypoints.size()]
	last_message=instruction
	_show_exam_marker(target,goal_name if final else "Следуйте к метке")

func _start_exam()->void:
	examination=ExamController.new()
	# All formal skills are in the regulation database. These are the tasks for
	# which this release has direct evidence. Other tasks remain not evaluated.
	var route:Array=["1.4","1.3","1.1","1.2","1.6","1.9","1.11","1.13","1.14","1.15"]
	if not examination.begin(route,[]):
		last_message="Не удалось загрузить экзаменационный лист."
		return
	exam_active=true
	exam_visible=true
	exam_end_saved=false
	last_journal_count=0
	exam_elapsed=0.0
	exam_transfer_count=0
	_start_pad(0,true,false)
	last_message="Учебный экзамен: проверьте ремень, зеркала и органы управления."

func _ensure_city()->bool:
	if city!=null and city.built:return true
	var sc:Script=load("res://scripts/bryansk_map.gd")
	if sc==null:return false
	city=sc.new()
	city.name="Fokinsky"
	city.position=Vector3(0,0,5000)
	add_child(city)
	var built:bool=city.build()
	if not built:
		city.queue_free()
		city=null
		return false
	city.player=car
	gi_city_status=DynamicGI.prepare_world(city)
	if DisplayServer.get_name()!="headless":TextureQuality.apply(city,graphics_profile)
	city.set_active(false)
	if minimap==null:
		minimap=RouteMinimap.new()
		minimap.position=Vector2(1420,115)
		minimap.size=Vector2(160,180)
		hud_root.add_child(minimap)
	minimap.guide=guide
	minimap.map=city
	minimap.hide()
	return guide.load_route()

func _enter_city(for_exam:bool)->void:
	PadCourse.set_reference_visible(self,false)
	if not _ensure_city():
		last_message="Карта не загрузилась; остались на площадке."
		return
	if not for_exam: change_mode(1)
	pad_assessment.active=false
	city_active=true
	exam_visible=true
	limiter=false
	road_limit=0
	speeding=false
	red_error=false
	city.set_active(true)
	_set_pad_traffic_active(false)
	_sync_reflection_zone()
	var spawn:Transform3D=city.spawn_transform()
	if for_exam:
		# Separate OSM map is not physically adjacent to the training course.
		# Transfer occurs only after driving to and stopping at the marked gate.
		# Preserve engine, gear, clutch, temperature, controls, belt, and accessories.
		exam_transfer_count+=1
		car.global_transform=spawn
		PhysicsServer3D.body_set_state(car.get_rid(),PhysicsServer3D.BODY_STATE_TRANSFORM,spawn)
		# Transfer is gated by stationary state; retain zero rather than injecting transit speed.
		PhysicsServer3D.body_set_state(car.get_rid(),PhysicsServer3D.BODY_STATE_LINEAR_VELOCITY,Vector3.ZERO)
		PhysicsServer3D.body_set_state(car.get_rid(),PhysicsServer3D.BODY_STATE_ANGULAR_VELOCITY,Vector3.ZERO)
		car.linear_velocity=Vector3.ZERO
		car.angular_velocity=Vector3.ZERO
	else:
		car.reset_at(spawn.origin,spawn.basis.get_euler().y)
	car_previous_z=spawn.origin.z
	city_previous_position=spawn.origin
	city_previous_road={}
	city_sample={}
	old_road_sample={}
	city_evidence.clear()
	turn_left_seen=false
	turn_right_seen=false
	last_heading=Vector2.ZERO
	last_road_name=""
	last_indicator_seen=0
	indicator_age=99
	speed_hold=0
	brake_from=0
	high_stop=false
	low_stop=false
	previous_speed=0
	guide_passed_count=0
	city_travel=0
	city_route_complete=false
	city_approach.clear()
	last_city_event=""
	exam_suppress=0.65
	collision_previous=false
	moving_previous=false
	guide.reset()
	minimap.show()
	last_message="Фокинский район. Переход с площадки на отдельную карту, состояние машины сохранено." if for_exam else "Фокинский район. Учебная реконструкция OSM; не официальный маршрут."

func _evaluate_pad_attempt()->void:
	if not pad_assessment.active or not exam_active or examination==null or examination.status!="running":return
	var stage:int=pad_assessment.stage
	_apply_pad_signal_events(pad_signals.finish())
	if examination.status!="running":
		pad_assessment.active=false
		_update_exam_panel()
		return
	var evidence:=pad_assessment.current_evidence(car)
	var outcome:Dictionary=examination.maneuver_result(PadAssessment.IDS[stage],evidence)
	if not bool(outcome.get("accepted",false)):
		last_message="Недостаточно данных для оценки."
		return
	if examination.status!="running":
		pad_assessment.active=false
		_update_exam_panel()
		return
	if bool(outcome.get("success",false)):
		_begin_exam_transit(stage+1)
	else:
		_begin_exam_transit(stage,true)
		last_message="Ошибка манёвра. Своим ходом вернитесь к старту для повторной попытки."

func _confirm_exam()->void:
	if examination!=null and examination.status!="running" and exam_active:
		_show_exam_sheet()
		return
	if exam_transit:
		last_message="Переезд выполняется самостоятельно. F10 не переносит автомобиль."
		return
	if not pad_assessment.active and not city_active:
		_show_exam_sheet()
		return
	if pad_assessment.active:
		# Parking report is required by Appendix 8 p.10 / p.16.
		if car.speed_kmh()>0.55:
			last_message="Сначала остановитесь в безопасном месте."
			return
		if not pad_assessment.started:
			last_message="Сначала выполните манёвр."
			return
		if not exam_active:
			var valid:bool=pad_assessment.valid()
			last_message="Манёвр зачтён в тренировке." if valid else "Манёвр не зачтён. Backspace — повтор."
			pad_assessment.instruction=last_message
			return
		# Hill/turn are measured while moving. F10 cannot skip a valid ongoing attempt.
		if pad_assessment.stage<2 and not pad_assessment.completed:
			if not pad_assessment.crossed and pad_assessment.reverse_count<=2 and not pad_assessment.brake_after_start:
				last_message="Это упражнение завершается движением. F10 нужен только для доклада о парковке."
				return
		_evaluate_pad_attempt()
	elif city_active:
		if car.speed_kmh()>0.55:
			last_message="Для завершения сначала остановитесь."
			return
		if not guide.completed:
			last_message="Учебный маршрут ещё не завершён."
			return
		city_route_complete=true
		_update_exam_panel()
		if exam_active:
			_mark_city_skill_evidence()
			exam_end_saved=false
			_save_exam_report()
			last_message="Учебный маршрут завершён. Оценены только объективно проверенные навыки."
			_show_exam_sheet()
		else:last_message="Учебный маршрут завершён."

func _mark_city_skill_evidence()->void:
	if not exam_active or examination==null:return
	for i in range(12):
		var id:String=str(examination.current_task.get("id",""))
		if id.is_empty() or not city_evidence.has(id):break
		if not examination.complete_skill(id,city_evidence[id]):break

func _city_observe(dt:float)->void:
	if not city_active or city==null:return
	var p:Vector3=car.global_position
	var heading3:Vector3=-car.global_transform.basis.z
	var loc:Vector3=city.to_local(p)
	var h:=Vector2(heading3.x,heading3.z).normalized()
	var local_position:=Vector2(loc.x,loc.z)
	guide.update(local_position,h)
	minimap.player_pos=local_position
	minimap.player_heading=h
	minimap.queue_redraw()
	var distance_travelled:float=city_previous_position.distance_to(p)
	if distance_travelled<10.0:city_travel+=distance_travelled
	city_previous_position=p
	var sample:Dictionary=city.sample_road(p,heading3)
	city_sample=sample
	road_limit=float(sample.get("speed_limit",0.0)) if not bool(sample.get("offroad",true)) else 0.0
	if not sample.has("road_id"):
		exam_label.text="Вне дорожной сети. Вернитесь на проезжую часть."
		return
	var k:float=car.speed_kmh()
	var signal_id:String=str(sample.get("stop_line_id",""))
	var signed_d:float=float(sample.get("stop_line_signed_distance",INF))
	var previous_d:float=float(old_road_sample.get("stop_line_signed_distance",INF))
	var prev_id:String=str(old_road_sample.get("stop_line_id",""))
	var crossed_signal:bool=not signal_id.is_empty() and signal_id==prev_id and previous_d>2.16 and signed_d<=2.16 and k>0.6
	if crossed_signal:
		if bool(sample.get("red_light",false)) and exam_active and exam_suppress<=0:
			examination.violation("2.5","signal:"+signal_id+":"+str(roundi(sim_time)),{"confirmed":true,"position":p,"signal":"red"})
		elif int(sample.get("signal_phase",-1))==2:
			city_evidence["1.6"]={"confirmed":true,"signal_id":signal_id,"position":p}
	# Actual directional movement through a marked crossing, plus proximity to a bus stop.
	var cross_dist:float=float(sample.get("crossing_signed_distance",INF))
	var prev_cross:float=float(old_road_sample.get("crossing_signed_distance",INF))
	if exam_active and exam_suppress<=0 and bool(sample.get("pedestrian_conflict",false)) and prev_cross>2.16 and cross_dist<=2.16 and k>2.0:
		examination.violation("2.3","pedestrian:"+str(roundi(sim_time)),{"confirmed":true,"position":p})
	if bool(sample.get("crossing",false)) and float(sample.get("event_distance",INF))<5.0 and k>0.8:
		city_evidence["crossing"]={"confirmed":true,"position":p}
	if bool(sample.get("bus_stop",false)) and k>0.8:
		city_evidence["bus_stop"]={"confirmed":true,"position":p}
	if city_evidence.has("crossing") and city_evidence.has("bus_stop"):
		city_evidence["1.14"]={"confirmed":true}
	# Only use well-aligned road samples and actual lane changes, not a lane index jump at a bend.
	if old_road_sample.has("road_id") and old_road_sample.road_id==sample.road_id and int(sample.get("lanes",1))>=2 and int(old_road_sample.get("lane",-1))!=int(sample.get("lane",-1)) and (bool(sample.get("oneway",false)) or int(sample.get("lanes",1))>=4) and bool(sample.get("right_side",false)):
		if bool(old_road_sample.get("right_side",false)) and k>8.0 and car.indicator in [-1,1]:
			city_evidence["1.11"]={"confirmed":true,"road":sample.road_name}
	# Real, large changes of heading between named streets: record turns not road bends.
	var road_name:String=str(sample.get("road_name",""))
	if car.indicator in [-1,1]:
		last_indicator_seen=car.indicator
		indicator_age=0.0
	else:indicator_age+=dt
	if not road_name.is_empty() and k>4.0:
		if last_road_name.is_empty():
			last_road_name=road_name;last_heading=h
		elif road_name==last_road_name:
			last_heading=last_heading.lerp(h,clampf(dt*2.0,0.0,1.0)).normalized()
		elif sim_time-last_turn_time>2.5:
			var angle:float=last_heading.angle_to(h)
			if absf(angle)>0.68 and absf(angle)<2.4:
				var turn:=1 if angle>0 else -1
				if turn==1:turn_right_seen=true
				else:turn_left_seen=true
				# Scoring a missing signal solely from a map-name change is unsafe; record observed direction.
				last_turn_time=sim_time
			last_road_name=road_name;last_heading=h
	if turn_left_seen and turn_right_seen:city_evidence["1.9"]={"confirmed":true,"left":true,"right":true}
	if road_limit>=20.0 and k<road_limit+0.05 and k>=road_limit-7.0 and not bool(sample.get("crossing",false)):
		speed_hold+=dt
		if speed_hold>=2.0:city_evidence["1.13"]={"confirmed":true,"limit":road_limit,"speed":k}
	else:speed_hold=0
	if car.brake>0.18:brake_from=maxf(brake_from,previous_speed)
	if k<0.6 and previous_speed>=0.6 and brake_from>=5.0:
		if brake_from>=20.0:high_stop=true
		else:low_stop=true
		brake_from=0
	if high_stop and low_stop:city_evidence["1.15"]={"confirmed":true,"different_speeds":true}
	previous_speed=k
	old_road_sample=sample.duplicate()
	_mark_city_skill_evidence()
	var road_desc:=road_name if not road_name.is_empty() else "Местная дорога"
	var rule_hint:=""
	if bool(sample.get("pedestrian_using_crossing",false)):rule_hint=" • пешеходы"
	elif bool(sample.get("red_light",false)) and signed_d>0:rule_hint=" • красный"
	elif bool(sample.get("crossing",false)):rule_hint=" • переход"
	elif bool(sample.get("bus_stop",false)):rule_hint=" • остановка"
	if bool(sample.get("offroad",false)):rule_hint=" • вне проезжей части"
	last_message=guide.command
	exam_label.text="%s %s\n%s%s\nМаршрут: %.2f / %.2f км"%[guide.direction,guide.command,road_desc,rule_hint,guide.progress_m/1000.0,guide.length_m/1000.0]
	if not exam_active:exam_log.text="Карта © OpenStreetMap · ODbL. Геометрия знаков и движение реконструированы."

func _apply_pad_signal_events(events:Array[Dictionary])->void:
	for event in events:
		var code:String=event.code
		var issue:="Не подан требуемый указатель" if code=="4.2" else ("Указатель включён поздно" if code=="6.1.1" else ("Указатель выключен до окончания манёвра" if code=="6.1.2" else "Указатель остался включён после манёвра"))
		pad_signal_feedback=issue+" • "+str(event.facts.context)
		if exam_active and examination!=null and examination.status=="running":
			examination.violation(code,str(event.episode),event.facts)

func _tick_pad_signals(dt:float)->void:
	var desired:=""
	var done:=false
	if not city_active:
		if pad_assessment.active:
			match pad_assessment.stage:
				1: desired="turn"
				2: desired="parking_left"
				3: desired="parking_right"
			done=pad_assessment.completed
		elif exam_transit and not exam_transit_retry:
			match exam_target_stage:
				3: desired="exit_left_turn"
				4: desired="exit_left_merge"
				2:
					# Brief straight exit from completed turnaround lets automatic cancellation settle.
					if pad_signals.context=="turn" and pad_signals.full_completed and not pad_signals.post_event:
						desired="turn"
						done=true
	if desired!=pad_signals.context:
		_apply_pad_signal_events(pad_signals.finish())
		pad_signal_serial+=1
		pad_signals.begin(desired,str(pad_signal_serial))
	if desired.is_empty():return
	var f:Vector3=-car.global_transform.basis.z
	var p:Vector3=car.global_position
	var snap:Dictionary={"position":Vector2(p.x,p.z),"heading":Vector2(f.x,f.z),"indicator":car.indicator,"forward_speed":car.forward_speed(),"gear":car.gear,"completed":done}
	_apply_pad_signal_events(pad_signals.observe(snap,dt))

func _update_training(dt:float)->void:
	exam_suppress=maxf(0.0,exam_suppress-dt)
	if city_active:_city_observe(dt)
	if exam_active and examination!=null and examination.status=="running" and exam_suppress<=0:
		# Observe moving/engine/errors even during navigation, before any task completion.
		var limit:float=road_limit if city_active else (20.0 if limiter else 0.0)
		var zone:String="Брянск" if city_active else ("Переезд по площадке" if exam_transit else PadAssessment.NAMES[pad_assessment.stage])
		var snap:Dictionary={"speed_kmh":car.speed_kmh(),"belt":car.belt,"handbrake":car.handbrake,"engine_running":car.running,"intentional_engine_off":not car.stalled,"position":car.global_position,"zone":zone}
		if limit>0:snap["speed_limit_kmh"]=limit
		examination.observe(snap,dt)
		var collision:=car.get_contact_count()>0
		if city_active and collision and not collision_previous and (car.speed_kmh()>8.0 or previous_speed>12.0):
			examination.violation("2.1","collision:"+str(roundi(sim_time)),{"confirmed":true,"position":car.global_position,"simulated_intervention":true})
		collision_previous=collision
	if exam_active and examination!=null and examination.status!="running":
		_hide_exam_marker()
		exam_transit=false
		pad_assessment.active=false
	elif exam_transit:
		_tick_pad_signals(dt)
		_update_exam_transit(dt)
	elif pad_assessment.active:
		pad_assessment.observe(car,dt)
		_tick_pad_signals(dt)
		exam_label.text=pad_assessment.instruction+"
"+pad_assessment.detail
		if pad_assessment.completed:
			if exam_active and pad_assessment.stage<2:
				# Hill and turnaround conclude by actual movement, without F10 or teleport.
				_evaluate_pad_attempt()
			elif pad_assessment.stage>=2:
				last_message="Автомобиль зафиксирован. F10 — сообщите о завершении."
			else:
				last_message="Манёвр завершён. Backspace — повтор."
		if not exam_active:exam_log.text="Тренировка · Backspace — повтор."+("\n"+pad_signal_feedback if not pad_signal_feedback.is_empty() else "")
	if exam_active and examination!=null:_update_exam_panel()

func _update_exam_panel()->void:
	if examination==null:return
	var result:Dictionary=examination.report()
	var suffix:=""
	if result.journal.size()>0:
		var latest:Dictionary=result.journal.back()
		suffix="\n"+str(latest.code)+": "+str(latest.title)
	var task_name:String=str(examination.current_task.get("title",""))
	exam_log.text="%d/7 штрафных · Навыки %d/15%s"%[examination.points,result.checked.size(),suffix]
	if city_active and not task_name.is_empty():
		exam_log.text+="\nЗадание: "+task_name
	if examination.status!="running":
		exam_label.text=str(result.result)+"\n"+("Это учебный результат, не официальный экзамен." if result.partial else "Экзамен завершён.")+"\nF9 — новая попытка"
		_save_exam_report()
	elif city_route_complete:
		exam_label.text="Маршрут завершён. Проверено %d из %d выбранных навыков.\nНепроверенные задания не засчитаны."%[result.checked.size(),result.route.size()]

func _save_exam_report()->void:
	if examination==null or exam_end_saved:return
	exam_end_saved=true
	var result:Dictionary=examination.report()
	result["map_version"]="OSM учебная реконструкция 25.12.2026; не официальный маршрут"
	result["legal_certification"]=false
	result["route_finished"]=city_route_complete
	result["map_transfer_count"]=exam_transfer_count
	result["map_transfer_note"]="После самостоятельного переезда к выезду: остановка, переход на отдельную карту с сохранением состояния автомобиля."
	result["observed_city_evidence"]=city_evidence
	var dir:=DirAccess.open("user://")
	dir.make_dir_recursive("exams")
	var f:=FileAccess.open("user://exams/last_result.json",FileAccess.WRITE)
	if f!=null:f.store_string(JSON.stringify(result,"\t"))
	print("EXAM REPORT "+str(result.result)+" points="+str(result.points)+" checked="+str(result.checked.size()))

func _city_test()->void:
	await get_tree().physics_frame
	_enter_city(false)
	if not city_active:
		print("CITY TEST map load failed")
		get_tree().quit(1)
		return
	for i in range(120): await get_tree().physics_frame
	var info:Dictionary=city.sample_road(car.global_position,-car.global_transform.basis.z)
	var start:Vector3=car.global_position
	var ok:bool=car.grounded>=3 and not bool(info.get("offroad",true)) and guide.path.size()>60
	car.control_override=true
	car.clutch_cmd=1.0
	car.throttle_cmd=0.0
	await get_tree().create_timer(0.35).timeout
	car.gear=1
	car.running=true
	car.omega=1500.0*TAU/60.0
	car.handbrake=false
	car.belt=true
	car.clutch_cmd=0.47
	car.throttle_cmd=0.8
	await get_tree().create_timer(0.65).timeout
	car.clutch_cmd=0.0
	car.throttle_cmd=0.65
	for i in range(360):await get_tree().physics_frame
	var moved:float=car.global_position.distance_to(start)
	print("CITY TEST spawn=",start," grounded=",car.grounded," drive_m=",moved," rpm=",car.rpm," running=",car.running," clutch=",car.clutch," contacts=",car.get_contact_count()," roads=",city.dataset.roads.size()," buildings=",city.dataset.buildings.size()," route_m=",guide.length_m," sample=",info)
	get_tree().quit(0 if ok and moved>2.0 and car.grounded>=3 else 1)


func _exam_transition_state()->Dictionary:
	return {"pos":car.global_position,"basis":car.global_transform.basis,"gear":car.gear,"running":car.running,"belt":car.belt,"omega":car.omega,"clutch_temp":car.clutch_temp,"handbrake":car.handbrake}

func _exam_progression_test()->void:
	await get_tree().physics_frame
	_start_exam()
	car.belt=true
	car.running=true
	car.gear=1
	car.omega=117.0
	car.clutch_temp=51.0
	car.handbrake=false
	# Synthetic sensor fixture: emulate completion; these positions are ONLY in test.
	# Application code must leave them unchanged on transition and report.
	pad_assessment.started=true
	pad_assessment.stopped_on_slope=true
	pad_assessment.uphill_started=true
	pad_assessment.completed=true
	pad_assessment.result={"inside":true}
	car.global_position=Vector3(-19,0.67,-25)
	var before:=_exam_transition_state()
	_evaluate_pad_attempt()
	var hill_ok:bool=exam_transit and exam_target_stage==1 and examination.checked.has("1.4") and before==_exam_transition_state()
	_confirm_exam()
	var no_skip:bool=exam_transit and exam_target_stage==1 and before==_exam_transition_state()
	# Teleport only the TEST fixture to each nav point to demonstrate logical progression;
	# the navigator itself never writes pose, gear or engine.
	for point in exam_waypoints.duplicate():
		car.global_transform=Transform3D(Basis(Vector3.UP,PadAssessment.HEADINGS[1]),point)
		var at:=_exam_transition_state()
		_update_exam_transit(0.01)
		no_skip=no_skip and at==_exam_transition_state()
	var arrive_ok:bool=not exam_transit and pad_assessment.active and pad_assessment.stage==1 and car.gear==1 and car.running and car.belt
	pad_assessment.started=true
	pad_assessment.reverse_count=1
	pad_assessment.reverse_moved=true
	pad_assessment.turn_forward_started=true
	pad_assessment.opposite_travel=1.6
	pad_assessment.completed=true
	pad_assessment.result={"inside":true,"reversed_direction":true}
	car.global_transform=Transform3D(Basis(Vector3.UP,PI/2),Vector3(-14,0.67,-45.5))
	var turn_pos:=_exam_transition_state()
	_evaluate_pad_attempt()
	var turn_ok:bool=exam_transit and exam_target_stage==2 and examination.checked.has("1.3") and turn_pos==_exam_transition_state()
	# Retry uses navigation too, not a reset.
	for point in exam_waypoints.duplicate():
		car.global_transform=Transform3D(Basis(Vector3.UP,PadAssessment.HEADINGS[2]),point)
		_update_exam_transit(0.01)
	pad_assessment.started=true
	pad_assessment.reverse_moved=true
	pad_assessment.reverse_count=3
	var retry_before:=_exam_transition_state()
	_evaluate_pad_attempt()
	var retry_ok:bool=exam_transit and exam_target_stage==2 and examination.points==3 and retry_before==_exam_transition_state()
	print("EXAM PROGRESSION hill=",hill_ok," f10_no_skip=",no_skip," arrival=",arrive_ok," turn=",turn_ok," retry=",retry_ok," (synthetic input fixture)")
	get_tree().quit(0 if hill_ok and no_skip and arrive_ok and turn_ok and retry_ok else 1)


func _city_transfer_test()->void:
	await get_tree().physics_frame
	_start_exam()
	await get_tree().physics_frame
	car.control_override=true
	car.running=true
	car.gear=1
	car.belt=true
	car.omega=117.0
	car.clutch_temp=51.0
	car.handbrake=true
	car.brake=0.5
	car.linear_velocity=Vector3.ZERO
	car.angular_velocity=Vector3.ZERO
	_begin_exam_transit(4)
	for point in exam_waypoints.duplicate():
		car.global_transform=Transform3D(Basis(Vector3.UP,PI),point)
		# Snapshot before each navigator call. The transfer is allowed to change only pose.
		_update_exam_transit(0.01)
	var ok:bool=city_active and not exam_transit and exam_transfer_count==1 and car.running and car.gear==1 and car.belt and absf(car.omega-117.0)<0.001 and absf(car.clutch_temp-51.0)<0.001 and car.handbrake
	print("CITY TRANSFER gate=",city_active," state_preserved=",ok," count=",exam_transfer_count," gear=",car.gear," omega=",car.omega)
	get_tree().quit(0 if ok else 1)

func _pad_assessment_test()->void:
	await get_tree().physics_frame
	_start_exam()
	var ok:=exam_active and pad_assessment.stage==0
	# Synthetic evidence tests supplement physical hill/clutch/parking tests.
	examination.observe({"speed_kmh":10.0,"belt":false},0.1)
	ok=ok and examination.points==4
	examination.observe({"speed_kmh":10.1,"belt":false},0.1)
	ok=ok and examination.points==4
	examination.observe({"speed_kmh":21.0,"belt":true,"speed_limit_kmh":20.0},0.1)
	ok=ok and examination.status=="failed"
	_start_pad(3,false)
	ok=ok and pad_assessment.stage==3 and not exam_active
	print("PAD ASSESSMENT TEST ",ok," shape route=4 exercise pads + city")
	get_tree().quit(0 if ok else 1)



func _toggle_pdd()->void:
	if pdd_browser!=null and pdd_browser.visible:
		pdd_browser.close()
		return
	if car.speed_kmh()>0.6 or (exam_active and examination!=null and examination.status=="running"):
		last_message="Справочник доступен на остановке вне активного экзамена."
		return
	if pdd_browser==null:
		var sc:Script=load("res://scripts/pdd_browser.gd")
		if sc==null:return
		var canvas:=CanvasLayer.new()
		canvas.layer=30
		canvas.process_mode=Node.PROCESS_MODE_ALWAYS
		add_child(canvas)
		pdd_browser=sc.new()
		canvas.add_child(pdd_browser)
		pdd_browser.closed.connect(_pdd_closed)
		pdd_browser.practice_requested.connect(_pdd_practice)
	pdd_browser.open()
	get_tree().paused=true

func _pdd_closed()->void:
	get_tree().paused=false

func _pdd_practice(id:String)->void:
	if pdd_browser!=null:pdd_browser.close()
	get_tree().paused=false
	match id:
		"city":_enter_city(false)
		"exam":_start_exam()
		"hill":_start_pad(0,false)
		"parking_90":_start_pad(2,false)
		"speed_limit":change_mode(4)
		"parallel":_start_pad(3,false)
		"turnaround":_start_pad(1,false)
func _show_exam_sheet()->void:
	if car.speed_kmh()>0.55:
		last_message="Остановитесь, чтобы открыть экзаменационный лист."
		return
	var rules:RefCounted=examination if examination!=null else ExamController.new()
	var sc:Script=load("res://scripts/exam_sheet.gd")
	if sc==null:return
	var canvas:=CanvasLayer.new()
	canvas.layer=31
	canvas.process_mode=Node.PROCESS_MODE_ALWAYS
	add_child(canvas)
	var sheet:Control=sc.new()
	canvas.add_child(sheet)
	sheet.setup(rules.rules,examination.report() if examination!=null else {})
	sheet.closed.connect(func():get_tree().paused=false;canvas.queue_free())
	get_tree().paused=true
