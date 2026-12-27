extends SceneTree
## Actual Forward+ proof: colored wall illuminated by a narrow moving-capable
## spot, neutral receiver outside the direct cone. Compare GI disabled/enabled
## and then extinguish the dynamic light. Not a game map modification.
const GI=preload("res://scripts/dynamic_gi.gd")
const OUT="res://tests/gi/bounce"
var world:Node3D
var camera:Camera3D
var env:Environment
var spot:SpotLight3D
var sample_point:=Vector3(-2.2,0.015,0.0)
var dynamic_sample_point:=Vector3(-2.0,0.24,0.90)
var dynamic_receiver:MeshInstance3D

func _initialize()->void:
	_run.call_deferred()

func _mat(c:Color)->StandardMaterial3D:
	var m:=StandardMaterial3D.new();m.albedo_color=c;m.roughness=0.86;m.metallic=0.0;return m

func _box(p:Vector3,s:Vector3,m:Material)->MeshInstance3D:
	var g:=MeshInstance3D.new();var b:=BoxMesh.new();b.size=s;g.mesh=b;g.material_override=m
	world.add_child(g);g.position=p
	return g

func _wait_frames(n:int)->void:
	for i in range(n):
		await process_frame
		await RenderingServer.frame_post_draw

func _sample(image:Image,probe_point:Vector3)->Dictionary:
	# Projection of a neutral surface within the test fixture, away from direct beam.
	var point:=camera.unproject_position(probe_point)
	var total:=Vector3.ZERO
	var n:=0
	var center:=Vector2i(roundi(point.x),roundi(point.y))
	for y in range(center.y-7,center.y+8):
		for x in range(center.x-7,center.x+8):
			if x<0 or y<0 or x>=image.get_width() or y>=image.get_height():continue
			var c:=image.get_pixel(x,y);total+=Vector3(c.r,c.g,c.b);n+=1
	var mean:=total/maxf(1.0,float(n))
	return {"pixel":[center.x,center.y],"mean_rgb":[mean.x,mean.y,mean.z],"red_excess":mean.x-(mean.y+mean.z)*0.5}

func _snap(name:String)->Dictionary:
	var image:=root.get_texture().get_image()
	if image==null or image.is_empty():return {}
	image.save_png(OUT+"-"+name+".png")
	var result:=_sample(image,sample_point)
	result["dynamic_receiver"]=_sample(image,dynamic_sample_point)
	return result

func _run()->void:
	if not GI.supported():
		print("GI BOUNCE: requires actual Forward+ viewport (not headless).")
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://tests/gi"))
	world=Node3D.new();root.add_child(world)
	var world_environment:=WorldEnvironment.new()
	env=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("#101014")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color.WHITE
	env.ambient_light_energy=0.0
	env.reflected_light_source=Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode=Environment.TONE_MAPPER_LINEAR
	world_environment.environment=env
	world.add_child(world_environment)
	_box(Vector3(0,-0.25,0),Vector3(10,0.5,10),_mat(Color("#dddddd")))
	# Bright saturated red wall and neutral perpendicular back wall.
	_box(Vector3(-3.7,2.0,-0.7),Vector3(0.5,4.0,6.6),_mat(Color(0.84,0.055,0.04)))
	_box(Vector3(0,2.0,-4),Vector3(7.0,4.0,0.5),_mat(Color("#c5c6c7")))
	# Small gray block near the colored wall casts no light; only receives GI.
	_box(Vector3(-1.45,0.35,-1.7),Vector3(0.65,0.7,0.65),_mat(Color("#d4d4d4")))
	# Dynamic-receiver analogue of a moving car surface: a neutral board
	# marked actor, held still solely for identical screenshot sampling.
	var actor:=Node3D.new();actor.set_meta("gi_dynamic_actor",true);world.add_child(actor)
	dynamic_receiver=MeshInstance3D.new();var dm:=BoxMesh.new();dm.size=Vector3(0.9,0.20,0.9);dynamic_receiver.mesh=dm;dynamic_receiver.material_override=_mat(Color("#dddddd"));actor.add_child(dynamic_receiver)
	dynamic_receiver.position=Vector3(-2.0,0.14,0.90)
	spot=SpotLight3D.new();world.add_child(spot)
	spot.position=Vector3(0.3,2.65,-1.45)
	spot.look_at(Vector3(-3.40,2.25,-1.45),Vector3.UP)
	spot.spot_angle=17.0
	spot.spot_range=8.0
	spot.spot_attenuation=0.85
	spot.light_color=Color.WHITE
	spot.light_energy=12.0
	spot.light_indirect_energy=1.0
	spot.light_bake_mode=Light3D.BAKE_DYNAMIC
	spot.shadow_enabled=true
	camera=Camera3D.new();world.add_child(camera)
	camera.position=Vector3(5.3,4.2,6.6)
	camera.look_at(Vector3(-1.4,1.3,-1.0),Vector3.UP)
	camera.fov=52
	camera.current=true
	GI.prepare_world(world)
	GI.configure(env,GI.OFF)
	await _wait_frames(12)
	var off:=_snap("off")
	var profile:=GI.configure(env,GI.BALANCED)
	await _wait_frames(75)
	var on:=_snap("on")
	spot.light_energy=0.0
	await _wait_frames(75)
	var dark:=_snap("light-off")
	var ok:=not off.is_empty() and not on.is_empty() and not dark.is_empty()
	if ok:
		ok=float(on.red_excess)>float(off.red_excess)+0.015 and float(on.mean_rgb[0])>float(off.mean_rgb[0])+0.025 and float(dark.mean_rgb[0])<float(on.mean_rgb[0])-0.015
		ok=ok and dynamic_receiver.gi_mode==GeometryInstance3D.GI_MODE_DYNAMIC and float(on.dynamic_receiver.red_excess)>float(off.dynamic_receiver.red_excess)+0.012 and float(dark.dynamic_receiver.mean_rgb[0])<float(on.dynamic_receiver.mean_rgb[0])-0.012
	var report:Dictionary={"off":off,"on":on,"dynamic_light_off":dark,"profile":profile,"passed":ok,"note":"Actual screenshot mean over neutral floor receiver; direct cone aimed above floor, ambient off. Not a frame-rate benchmark."}
	var out:=FileAccess.open(OUT+"-metrics.json",FileAccess.WRITE)
	if out!=null:out.store_string(JSON.stringify(report,"\t"))
	print("GI BOUNCE ",JSON.stringify(report))
	GI.configure(env,GI.OFF)
	quit(0 if ok else 1)
