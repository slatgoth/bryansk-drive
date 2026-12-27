extends SceneTree
# Same scene and camera coordinates for RC3 baseline and RC4 texture-only render.
# Actual viewport rendering, not a headless substitute.
var scene:Node3D
var car
var camera:Camera3D
var out:String=""
var samples:Dictionary={}
var material_records:Dictionary={}
var failed:=false

func _initialize()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):out=arg.trim_prefix("--out=")
	_run.call_deferred()

func _run()->void:
	if out.is_empty():out=ProjectSettings.globalize_path("res://tests/textures/after")
	DirAccess.make_dir_recursive_absolute(out)
	scene=load("res://main.tscn").instantiate()
	root.add_child(scene)
	await create_timer(0.7).timeout
	car=scene.car
	scene.hud_root.visible=false
	scene._start_pad(0,false)
	await create_timer(0.7).timeout
	car.control_override=true
	car.brake_cmd=1.0
	car.handbrake=true
	car.set_external_camera(false,false)
	camera=Camera3D.new()
	scene.add_child(camera)
	camera.near=0.018
	camera.current=true
	await shot("01-exterior",Vector3(-3.8,1.3,-4.3),Vector3(-0.2,0.22,-0.22),47)
	await shot("02-paint-trim-front",Vector3(-1.75,0.45,-2.95),Vector3(-0.53,0.22,-1.62),39)
	await shot("03-tire-wheel",Vector3(-1.85,-0.18,-1.07),Vector3(-0.71,-0.34,-1.238),47)
	await shot("04-door-mirror",Vector3(-1.7,0.55,-0.48),Vector3(-0.80,0.37,-0.41),48)
	await shot("05-rear-lamp-trim",Vector3(-2.0,0.50,3.0),Vector3(-0.59,0.22,1.75),45)
	car.set_external_camera(false,false)
	car.camera_inside.current=true
	await snap("06-driver-cabin")
	await measure("pad_cabin")
	await shot("07-dashboard",Vector3(0.10,0.58,0.24),Vector3(0.05,0.35,-0.58),51)
	await shot("08-wheel-stitched-trim",Vector3(-0.40,0.62,0.04),Vector3(-0.40,0.28,-0.53),55)
	await shot("09-pedals-carpet",Vector3(-0.38,0.27,-0.05),Vector3(-0.38,0.075,-0.49),67)
	await shot("10-seat-fabric",Vector3(0.03,0.65,0.71),Vector3(0.38,0.15,0.45),58)
	await worldshot("11-pad-asphalt-curb",Vector3(-18.2,1.3,-5),Vector3(-20.9,0.0,-7.2),46)
	await worldshot("12-pad-wide",Vector3(30,18,40),Vector3(0,0,-12),64)
	collect_materials("car",car)
	collect_materials("pad",scene,car)
	car.set_external_camera(true,false)
	await measure("pad_exterior")
	scene._enter_city(false)
	await create_timer(1.8).timeout
	car.control_override=true
	car.brake_cmd=1.0
	car.handbrake=true
	car.set_external_camera(false,false)
	car.camera_inside.current=true
	await snap("13-city-driver")
	await measure("city_cabin")
	car.set_external_camera(true,false)
	await snap("14-city-exterior")
	await measure("city_exterior")
	var cp:Vector3=car.global_position
	await worldshot("15-city-road-close",cp+Vector3(1.1,1.1,-1.9),cp+Vector3(2.4,-0.65,-4.5),53)
	collect_materials("city",scene.city)
	# Geometry/data can be expensive in city: keep this brief, no asset modifications.
	var f:=FileAccess.open(out.path_join("metrics.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify({"resolution":str(root.get_texture().get_size()),"samples":samples,"materials":material_records}, "  "))
	print("TEXTURE AUDIT ",out," ",samples)
	quit(1 if failed else 0)

func shot(name:String,local_p:Vector3,target:Vector3,fov:float)->void:
	await worldshot(name,car.to_global(local_p),car.to_global(target),fov)

func worldshot(name:String,p:Vector3,target:Vector3,fov:float)->void:
	camera.current=true
	camera.fov=fov
	camera.global_position=p
	camera.look_at(target,Vector3.UP)
	await snap(name)

func snap(name:String)->void:
	for i in range(10):await process_frame
	await RenderingServer.frame_post_draw
	var im:=root.get_texture().get_image()
	var result:=im.save_png(out.path_join(name+".png"))
	if result!=OK: push_error("Could not save "+name);failed=true

func measure(name:String)->void:
	await create_timer(1.2).timeout
	var fps:Array=[]
	var calls:Array=[]
	var vram:Array=[]
	for i in range(5):
		await create_timer(0.23).timeout
		fps.append(float(Engine.get_frames_per_second()))
		calls.append(float(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)))
		vram.append(float(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED)))
	samples[name]={"fps":fps,"draw_calls":calls,"texture_mem_bytes":vram}

func texture_path(t:Texture2D)->String:
	if t==null:return ""
	return t.resource_path if not t.resource_path.is_empty() else "(generated image/viewport)"

func collect_materials(category:String,node:Node,excluded:Node=null)->void:
	var records:Dictionary={}
	for mesh in node.find_children("*","MeshInstance3D",true,false):
		if excluded!=null and (mesh==excluded or excluded.is_ancestor_of(mesh)):continue
		if mesh.mesh==null:continue
		for i in range(mesh.mesh.get_surface_count()):
			var mat:Material=mesh.get_active_material(i)
			if not mat is StandardMaterial3D:continue
			var key:=str(mat.get_instance_id())
			if not records.has(key):
				var t:StandardMaterial3D=mat
				records[key]={"uses":0,"albedo":texture_path(t.albedo_texture),"normal":texture_path(t.normal_texture) if t.normal_enabled else "","roughness":texture_path(t.roughness_texture),"metallic":texture_path(t.metallic_texture),"triplanar":t.uv1_triplanar,"world_triplanar":t.uv1_world_triplanar,"scale":str(t.uv1_scale),"filter":int(t.texture_filter)}
			records[key].uses+=1
	material_records[category]=records.values()
	var instance_records:Dictionary={}
	for node_instance in node.find_children("*","MultiMeshInstance3D",true,false):
		if excluded!=null and excluded.is_ancestor_of(node_instance):continue
		if node_instance.multimesh==null or node_instance.multimesh.mesh==null:continue
		var mmesh:MultiMesh=node_instance.multimesh
		for i in range(mmesh.mesh.get_surface_count()):
			var mat:Material=node_instance.material_override
			if mat==null:mat=mmesh.mesh.surface_get_material(i)
			if not mat is StandardMaterial3D:continue
			var key:=str(mat.get_instance_id())
			if not instance_records.has(key):
				var t:StandardMaterial3D=mat
				instance_records[key]={"uses":0,"albedo":texture_path(t.albedo_texture),"normal":texture_path(t.normal_texture) if t.normal_enabled else "","roughness":texture_path(t.roughness_texture),"metallic":texture_path(t.metallic_texture),"triplanar":t.uv1_triplanar,"world_triplanar":t.uv1_world_triplanar,"scale":str(t.uv1_scale),"filter":int(t.texture_filter)}
			instance_records[key].uses+=mmesh.instance_count
	if not instance_records.is_empty():material_records[category+"_instanced"]=instance_records.values()


