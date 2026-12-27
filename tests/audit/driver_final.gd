extends SceneTree
func _initialize()->void:call_deferred("run")
func shot(name:String)->void:
	for i:int in range(20):await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://tests/audit/driver_final_"+name+".png")
func run()->void:
	root.mode=Window.MODE_WINDOWED;root.size=Vector2i(1280,720)
	var scene=load("res://main.tscn").instantiate();root.add_child(scene);current_scene=scene
	await create_timer(0.7).timeout
	var car=scene.car
	scene._start_pad(0,false);await create_timer(0.6).timeout
	car.set_external_camera(false,false);car.control_override=true;car.brake_cmd=1.0;car.handbrake=true
	await shot("hill_approach")
	car.reset_at(Vector3(-19,1.3,-16.0));await create_timer(0.7).timeout;await shot("hill_mid")
	scene._start_pad(2,false);await create_timer(0.7).timeout;await shot("bay_forward")
	car.camera_inside.rotation.y=1.0;await shot("bay_left");car.camera_inside.rotation.y=0.0
	scene._start_pad(3,false);await create_timer(0.7).timeout;await shot("parallel_forward")
	car.camera_inside.rotation.y=-1.05;await shot("parallel_right")
	quit()
