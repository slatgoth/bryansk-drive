extends SceneTree

var scene:Node3D
var car
var shot_cam:Camera3D
var folder:String
var tag:String="before"
var fps:Array[float]=[]

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--tag="): tag=arg.trim_prefix("--tag=")
	_run.call_deferred()

func _run() -> void:
	folder="res://tests/audit/"+tag
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	scene=load("res://main.tscn").instantiate()
	root.add_child(scene)
	await create_timer(0.7).timeout
	car=scene.car
	scene.hud_root.visible=false
	car.control_override=true
	car.brake_cmd=1.0
	car.handbrake=true
	car.set_external_camera(false,false)
	shot_cam=Camera3D.new()
	scene.add_child(shot_cam)
	shot_cam.near=0.025
	shot_cam.fov=52
	shot_cam.current=true
	await create_timer(0.4).timeout
	if "--quick-pedals" in OS.get_cmdline_user_args():
		await shot("24_pedals",Vector3(-0.38,0.27,-0.05),Vector3(-0.38,0.075,-0.49),67)
		car.set_external_camera(false,false)
		scene.hud_root.visible=true
		await snap("37_hud_driver")
		car.set_external_camera(true,false)
		car.orbit_yaw=2.2
		await create_timer(0.2).timeout
		await snap("38_hud_orbit")
		quit()
		return
	await shot("01_front",Vector3(0,0.65,-6.8),Vector3(0,0.24,0),44)
	await shot("02_rear",Vector3(0,0.72,6.8),Vector3(0,0.24,0),44)
	await shot("03_left",Vector3(-6.8,0.65,0),Vector3(0,0.24,0),44)
	await shot("04_right",Vector3(6.8,0.65,0),Vector3(0,0.24,0),44)
	await shot("05_top",Vector3(0,7.8,0.05),Vector3(0,0.18,0),44,Vector3.FORWARD)
	await shot("06_front_left",Vector3(-4.6,1.3,-5.0),Vector3(0,0.18,0),45)
	await shot("07_front_right",Vector3(4.6,1.3,-5.0),Vector3(0,0.18,0),45)
	await shot("08_rear_left",Vector3(-4.6,1.3,5.0),Vector3(0,0.18,0),45)
	await shot("09_rear_right",Vector3(4.6,1.3,5.0),Vector3(0,0.18,0),45)
	for i in range(4):
		var m:Vector3=car.wheel_mounts[i]
		var side:float=signf(m.x)
		await shot("1"+str(i)+"_wheel",m+Vector3(side*1.35,0.15,-0.18),m-Vector3.UP*0.35,42)
	await shot("14_mirror_left",Vector3(-1.9,0.56,-0.25),Vector3(-0.88,0.48,-0.66),35)
	await shot("15_mirror_right",Vector3(1.9,0.56,-0.25),Vector3(0.88,0.48,-0.66),35)
	await shot("16_lamp_left",Vector3(-1.32,0.32,-3.15),Vector3(-0.54,0.18,-2.10),36)
	await shot("17_lamp_right",Vector3(1.32,0.32,-3.15),Vector3(0.54,0.18,-2.10),36)
	await shot("18_tail_left",Vector3(-1.32,0.32,3.15),Vector3(-0.56,0.18,2.1),36)
	await shot("19_tail_right",Vector3(1.32,0.32,3.15),Vector3(0.56,0.18,2.1),36)
	car.camera_inside.current=true
	await snap("20_driver")
	shot_cam.current=true
	await shot("21_passenger",Vector3(0.38,0.65,0.12),Vector3(0.12,0.38,-0.48),80)
	await shot("22_backseat",Vector3(0,0.57,0.92),Vector3(0,0.36,-0.45),84)
	await shot("23_console",Vector3(0.12,0.52,0.32),Vector3(0.17,0.34,-0.45),50)
	await shot("24_pedals",Vector3(-0.38,0.27,-0.05),Vector3(-0.38,0.075,-0.49),67)
	car.steer_cmd=-1.0
	await create_timer(0.35).timeout
	await shot("25_steered_front_left",Vector3(-2.2,0.25,-2.2),Vector3(-0.72,-0.25,-1.23),52)
	car.camera_inside.current=true
	await snap("26_steered_cockpit")
	car.steer_cmd=1.0
	await create_timer(0.35).timeout
	shot_cam.current=true
	await shot("27_steered_front_right",Vector3(2.2,0.25,-2.2),Vector3(0.72,-0.25,-1.23),52)
	car.steer_cmd=0.0
	car.belt=true
	car.light_mode=2
	car.indicator=2
	car.wiper_mode=2
	await create_timer(0.28).timeout
	car.camera_inside.current=true
	await snap("28_day_lights_wipers")
	scene.set_night(true)
	await create_timer(0.1).timeout
	await snap("29_night_cockpit")
	shot_cam.current=true
	await shot("30_night_front",Vector3(-3.1,0.75,-4.8),Vector3(0,0.16,-1.3),49)
	await shot("31_night_rear",Vector3(2.1,0.8,4.7),Vector3(0,0.16,1.2),50)
	car.light_mode=3
	await shot("32_high_beam",Vector3(-1.2,1.1,2.7),Vector3(0,0.1,-13),65)
	car.light_mode=0
	car.indicator=0
	car.wiper_mode=0
	scene.set_night(false)
	car.brake_cmd=1.0
	car.gear=-1
	car.start_engine()
	await create_timer(0.2).timeout
	await shot("33_brake_reverse",Vector3(0,0.7,4.8),Vector3(0,0.15,1.9),43)
	car.set_external_camera(true,false)
	car.orbit_yaw=2.2
	await create_timer(0.08).timeout
	await snap("34_actual_orbit")
	car.set_external_camera(false,false)
	car.reset_at(Vector3(1.7,0.67,25))
	car.control_override=true
	car.steer_cmd=0.0
	car.brake_cmd=0.0
	car.throttle_cmd=0.0
	car.clutch_cmd=1.0
	await create_timer(0.65).timeout
	car.start_engine()
	car.gear=1
	car.omega=1500.0*TAU/60.0
	car.handbrake=false
	car.throttle_cmd=0.8
	car.clutch_cmd=0.47
	await create_timer(0.65).timeout
	car.clutch_cmd=0.0
	car.throttle_cmd=1.0
	car.set_external_camera(true,false)
	var exterior_fps:Array[float]=[]
	var exterior_calls:Array[float]=[]
	for t in range(8):
		await create_timer(0.2).timeout
		exterior_fps.append(float(Engine.get_frames_per_second()))
		exterior_calls.append(float(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
	var moving_speed:float=car.speed_kmh()
	await snap("35_rolling_wheels")
	car.set_external_camera(false,false)
	var cabin_fps:Array[float]=[]
	var cabin_calls:Array[float]=[]
	for t in range(6):
		await create_timer(0.15).timeout
		cabin_fps.append(float(Engine.get_frames_per_second()))
		cabin_calls.append(float(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
	await snap("36_rolling_cockpit")
	print("AUDIT "+tag+" exterior_fps="+str(exterior_fps)+" cabin_fps="+str(cabin_fps)+" exterior_calls="+str(exterior_calls)+" cabin_calls="+str(cabin_calls)+" speed="+str(moving_speed)+" size="+str(root.get_texture().get_size()))
	# Normal in-game HUD view, comparable with archived 0.7 visual test.
	car.reset_at(Vector3(1.7,0.64,24))
	car.control_override=false
	car.set_external_camera(false,false)
	scene.hud_root.visible=true
	await create_timer(0.65).timeout
	print("AUDIT reset HUD position="+str(car.global_position)+" speed="+str(car.speed_kmh()))
	await snap("37_hud_driver")
	car.set_external_camera(true,false)
	car.orbit_yaw=2.2
	await create_timer(0.2).timeout
	await snap("38_hud_orbit")
	quit()

func shot(name:String,p:Vector3,target:Vector3,fov:float,up:Vector3=Vector3.UP)->void:
	shot_cam.current=true
	shot_cam.fov=fov
	shot_cam.global_position=car.to_global(p)
	shot_cam.look_at(car.to_global(target),up)
	await snap(name)

func snap(name:String)->void:
	await process_frame
	await RenderingServer.frame_post_draw
	await process_frame
	await RenderingServer.frame_post_draw
	var im:=root.get_texture().get_image()
	var result:=im.save_png(folder+"/"+name+".png")
	if result!=OK: push_error("Could not save "+name+" "+str(result))
