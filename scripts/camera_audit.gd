extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var tag: String="before"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--tag="): tag=arg.trim_prefix("--tag=")
	var folder: String="res://tests/camera_audit/"+tag
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	var scene=load("res://main.tscn").instantiate()
	root.add_child(scene)
	await create_timer(0.7).timeout
	var car=scene.car
	car.set_external_camera(false,false)
	car.control_override=true
	car.brake_cmd=1.0
	car.handbrake=true
	var points=[Vector3(1.7,0.64,24),Vector3(-19,0.67,-4),Vector3(-19,0.89,-11),Vector3(-19,1.4,-16),Vector3(-19,1.96,-21)]
	for i in range(points.size()):
		car.reset_at(points[i])
		car.control_override=true
		car.brake_cmd=1.0
		car.handbrake=true
		await create_timer(0.7).timeout
		await RenderingServer.frame_post_draw
		var image:=root.get_texture().get_image()
		image.save_png(folder+"/"+str(i)+".png")
		print("CAMERA shot "+str(i)+" eye="+str(car.camera_inside.global_position)+" car="+str(car.global_position)+" pitch="+str(car.rotation.x)+" fov="+str(car.camera_inside.fov))
	quit()
