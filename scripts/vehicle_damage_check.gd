extends SceneTree
const Vehicle=preload("res://scripts/vehicle.gd")
const Damage=preload("res://scripts/vehicle_damage.gd")
class ContactBody extends RigidBody3D:
	var damage:Node
	func _integrate_forces(state:PhysicsDirectBodyState3D)->void:
		if damage!=null:damage.capture_contacts(state)

func _initialize()->void:
	call_deferred("run")
func _shape(parent:CollisionObject3D,size:Vector3)->void:
	var c:=CollisionShape3D.new()
	var b:=BoxShape3D.new()
	b.size=size
	c.shape=b
	parent.add_child(c)
func run()->void:
	var car:RigidBody3D=Vehicle.new()
	root.add_child(car)
	car.freeze=true
	var sfx:=Damage.new()
	car.add_child(sfx)
	sfx.setup(car,car.shell_model)
	assert(sfx.status().candidate_meshes>8)
	var p:=Vector3(-0.2,0.25,-2.05)
	assert(not sfx.hit(p,Vector3.BACK,250.0))
	assert(sfx.hit(p,Vector3.BACK,2000.0))
	var first:Dictionary=sfx.status()
	assert(first.impact_count==1 and first.zones.front>0.0 and first.damaged_meshes>0 and first.peak_displacement_m>0.01)
	assert(sfx.hit(p,Vector3.BACK,14000.0))
	var second:Dictionary=sfx.status()
	assert(second.impact_count==2 and second.peak_displacement_m>first.peak_displacement_m and second.peak_displacement_m<=0.42001)
	assert(sfx.hit(Vector3(-0.84,0.15,0),Vector3.RIGHT,5000.0))
	assert(sfx.status().zones.left>0.0)
	var outer:=car.shell_model.find_child("V11_PanelSkin_front_left",true,false) as MeshInstance3D
	var backing:=car.shell_model.find_child("V11_PanelBacking_front_left",true,false) as MeshInstance3D
	if outer!=null and backing!=null:
		assert(outer in sfx.original_meshes and backing in sfx.original_meshes)
		assert(outer.mesh!=sfx.original_meshes[outer] and backing.mesh!=sfx.original_meshes[backing])
		print("DAMAGE PANEL COHERENCE PASS")
	sfx.reset()
	assert(sfx.status().damaged_meshes==0 and sfx.status().impact_count==0)
	for item in sfx.original_meshes:assert(item.mesh==sfx.original_meshes[item])
	print("DAMAGE DIRECT PASS candidates=",first.candidate_meshes," moderate=",first.peak_displacement_m," heavy=",second.peak_displacement_m)
	car.queue_free()
	await process_frame
	# Real wall collision with translated+rotated body proves world->local mapping.
	var body:=ContactBody.new()
	body.mass=1000.0
	body.gravity_scale=0.0
	body.contact_monitor=true
	body.max_contacts_reported=8
	body.continuous_cd=true
	root.add_child(body)
	body.position=Vector3(10,4,0)
	body.rotation.y=PI/2
	_shape(body,Vector3(1.63,.65,4.12))
	var shell:=Node3D.new()
	body.add_child(shell)
	var mi:=MeshInstance3D.new()
	var mesh:=BoxMesh.new();mesh.size=Vector3(1.7,.65,4.26)
	mesh.subdivide_width=12;mesh.subdivide_depth=24;mesh.subdivide_height=5
	mi.mesh=mesh
	var mat:=StandardMaterial3D.new();mat.resource_name="PBR / automotive metallic-flake clearcoat"
	mi.material_override=mat
	shell.add_child(mi)
	body.damage=Damage.new()
	body.add_child(body.damage)
	body.damage.setup(body,shell)
	var wall:=StaticBody3D.new()
	root.add_child(wall)
	wall.position=Vector3(4,4,0)
	_shape(wall,Vector3(.4,4,10))
	body.linear_velocity=Vector3(-12,0,0)
	for frame in range(120):
		await physics_frame
		if body.damage.status().collision_impacts>0:break
	var hit:Dictionary=body.damage.status()
	print("DAMAGE CONTACT ",hit)
	assert(hit.collision_impacts>0 and hit.zones.front>0.0 and hit.damaged_meshes>0)
	assert(hit.last_point.z<-1.0 and absf(hit.last_point.x)<1.30)
	body.queue_free();wall.queue_free()
	await process_frame
	print("VEHICLE DAMAGE PASS")
	quit()
