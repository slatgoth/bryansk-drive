extends SceneTree

func _initialize()->void:
	_run.call_deferred()

func _run()->void:
	var tag:String="before"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--tag="):tag=arg.trim_prefix("--tag=")
	var folder:="res://tests/pad_course/"+tag
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	var scene=load("res://main.tscn").instantiate()
	root.add_child(scene)
	await create_timer(0.65).timeout
	var cam:=Camera3D.new()
	scene.add_child(cam)
	cam.fov=52
	cam.current=true
	var shots:Array=[["01-overview",Vector3(0,125,1),Vector3(0,0,0),Vector3.FORWARD],["02-hill",Vector3(-19,4.5,4),Vector3(-19,.3,-24),Vector3.UP],["03-turn",Vector3(-12,3.8,-42.5),Vector3(7,.5,-44),Vector3.UP],["04-parking90",Vector3(24.5,4.8,-1.7),Vector3(18.75,0.2,-9.5),Vector3.UP],["05-parallel",Vector3(28,4.0,23),Vector3(25.25,0.3,14),Vector3.UP],["06-exit",Vector3(28,2.1,34),Vector3(28,0.2,47),Vector3.UP]]
	for shot in shots:
		cam.global_position=shot[1]
		cam.look_at(shot[2],shot[3])
		for i in range(5):await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(folder+"/"+str(shot[0])+".png")
	var positions:Array=[Vector3(-19,0.67,1),Vector3(-19,1.40,-16),Vector3(-10,0.67,-42.5),Vector3(24.5,0.67,-3.9),Vector3(28,0.67,21.5),Vector3(28,0.67,38)]
	var headings:Array=[0.0,0.0,-PI/2,-PI/2,PI,PI]
	for i in range(positions.size()):
		scene.car.reset_at(positions[i],headings[i])
		scene.car.set_external_camera(false,false)
		scene.car.control_override=true
		scene.car.brake_cmd=1.0
		scene.car.handbrake=true
		await create_timer(0.65).timeout
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(folder+"/cockpit_"+str(i)+".png")
	var ref:Node3D=scene.get_node_or_null("TrainingReference")
	if ref!=null:
		assert(not ref.visible)
		ref.visible=true
		scene.car.reset_at(Vector3(24.5,.67,-3.9),-PI/2)
		scene.car.control_override=true
		scene.car.brake_cmd=1.0
		scene.car.camera_inside.rotation.y=1.10
		await create_timer(.65).timeout
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(folder+"/cockpit_training_reference.png")
		ref.visible=false
		assert(not ref.visible)
	print("PAD COURSE VISUAL "+tag+" rendered geometry and cabin views")
	quit()
