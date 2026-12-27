extends SceneTree
## RC5 repeatable actual render under three different lights, actual player car.
## --path . --windowed --resolution 1280x720 --script res://scripts/exterior_pbr_audit.gd
const Car=preload("res://scripts/vehicle.gd")
const PBR=preload("res://scripts/exterior_materials.gd")
var camera:Camera3D
var car:Car
var sun:DirectionalLight3D
var env:Environment
func _initialize()->void:call_deferred("run")
func shot(name:String,p:Vector3,target:Vector3)->void:
	camera.position=p;camera.look_at(target)
	for i:int in range(18):await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://tests/audit/pbr5_exterior_"+name+".png")
	print("EXTERIOR_PBR_VIEW ",name," fps=",Engine.get_frames_per_second())
func run()->void:
	root.mode=Window.MODE_WINDOWED;root.size=Vector2i(1280,720)
	var world:=WorldEnvironment.new();env=Environment.new();world.environment=env
	env.background_mode=Environment.BG_SKY
	var sky:=Sky.new();sky.sky_material=ProceduralSkyMaterial.new();env.sky=sky
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.ambient_light_color=Color("#d0ddee");env.ambient_light_energy=0.48
	root.add_child(world)
	sun=DirectionalLight3D.new();root.add_child(sun);sun.rotation_degrees=Vector3(-42,-33,0);sun.light_energy=0.9;sun.shadow_enabled=true
	var floor:=StaticBody3D.new();root.add_child(floor);floor.position=Vector3(0,-0.10,0)
	var shape:=CollisionShape3D.new();var b:=BoxShape3D.new();b.size=Vector3(50,0.2,50);shape.shape=b;floor.add_child(shape)
	var mi:=MeshInstance3D.new();var bm:=BoxMesh.new();bm.size=b.size;mi.mesh=bm;mi.material_override=PBR.base(Color("#5a6064"),0.92,0.0);floor.add_child(mi)
	car=Car.new();root.add_child(car);car.reset_at(Vector3(0,0.67,0));car.control_override=true;car.brake_cmd=1.0;car.handbrake=true
	camera=Camera3D.new();root.add_child(camera);camera.fov=52;camera.current=true
	await create_timer(.65).timeout
	await shot("day_front",Vector3(-3.60,1.95,-4.80),Vector3(0,0.76,0))
	await shot("day_wheel",Vector3(-1.9,0.58,-1.85),Vector3(-0.74,0.30,-1.238))
	# Low grazing warm daylight shows the different lobe widths on paint/rubber/metal.
	sun.rotation_degrees=Vector3(-13,100,0);sun.light_color=Color("#ffdbb0");sun.light_energy=0.79;env.ambient_light_energy=0.32
	await shot("grazing_side",Vector3(-4.3,1.25,1.90),Vector3(0,0.72,0.1))
	await shot("grazing_front",Vector3(-3.60,1.95,-4.8),Vector3(0,0.76,0))
	# Low ambient night, emitted lights still visible and SpotLights illuminate road.
	env.background_mode=Environment.BG_COLOR;env.background_color=Color("#17212b");env.ambient_light_energy=0.10;env.ambient_light_color=Color("#aebfdf");sun.light_energy=0.035
	car.light_mode=2;car.headlights=true;car.indicator=2
	await ticks(30)
	await shot("night_front",Vector3(-3.3,1.58,-4.4),Vector3(0,0.62,0))
	await shot("night_rear",Vector3(-3.3,1.42,4.9),Vector3(0,0.62,0))
	quit()
func ticks(n:int)->void:
	for i:int in range(n):await physics_frame
