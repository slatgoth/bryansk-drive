extends SceneTree
# Independent RC6 actual renderer audit. Timing sampled from completed process frames.
var scene:Node3D
var car
var out:String=""
var profile:String=""
var data:Dictionary={}
var failed:=false
func _initialize()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):out=arg.trim_prefix("--out=")
		if arg.begins_with("--profile="):profile=arg.trim_prefix("--profile=")
	_run.call_deferred()
func _run()->void:
	if out.is_empty():out=ProjectSettings.globalize_path("res://tests/gi/current")
	DirAccess.make_dir_recursive_absolute(out)
	scene=load("res://main.tscn").instantiate()
	root.add_child(scene)
	await create_timer(0.7).timeout
	car=scene.car
	scene.hud_root.visible=false
	scene._start_pad(0,false)
	await create_timer(1.0).timeout
	if not profile.is_empty():
		apply_profile()
	car.control_override=true
	car.brake_cmd=1.0
	car.handbrake=true
	car.set_external_camera(false,false)
	await create_timer(2.0).timeout
	await shot("01-pad-day-cabin")
	await benchmark("pad-static-cabin",2.5)
	car.set_external_camera(true,false)
	await shot("02-pad-day-exterior")
	await benchmark("pad-static-exterior",2.5)
	await drive("pad-moving-exterior")
	scene.set_night(true)
	car.light_mode=2
	car.set_external_camera(false,false)
	await shot("03-pad-night-cabin")
	await benchmark("pad-night-cabin",2.5)
	scene.set_night(false)
	scene._enter_city(false)
	await create_timer(2.3).timeout
	car.control_override=true
	car.brake_cmd=1.0
	car.handbrake=true
	car.light_mode=0
	car.set_external_camera(false,false)
	await shot("04-city-day-cabin")
	await benchmark("city-static-cabin",2.5)
	await drive("city-moving-cabin")
	await shot("05-city-moving-cabin")
	car.set_external_camera(true,false)
	car.set_surface_mode("wet")
	preload("res://scripts/world_materials.gd").set_surface_appearance("wet")
	await create_timer(1.0).timeout
	await shot("06-city-wet-exterior")
	await benchmark("city-wet-exterior",2.5)
	scene.set_night(true)
	car.light_mode=2
	car.set_external_camera(false,false)
	await shot("07-city-night-cabin")
	await benchmark("city-night-cabin",2.5)
	data["renderer"]=RenderingServer.get_current_rendering_method()
	data["adapter"]=RenderingServer.get_video_adapter_name()
	data["resolution"]=str(root.get_texture().get_size())
	data["profile_arg"]=profile
	var f:=FileAccess.open(out.path_join("gi_metrics.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify(data,"  "))
	print("GI AUDIT ",out," complete")
	quit(1 if failed else 0)
func apply_profile()->void:
	# Adapter set on integration. Baseline has no such profile API.
	if scene.has_method("set_graphics_profile"):
		scene.call("set_graphics_profile",profile)
	else:
		push_warning("No profile API; using scene default")
func drive(label:String)->void:
	car.control_override=true
	car.brake_cmd=0.0
	car.handbrake=false
	car.clutch_cmd=1.0
	car.gear=0
	car.start_engine()
	# Same initial flywheel speed and engagement as existing drivetrain regression;
	# moving speed is produced by actual physics, not position/velocity injection.
	car.omega=1500.0*TAU/60.0
	car.gear=1
	car.throttle_cmd=0.8
	car.clutch_cmd=0.47
	await create_timer(0.65).timeout
	car.clutch_cmd=0.0
	car.throttle_cmd=0.65
	await create_timer(0.8).timeout
	await benchmark(label,2.4)
	car.throttle_cmd=0.0
	car.clutch_cmd=1.0
	car.brake_cmd=1.0
	await create_timer(1.2).timeout
	car.handbrake=true
func shot(name:String)->void:
	await create_timer(0.9).timeout
	await RenderingServer.frame_post_draw
	var im:=root.get_texture().get_image()
	if im.save_png(out.path_join(name+".png"))!=OK:failed=true
func benchmark(label:String,seconds:float)->void:
	var start:int=Time.get_ticks_usec()
	var prev:int=start
	var elapsed:float=0.0
	var frame_ms:Array=[]
	var p:Vector3=car.global_position
	var max_speed:float=0.0
	var calls:Array=[]
	while elapsed<seconds:
		await process_frame
		var now:int=Time.get_ticks_usec()
		var dt_ms:float=float(now-prev)/1000.0
		if dt_ms>0.0:frame_ms.append(dt_ms)
		elapsed=float(now-start)/1000000.0
		prev=now
		max_speed=maxf(max_speed,car.speed_kmh())
		if frame_ms.size()%20==0:calls.append(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	frame_ms.sort()
	var n:int=frame_ms.size()
	var env:Environment=scene.ambient_env
	var mir:Array=[]
	for vp in car.mirror_views:
		mir.append({"size":str(vp.size),"update_mode":vp.render_target_update_mode,"own_world":vp.own_world_3d})
	var sky:Material=env.sky.sky_material
	data[label]={"frames":n,"avg_fps":float(n)/elapsed,"median_ms":frame_ms[n/2],"p95_ms":frame_ms[mini(n-1,int(n*.95))],"p99_ms":frame_ms[mini(n-1,int(n*.99))],"max_ms":frame_ms[n-1],"elapsed":elapsed,"speed_kmh":max_speed,"displacement_m":p.distance_to(car.global_position),"texture_bytes":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED),"video_bytes":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED),"draw_calls":calls,"sdfgi":env.sdfgi_enabled,"sdfgi_cascades":env.sdfgi_cascades,"sdfgi_min_cell":env.sdfgi_min_cell_size,"ssr":env.ssr_enabled,"ssr_steps":env.ssr_max_steps,"ssao":env.ssao_enabled,"ssil":env.ssil_enabled,"sky":sky.get_class(),"sun_energy":scene.sun_node.light_energy,"sun_color":str(scene.sun_node.light_color),"mirrors":mir,"headlights_visible":count_lights()}
	print(label," fps=",data[label].avg_fps," p95=",data[label].p95_ms," p99=",data[label].p99_ms," speed=",max_speed," SDFGI=",env.sdfgi_enabled," SSR=",env.ssr_enabled)
func count_lights()->int:
	var count:=0
	for n in car.find_children("*","SpotLight3D",true,false):
		if n.is_visible_in_tree():count+=1
	return count
