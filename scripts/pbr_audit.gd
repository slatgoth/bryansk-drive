extends SceneTree
# Camera-matched actual PBR scene QA. No production changes.
var scene:Node3D
var car
var camera:Camera3D
var out:String=""
var records:Dictionary={}
var samples:Dictionary={}
var lighting:Dictionary={}
var surface_pairs:=false
func _initialize()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):out=arg.trim_prefix("--out=")
		if arg=="--surface-pairs":surface_pairs=true
	_run.call_deferred()
func _run()->void:
	if out.is_empty():out=ProjectSettings.globalize_path("res://tests/pbr/after")
	DirAccess.make_dir_recursive_absolute(out)
	scene=load("res://main.tscn").instantiate()
	root.add_child(scene)
	await create_timer(0.7).timeout
	car=scene.car
	scene.hud_root.visible=false
	scene._start_pad(0,false)
	await create_timer(0.8).timeout
	car.control_override=true
	car.brake_cmd=1.0
	car.handbrake=true
	camera=Camera3D.new()
	scene.add_child(camera)
	camera.near=0.018
	camera.fov=47
	car.set_external_camera(true,false)
	camera.current=true
	camera.global_position=car.to_global(Vector3(-3.8,1.3,-4.3))
	camera.look_at(car.to_global(Vector3(-0.2,0.22,-0.22)),Vector3.UP)
	var original:Vector3=scene.sun_node.rotation_degrees
	await snap("01-exterior-day")
	collect("car",car)
	collect("pad",scene,car)
	await measure("pad_exterior")
	scene.sun_node.rotation_degrees=Vector3(-15,45,0)
	await snap("02-exterior-low-light")
	if surface_pairs:
		var old_surface:String=car.surface_mode
		car.set_surface_mode("dry")
		preload("res://scripts/world_materials.gd").set_surface_appearance("dry")
		await snap("09-low-angle-dry")
		car.set_surface_mode("wet")
		preload("res://scripts/world_materials.gd").set_surface_appearance("wet")
		await snap("10-low-angle-wet")
		car.set_surface_mode(old_surface)
		preload("res://scripts/world_materials.gd").set_surface_appearance(old_surface)
	scene.sun_node.rotation_degrees=Vector3(-44,147,0)
	await snap("03-exterior-backlit")
	scene.sun_node.rotation_degrees=original
	car.set_external_camera(false,false)
	car.camera_inside.current=true
	await snap("04-cabin-day")
	await measure("pad_cabin")
	scene.set_night(true)
	car.light_mode=0
	car.set_external_camera(true,false)
	camera.current=true
	await snap("05-exterior-night-off")
	car.light_mode=2
	car.indicator=2
	await snap("06-exterior-night-on")
	car.set_external_camera(false,false)
	car.camera_inside.current=true
	await snap("07-cabin-night-on")
	await measure("pad_night_cabin")
	scene.set_night(false)
	scene._enter_city(false)
	await create_timer(1.8).timeout
	car.control_override=true
	car.brake_cmd=1.0
	car.handbrake=true
	car.light_mode=0
	car.indicator=0
	car.set_external_camera(false,false)
	car.camera_inside.current=true
	await snap("08-city-day")
	await measure("city_cabin")
	car.set_external_camera(true,false)
	await measure("city_exterior")
	collect("city",scene.city)
	var f:=FileAccess.open(out.path_join("audit.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify({"resolution":str(root.get_texture().get_size()),"renderer":RenderingServer.get_current_rendering_method(),"adapter":RenderingServer.get_video_adapter_name(),"samples":samples,"lighting":lighting,"materials":records},"  "))
	print("PBR QA ",out," ",samples)
	quit()
func snap(name:String)->void:
	await create_timer(0.65).timeout
	await RenderingServer.frame_post_draw
	var im:=root.get_texture().get_image()
	im.save_png(out.path_join(name+".png"))
	lighting[name]={"sun_rotation":str(scene.sun_node.rotation_degrees),"sun_energy":scene.sun_node.light_energy,"ambient_energy":scene.ambient_env.ambient_light_energy,"exposure":scene.ambient_env.tonemap_exposure,"tonemap":scene.ambient_env.tonemap_mode,"night":scene.night_mode,"light_mode":car.light_mode,"lights_visible":count_visible(car,"SpotLight3D"),"subviewports":car.mirror_views.size()}
func count_visible(node:Node,cls:String)->int:
	var count:=0
	for n in node.find_children("*",cls,true,false):
		if n.is_visible_in_tree():count+=1
	return count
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
func path(t:Texture2D)->String:
	return "" if t==null else (t.resource_path if not t.resource_path.is_empty() else "(generated/viewport)")
func record(mat:Material,node:Node,uses:int,group:Dictionary)->void:
	if mat==null:return
	var key:=str(mat.get_instance_id())
	if not group.has(key):
		var r:Dictionary={"uses":0,"class":mat.get_class(),"example":str(node.get_path())}
		if mat is BaseMaterial3D:
			var m:BaseMaterial3D=mat
			r.merge({"albedo":path(m.albedo_texture),"color":str(m.albedo_color),"alpha":m.albedo_color.a,"shading":m.shading_mode,"transparency":m.transparency,"normal":path(m.normal_texture),"normal_enabled":m.normal_enabled,"normal_scale":m.normal_scale,"roughness":m.roughness,"roughness_map":path(m.roughness_texture),"roughness_channel":m.roughness_texture_channel,"metallic":m.metallic,"metallic_map":path(m.metallic_texture),"metallic_channel":m.metallic_texture_channel,"specular":m.metallic_specular,"clearcoat":m.clearcoat if m.clearcoat_enabled else 0.0,"clearcoat_roughness":m.clearcoat_roughness,"emission_enabled":m.emission_enabled,"emission_energy":m.emission_energy_multiplier,"emission":str(m.emission),"ao_enabled":m.ao_enabled,"ao":path(m.ao_texture),"ao_channel":m.ao_texture_channel})
		elif mat is ShaderMaterial:
			r["shader"]=mat.shader.resource_path if mat.shader!=null else ""
		group[key]=r
	group[key].uses+=uses
func collect(name:String,node:Node,excluded:Node=null)->void:
	var group:Dictionary={}
	for mesh in node.find_children("*","MeshInstance3D",true,false):
		if excluded!=null and excluded.is_ancestor_of(mesh):continue
		if mesh.mesh==null:continue
		for i in range(mesh.mesh.get_surface_count()):
			record(mesh.get_active_material(i),mesh,1,group)
	for inst in node.find_children("*","MultiMeshInstance3D",true,false):
		if excluded!=null and excluded.is_ancestor_of(inst):continue
		if inst.multimesh==null or inst.multimesh.mesh==null:continue
		for i in range(inst.multimesh.mesh.get_surface_count()):
			record(inst.material_override if inst.material_override!=null else inst.multimesh.mesh.surface_get_material(i),inst,inst.multimesh.instance_count,group)
	records[name]=group.values()
