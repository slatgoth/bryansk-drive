extends Node
## Export-callable, independent regression exercising mechanics API and actual
## Godot contact impulses. Test-only fixture, no production physics modifications.
var fails:int=0
var checks:int=0
var car
const ORIGIN:=Vector3(1050,0.67,1050)
const IDS:=["hood","trunk","front_left","front_right","rear_left","rear_right"]
func check(ok:bool,label:String)->void:
	checks+=1
	print(("PASS " if ok else "FAIL ")+label)
	if not ok:fails+=1
func frames(n:int)->void:
	for i in range(n):await get_tree().physics_frame
func shape_box(p:Vector3,size:Vector3)->StaticBody3D:
	var b:=StaticBody3D.new()
	b.collision_layer=1;b.collision_mask=1
	var cs:=CollisionShape3D.new()
	var bs:=BoxShape3D.new();bs.size=size
	cs.shape=bs
	b.add_child(cs)
	car.get_parent().add_child(b)
	b.global_position=p
	return b
func set_velocity(v:Vector3)->void:
	car.linear_velocity=v
	PhysicsServer3D.body_set_state(car.get_rid(),PhysicsServer3D.BODY_STATE_LINEAR_VELOCITY,v)
func parked()->void:
	car.reset_at(ORIGIN,0.0)
	car.control_override=true
	car.throttle_cmd=0.0;car.brake_cmd=1.0;car.clutch_cmd=1.0;car.steer_cmd=0.0
	car.handbrake=true
	await frames(120)
func damage_value(status:Dictionary,zone:String)->float:
	return float(status.get("zones",{}).get(zone,0.0))
func damage_count()->int:return int(car.damage_model.status().get("impact_count",0))
func panel_angle(status:Dictionary,id:String)->float:
	return float(status.get(id,{}).get("angle",0.0))
func step_panels()->void:
	for i in range(24):car.panels.update(.05)
func direct_damage()->void:
	# Inward normals in car coordinates, vehicle forward = -Z.
	var tests:Array=[
		["front",Vector3(0,.20,-2.05),Vector3.BACK],
		["rear",Vector3(0,.20,2.05),Vector3.FORWARD],
		["left",Vector3(-.84,.22,-.35),Vector3.RIGHT],
		["right",Vector3(.84,.22,.35),Vector3.LEFT]
	]
	car.damage_model.reset()
	car.damage_model.hit(Vector3(0,.20,-2.05),Vector3.BACK,250.0)
	check(damage_count()==0,"Sub-yield contact (250Ns) causes no damage")
	for item in tests:
		var zone:String=item[0]
		car.damage_model.reset()
		car.damage_model.hit(item[1],item[2],1800.0)
		await get_tree().process_frame
		var moderate:Dictionary=car.damage_model.status().duplicate(true)
		car.damage_model.reset()
		car.damage_model.hit(item[1],item[2],12000.0)
		await get_tree().process_frame
		var severe:Dictionary=car.damage_model.status().duplicate(true)
		var m:=damage_value(moderate,zone)
		var v:=damage_value(severe,zone)
		var p1:=float(moderate.get("peak_displacement_m",0))
		var p2:=float(severe.get("peak_displacement_m",0))
		check(m>0.0 and v>m and p1>0 and p2>p1 and p2<=.421 and int(severe.get("damaged_meshes",0))>0,"Damage %s local and impulse dependent: severity %.3f->%.3f dent %.3f->%.3fm"%[zone,m,v,p1,p2])
		var others:=0.0
		for z in severe.get("zones",{}):
			if z!=zone:others+=damage_value(severe,str(z))
		check(others<v,"Impact primarily affects "+zone)
		var changed:bool=false
		for candidate in car.damage_model.original_meshes:
			if is_instance_valid(candidate) and candidate.mesh!=car.damage_model.original_meshes[candidate]:
				var before:PackedVector3Array=car.damage_model.original_meshes[candidate].surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
				var after:PackedVector3Array=candidate.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
				if before.size()==after.size() and before!=after:changed=true;break
		check(changed,"Impact rebuilt real mesh vertices "+zone)
		car.damage_model.reset()
		var restored:Dictionary=car.damage_model.status()
		check(int(restored.get("impact_count",-1))==0 and int(restored.get("damaged_meshes",-1))==0 and float(restored.get("peak_displacement_m",-1))<.001,"Damage reset restores "+zone)
	car.damage_model.reset()
	for i in range(3):car.damage_model.hit(Vector3(0,.20,-2.05),Vector3.BACK,20000.0)
	var repeat:Dictionary=car.damage_model.status()
	check(damage_count()==3 and float(repeat.peak_displacement_m)<=.421 and damage_value(repeat,"front")<=1.0,"Repeated severe impacts accumulate with bounded dent")
	car.damage_model.reset()
func panels_test()->void:
	for id in IDS:
		var skin:MeshInstance3D=car.panels.skin_meshes.get(id)
		check(skin!=null and skin.mesh!=null and skin.mesh.get_faces().size()>12,"Panel has actual movable outer skin "+id)
		if skin==null or skin.mesh==null:continue
		var point:Vector3=skin.mesh.get_aabb().get_center()
		var before:Vector3=car.to_local(skin.to_global(point))
		car.panels.set_open(id,true)
		step_panels()
		var now:Dictionary=car.panels.status()
		var p:Node3D=car.panels.panel_pivots[id]
		var open_angle:=absf(panel_angle(now,id))
		check(open_angle>.20 and p.rotation.length()>.20 and p.global_transform.is_finite(),"Panel opens with finite hinge transform "+id+" angle="+str(open_angle))
		var opened:Vector3=car.to_local(skin.to_global(point))
		var correct_direction:bool=opened.y>before.y+.12 if id in ["hood","trunk"] else absf(opened.x)>absf(before.x)+.12
		check(correct_direction,"Actual outer skin opens outward/up, not through body "+id)
		car.panels.set_open(id,false)
		step_panels()
		now=car.panels.status()
		check(absf(panel_angle(now,id))<.02 and p.rotation.length()<.02 and car.to_local(skin.to_global(point)).distance_to(before)<.004,"Panel closes back to original hinge and skin position "+id)
	# Opening while moving must not be possible, while closing remains safe.
	set_velocity(Vector3(0,0,-6.0))
	car.panels.set_open("hood",true)
	step_panels()
	check(absf(panel_angle(car.panels.status(),"hood"))<.02,"Panel opening blocked at 21.6 km/h")
	set_velocity(Vector3.ZERO)
	await frames(2)
func input_key(code:int,pressed:bool,shifted:=false)->void:
	var event:=InputEventKey.new()
	event.physical_keycode=code
	event.keycode=code
	event.pressed=pressed
	event.shift_pressed=shifted
	Input.parse_input_event(event)
	Input.flush_buffered_events()
func input_chord(code:int)->void:
	input_key(KEY_SHIFT,true,true)
	input_key(code,true,true)
	input_key(code,false,true)
	input_key(KEY_SHIFT,false,false)
	await get_tree().process_frame
func keyboard_mechanics()->void:
	await parked()
	var scene=car.get_parent()
	var old_mode:int=scene.mode
	var old_gear:int=car.gear
	var old_surface:String=car.surface_mode
	var old_profile:String=scene.graphics_profile
	var old_city:bool=scene.city_active
	var old_position:Vector3=car.global_position
	await input_chord(KEY_1)
	step_panels()
	check(absf(panel_angle(car.panels.status(),"hood"))>.5,"Shift+1 actual input opens hood")
	await input_chord(KEY_2)
	step_panels()
	check(absf(panel_angle(car.panels.status(),"trunk"))>.5,"Shift+2 actual input opens trunk")
	await input_chord(KEY_3)
	step_panels()
	check(absf(panel_angle(car.panels.status(),"front_left"))>.5,"Shift+3 actual input opens front-left door")
	await input_chord(KEY_0)
	step_panels()
	var all_closed:=true
	for id in IDS:
		all_closed=all_closed and absf(panel_angle(car.panels.status(),id))<.02
	check(all_closed,"Shift+0 closes all hinges through real keyboard path")
	await input_chord(KEY_7)
	await frames(3)
	check(car.inspection.index==0 and car.camera_external and car.camera_outside.current and car.camera_outside.global_transform.is_finite(),"Shift+7 selects first physical inspection camera")
	await input_chord(KEY_8)
	await frames(3)
	check(car.inspection.cutaway and not car.shell_model.visible and car.camera_external,"Shift+8 inspection cutaway hides body shell")
	input_key(KEY_F,true)
	input_key(KEY_F,false)
	await frames(3)
	check(not car.inspection.cutaway and car.inspection.index==-1 and car.shell_model.visible and car.steering_wheel.visible and car.camera_inside.current and not car.camera_external,"F restores body visibility and cabin camera")
	check(scene.mode==old_mode and scene.graphics_profile==old_profile and car.surface_mode==old_surface and car.gear==old_gear and scene.city_active==old_city and car.global_position.distance_to(old_position)<.5,"Shift chord/release does not change mode, gear, graphics, road or teleport")
func suspension_test()->void:
	await parked()
	car.suspension.update_visuals()
	var initial:Dictionary=car.suspension.status()
	check(bool(initial.get("initialized",false)) and initial.get("corners",[]).size()==4 and float(initial.get("rear_beam_length",0))>.9,"Four suspension mechanisms and rear beam initialized")
	# Fixture geometry drives actual ray contact, no wheel or spring force injection.
	var wheel:Vector3=car.wheel_mounts[0]
	var bump:=shape_box(Vector3(ORIGIN.x+wheel.x,.065,ORIGIN.z+wheel.z),Vector3(.44,.13,.62))
	await parked()
	car.suspension.update_visuals()
	var raised:Dictionary=car.suspension.status()
	var travel0:=float(initial.corners[0].travel)
	var travel1:=float(raised.corners[0].travel)
	var shock0:=float(initial.corners[0].shock_length)
	var shock1:=float(raised.corners[0].shock_length)
	check(travel1<travel0-.015 and shock1<shock0-.006,"Physical bump compresses left front travel %.3f->%.3fm shock %.3f->%.3fm"%[travel0,travel1,shock0,shock1])
	for i in range(4):
		var c:Dictionary=raised.corners[i]
		var expected:float=car.wheel_mounts[i].y-car.wheel_visuals[i].position.y
		check(absf(float(c.travel)-expected)<.002 and float(c.spring_length)>0.01 and float(c.shock_length)>0.01 and (c.hub as Vector3).is_finite(),"Suspension follows actual wheel carrier corner %d"%i)
	bump.queue_free()
	await get_tree().process_frame
	await parked()
	car.steer_cmd=.8
	await frames(45)
	car.suspension.update_visuals()
	var steered:Dictionary=car.suspension.status()
	var l:=float(steered.corners[0].steer)
	var r:=float(steered.corners[1].steer)
	check(absf(l)>.15 and absf(r)>.15 and absf(l-r)>.01 and absf(float(steered.corners[2].steer))<.001 and absf(float(steered.corners[3].steer))<.001,"Real Ackermann steering moves only front suspension %.3f %.3f"%[l,r])
	car.steer_cmd=0.0
func actual_collision(zone:String,direction:Vector3,speed:float)->Dictionary:
	await parked()
	car.damage_model.reset()
	# Short gap ensures physical contact with the actual retained hull, not a fake hit call.
	var wall_offset:float=4.0 if absf(direction.z)>.5 else 2.35
	var wall_size:=Vector3(7,2.5,.35) if absf(direction.z)>.5 else Vector3(.35,2.5,7)
	var wall:=shape_box(ORIGIN+direction*wall_offset+Vector3(0,.20,0),wall_size)
	car.gear=0
	car.handbrake=false
	car.brake_cmd=0.0
	await frames(24)
	set_velocity(direction*speed)
	var max_count:=0
	var status:Dictionary={}
	for i in range(200):
		await get_tree().physics_frame
		status=car.damage_model.status().duplicate(true)
		max_count=maxi(max_count,int(status.get("impact_count",0)))
		if max_count>0:break
	await frames(18)
	status=car.damage_model.status().duplicate(true)
	check(max_count>0 and int(status.get("collision_impacts",0))>0 and damage_value(status,zone)>0 and float(status.get("peak_displacement_m",0))>0,"Real contact %s %.1fkm/h reports impulse=%.1fNs dent=%.3fm"%[zone,speed*3.6,float(status.get("last_impulse_ns",0)),float(status.get("peak_displacement_m",0))])
	wall.queue_free()
	await get_tree().process_frame
	return status
func run(vehicle)->void:
	car=vehicle
	await frames(3)
	var valid:bool=car.damage_model!=null and car.panels!=null and car.suspension!=null
	check(valid,"All 3 mechanics modules integrated")
	if not valid:get_tree().quit(1);return
	var ground:=shape_box(Vector3(ORIGIN.x,-.10,ORIGIN.z),Vector3(50,.20,50))
	await parked()
	var hull:CollisionShape3D
	for child in car.get_children():
		if child is CollisionShape3D:hull=child;break
	var shape_before:Shape3D=hull.shape
	await direct_damage()
	await panels_test()
	await keyboard_mechanics()
	await suspension_test()
	await actual_collision("front",Vector3.FORWARD,8.0)
	await actual_collision("rear",Vector3.BACK,8.0)
	await actual_collision("left",Vector3.LEFT,8.0)
	await actual_collision("right",Vector3.RIGHT,8.0)
	await parked()
	check(damage_count()==0,"Reset_at clears actual collision damage")
	check(hull.shape==shape_before and (hull.shape as BoxShape3D).size.is_equal_approx(Vector3(1.63,.61,4.12)),"Collision hull unchanged by visual deformation and panels")
	ground.queue_free()
	print("MECHANICS REGRESSION checks=",checks," failures=",fails)
	get_tree().quit(0 if fails==0 else 1)
