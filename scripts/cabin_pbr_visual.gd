extends SceneTree
## Actual rendered oblique cabin checks, same cameras by day and night.
func _initialize()->void:_run.call_deferred()
func _run()->void:
	var folder:="res://tests/pbr/cabin_angles"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	var scene=load("res://main.tscn").instantiate()
	root.add_child(scene)
	await create_timer(.65).timeout
	scene._start_pad(0,false)
	await create_timer(.65).timeout
	scene.hud_root.visible=false
	var car=scene.car
	car.control_override=true
	car.brake_cmd=1.0
	car.handbrake=true
	car.set_external_camera(false,false)
	var cam:=Camera3D.new()
	scene.add_child(cam)
	cam.near=.025
	cam.fov=55
	var angles:Array=[[Vector3(0.10,.58,.24),Vector3(.05,.35,-.58)],[Vector3(-.40,.62,.04),Vector3(-.40,.28,-.53)],[Vector3(.03,.65,.71),Vector3(.38,.15,.45)]]
	for night in [false,true]:
		scene.set_night(night)
		car.light_mode=2 if night else 0
		for i in range(angles.size()):
			cam.current=true
			cam.global_position=car.to_global(angles[i][0])
			cam.look_at(car.to_global(angles[i][1]),Vector3.UP)
			await create_timer(.4).timeout
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(folder+"/"+("night" if night else "day")+"_"+str(i)+".png")
	print("CABIN PBR OBLIQUE 6 views saved")
	quit()
