extends CharacterBody3D
const ExteriorMaterials=preload("res://scripts/exterior_materials.gd")
const WorldGeometry=preload("res://scripts/world_geometry.gd")
var direction: float=1.0
var fixed_z:float=-38.0
var desired_speed:float=7.0
var current_speed:float=0.0
var green:=false

func setup(dir:float,z:float,start_x:float,col:Color) -> void:
	direction=dir
	fixed_z=z
	position=Vector3(start_x,0.0,z)
	rotation.y=-PI/2.0 if dir>0 else PI/2.0
	var shape:=CollisionShape3D.new()
	var bs:=BoxShape3D.new()
	bs.size=Vector3(1.70,1.30,4.0)
	shape.shape=bs
	shape.position.y=0.85
	add_child(shape)
	var paint:=ExteriorMaterials.paint(col)
	var dark:=ExteriorMaterials.window(Color("#263542"))
	dark.transparency=BaseMaterial3D.TRANSPARENCY_DISABLED
	var rubber:=ExteriorMaterials.rubber()
	var red:=ExteriorMaterials.lens(Color("#b41c2d"))
	WorldGeometry.sedan_visual(self,paint,dark,rubber,ExteriorMaterials.metal(),ExteriorMaterials.lens(Color("#b4b8b9")),red)

func _make_box(pos:Vector3,s:Vector3,mat:Material) -> void:
	var mesh:=BoxMesh.new()
	mesh.size=s
	var inst:=MeshInstance3D.new()
	inst.mesh=mesh
	inst.material_override=mat
	add_child(inst)
	inst.position=pos

func _physics_process(dt:float)->void:
	var x:=global_position.x
	var wanted:=desired_speed
	var line:= -7.5 if direction>0 else 7.5
	var dist:float=(line-x)*direction
	if not green and dist>=0.0:
		wanted=minf(wanted,sqrt(maxf(0.0,(dist-2.0)*4.0)))
	var from:=global_position+Vector3(0,0.65,0)+Vector3(direction*1.9,0,0)
	var q:=PhysicsRayQueryParameters3D.create(from,from+Vector3(direction*7.0,0,0),1,[get_rid()])
	var hit:=get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		wanted=minf(wanted,sqrt(maxf(0.0,(from.distance_to(hit.position)-1.0)*4.0)))
	current_speed=move_toward(current_speed,wanted,dt*(2.5 if wanted>current_speed else 4.0))
	velocity=Vector3(direction*current_speed,0,0)
	move_and_slide()
	if direction*global_position.x>32.2:
		global_position=Vector3(-direction*31.5,0.0,fixed_z)
		current_speed=0.0


