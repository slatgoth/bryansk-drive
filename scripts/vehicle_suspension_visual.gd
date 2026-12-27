extends Node3D
## Visual-only, reference-inspired Granta FL suspension. Local coordinates in
## metres. Reads the actual wheel-carrier transforms; never changes physics.
var car: Node3D
var corners: Array[Dictionary]=[]
var beam_cross: MeshInstance3D
var beam_lip: MeshInstance3D
var rack: MeshInstance3D
var crossbar: MeshInstance3D
var telemetry: Array[Dictionary]=[]
var initialized:=false
var black: StandardMaterial3D
var steel: StandardMaterial3D
var alloy: StandardMaterial3D
var rubber: StandardMaterial3D
var spring_paint: StandardMaterial3D

func setup(vehicle:Node3D)->void:
	car=vehicle
	name="SuspensionMechanics"
	if initialized:return
	if car.get("wheel_mounts").size()!=4 or car.get("wheel_visuals").size()!=4:return
	black=_material(Color("#33373a"),0.62,0.28)
	steel=_material(Color("#91999d"),0.32,0.78)
	alloy=_material(Color("#70777d"),0.50,0.61)
	rubber=_material(Color("#171a1c"),0.94,0.0)
	spring_paint=_material(Color("#344a52"),0.52,0.27)
	for i in range(4):
		var mount:Vector3=car.get("wheel_mounts")[i]
		var side:=signf(mount.x)
		var corner:=Node3D.new()
		corner.name=("Front" if i<2 else "Rear")+("Left" if side<0.0 else "Right")
		add_child(corner)
		var d:Dictionary={"mount":mount,"side":side,"front":i<2,"node":corner}
		d["knuckle"]=_sphere(corner,0.034,alloy,"HubCarrier")
		d["bearing"]=_cylinder(corner,0.048,alloy,"HubBearing")
		d["joint"]=_sphere(corner,0.024,rubber,"BallJoint")
		d["arm_a"]=_cylinder(corner,0.021,black,"ControlArmFront")
		d["arm_b"]=_cylinder(corner,0.019,black,"ControlArmRear")
		d["arm_web"]=_box(corner,Vector3(0.048,1.0,0.041),black,"PressedArmWeb")
		d["bushing_a"]=_cylinder(corner,0.034,rubber,"ChassisBushingA")
		d["bushing_b"]=_cylinder(corner,0.031,rubber,"ChassisBushingB")
		d["damper_body"]=_cylinder(corner,0.029 if i<2 else 0.022,black,"DamperBody")
		d["piston"]=_cylinder(corner,0.011 if i<2 else 0.008,steel,"PistonRod")
		d["dust_boot"]=_bellows(corner,0.024 if i<2 else 0.019,rubber,"DamperDustBoot")
		d["upper_mount"]=_cylinder(corner,0.060 if i<2 else 0.042,black,"BodyTopMount")
		d["upper_washer"]=_cylinder(corner,0.035 if i<2 else 0.025,steel,"TopMountWasher")
		d["spring_lower"]=_cylinder(corner,0.066 if i<2 else 0.073,black,"LowerSpringSeat")
		d["spring_upper"]=_cylinder(corner,0.066 if i<2 else 0.073,black,"UpperSpringSeat")
		d["spring"]=_spring(corner,0.054 if i<2 else 0.061,0.0065 if i<2 else 0.0068,6.0 if i<2 else 6.5)
		if i<2:
			d["tie"]=_cylinder(corner,0.010,steel,"SteeringTieRod")
			d["tie_boot"]=_bellows(corner,0.020,rubber,"SteeringRackBellows")
			d["tie_joint"]=_sphere(corner,0.015,alloy,"SteeringRodEnd")
			d["halfshaft"]=_cylinder(corner,0.014,steel,"DriveHalfshaft")
			d["cv_inner"]=_bellows(corner,0.030,rubber,"InnerCVBoot")
			d["cv_outer"]=_bellows(corner,0.028,rubber,"OuterCVBoot")
			d["stabilizer_link"]=_cylinder(corner,0.009,steel,"StabilizerDropLink")
		corners.append(d)
		telemetry.append({})
	var front_z:float=car.get("wheel_mounts")[0].z
	rack=_cylinder(self,0.024,black,"SteeringRack")
	_link(rack,Vector3(-0.37,-0.05,front_z+0.12),Vector3(0.37,-0.05,front_z+0.12))
	crossbar=_cylinder(self,0.013,black,"FrontAntiRollBar")
	_link(crossbar,Vector3(-0.47,-0.10,front_z+0.29),Vector3(0.47,-0.10,front_z+0.29))
	beam_cross=_box(self,Vector3(0.055,1.0,0.085),black,"RearTwistBeam")
	beam_lip=_box(self,Vector3(0.018,1.0,0.098),alloy,"RearBeamPressedLip")
	initialized=true
	update_visuals()

func _material(color:Color,rough:float,metal:float)->StandardMaterial3D:
	var m:=StandardMaterial3D.new()
	m.albedo_color=color
	m.roughness=rough
	m.metallic=metal
	return m

func _mesh(parent:Node3D,model:Mesh,mat:Material,label:String)->MeshInstance3D:
	var part:=MeshInstance3D.new()
	part.name=label
	part.mesh=model
	part.material_override=mat
	part.layers=2 # player-only geometry: no recursive live mirror rendering
	part.gi_mode=GeometryInstance3D.GI_MODE_DYNAMIC
	parent.add_child(part)
	return part

func _cylinder(parent:Node3D,radius:float,mat:Material,label:String)->MeshInstance3D:
	var model:=CylinderMesh.new()
	model.top_radius=radius
	model.bottom_radius=radius
	model.height=1.0
	model.radial_segments=24
	model.rings=1
	return _mesh(parent,model,mat,label)

func _sphere(parent:Node3D,radius:float,mat:Material,label:String)->MeshInstance3D:
	var model:=SphereMesh.new()
	model.radius=radius;model.height=radius*2.0
	model.radial_segments=20;model.rings=10
	return _mesh(parent,model,mat,label)

func _box(parent:Node3D,size:Vector3,mat:Material,label:String)->MeshInstance3D:
	var model:=BoxMesh.new()
	model.size=size
	return _mesh(parent,model,mat,label)

func _link(part:MeshInstance3D,a:Vector3,b:Vector3)->void:
	var delta:=b-a
	var length:=maxf(delta.length(),0.001)
	part.position=(a+b)*0.5
	if delta.length_squared()>0.0000001:
		part.quaternion=Quaternion(Vector3.UP,delta.normalized())
	part.scale=Vector3(1.0,length,1.0)

func _spring(parent:Node3D,radius:float,wire:float,turns:float)->MeshInstance3D:
	# Helical centerline along a normalized Y axis; each wire has real circular
	# section. Scaling Y animates coil pitch, not rigid translation of a spring.
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const SEGMENTS:=160
	const AROUND:=8
	for j in range(SEGMENTS):
		for k in range(AROUND):
			for idx:Vector2i in [Vector2i(j,k),Vector2i(j+1,k),Vector2i(j+1,k+1),Vector2i(j,k),Vector2i(j+1,k+1),Vector2i(j,k+1)]:
				var u:=float(idx.x)/SEGMENTS
				var a:=TAU*turns*u
				var b:=TAU*float(idx.y)/AROUND
				var radial:=Vector3(cos(a),0,sin(a))
				var axis:=Vector3(-sin(a),0.30/maxf(TAU*turns*radius,0.001),cos(a)).normalized()
				var across:=axis.cross(radial).normalized()
				var n:Vector3=radial*cos(b)+across*sin(b)
				var p:Vector3=radial*radius+Vector3.UP*(u-0.5)+Vector3(n.x*wire,n.y*wire/0.30,n.z*wire)
				st.set_normal(n)
				st.add_vertex(p)
	var m:=spring_paint.duplicate() as StandardMaterial3D
	m.cull_mode=BaseMaterial3D.CULL_DISABLED
	return _mesh(parent,st.commit(),m,"CoilSpring")

func _bellows(parent:Node3D,radius:float,mat:Material,label:String)->MeshInstance3D:
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const N:=24
	const M:=20
	for j in range(N):
		for k in range(M):
			for idx:Vector2i in [Vector2i(j,k),Vector2i(j+1,k),Vector2i(j+1,k+1),Vector2i(j,k),Vector2i(j+1,k+1),Vector2i(j,k+1)]:
				var u:=float(idx.x)/N
				var a:=TAU*float(idx.y)/M
				var r:=radius*(0.78+0.22*sin(PI*float(idx.x%4)/4.0))
				st.add_vertex(Vector3(cos(a)*r,u-0.5,sin(a)*r))
	st.generate_normals()
	var dm:=mat.duplicate() as StandardMaterial3D
	dm.cull_mode=BaseMaterial3D.CULL_DISABLED
	return _mesh(parent,st.commit(),dm,label)

func _shock(d:Dictionary,low:Vector3,top:Vector3)->float:
	var axis:Vector3=(top-low).normalized()
	var length:=top.distance_to(low)
	var body_end:=low+axis*minf(0.205 if d.front else 0.16,length*0.67)
	_link(d.damper_body,low,body_end)
	_link(d.piston,body_end-axis*0.014,top)
	_link(d.dust_boot,body_end-axis*0.019,body_end+axis*minf((top-body_end).length()*0.76,0.11))
	_link(d.upper_mount,top-axis*0.018,top+axis*0.003)
	_link(d.upper_washer,top+axis*0.003,top+axis*0.012)
	return length

func _coil(d:Dictionary,low:Vector3,top:Vector3)->float:
	var axis:Vector3=(top-low).normalized()
	_link(d.spring,low,top)
	_link(d.spring_lower,low-axis*0.009,low+axis*0.006)
	_link(d.spring_upper,top-axis*0.006,top+axis*0.010)
	return low.distance_to(top)

func update_visuals()->void:
	if not initialized or not is_instance_valid(car):return
	var wheels:Array=car.get("wheel_visuals")
	var rear_points:Array[Vector3]=[]
	for i in range(4):
		var d:=corners[i]
		var center:Vector3=wheels[i].position
		var mount:Vector3=d.mount
		# Before the first solver update wheel carriers sit at zero.
		if absf(center.x)<0.35:center=mount-Vector3.UP*0.40
		var side:float=d.side
		var steer:float=wheels[i].rotation.y if i<2 else 0.0
		var bias:=Basis(Vector3.UP,steer)
		var inboard:=bias*Vector3(-side*0.104,0,0)
		var upright:=center+inboard
		var bearing_a:=center+bias*Vector3(-side*0.110,0,0)
		var bearing_b:=center+bias*Vector3(-side*0.042,0,0)
		d.knuckle.position=upright
		_link(d.bearing,bearing_a,bearing_b)
		var lower:Vector3=upright+Vector3(0,-0.037,0)
		d.joint.position=lower
		var arm_a:Vector3
		var arm_b:Vector3
		var shock_length:=0.0
		var spring_length:=0.0
		if i<2:
			# McPherson strut mounts directly on steering upright; fixed upper tower.
			var strut_low:=upright+Vector3(0,0.028,0)
			var top:=Vector3(side*0.49,0.277,mount.z+0.019)
			shock_length=_shock(d,strut_low,top)
			var axis:Vector3=(top-strut_low).normalized()
			spring_length=_coil(d,strut_low+axis*minf(0.135,shock_length*0.47),top-axis*0.019)
			arm_a=Vector3(side*0.29,-0.09,mount.z-0.08)
			arm_b=Vector3(side*0.34,-0.09,mount.z+0.25)
			var rack_tip:=Vector3(side*0.36,-0.05,mount.z+0.12)
			var rod_tip:=upright+bias*Vector3(-side*0.007,0.002,0.104)
			_link(d.tie,rack_tip,rod_tip)
			_link(d.tie_boot,rack_tip,rack_tip.lerp(rod_tip,0.28))
			d.tie_joint.position=rod_tip
			var cv_start:=Vector3(side*0.20,-0.025,mount.z+0.015)
			_link(d.halfshaft,cv_start,upright)
			_link(d.cv_inner,cv_start,cv_start.lerp(upright,0.24))
			_link(d.cv_outer,upright.lerp(cv_start,0.20),upright)
			_link(d.stabilizer_link,Vector3(side*0.47,-0.10,mount.z+0.29),lower+Vector3(0,0.10,0.025))
		else:
			# Rear driven by the existing independent ray contacts visually; the
			# actual beam/arms are coupled mesh endpoints, not separate colliders.
			arm_a=Vector3(side*0.48,-0.12,mount.z-0.56)
			arm_b=arm_a+Vector3(-side*0.066,0,0.025)
			var shock_low:=upright+Vector3(-side*0.026,0.004,0.092)
			var shock_top:=Vector3(side*0.50,0.261,mount.z+0.145)
			shock_length=_shock(d,shock_low,shock_top)
			# Granta rear coil sits around the telescopic damper: welded lower
			# spring plate on its body, upper rubber seat against the wheel well.
			var rear_axis:Vector3=(shock_top-shock_low).normalized()
			spring_length=_coil(d,shock_low+rear_axis*minf(0.13,shock_length*0.46),shock_top-rear_axis*0.019)
			rear_points.append(lower+Vector3(-side*0.023,0.018,-0.22))
		_link(d.arm_a,arm_a,lower)
		_link(d.arm_b,arm_b,lower)
		_link(d.arm_web,(arm_a+arm_b)*0.5,lower)
		_link(d.bushing_a,arm_a+Vector3(-0.025,0,0),arm_a+Vector3(0.025,0,0))
		_link(d.bushing_b,arm_b+Vector3(-0.025,0,0),arm_b+Vector3(0.025,0,0))
		telemetry[i]={"travel":mount.y-center.y,"steer":steer,"shock_length":shock_length,"spring_length":spring_length,"hub":center}
	if rear_points.size()==2:
		_link(beam_cross,rear_points[0],rear_points[1])
		_link(beam_lip,rear_points[0]+Vector3(0,-0.017,0),rear_points[1]+Vector3(0,-0.017,0))

func status()->Dictionary:
	return {"initialized":initialized,"corners":telemetry.duplicate(true),"rear_beam_length":beam_cross.scale.y if is_instance_valid(beam_cross) else 0.0}
