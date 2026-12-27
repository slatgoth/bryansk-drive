extends SceneTree
# Integrated renderer QA at 1080p. Source scene, actual car + map + HUD.
var root_scene:Node3D
var out_dir:="res://tests/release10"
func _initialize()->void:
	call_deferred("_run")
func shot(name:String,frames:=24)->void:
	for i in range(frames):await process_frame
	await RenderingServer.frame_post_draw
	var im:=root.get_texture().get_image()
	im.save_png(out_dir+"/"+name+".png")
	print("RENDER "+name+" fps="+str(Engine.get_frames_per_second())+" draws="+str(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)))
func _run()->void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))
	root_scene=load("res://main.tscn").instantiate()
	root.add_child(root_scene)
	current_scene=root_scene
	await create_timer(0.7).timeout
	root_scene._start_pad(0,false)
	await create_timer(0.6).timeout
	await shot("01-cockpit-hill-approach",30)
	root_scene.car.reset_at(Vector3(-19,1.30,-16.0))
	await create_timer(0.7).timeout
	await shot("02-hill",30)
	root_scene._enter_city(false)
	await create_timer(1.7).timeout
	await shot("03-city-spawn-cockpit",100)
	root_scene.car.set_external_camera(true,false)
	await create_timer(0.8).timeout
	await shot("04-city-spawn-exterior",50)
	var ev:Dictionary={}
	for e in root_scene.city.events:
		if e.kind=="traffic_signals":
			ev=e;break
	var ep:Vector2=ev.p
	var hd:Vector2=ev.heading
	var pos:Vector2=ep-hd*18.0+Vector2(-hd.y,hd.x)*1.6
	root_scene.car.reset_at(root_scene.city.to_global(Vector3(pos.x,0.67,pos.y)),atan2(-hd.x,-hd.y))
	root_scene.car.set_external_camera(false,false)
	await create_timer(0.8).timeout
	await shot("05-city-intersection",60)
	root_scene._toggle_pdd()
	await shot("06-pdd-browser",30)
	root_scene._pdd_closed()
	if root_scene.pdd_browser!=null:root_scene.pdd_browser.close()
	root_scene._start_exam()
	await create_timer(0.7).timeout
	await shot("07-exam",30)
	root_scene.change_mode(1)
	root_scene._show_exam_sheet()
	await shot("08-exam-sheet",30)
	quit(0)

