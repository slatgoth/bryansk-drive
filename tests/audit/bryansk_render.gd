extends SceneTree
const Map=preload("res://scripts/bryansk_map.gd")
func _initialize()->void:call_deferred("test")
func test()->void:
	root.mode=Window.MODE_WINDOWED;root.size=Vector2i(1920,1080)
	var m:=Map.new();root.add_child(m);m.build();m.set_active(true)
	var env:=WorldEnvironment.new();env.environment=Environment.new();env.environment.background_mode=Environment.BG_COLOR;env.environment.background_color=Color("#a8c0d0");env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.environment.ambient_light_color=Color("#dbe2ed");env.environment.ambient_light_energy=0.65;root.add_child(env)
	var sun:=DirectionalLight3D.new();root.add_child(sun);sun.rotation_degrees=Vector3(-45,-35,0);sun.light_energy=0.85;sun.shadow_enabled=true
	var cam:=Camera3D.new();root.add_child(cam);cam.far=3500;cam.current=true;m.player=cam
	var s:=m.spawn_transform();var d:Vector3=-s.basis.z
	var a:=s.origin+d*3;cam.position=s.origin+Vector3(0,1.3,0);cam.look_at(a+Vector3(0,1.2,0))
	await capture("spawn_road")
	cam.position=s.origin+Vector3(55,85,65);cam.look_at(s.origin);await capture("mreo_overview")
	var target:Dictionary={}
	for e:Dictionary in m.events:
		if e.kind=="traffic_signals" and e.p.length()<1300:target=e;break
	if not target.is_empty():
		var p:=Vector3(target.p.x,0,target.p.y);var hd:=Vector3(target.heading.x,0,target.heading.y)
		var stop:=Vector3(target.stop.x,0,target.stop.y);cam.position=stop-hd*8+Vector3(-hd.z*float(target.width)*0.25,1.6,hd.x*float(target.width)*0.25);cam.look_at(stop+hd*10+Vector3(0,1.5,0));await capture("intersection_driver")
		cam.position=p+Vector3(45,52,45);cam.look_at(p);await capture("intersection_overview")
	cam.position=Vector3(-1100,2200,300);cam.look_at(Vector3(-1099,0,290));await capture("district_overview")
	print("BRYANSK_RENDER fps=",Engine.get_frames_per_second()," pedestrians=",m.pedestrians.size()," signals=",m.sign_meshes.size())
	quit()
func capture(name:String)->void:
	for i:int in range(30):await process_frame
	await RenderingServer.frame_post_draw
	print("BRYANSK_VIEW ",name," fps=",Engine.get_frames_per_second());var image:=root.get_texture().get_image();image.save_png("res://tests/audit/bryansk_"+name+".png")
