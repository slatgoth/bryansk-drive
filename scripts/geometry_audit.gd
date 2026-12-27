extends SceneTree
## RC8 matched cameras, true source mesh triangle inventory + rendered frame timings.
const Mix=preload("res://scripts/audio_mix.gd")
var scene:Node3D
var car
var camera:Camera3D
var out:String=""
var profile:String="high"
var metrics:Dictionary={}
var mesh_cache:Dictionary={}
var fail:=false
func _initialize()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):out=arg.trim_prefix("--out=")
		if arg.begins_with("--profile="):profile=arg.trim_prefix("--profile=")
	_run.call_deferred()
func _run()->void:
	if out.is_empty():out=ProjectSettings.globalize_path("res://tests/geometry/current")
	DirAccess.make_dir_recursive_absolute(out)
	scene=load("res://main.tscn").instantiate()
	root.add_child(scene)
	await create_timer(.6).timeout
	Mix.set_volume(0.0,false)
	car=scene.car
	scene.set_graphics_profile(profile,false)
	scene.hud_root.visible=false
	scene._start_pad(0,false)
	car.control_override=true
	car.brake_cmd=1.0
	car.handbrake=true
	await create_timer(1.0).timeout
	camera=Camera3D.new()
	camera.near=.018
	scene.add_child(camera)
	if DisplayServer.get_name()!="headless":
		await shot("01-front-quarter",Vector3(-3.9,1.35,-4.5),Vector3(-.06,.22,-.1),46)
		await benchmark("pad-static-exterior",1.5)
		await shot("02-front",Vector3(0,.70,-5.7),Vector3(0,.23,0),45)
		await shot("03-rear-quarter",Vector3(-3.9,1.2,4.7),Vector3(0,.20,0),46)
		await shot("04-side",Vector3(-5.3,.73,.02),Vector3(0,.25,0),46)
		await shot("05-wheel",Vector3(-2.2,.25,-1.47),Vector3(-.72,-.34,-1.24),45)
		await shot("06-mirror",Vector3(-1.78,.65,-.13),Vector3(-.88,.5,-.66),37)
		car.set_external_camera(false,false)
		car.camera_inside.current=true
		await snap("07-driver")
		await benchmark("pad-static-cabin",1.5)
		await shot("08-console",Vector3(.34,.61,.29),Vector3(.1,.33,-.43),66)
		await shot("09-pedals",Vector3(-.38,.26,-.04),Vector3(-.38,.075,-.49),67)
		car.set_external_camera(false,false)
		car.camera_inside.current=true
		await drive("pad-moving-cabin")
	metrics["car_geometry"]=inventory(car)
	metrics["pad_geometry"]=inventory(scene,car)
	scene._enter_city(false)
	await create_timer(1.8).timeout
	car.control_override=true
	car.brake_cmd=1.0
	car.handbrake=true
	if DisplayServer.get_name()!="headless":
		car.set_external_camera(false,false)
		car.camera_inside.current=true
		await snap("10-city-driver")
		await benchmark("city-static-cabin",1.5)
		await shot("11-city-thirdperson",Vector3(-4.2,2.4,5.6),Vector3(0,.20,-7.0),60)
		await shot("12-city-street",Vector3(-1.9,2.0,-2.0),Vector3(-2.6,.9,-25.0),70)
		car.set_external_camera(false,false)
		car.camera_inside.current=true
		await drive("city-moving-cabin")
	metrics["city_geometry"]=inventory(scene.city)
	metrics["renderer"]=RenderingServer.get_current_rendering_method()
	metrics["adapter"]=RenderingServer.get_video_adapter_name()
	metrics["resolution"]=str(root.get_texture().get_size()) if DisplayServer.get_name()!="headless" else "headless"
	metrics["profile"]=profile
	if DisplayServer.get_name()!="headless" and scene.has_method("set_graphics_profile"):
		metrics["texture_quality"]=preload("res://scripts/texture_quality.gd").apply(scene,profile)
	var f:=FileAccess.open(out.path_join("geometry-metrics.json"),FileAccess.WRITE)
	if f!=null:f.store_string(JSON.stringify(metrics,"  "))
	print("GEOMETRY QA car=",metrics.car_geometry.total_triangles," pad=",metrics.pad_geometry.total_triangles," city=",metrics.city_geometry.total_triangles," failed=",fail)
	quit(1 if fail else 0)
func shot(label:String,pos:Vector3,target:Vector3,fov:float)->void:
	car.set_external_camera(true,false)
	camera.current=true
	camera.fov=fov
	camera.global_position=car.to_global(pos)
	camera.look_at(car.to_global(target),Vector3.UP)
	await snap(label)
func snap(label:String)->void:
	await create_timer(.55).timeout
	await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image()
	if image.save_png(out.path_join(label+".png"))!=OK:fail=true
func benchmark(label:String,seconds:float)->void:
	var t:=Time.get_ticks_usec()
	var last:=t
	var start_pos:Vector3=car.global_position
	var times:Array[float]=[]
	var calls:=0
	var prim:=0
	while (Time.get_ticks_usec()-t)*.000001<seconds:
		await process_frame
		var now:=Time.get_ticks_usec()
		times.append((now-last)*.001)
		last=now
		calls=maxi(calls,RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
		prim=maxi(prim,RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	times.sort()
	metrics[label]={"fps":times.size()/maxf(.001,(last-t)*.000001),"p95_ms":times[clampi(ceili(float(times.size())*.95)-1,0,times.size()-1)],"p99_ms":times[clampi(ceili(float(times.size())*.99)-1,0,times.size()-1)],"speed_kmh":car.speed_kmh(),"travel_m":car.global_position.distance_to(start_pos),"max_calls":calls,"render_primitives":prim,"video_bytes":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)}
func drive(label:String)->void:
	car.control_override=true
	car.brake_cmd=0.0
	car.handbrake=false
	car.clutch_cmd=1.0
	car.gear=0
	car.start_engine()
	car.omega=1500.0*TAU/60.0
	car.gear=1
	car.throttle_cmd=.8
	car.clutch_cmd=.47
	await create_timer(.65).timeout
	car.clutch_cmd=0.0
	car.throttle_cmd=.65
	await create_timer(.8).timeout
	await benchmark(label,2.4)
	car.throttle_cmd=0.0
	car.clutch_cmd=1.0
	car.brake_cmd=1.0
	await create_timer(1.2).timeout
	car.handbrake=true
func count_mesh(mesh:Mesh)->int:
	if mesh==null:return 0
	var id:=mesh.get_instance_id()
	if mesh_cache.has(id):return int(mesh_cache[id])
	var count:=0
	for i in mesh.get_surface_count():
		var data:=mesh.surface_get_arrays(i)
		if data.is_empty():continue
		var indices=data[Mesh.ARRAY_INDEX]
		var verts=data[Mesh.ARRAY_VERTEX]
		var n:int=indices.size() if indices!=null and indices.size()>0 else verts.size()
		count+=int(n/3.0)
	mesh_cache[id]=count
	return count
func inventory(node:Node,excluded:Node=null)->Dictionary:
	var total:=0
	var count:=0
	var unique:Dictionary={}
	var by_layer:Dictionary={}
	var largest:Array[Dictionary]=[]
	for child in node.find_children("*","GeometryInstance3D",true,false):
		if excluded!=null and excluded.is_ancestor_of(child):continue
		var mesh:Mesh=null
		var instances:=1
		if child is MeshInstance3D:mesh=child.mesh
		elif child is MultiMeshInstance3D and child.multimesh!=null:
			mesh=child.multimesh.mesh
			instances=child.multimesh.instance_count
		if mesh==null:continue
		var tri:=count_mesh(mesh)
		total+=tri*instances
		count+=instances
		unique[mesh.get_instance_id()]=tri
		var k:=str(child.layers)
		by_layer[k]=int(by_layer.get(k,0))+tri*instances
		largest.append({"name":str(child.get_path()),"triangles":tri,"instances":instances,"total":tri*instances})
	largest.sort_custom(func(a:Dictionary,b:Dictionary)->bool:return a.total>b.total)
	if largest.size()>15:largest.resize(15)
	var distinct_tri:=0
	for v in unique.values():distinct_tri+=int(v)
	return {"total_triangles":total,"instances":count,"unique_meshes":unique.size(),"unique_triangles":distinct_tri,"layer_triangles":by_layer,"largest":largest}
