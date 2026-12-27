from pathlib import Path
p=Path("scripts/vehicle.gd")
s=p.read_text(encoding="utf-8")
def sub(old,new):
 global s
 assert s.count(old)==1, (old[:120],s.count(old))
 s=s.replace(old,new,1)
sub('const RoadAudio=preload("res://scripts/vehicle_road_audio.gd")','''const RoadAudio=preload("res://scripts/vehicle_road_audio.gd")
const VehicleDamage=preload("res://scripts/vehicle_damage.gd")
const SuspensionVisual=preload("res://scripts/vehicle_suspension_visual.gd")
const InspectionCamera=preload("res://scripts/vehicle_inspection_camera.gd")''')
sub('var shell_model:Node3D','''var shell_model:Node3D
var damage_model:Node
var suspension:Node3D
var inspection:Node''')
sub('\t_make_car()\n\tif DisplayServer.get_name()!="headless":','''	_make_car()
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
	if DisplayServer.get_name()!="headless":''')
sub('\tif road_audio!=null:road_audio.reset()','''	if panels!=null:panels.close_all(true)
	if damage_model!=null:damage_model.reset()
	if inspection!=null:inspection.reset(self)
	if road_audio!=null:road_audio.reset()''')
sub('\t\treset_pending=false\n\n\nfunc _legacy_control_test','''		reset_pending=false
	elif damage_model!=null:
		damage_model.capture_contacts(state)


func _on_collision_damage(zone:String,severity:float,impulse_ns:float)->void:
	var names:Dictionary={"front":"передняя часть","rear":"задняя часть","left":"левый бок","right":"правый бок","roof":"крыша"}
	if severity>=0.18:tell("Повреждение: "+str(names.get(zone,zone))+" • %.1f кН·с"%(impulse_ns/1000.0))

func _legacy_control_test''')
sub('\tvar watched: Array[int]=[KEY_KP_4','''	if event.pressed and not event.echo and event.shift_pressed and code>=KEY_0 and code<=KEY_8:
		get_viewport().set_input_as_handled()
		_mechanics_shortcut(code)
		return
	var watched: Array[int]=[KEY_KP_4''')
sub('func adjust_driver_eye(delta:Vector3) -> void:', '''func _mechanics_shortcut(code:int)->void:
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

func adjust_driver_eye(delta:Vector3) -> void:''')
sub('\tcamera_external=external\n\tcamera_inside.current','''	camera_external=external
	if not external and inspection!=null:inspection.reset(self)
	camera_inside.current''')
sub('func update_orbit() -> void:\n\tif not camera_external: return','''func update_orbit() -> void:
	if not camera_external: return
	if inspection!=null and inspection.update_view(self):return''')
sub('\t\torbit_yaw=fposmod', '\t\torbit_yaw=fposmod') if False else None
sub('\t\t\torbit_yaw=fposmod(orbit_yaw-event.relative.x*0.0038+PI,TAU)-PI','''			if inspection!=null:inspection.index=-1
			orbit_yaw=fposmod(orbit_yaw-event.relative.x*0.0038+PI,TAU)-PI''')
sub('\t_update_accessories(dt)\n\tif cabin_audio!=null:', '''	_update_accessories(dt)
	if panels!=null:
		if speed_kmh()>2.0 or not handbrake:panels.close_all()
		panels.update(dt)
	if suspension!=null:suspension.update_visuals()
	if cabin_audio!=null:''')
sub('\tfor node in brake_lights: node.visible=brake_pressure>0.10','''	for node in brake_lights: node.visible=brake_pressure>0.10
	# Collision damage persists when electrical controls are toggled.
	for group in [front_position,front_low,front_high,rear_position,reverse_lights,brake_lights,blink_parts]:
		for node in group:
			if bool(node.get_meta("collision_broken",false)):node.visible=false
	for i in range(lamps.size()):
		if light_mode==2 and i<front_low.size() and bool(front_low[i].get_meta("collision_broken",false)):lamps[i].visible=false
		if light_mode==3 and i<front_high.size() and bool(front_high[i].get_meta("collision_broken",false)):lamps[i].visible=false''')
sub('\tvar first_cabin_child:=shell.get_child_count()','''	var first_cabin_child:=shell.get_child_count()
	shell.set_meta("damage_exterior_count",first_cabin_child)''')
p.write_text(s,encoding="utf-8")
p=Path("scripts/main.gd")
s=p.read_text(encoding="utf-8")
sub('\tif "--hires-test" in OS.get_cmdline_user_args():','''	if "--mechanics-test" in OS.get_cmdline_user_args():
		var mechanics_test:=preload("res://scripts/mechanics_regression.gd").new()
		add_child(mechanics_test)
		mechanics_test.run.call_deferred(car)
	if "--hires-test" in OS.get_cmdline_user_args():''')
sub('label("DRIVELAB 1.0 FINAL",','label("DRIVELAB 1.1 MECHANICS",')
sub('help_panel=panel(Vector2(1060,100),Vector2(535,510),base)','help_panel=panel(Vector2(1060,100),Vector2(535,575),base)')
sub('diagnostic_panel=panel(Vector2(1115,105),Vector2(466,244),base)','diagnostic_panel=panel(Vector2(1115,105),Vector2(466,285),base)')
sub('\tclutch_bar.value=car.clutch','''		if car.damage_model!=null:
			var ds:Dictionary=car.damage_model.status()
			diagnostic_text.text+="\\nКузов: %d ударов · смятие до %.0f мм"%[int(ds.get("impact_count",0)),1000.0*float(ds.get("peak_displacement_m",0))]
	clutch_bar.value=car.clutch''')
sub('\tif car.binding_stage>0 or (car.hint_timeout>0','''		help_text.text+="\\nShift+1/2 — капот/багажник; Shift+3–6 — двери\\nShift+0 — закрыть всё; Shift+7 — осмотр; Shift+8 — кузов"
	if car.binding_stage>0 or (car.hint_timeout>0''')
p.write_text(s,encoding="utf-8")
print("Mechanics integrated")
