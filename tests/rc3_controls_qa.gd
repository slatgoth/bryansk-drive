extends SceneTree
# Top-row 9 selects sensitivity, but the live exam keeps its starting profile.
func _initialize()->void:
	call_deferred("_run")
func press(scene:Node,code:int)->void:
	var e:=InputEventKey.new()
	e.physical_keycode=code
	e.keycode=code
	e.pressed=true
	scene._unhandled_key_input(e)
func _run()->void:
	var scene=load("res://main.tscn").instantiate()
	root.add_child(scene)
	await physics_frame
	var car=scene.car
	car.set_gas_profile("soft")
	var ok:bool=car.gas_profile=="soft"
	press(scene,KEY_9)
	ok=ok and car.gas_profile=="normal"
	press(scene,KEY_9)
	ok=ok and car.gas_profile=="quick"
	press(scene,KEY_9)
	ok=ok and car.gas_profile=="soft"
	scene._start_exam()
	press(scene,KEY_9)
	ok=ok and car.gas_profile=="soft"
	print("RC3 CONTROL: three gas profiles and no in-exam change: ",ok)
	quit(0 if ok else 1)
