extends Node
## DriveLab 1.1: original shell quads split into hinged panels; visual only.
## All positions in the pre-existing scaled shell coordinate system.
const IDS: Array[String] = ["hood","trunk","front_left","front_right","rear_left","rear_right"]
const HOOD_START:float=-1.99
const HOOD_END:float=-0.92
const BOOT_START:float=1.20
const FRONT_START:float=-0.865
const DOOR_MID:float=0.12
const REAR_END:float=0.947
var car
var shell:Node3D
var paint:Material
var black:Material
var metal:Material
var rubber:Material
var dark:Material
var panel_pivots:Dictionary={}
var panel_anchors:Dictionary={}
var panel_surfaces:Dictionary={}
var panel_inner:Dictionary={}
var edge_maps:Dictionary={}
var target_angles:Dictionary={}
var open_angles:Dictionary={}
var skin_meshes:Dictionary={}
var bay_root:Node3D
var support_links:Array[Dictionary]=[]
var fan_pivot:Node3D
var fan_speed:float=0.0

func setup(vehicle,body_shell:Node3D,paint_mat:Material,black_mat:Material,metal_mat:Material)->void:
	car=vehicle
	shell=body_shell
	paint=paint_mat.duplicate()
	paint.cull_mode=BaseMaterial3D.CULL_DISABLED
	black=black_mat
	metal=metal_mat
	rubber=car.material(Color("#171a1c"),0.94)
	dark=car.material(Color("#34373a"),0.85)
	_create("hood",Vector3(0,0.49,HOOD_END),deg_to_rad(63.0))
	_create("trunk",Vector3(0,0.49,BOOT_START),deg_to_rad(-64.0))
	for side:float in [-1.0,1.0]:
		_create(_door_id(side,true),Vector3(side*0.78,0.15,FRONT_START),side*deg_to_rad(67.0))
		_create(_door_id(side,false),Vector3(side*0.78,0.15,DOOR_MID),side*deg_to_rad(65.0))
	bay_root=Node3D.new()
	bay_root.name="V11_StationaryServiceBays"
	bay_root.set_meta("damageable_panel",false)
	shell.add_child(bay_root)
	_build_bays()
	_build_support_links()
	_update_support_links()

func _door_id(side:float,front:bool)->String:
	return ("front_" if front else "rear_")+("left" if side<0.0 else "right")

func _create(id:String,hinge:Vector3,angle:float)->void:
	var pivot:=Node3D.new()
	pivot.name="V11_Hinge_"+id
	pivot.position=hinge
	shell.add_child(pivot)
	var anchor:=Node3D.new()
	anchor.name="V11_PanelAnchor_"+id
	anchor.position=-hinge
	pivot.add_child(anchor)
	panel_pivots[id]=pivot
	panel_anchors[id]=anchor
	open_angles[id]=angle
	target_angles[id]=0.0
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	panel_surfaces[id]=st
	var inside:=SurfaceTool.new()
	inside.begin(Mesh.PRIMITIVE_TRIANGLES)
	panel_inner[id]=inside
	edge_maps[id]={}

func door_parent(side:float,front:bool)->Node3D:
	return panel_anchors[_door_id(side,front)]

func lid_parent(id:String)->Node3D:
	return panel_anchors[id]

func _panel_for(z0:float,z1:float,j:int,subdiv:int)->String:
	if j>=6*subdiv and j<10*subdiv:
		if z0>=HOOD_START-0.00001 and z1<=HOOD_END+0.00001:return "hood"
		if z0>=BOOT_START-0.00001:return "trunk"
	if (j>=2*subdiv and j<6*subdiv) or (j>=10*subdiv and j<14*subdiv):
		var side:float=-1.0 if j<6*subdiv else 1.0
		if z0>=FRONT_START-0.00001 and z1<=DOOR_MID+0.00001:return _door_id(side,true)
		if z0>=DOOR_MID-0.00001 and z1<=REAR_END+0.00001:return _door_id(side,false)
	return ""

func _offset(id:String)->Vector3:
	if id=="hood" or id=="trunk":return Vector3(0,-0.018,0)
	return Vector3(0.021 if id.ends_with("left") else -0.021,0,0)

func _edge_key(a:Vector3,b:Vector3)->String:
	var sa:=str(a.snapped(Vector3.ONE*0.00001))
	var sb:=str(b.snapped(Vector3.ONE*0.00001))
	return sa+"|"+sb if sa<sb else sb+"|"+sa

func add_skin_quad(z0:float,z1:float,j:int,subdiv:int,points:Array)->bool:
	var id:=_panel_for(z0,z1,j,subdiv)
	if id.is_empty():return false
	var outer:SurfaceTool=panel_surfaces[id]
	var inner:SurfaceTool=panel_inner[id]
	var off:=_offset(id)
	for index in [0,1,2,0,2,3]:
		outer.add_vertex(points[index])
	for index in [0,2,1,0,3,2]:
		inner.add_vertex(points[index]+off)
	var edges:Dictionary=edge_maps[id]
	for k in range(4):
		var a:Vector3=points[k]
		var b:Vector3=points[(k+1)%4]
		var key:=_edge_key(a,b)
		if edges.has(key):edges.erase(key)
		else:edges[key]=[a,b]
	return true

func finish_skin()->void:
	var inner_mat:=paint.duplicate() as StandardMaterial3D
	inner_mat.albedo_color=Color("#474e54")
	inner_mat.roughness=0.75
	for id in IDS:
		var outer:SurfaceTool=panel_surfaces[id]
		var inner:SurfaceTool=panel_inner[id]
		var off:=_offset(id)
		for edge in edge_maps[id].values():
			var a:Vector3=edge[0]
			var b:Vector3=edge[1]
			for v:Vector3 in [a,b,b+off,a,b+off,a+off]:inner.add_vertex(v)
		outer.generate_normals()
		inner.generate_normals()
		var anchor:Node3D=panel_anchors[id]
		var surface:MeshInstance3D=car.mesh(anchor,outer.commit(),Vector3.ZERO,paint)
		surface.layers=6
		surface.name="V11_PanelSkin_"+id
		surface.set_meta("damageable_panel",true)
		skin_meshes[id]=surface
		var backing:MeshInstance3D=car.mesh(anchor,inner.commit(),Vector3.ZERO,inner_mat)
		backing.name="V11_PanelBacking_"+id
		backing.set_meta("damageable_panel",false)
		# Thin, physical perimeter seals (one mesh per panel, no hundreds of nodes).
		var seal:=SurfaceTool.new()
		seal.begin(Mesh.PRIMITIVE_TRIANGLES)
		for edge in edge_maps[id].values():
			var a:Vector3=edge[0]
			var b:Vector3=edge[1]
			# Narrow offset band lies on the skin and visually separates jambs when shut.
			var out:Vector3=Vector3.UP if id in ["hood","trunk"] else Vector3(-1 if id.ends_with("left") else 1,0,0)
			var tangent:Vector3=(b-a).normalized()
			var w:Vector3=out.cross(tangent).normalized()*0.0016
			var shift:=out*0.0015
			for v:Vector3 in [a-w+shift,b-w+shift,b+w+shift,a-w+shift,b+w+shift,a+w+shift]:
				seal.set_normal(out)
				seal.add_vertex(v)
		var seal_mat:=rubber.duplicate() as StandardMaterial3D
		seal_mat.cull_mode=BaseMaterial3D.CULL_DISABLED
		var seal_mesh:MeshInstance3D=car.mesh(anchor,seal.commit(),Vector3.ZERO,seal_mat)
		seal_mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		seal_mesh.name="V11_Shutline_"+id
		_build_panel_reinforcement(id,anchor)
	panel_surfaces.clear()
	panel_inner.clear()
	edge_maps.clear()

func _clip(points:Array[Vector2],axis:int,value:float,keep_greater:bool)->Array[Vector2]:
	var out:Array[Vector2]=[]
	if points.is_empty():return out
	for k in range(points.size()):
		var a:Vector2=points[k]
		var b:Vector2=points[(k+1)%points.size()]
		var aa:float=a[axis]-value
		var bb:float=b[axis]-value
		var ai:bool=aa>=-0.000001 if keep_greater else aa<=0.000001
		var bi:bool=bb>=-0.000001 if keep_greater else bb<=0.000001
		if ai:out.append(a)
		if ai!=bi and absf(aa-bb)>0.000001:out.append(a.lerp(b,aa/(aa-bb)))
	return out

func rear_cap(cap:Array[Vector2],carmat:Material)->void:
	# Leave lower bumper and lamp wings fixed; centre upper boot face follows lid.
	var left:=_clip(cap,0,-0.495,false)
	var right:=_clip(cap,0,0.495,true)
	var middle:=_clip(_clip(cap,0,-0.495,true),0,0.495,false)
	var bottom:=_clip(middle,1,0.022,false)
	var top:=_clip(middle,1,0.022,true)
	for points in [left,right,bottom]:
		if points.size()>=3:
			var fixed:MeshInstance3D=car._fl_face(shell,points,1,0.0,carmat,6)
			fixed.layers=6
	if top.size()>=3:
		var cap_mesh:MeshInstance3D=car._fl_face(lid_parent("trunk"),top,1,0.0,carmat,8)
		cap_mesh.layers=6
		cap_mesh.name="V11_PanelSkin_trunk_rear"
		cap_mesh.set_meta("damageable_panel",true)
		var lining:MeshInstance3D=car._fl_face(lid_parent("trunk"),top,1,-0.023,dark,6)
		lining.set_meta("damageable_panel",false)

func _round(parent:Node3D,p:Vector3,size:Vector3,r:float,mat:Material,label:String)->MeshInstance3D:
	var m:MeshInstance3D=car._cabin_bevel(parent,p,size,r,mat)
	m.name=label
	m.set_meta("damageable_panel",false)
	return m

func _beam(parent:Node3D,a:Vector3,b:Vector3,w:float,d:float,mat:Material)->MeshInstance3D:
	var m:MeshInstance3D=car.beam(parent,a,b,w,d,mat)
	m.set_meta("damageable_panel",false)
	return m

func _tube(parent:Node3D,a:Vector3,b:Vector3,radius:float,mat:Material)->void:
	var cy:=CylinderMesh.new()
	cy.top_radius=radius
	cy.bottom_radius=radius
	cy.height=a.distance_to(b)
	cy.radial_segments=24
	var m:MeshInstance3D=car.mesh(parent,cy,(a+b)*0.5,mat)
	m.quaternion=Quaternion(Vector3.UP,(b-a).normalized())
	m.set_meta("damageable_panel",false)

func _hose(points:Array[Vector3],radius:float,mat:Material)->void:
	for j in range(points.size()-1):_tube(bay_root,points[j],points[j+1],radius,mat)

func _build_bays()->void:
	var cast:Material=car.material(Color("#6d7376"),0.72,0.5)
	var aluminum:Material=car.material(Color("#979a99"),0.50,0.75)
	var plastic:Material=car.material(Color("#28292a"),0.82)
	var red:Material=car.material(Color("#a63d2b"),0.58)
	var blue:Material=car.material(Color("#2e628b"),0.68)
	var translucent:Material=car.material(Color("#b5b69d"),0.76)
	var cloth:=preload("res://scripts/cabin_materials.gd").make("Luggage carpet",Color("#414447"),0.95,"fabric",4.0,0.18)
	_round(bay_root,Vector3(0,-0.28,-1.47),Vector3(1.20,0.065,1.02),0.025,dark,"Engine undertray")
	_round(bay_root,Vector3(0,0.04,-0.95),Vector3(1.24,0.46,0.055),0.018,dark,"Firewall bulkhead")
	for side:float in [-1.0,1.0]:
		_round(bay_root,Vector3(side*0.61,0.015,-1.47),Vector3(0.09,0.52,1.03),0.045,paint,"Inner fender")
		var tower:=CylinderMesh.new()
		tower.top_radius=0.108;tower.bottom_radius=0.138;tower.height=0.22;tower.radial_segments=40
		car.mesh(bay_root,tower,Vector3(side*0.49,0.16,-1.25),paint)
		var mount:=CylinderMesh.new()
		mount.top_radius=0.062;mount.bottom_radius=0.062;mount.height=0.014;mount.radial_segments=32
		car.mesh(bay_root,mount,Vector3(side*0.49,0.277,-1.25),cast)
		for dz in [-0.043,0.043]:_round(bay_root,Vector3(side*0.49,0.288,-1.25+dz),Vector3(0.018,0.012,0.017),0.003,aluminum,"Strut nut")
	# Transverse compact 8-valve engine and gearbox, separate block/head/sump.
	_round(bay_root,Vector3(-0.09,-0.045,-1.47),Vector3(0.57,0.33,0.48),0.042,cast,"Cast engine block")
	_round(bay_root,Vector3(-0.09,0.12,-1.47),Vector3(0.60,0.12,0.48),0.024,aluminum,"Cylinder head")
	_round(bay_root,Vector3(-0.09,0.219,-1.47),Vector3(0.50,0.082,0.35),0.026,plastic,"8V rocker cover")
	_round(bay_root,Vector3(-0.10,-0.218,-1.48),Vector3(0.44,0.095,0.34),0.020,cast,"Oil sump")
	_round(bay_root,Vector3(0.34,-0.08,-1.47),Vector3(0.28,0.37,0.37),0.068,cast,"Transaxle case")
	for j in range(8):
		var zz:float=-1.64+float(j)*0.048
		_round(bay_root,Vector3(-0.36,-0.005,zz),Vector3(0.028,0.21,0.013),0.004,aluminum,"Cooling rib")
	for i in range(5):
		_round(bay_root,Vector3(-0.26+float(i)*0.086,0.262,-1.47),Vector3(0.012,0.013,0.28),0.004,plastic,"Rocker cover rib")
	var oil:=CylinderMesh.new()
	oil.top_radius=0.040;oil.bottom_radius=0.040;oil.height=0.024;oil.radial_segments=48
	car.mesh(bay_root,oil,Vector3(-0.23,0.27,-1.38),plastic)
	var warning:Label3D=car.label3(bay_root,Vector3(-0.073,0.266,-1.49),"LADA  1.6  8V",0.00048)
	warning.rotation.x=-PI/2.0
	warning.modulate=Color("#a3a6a7")
	# Radiator, fan shroud and dense horizontal fins.
	_round(bay_root,Vector3(0,-0.02,-1.89),Vector3(1.06,0.46,0.082),0.014,plastic,"Radiator shroud")
	_round(bay_root,Vector3(0,-0.02,-1.845),Vector3(0.90,0.36,0.045),0.004,cast,"Radiator core")
	for j in range(18):
		_round(bay_root,Vector3(0,-0.18+float(j)*0.019,-1.815),Vector3(0.88,0.006,0.012),0.002,aluminum,"Radiator fin")
	var fan_shroud:=TorusMesh.new()
	fan_shroud.inner_radius=0.144
	fan_shroud.outer_radius=0.156
	fan_shroud.rings=64
	fan_shroud.ring_segments=12
	var shroud:MeshInstance3D=car.mesh(bay_root,fan_shroud,Vector3(0.13,-0.02,-1.778),plastic)
	shroud.rotation.x=PI/2.0
	shroud.name="Radiator fan shroud"
	shroud.set_meta("damageable_panel",false)
	fan_pivot=Node3D.new()
	fan_pivot.name="V11_RadiatorFanRotor"
	fan_pivot.position=Vector3(0.13,-0.02,-1.765)
	bay_root.add_child(fan_pivot)
	var hub:=CylinderMesh.new()
	hub.top_radius=0.038
	hub.bottom_radius=0.043
	hub.height=0.023
	hub.radial_segments=40
	var hub_mesh:MeshInstance3D=car.mesh(fan_pivot,hub,Vector3.ZERO,plastic)
	hub_mesh.rotation.x=PI/2.0
	for j in range(7):
		var a:float=TAU*float(j)/7.0
		var blade:MeshInstance3D=_round(fan_pivot,Vector3(cos(a)*0.086,sin(a)*0.086,0),Vector3(0.115,0.036,0.012),0.005,cast,"Cooling fan blade")
		blade.rotation.z=a+0.35
	# Battery with terminals, hold-down bracket, colored cable leads.
	_round(bay_root,Vector3(0.39,0.115,-1.72),Vector3(0.235,0.222,0.178),0.018,plastic,"12V battery")
	_round(bay_root,Vector3(0.39,0.232,-1.72),Vector3(0.24,0.025,0.18),0.008,dark,"Battery lid")
	_round(bay_root,Vector3(0.39,0.247,-1.72),Vector3(0.21,0.016,0.021),0.005,cast,"Hold-down bracket")
	for xx in [0.31,0.47]:
		_tube(bay_root,Vector3(xx,0.245,-1.665),Vector3(xx,0.273,-1.665),0.019,aluminum)
	_hose([Vector3(0.31,0.27,-1.665),Vector3(0.27,0.29,-1.62),Vector3(0.26,0.24,-1.53),Vector3(0.15,0.17,-1.52)],0.009,red)
	_hose([Vector3(0.47,0.27,-1.665),Vector3(0.54,0.27,-1.65),Vector3(0.55,0.12,-1.61)],0.008,rubber)
	_round(bay_root,Vector3(-0.43,0.14,-1.68),Vector3(0.22,0.21,0.22),0.036,plastic,"Air filter box")
	for j in range(5):_round(bay_root,Vector3(-0.43,0.253,-1.76+float(j)*0.032),Vector3(0.19,0.012,0.008),0.003,plastic,"Airbox rib")
	_hose([Vector3(-0.37,0.18,-1.58),Vector3(-0.34,0.21,-1.53),Vector3(-0.29,0.23,-1.45),Vector3(-0.26,0.22,-1.39)],0.037,rubber)
	_round(bay_root,Vector3(-0.47,0.16,-1.05),Vector3(0.18,0.17,0.16),0.045,translucent,"Coolant expansion tank")
	_tube(bay_root,Vector3(-0.47,0.24,-1.05),Vector3(-0.47,0.265,-1.05),0.039,plastic)
	_round(bay_root,Vector3(0.48,0.14,-1.02),Vector3(0.15,0.16,0.14),0.032,translucent,"Washer bottle")
	_tube(bay_root,Vector3(0.48,0.22,-1.02),Vector3(0.48,0.25,-1.02),0.034,blue)
	_hose([Vector3(-0.47,0.12,-1.11),Vector3(-0.51,0.02,-1.23),Vector3(-0.50,0.01,-1.66),Vector3(-0.43,0.09,-1.80)],0.018,rubber)
	_hose([Vector3(0.36,0.11,-1.81),Vector3(0.25,0.14,-1.73),Vector3(0.16,0.12,-1.63)],0.025,rubber)
	# Carpeted boot with stamped wheel tub underneath removable luggage floor.
	_round(bay_root,Vector3(0,-0.23,1.62),Vector3(1.22,0.055,0.80),0.022,cloth,"Luggage floor")
	_round(bay_root,Vector3(0,0.045,1.15),Vector3(1.24,0.57,0.05),0.024,cloth,"Rear seat bulkhead")
	for side:float in [-1.0,1.0]:
		_round(bay_root,Vector3(side*0.57,0.015,1.56),Vector3(0.17,0.45,0.82),0.075,cloth,"Luggage wheel arch liner")
	_round(bay_root,Vector3(0,-0.09,2.025),Vector3(1.10,0.30,0.045),0.016,cloth,"Luggage rear sill")
	# A visible shallow recessed spare-wheel floor contour and jack pocket.
	var tub:=TorusMesh.new()
	tub.inner_radius=0.257;tub.outer_radius=0.279;tub.rings=64;tub.ring_segments=12
	car.mesh(bay_root,tub,Vector3(0,-0.193,1.64),cloth)
	_round(bay_root,Vector3(0,-0.19,1.90),Vector3(0.16,0.012,0.045),0.005,plastic,"Luggage floor pull tab")
	for side:float in [-1.0,1.0]:
		# Fixed jamb and hinge anchors in opening; no collision/physics change.
		_round(bay_root,Vector3(side*0.765,-0.25,0.045),Vector3(0.055,0.10,1.81),0.020,paint,"Door sill jamb")
		_round(bay_root,Vector3(side*0.75,0.11,DOOR_MID),Vector3(0.085,0.60,0.075),0.022,paint,"B pillar lower")
		for z in [FRONT_START,DOOR_MID]:
			for y in [-0.17,0.27]:
				_round(bay_root,Vector3(side*0.75,y,z),Vector3(0.080,0.065,0.035),0.009,cast,"Door hinge fixed leaf")
				_tube(bay_root,Vector3(side*0.78,y-0.044,z),Vector3(side*0.78,y+0.044,z),0.012,aluminum)

func _build_panel_reinforcement(id:String,anchor:Node3D)->void:
	if id=="hood":
		for side:float in [-1.0,1.0]:
			_beam(anchor,Vector3(side*0.49,0.41,-0.99),Vector3(side*0.27,0.32,-1.92),0.040,0.017,dark)
			_round(anchor,Vector3(side*0.44,0.43,-0.95),Vector3(0.12,0.037,0.13),0.012,metal,"Bonnet hinge leaf")
		_round(anchor,Vector3(0,0.319,-1.94),Vector3(0.11,0.027,0.08),0.011,metal,"Bonnet latch hook")
	elif id=="trunk":
		for side:float in [-1.0,1.0]:
			_beam(anchor,Vector3(side*0.43,0.43,1.24),Vector3(side*0.36,0.33,1.97),0.041,0.019,dark)
			_round(anchor,Vector3(side*0.40,0.43,1.23),Vector3(0.12,0.041,0.11),0.014,metal,"Boot hinge leaf")
		_round(anchor,Vector3(0,0.18,2.08),Vector3(0.10,0.07,0.035),0.010,metal,"Boot latch")
	else:
		var side:float=-1.0 if id.ends_with("left") else 1.0
		var start:float=FRONT_START if id.begins_with("front") else DOOR_MID
		var end:float=DOOR_MID if id.begins_with("front") else REAR_END
		for y in [-0.17,0.27]:
			_round(anchor,Vector3(side*0.77,y,start+0.035),Vector3(0.048,0.055,0.080),0.009,metal,"Door hinge moving leaf")
		_round(anchor,Vector3(side*0.775,0.11,end-0.025),Vector3(0.032,0.075,0.04),0.009,metal,"Door latch")

# Telescoping visual links: the fixed lower joint stays in shell space,
# while the upper joint is evaluated from the actual animated panel anchor.
func _unit_link(radius:float,mat:Material,label:String)->MeshInstance3D:
	var cy:=CylinderMesh.new()
	cy.top_radius=radius
	cy.bottom_radius=radius
	cy.height=1.0
	cy.radial_segments=24
	var part:MeshInstance3D=car.mesh(bay_root,cy,Vector3.ZERO,mat)
	part.name=label
	part.set_meta("damageable_panel",false)
	return part

func _joint(parent:Node3D,p:Vector3,r:float,mat:Material,label:String)->MeshInstance3D:
	var sphere:=SphereMesh.new()
	sphere.radius=r
	sphere.height=2.0*r
	sphere.radial_segments=24
	sphere.rings=12
	var part:MeshInstance3D=car.mesh(parent,sphere,p,mat)
	part.name=label
	part.set_meta("damageable_panel",false)
	return part

func _support_link(id:String,lower:Vector3,upper:Vector3,large:float,small:float,link_name:String)->void:
	var casing_mat:Material=car.material(Color("#343a40"),0.54,0.28)
	var rod_mat:Material=car.material(Color("#a9b0b0"),0.39,0.85)
	var base:MeshInstance3D=_unit_link(large,casing_mat,link_name+" casing")
	var rod:MeshInstance3D=_unit_link(small,rod_mat,link_name+" rod")
	_joint(bay_root,lower,large*1.35,casing_mat,link_name+" fixed ball")
	_joint(panel_anchors[id],upper,large*1.25,casing_mat,link_name+" lid ball")
	support_links.append({"id":id,"lower":lower,"upper":upper,"casing":base,"rod":rod,"name":link_name})

func _build_support_links()->void:
	# Single bonnet support, plus compact hinge links. Positions remain inside
	# the inner fender and bonnet reinforcement at every animation angle.
	_support_link("hood",Vector3(-0.56,0.218,-1.62),Vector3(-0.54,0.418,-1.30),0.010,0.0055,"Bonnet support")
	for side:float in [-1.0,1.0]:
		_support_link("hood",Vector3(side*0.44,0.35,-0.997),Vector3(side*0.44,0.43,-0.955),0.009,0.0065,"Bonnet hinge")
		_support_link("trunk",Vector3(side*0.47,0.13,1.52),Vector3(side*0.43,0.402,1.47),0.011,0.0058,"Boot lid support")
		_support_link("trunk",Vector3(side*0.40,0.35,1.18),Vector3(side*0.40,0.43,1.235),0.009,0.0065,"Boot hinge")

func _span_link(part:MeshInstance3D,from:Vector3,to:Vector3)->void:
	var delta:=to-from
	var length:=delta.length()
	part.visible=length>0.001
	if length<=0.001:return
	part.position=(from+to)*0.5
	part.quaternion=Quaternion(Vector3.UP,delta/length)
	part.scale=Vector3(1,length,1)

func _update_support_links()->void:
	for link in support_links:
		var anchor:Node3D=panel_anchors[link.id]
		var fixed:Vector3=link.lower
		var moving:Vector3=bay_root.to_local(anchor.to_global(link.upper))
		var join:Vector3=fixed.lerp(moving,0.62)
		_span_link(link.casing,fixed,join)
		_span_link(link.rod,fixed.lerp(moving,0.47),moving)

func set_open(id:String,enabled:bool)->bool:
	if not panel_pivots.has(id):return false
	if enabled and (car.speed_kmh()>1.0 or not car.handbrake):return false
	target_angles[id]=open_angles[id] if enabled else 0.0
	return true

func toggle(id:String)->bool:
	if not target_angles.has(id):return false
	return set_open(id,absf(float(target_angles[id]))<0.001)

func update(dt:float)->void:
	for id in IDS:
		var pivot:Node3D=panel_pivots[id]
		var angle:float=float(target_angles[id])
		if id in ["hood","trunk"]:pivot.rotation.x=move_toward(pivot.rotation.x,angle,dt*1.65)
		else:pivot.rotation.y=move_toward(pivot.rotation.y,angle,dt*1.85)
	_update_support_links()
	# Visual electric fan proxy only; no cooling/torque effect. Smooth run-down.
	if fan_pivot!=null:
		var desired:float=clampf(15.0+float(car.rpm)*0.009,15.0,62.0) if car.running else 0.0
		fan_speed=move_toward(fan_speed,desired,dt*100.0)
		fan_pivot.rotation.z=fposmod(fan_pivot.rotation.z+fan_speed*dt,TAU)

func status()->Dictionary:
	var result:Dictionary={}
	for id in IDS:
		var p:Node3D=panel_pivots[id]
		var a:float=p.rotation.x if id in ["hood","trunk"] else p.rotation.y
		var t:float=float(target_angles[id])
		result[id]={"open":absf(a)>0.02,"angle":a,"target_angle":t}
	return result

func close_all(instant:bool=false)->void:
	for id in IDS:
		set_open(id,false)
		if instant:
			var pivot:Node3D=panel_pivots[id]
			pivot.rotation=Vector3.ZERO
	if instant:_update_support_links()
