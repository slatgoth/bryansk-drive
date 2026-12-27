extends SceneTree
# Isolated actual 3D diffuse color bounce check; no scene/production changes.
# White floor outside spotlight cone should pick up red light from indirectly lit red wall.
var env:Environment
var stage:Node3D
var out:String=""
var stats:Dictionary={}
func _initialize()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):out=arg.trim_prefix("--out=")
	_run.call_deferred()
func _run()->void:
	if out.is_empty():out=ProjectSettings.globalize_path("res://tests/gi/bounce")
	DirAccess.make_dir_recursive_absolute(out)
	stage=Node3D.new()
	root.add_child(stage)
	env=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("#101010")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color.WHITE
	env.ambient_light_energy=0.005
	env.tonemap_mode=Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure=1.0
	env.sdfgi_enabled=false
	env.sdfgi_cascades=4
	env.sdfgi_min_cell_size=0.20
	env.sdfgi_bounce_feedback=0.35
	env.sdfgi_read_sky_light=false
	env.sdfgi_use_occlusion=true
	var world:=WorldEnvironment.new()
	world.environment=env
	stage.add_child(world)
	box(Vector3(0,-0.15,0),Vector3(8,0.3,8),Color("#cccccc"))
	box(Vector3(0,2.0,-2.5),Vector3(5,4,0.5),Color("#df1212"))
	box(Vector3(-2.5,2.0,0),Vector3(0.5,4,5),Color("#cccccc"))
	box(Vector3(2.5,2.0,0),Vector3(0.5,4,5),Color("#cccccc"))
	var l:=SpotLight3D.new()
	stage.add_child(l)
	l.position=Vector3(0,1.9,1.4)
	l.look_at(Vector3(0,1.9,-2.25),Vector3.UP)
	l.light_energy=11.0
	l.light_indirect_energy=1.0
	l.spot_range=6.0
	l.spot_angle=17.0
	l.shadow_enabled=true
	l.light_bake_mode=Light3D.BAKE_DYNAMIC
	var c:=Camera3D.new()
	stage.add_child(c)
	c.position=Vector3(0,2.9,4.7)
	c.look_at(Vector3(0,1.1,-1.7),Vector3.UP)
	c.fov=52
	c.current=true
	await snap("01-gi-off",2.0)
	env.sdfgi_enabled=true
	await snap("02-gi-on",8.0)
	l.light_energy=0.0
	await snap("03-light-off-gi-on",8.0)
	var f:=FileAccess.open(out.path_join("bounce.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify(stats,"  "))
	print("GI BOUNCE ",stats)
	quit()
func box(p:Vector3,s:Vector3,color:Color)->void:
	var m:=MeshInstance3D.new()
	var shape:=BoxMesh.new()
	shape.size=s
	m.mesh=shape
	m.position=p
	m.gi_mode=GeometryInstance3D.GI_MODE_STATIC
	var mat:=StandardMaterial3D.new()
	mat.albedo_color=color
	mat.roughness=0.95
	mat.metallic=0
	m.material_override=mat
	stage.add_child(m)
func snap(name:String,seconds:float)->void:
	await create_timer(seconds).timeout
	await RenderingServer.frame_post_draw
	var im:=root.get_texture().get_image()
	im.save_png(out.path_join(name+".png"))
	# Bottom central patch in camera, on white floor; avoid directly lit spotlight wall.
	var rgb:=Vector3.ZERO
	var n:=0
	var w:int=im.get_width()
	var h:int=im.get_height()
	for y in range(int(h*.70),int(h*.84),4):
		for x in range(int(w*.40),int(w*.60),4):
			var px:Color=im.get_pixel(x,y)
			rgb+=Vector3(px.r,px.g,px.b)
			n+=1
	rgb/=float(n)
	stats[name]={"floor_rgb":str(rgb),"red_excess":rgb.x-0.5*(rgb.y+rgb.z),"sdfgi":env.sdfgi_enabled,"renderer":RenderingServer.get_current_rendering_method()}
