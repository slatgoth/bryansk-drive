extends SceneTree
## Focused regression for the calibrated cabin StandardMaterial3D instances.
func _initialize()->void:
	_run.call_deferred()

func _run()->void:
	var scene=load("res://main.tscn").instantiate()
	root.add_child(scene)
	await create_timer(.65).timeout
	var car=scene.car
	var mats:Dictionary={}
	for node in car.find_children("*","MeshInstance3D",true,false):
		var m=node.material_override
		if m is StandardMaterial3D and not str(m.resource_name).is_empty():mats[m.resource_name]=m
	var expected:Array[String]=["Cabin moulded dash","Cabin door/fascia plastic","Cabin satin-painted ABS","Cabin satin console plastic","Seat thread","Cabin black trim","Cabin steel shaft/rails","Instrument face matte ink","Seat upholstery","Cabin carpet","Rubber mats and pedal faces","Pedal grip rubber ribs","Gear lever boot vinyl","Seat fabric inserts","Seatbelt webbing","Wheel grip leather/vinyl","Woven headliner","Dial satin-painted ABS","Gauge needle backlight","Instrument display diffuser","Infotainment screen anti-glare"]
	var ok:=true
	for key in expected:
		if not mats.has(key):
			print("CABIN MATERIAL MISSING ",key)
			ok=false
			continue
		var m:StandardMaterial3D=mats[key]
		var expected_metal:float=1.0 if key=="Cabin steel shaft/rails" else 0.0
		var valid:bool=is_equal_approx(m.metallic,expected_metal)
		if m.roughness_texture!=null:valid=valid and is_equal_approx(m.roughness,1.0)
		if m.normal_enabled:valid=valid and m.normal_texture!=null and m.normal_scale<=0.35
		if key=="Cabin satin console plastic":valid=valid and m.roughness_texture==null and is_equal_approx(m.roughness,0.48)
		if key=="Gauge needle backlight":valid=valid and m.emission_enabled
		print("CABIN MATERIAL ",key," metal=",m.metallic," rough=",m.roughness," norm=",m.normal_scale," ok=",valid)
		ok=ok and valid
	car.light_mode=2
	car.indicator=2
	await create_timer(.12).timeout
	var lit:bool=true
	for m in car.gauge_backlights:lit=lit and m.emission_enabled and absf(m.emission_energy_multiplier-.75)<.02
	var display:bool=not car.dash_speed.shaded and not car.dash_rpm.shaded and not car.dash_gear.shaded
	print("CABIN PBR names=",expected.size()," illuminated=",lit," unshaded_displays=",display," RESULT=",ok and lit and display)
	quit(0 if ok and lit and display else 1)
