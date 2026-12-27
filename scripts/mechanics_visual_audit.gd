extends SceneTree
## Actual Forward+ render audit for 1.1; not part of player-facing runtime.
var scene:Node3D
var car
var camera:Camera3D
var folder:String
var failures:=0
var metrics:Dictionary={}
func _initialize()->void:
	folder=ProjectSettings.globalize_path("res://tests/mechanics_visual")
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):folder=a.trim_prefix("--out=")
	_run.call_deferred()

func _run()->void:
	DirAccess.make_dir_recursive_absolute(folder)
	scene=load("res://main.tscn").instantiate()
	root.add_child(scene)
	await create_timer(.8).timeout
	car=scene.car
	scene.set_graphics_profile("high",false)
	scene.hud_root.visible=false
	preload("res://scripts/audio_mix.gd").set_volume(0.0,false)
	car.control_override=true
	car.brake_cmd=1.0
	car.handbrake=true
	car.set_external_camera(true,false)
	await create_timer(.7).timeout
	camera=Camera3D.new()
	camera.near=.025
	scene.add_child(camera)
	await shot("01_closed_front",Vector3(-3.9,1.35,-4.5),Vector3(0,.22,0),46)
	await shot("02_closed_side",Vector3(-5.3,.73,.02),Vector3(0,.25,0),46)
	await shot("03_closed_rear",Vector3(-3.9,1.2,4.7),Vector3(0,.20,0),46)
	car.panels.set_open("hood",true)
	await create_timer(.9).timeout
	await shot("04_hood_open",Vector3(-1.5,1.44,-2.62),Vector3(0,.24,-1.45),52)
	await shot("05_engine_bay",Vector3(.18,1.45,-2.43),Vector3(0,.18,-1.48),51)
	car.panels.set_open("trunk",true)
	await create_timer(.9).timeout
	await shot("06_trunk_open",Vector3(-1.10,1.36,2.77),Vector3(0,.19,1.53),55)
	for id in ["front_left","rear_left","front_right","rear_right"]:car.panels.set_open(id,true)
	await create_timer(.9).timeout
	await shot("07_doors_left",Vector3(-4.3,1.12,-1.05),Vector3(-.2,.3,.1),50)
	await shot("08_doors_right",Vector3(4.3,1.4,1.12),Vector3(.2,.3,0),50)
	await shot("09_all_open",Vector3(-4.4,2.25,-4.9),Vector3(0,.20,0),53)
	car.panels.close_all(true)
	car.inspection.toggle_cutaway(car)
	car.steer_cmd=-.82
	await create_timer(.5).timeout
	await shot("10_suspension_front",Vector3(-1.95,.58,-2.18),Vector3(-.4,-.14,-1.2),42)
	await shot("11_suspension_rear",Vector3(-1.85,.78,2.05),Vector3(-.3,-.17,1.23),42)
	await shot("12_suspension_overview",Vector3(-3,1.5,-3.7),Vector3(0,-.17,0),54)
	car.inspection.toggle_cutaway(car)
	car.steer_cmd=0.0
	await create_timer(.4).timeout
	car.damage_model.hit(Vector3(-.36,.2,-2.04),Vector3.BACK,8500.0)
	car.damage_model.hit(Vector3(-.82,.20,-.26),Vector3.RIGHT,4600.0)
	await create_timer(.65).timeout
	await shot("13_damage_front",Vector3(-3.9,1.35,-4.5),Vector3(0,.22,0),46)
	await shot("14_damage_side",Vector3(-4.2,.82,-.6),Vector3(0,.22,0),46)
	car.damage_model.hit(Vector3(.30,.20,2.04),Vector3.FORWARD,6800.0)
	await create_timer(.5).timeout
	await shot("15_damage_rear",Vector3(3.9,1.2,4.7),Vector3(0,.20,0),46)
	metrics["damage"]=car.damage_model.status()
	metrics["suspension"]=car.suspension.status()
	var start:=Time.get_ticks_usec()
	var samples:=0
	var last:=start
	var frames:Array[float]=[]
	while Time.get_ticks_usec()-start<1800000:
		await process_frame
		var now:=Time.get_ticks_usec()
		frames.append(float(now-last)*.001)
		last=now
		samples+=1
	frames.sort()
	metrics["fps"]=samples/maxf(.001,float(last-start)*.000001)
	metrics["p95_frame_ms"]=frames[clampi(ceili(float(frames.size())*.95)-1,0,frames.size()-1)]
	car.damage_model.reset()
	await shot("16_restored",Vector3(-3.9,1.35,-4.5),Vector3(0,.22,0),46)
	metrics["restored"]=car.damage_model.status()
	metrics["renderer"]=RenderingServer.get_current_rendering_method()
	metrics["adapter"]=RenderingServer.get_video_adapter_name()
	var f:=FileAccess.open(folder.path_join("metrics.json"),FileAccess.WRITE)
	if f!=null:f.store_string(JSON.stringify(metrics,"  "))
	print("MECHANICS VISUAL AUDIT: failures=",failures," FPS=",metrics.fps)
	quit(1 if failures>0 else 0)

func shot(label:String,pos:Vector3,target:Vector3,fov:float)->void:
	camera.current=true
	camera.fov=fov
	camera.global_position=car.to_global(pos)
	camera.look_at(car.to_global(target),Vector3.UP)
	await create_timer(.45).timeout
	await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image()
	if image==null or image.save_png(folder.path_join(label+".png"))!=OK:
		failures+=1
	print("CAPTURE ",label)
