extends SceneTree
## Actual map/vehicle reflection QA. No scene geometry added; all shots use the
## production road, car and camera. Toggle only the relevant reflection profile.
const SceneReflections=preload("res://scripts/scene_reflections.gd")
const WorldMaterials=preload("res://scripts/world_materials.gd")
var scene:Node3D
var manager:Node3D
var qa_camera:Camera3D
func _initialize()->void:call_deferred("run")
func shot(name:String,frames:=48)->void:
	for i:int in range(frames):await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://tests/audit/rc6_reflection_"+name+".png")
	print("REFLECTION_VIEW ",name," fps=",Engine.get_frames_per_second()," ",manager.status())
func frame_car(back:bool=false)->void:
	var car=scene.car
	var basis:Basis=car.global_transform.basis
	var at:Vector3=car.global_position
	# Low, oblique camera gives the existing road and car useful reflection rays.
	qa_camera.global_position=at+basis*Vector3(-3.3,0.85,4.8 if back else -4.8)
	qa_camera.look_at(at+Vector3(0,-0.10,0))
func run()->void:
	root.mode=Window.MODE_WINDOWED;root.size=Vector2i(1280,720)
	scene=load("res://main.tscn").instantiate();root.add_child(scene);current_scene=scene
	await create_timer(.8).timeout
	for child:Node in scene.get_children():
		if child.get_script()==SceneReflections:manager=child;break
	if manager==null:
		manager=SceneReflections.new();scene.add_child(manager);manager.configure(scene.ambient_env,"balanced")
	scene._start_pad(0,false)
	var car=scene.car
	car.control_override=true;car.brake_cmd=1.0;car.handbrake=true
	car.set_external_camera(true,false)
	qa_camera=Camera3D.new();scene.add_child(qa_camera);qa_camera.fov=52;qa_camera.current=true
	await create_timer(.7).timeout
	frame_car()
	WorldMaterials.set_surface_appearance("dry");manager.set_quality("off");await shot("pad_dry_off")
	WorldMaterials.set_surface_appearance("wet");manager.set_quality("off");await shot("pad_wet_off")
	manager.set_quality("fast");await shot("pad_wet_ssr24")
	manager.set_quality("balanced");await shot("pad_wet_ssr48_probe",95)
	qa_camera.global_position=car.global_position+Vector3(-3.8,1.8,-1.7);qa_camera.look_at(car.global_position+Vector3(0,0.2,0));await shot("pad_car_reflect")
	scene._enter_city(false)
	car.control_override=true;car.brake_cmd=1.0;car.handbrake=true
	car.set_external_camera(true,false);qa_camera.current=true
	manager.set_zone(true,scene.city.global_position)
	WorldMaterials.set_surface_appearance("wet")
	await create_timer(.8).timeout;frame_car()
	manager.set_quality("off");await shot("city_wet_off")
	manager.set_quality("balanced");await shot("city_wet_ssr48_probe",100)
	scene.set_night(true);manager.set_night(true)
	car.light_mode=2;car.headlights=true
	frame_car();await shot("city_wet_night_lamps",80)
	# Check the actual live mirror camera view from the real driver's seat at night.
	car.set_external_camera(false,false);await shot("city_wet_cabin_mirrors",65)
	quit()
