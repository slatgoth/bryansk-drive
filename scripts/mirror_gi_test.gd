extends SceneTree
## Actual render regression: camera override isolates GI without losing moving
## layer-8 traffic, night sky, shared World3D, or mirror refresh after orbit.
func _initialize()->void:_run.call_deferred()

func shot(vp:SubViewport,path:String)->Image:
	var im:=vp.get_texture().get_image()
	im.save_png(path)
	return im

func red_pixels(im:Image)->int:
	var n:=0
	for y in range(im.get_height()):
		for x in range(im.get_width()):
			var p:=im.get_pixel(x,y)
			if p.r>.55 and p.r>p.g*1.6 and p.r>p.b*1.6:n+=1
	return n

func average(im:Image)->float:
	var sum:=0.0
	for y in range(0,im.get_height(),4):
		for x in range(0,im.get_width(),4):sum+=im.get_pixel(x,y).get_luminance()
	return sum/float(ceili(float(im.get_width())/4)*ceili(float(im.get_height())/4))

func _run()->void:
	var scene=load("res://main.tscn").instantiate()
	root.add_child(scene)
	await create_timer(.65).timeout
	var car=scene.car
	car.control_override=true
	car.brake_cmd=1.0
	car.handbrake=true
	car.set_external_camera(false,false)
	var source:Environment=scene.ambient_env
	# Enable real expensive settings on root only for this process. No file edits.
	source.sdfgi_enabled=true
	source.ssr_enabled=true
	source.ssil_enabled=true
	car.sync_mirror_environment(true)
	await create_timer(.4).timeout
	var shared:=car.mirror_environment as Environment
	var isolated:bool=shared!=source and not shared.sdfgi_enabled and not shared.ssr_enabled and not shared.ssil_enabled and source.sdfgi_enabled and source.ssr_enabled and source.ssil_enabled
	var cull_ok:=true
	for i in range(3):
		var vp:SubViewport=car.mirror_views[i]
		var cam:Camera3D=car.mirror_cams[i]
		cull_ok=cull_ok and vp.world_3d==car.get_world_3d() and cam.environment==shared and cam.cull_mask==9 and vp.msaa_3d==Viewport.MSAA_DISABLED and not vp.use_taa and vp.positional_shadow_atlas_size==0
	var probes:Array[MeshInstance3D]=[]
	for cam in car.mirror_cams:
		var obj:=MeshInstance3D.new()
		var box:=BoxMesh.new()
		box.size=Vector3(.80,.65,.80)
		var mat:=StandardMaterial3D.new()
		mat.albedo_color=Color("#e51c15")
		mat.emission_enabled=true
		mat.emission=Color("#ed160a")
		mat.emission_energy_multiplier=1.2
		obj.mesh=box
		obj.material_override=mat
		obj.layers=8
		obj.gi_mode=GeometryInstance3D.GI_MODE_DYNAMIC
		scene.add_child(obj)
		obj.global_position=cam.global_position-cam.global_transform.basis.z*5.0
		probes.append(obj)
	await create_timer(.8).timeout
	await RenderingServer.frame_post_draw
	var folder:="res://tests/mirror_gi"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	var reds:Array[int]=[]
	var day:Array[float]=[]
	var hashes:Array[int]=[]
	var dynamic_visible:=true
	for i in range(3):
		var im:=shot(car.mirror_views[i],folder+"/day_"+str(i)+".png")
		reds.append(red_pixels(im))
		day.append(average(im))
		dynamic_visible=dynamic_visible and reds.back()>12
	# Day/night environment copy must update without calling the sync API manually.
	scene.set_night(true)
	await create_timer(.65).timeout
	await RenderingServer.frame_post_draw
	var night_sync:bool=car.mirror_environment.sky==source.sky and is_equal_approx(car.mirror_environment.ambient_light_energy,source.ambient_light_energy) and not car.mirror_environment.sdfgi_enabled and not car.mirror_environment.ssr_enabled
	var night:Array[float]=[]
	var night_visible:=true
	for i in range(3):
		var im:=shot(car.mirror_views[i],folder+"/night_"+str(i)+".png")
		night.append(average(im))
		night_visible=night_visible and night[i]<day[i] and red_pixels(im)>12
	# Orbit stops render-target updates entirely; returning to cabin refreshes.
	car.set_external_camera(true,false)
	await create_timer(.25).timeout
	await RenderingServer.frame_post_draw
	var paused:=true
	for vp in car.mirror_views:
		paused=paused and vp.render_target_update_mode==SubViewport.UPDATE_DISABLED
		hashes.append(hash(vp.get_texture().get_image().get_data()))
	for obj in probes:obj.position+=Vector3(3.0,0,0)
	await create_timer(.35).timeout
	await RenderingServer.frame_post_draw
	for i in range(3):paused=paused and hashes[i]==hash(car.mirror_views[i].get_texture().get_image().get_data())
	car.set_external_camera(false,false)
	await create_timer(.4).timeout
	await RenderingServer.frame_post_draw
	var resumed:=true
	for i in range(3):
		var im:=shot(car.mirror_views[i],folder+"/resumed_"+str(i)+".png")
		resumed=resumed and hashes[i]!=hash(im.get_data())
	var ok:=isolated and cull_ok and dynamic_visible and night_sync and night_visible and paused and resumed
	print("MIRROR GI isolation=",isolated," shared_world=",cull_ok," dynamic_pixels=",reds," day=",day," night=",night," sync=",night_sync," live_night=",night_visible," paused=",paused," resumed=",resumed," RESULT=",ok)
	quit(0 if ok else 1)
