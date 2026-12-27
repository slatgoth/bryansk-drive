extends SceneTree
# Integrated RC2 controls and training-only reference check.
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
	var ok:bool=true
	ok=ok and car.surface_mode=="dry"
	press(scene,KEY_8)
	ok=ok and car.surface_mode=="wet"
	press(scene,KEY_8)
	ok=ok and car.surface_mode=="snow"
	press(scene,KEY_8)
	ok=ok and car.surface_mode=="ice"
	press(scene,KEY_8)
	ok=ok and car.surface_mode=="dry"
	scene._start_pad(2,false)
	var cue:Node3D=scene.get_node("TrainingReference")
	ok=ok and cue.visible
	scene._start_exam()
	ok=ok and not cue.visible
	press(scene,KEY_8)
	ok=ok and car.surface_mode=="dry"
	print("RC2 CONTROLS surface_cycle, training_reference_only, lock_in_exam: ",ok)
	quit(0 if ok else 1)
