extends RefCounted
const WorldMaterials=preload("res://scripts/world_materials.gd")
const WorldGeometry=preload("res://scripts/world_geometry.gd")
## Connected training course. World coordinates (x,z) in metres.
## App.8 MVD order 80: §26–28 ramp, §21–24 figure 7 turn (6.5 m),
## §7–12 figure 2 reverse bay and §13–17 figure 4 parallel bay.
const STARTS: Array[Vector3]=[Vector3(-19,0.67,1),Vector3(-10,0.67,-42.5),Vector3(24.5,0.67,-3.9),Vector3(28,0.67,21.5)]
const HEADINGS: Array[float]=[0.0,-PI/2,-PI/2,PI]
const HILL_BOUNDS:=Rect2(-21,-22,4,12)
const TURN_BOUNDS:=Rect2(-13,-47.25,27,6.5)
const BAY_BOUNDS:=Rect2(17.5,-12,2.5,5)
const PARALLEL_BOUNDS:=Rect2(24,10.25,2.5,7.5)
const EXIT_POINT:=Vector3(28,0.67,46)
# Training navigation, not a compulsory exact path or virtual barrier.
const ROUTES: Array=[[[ -19,1],[-19,-38],[-18,-42.5],[-13,-42.5],[-10,-42.5]], [[-8,-45.5],[-22,-45.5],[-27,-41],[-27,-10],[-23,-3.9],[5,-3.9],[24.5,-3.9]], [[18.75,-3.2],[25,-3.2],[28,1],[28,21.5]], [[28,24],[28,46]]]

static func _surface(s,a:Vector2,b:Vector2,width:float,m:Material,y:float=0.005)->void:
	var d:=b-a
	var center:=(a+b)*0.5
	s.box(Vector3(center.x,y,center.y),Vector3(width,0.006,d.length()),m,false,Vector3(0,atan2(d.x,d.y),0))

static func _line(s,a:Vector2,b:Vector2,m:Material,width:float=0.10,y:float=0.020)->void:
	_surface(s,a,b,width,m,y)

static func _arrow(s,at:Vector2,dir:Vector2,m:Material)->void:
	# White directional arrow decal, broad enough to remain readable from the cabin.
	var f:=dir.normalized()
	var right:=Vector2(-f.y,f.x)
	var outline:Array[Vector2]=[at-f*0.85-right*0.095,at+f*0.20-right*0.095,at+f*0.20-right*0.36,at+f*0.95,at+f*0.20+right*0.36,at+f*0.20+right*0.095,at-f*0.85+right*0.095]
	var t:=Geometry2D.triangulate_polygon(PackedVector2Array(outline))
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in t:
		var p:=outline[i]
		st.add_vertex(Vector3(p.x,0.023,p.y))
	st.generate_normals()
	var mat:=m.duplicate() as StandardMaterial3D
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	var mesh:=MeshInstance3D.new()
	mesh.mesh=st.commit()
	mesh.material_override=mat
	mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	s.add_child(mesh)

static func _board(s,p:Vector3,angle:float,number:String,title:String,sub:String="",large:bool=false)->void:
	# Physical training wayfinding; not a claim that these are legal road signs.
	var n:=Node3D.new()
	s.add_child(n)
	n.position=p
	n.rotation.y=angle
	var w:=2.8 if large else 2.45
	var h:=1.00 if large else 0.79
	var bg:Material=s.material(Color("#15354e"),0.7)
	var accent:Material=s.material(Color("#27b0ad"),0.6)
	var frame:Material=s.material(Color("#b4bdc4"),0.55,0.4)
	for x in [-w*0.32,w*0.32]:
		WorldGeometry.visual(n,WorldGeometry.cylinder(24),frame,Vector3(x,.85,0),Vector3(.06,1.7,.06))
	s.box(Vector3(0,1.78,0),Vector3(w,h,0.09),frame,false,Vector3.ZERO,n)
	s.box(Vector3(0,1.78,0.052),Vector3(w-0.045,h-0.045,0.016),bg,false,Vector3.ZERO,n)
	s.box(Vector3(-w*0.40,1.78,0.068),Vector3(0.33,h-0.10,0.012),accent,false,Vector3.ZERO,n)
	var num:=Label3D.new()
	n.add_child(num)
	num.position=Vector3(-w*0.4,1.79,0.08)
	num.text=number
	num.font_size=42
	num.pixel_size=0.006
	num.outline_size=0
	var txt:=Label3D.new()
	n.add_child(txt)
	txt.position=Vector3(0.12,1.90,0.078)
	txt.text=title
	txt.font_size=38
	txt.pixel_size=0.0040 if title.length()<19 else 0.0031
	txt.outline_size=0
	var under:=Label3D.new()
	n.add_child(under)
	under.position=Vector3(0.12,1.63,0.078)
	under.text=sub
	under.modulate=Color("#aadddc")
	under.font_size=34
	under.pixel_size=0.0039 if sub.length()<20 else 0.0030
	under.outline_size=0

static func _road_edge(s,a:Vector2,b:Vector2,white:Material,edge:Material)->void:
	_line(s,a,b,white,0.12,0.025)
	# A thin visual curb outside the assessed wheel boundary, deliberately no
	# collider: the wheel-boundary test records the actual error, not a bounce.
	var d:=b-a
	var c:=(a+b)*0.5
	s.box(Vector3(c.x,0.025,c.y),Vector3(0.20,0.05,d.length()),edge,false,Vector3(0,atan2(d.x,d.y),0))

static func _island(s,p:Vector2,size:Vector2,grass:Material,curb:Material)->void:
	s.box(Vector3(p.x,0.045,p.y),Vector3(size.x+0.20,0.09,size.y+0.20),curb)
	s.box(Vector3(p.x,0.095,p.y),Vector3(size.x,0.05,size.y),grass)

static func set_reference_visible(s,enabled:bool)->void:
	var ref:Node3D=s.get_node_or_null("TrainingReference")
	if ref!=null:ref.visible=enabled

static func _training_reference(s)->void:
	# Granta-specific starting geometry: rear axle offset ≈1.238 m,
	# turning radius near 4.53 m at a practical 0.50 rad steering angle.
	# For a vehicle center z=-3.9, the idealized 90-degree arc starts at
	# x=18.75+1.238+4.53 ≈24.52. Rear bumper then aligns almost
	# with the natural outer adjacent-bay line at x=22.5. Real dynamics
	# require mirror correction; never treat this point as a universal rule.
	var ref:=Node3D.new()
	ref.name="TrainingReference"
	ref.set_meta("gi_exclude",true)
	s.add_child(ref)
	var cyan:Material=s.material(Color("#5bd9d0"),0.72)
	var bg:Material=s.material(Color("#213749"),0.8)
	# Side pole aligned approximately to the left shoulder; outside the road.
	s.box(Vector3(24.5,0.52,-8.18),Vector3(0.10,1.04,0.10),cyan,false,Vector3.ZERO,ref)
	s.box(Vector3(24.5,1.24,-8.12),Vector3(1.05,0.40,0.07),bg,false,Vector3.ZERO,ref)
	var l:=Label3D.new()
	ref.add_child(l)
	l.position=Vector3(24.5,1.24,-8.07)
	l.text="ОРИЕНТИР\nГРАНТА"
	l.font_size=42
	l.pixel_size=0.0037
	l.modulate=Color("#a6f7ef")
	l.outline_size=0
	for j in range(6):
		s.box(Vector3(24.5,0.026,-6.15+float(j)*0.68),Vector3(0.07,0.006,0.36),cyan,false,Vector3.ZERO,ref)
	# The natural rear-bumper reference: highlight the neighbouring outer bay
	# separator (x=22.5) from which the learner can judge distance in mirrors.
	s.box(Vector3(22.5,0.030,-7.10),Vector3(0.13,0.008,0.52),cyan,false,Vector3.ZERO,ref)
	# Additional ground track samples show the nominal starting distance;
	# this is NOT an exact prescribed path nor a marker used in the exam.
	for j in range(7):
		s.box(Vector3(16.0+float(j)*1.3,0.025,-3.9),Vector3(0.12,0.006,0.12),cyan,false,Vector3.ZERO,ref)
	ref.visible=false

static func build(s)->void:
	var dark:Material=WorldMaterials.road(Color(0.88,0.89,0.90))
	var off:Material=WorldMaterials.paving()
	var soft_yellow:Material=WorldMaterials.marking(Color("#e9b847"))
	var grass:Material=WorldMaterials.ground()
	var curb:Material=WorldMaterials.concrete()
	var white:Material=s.white
	# Road ribbon highlights all physically connected approaches on the real
	# original asphalt base. Join caps overlap by a small, differing height.
	_surface(s,Vector2(-19,8),Vector2(-19,-10),4.2,dark,0.003)
	_surface(s,Vector2(-19,-40),Vector2(-19,-43.1),5.8,dark,0.004)
	_surface(s,Vector2(-27,-44),Vector2(14,-44),6.5,dark,0.006)
	_surface(s,Vector2(-27,-44),Vector2(-27,-4),6.5,dark,0.007)
	_surface(s,Vector2(-27,-3.9),Vector2(28,-3.9),8.0,dark,0.008)
	_surface(s,Vector2(28,-4),Vector2(28,49),7.2,dark,0.009)
	_surface(s,Vector2(15,-9.5),Vector2(22.5,-9.5),5.0,dark,0.010)
	# Hill: original verified 12% grade and physical colliders retained.
	s.ramp(-19,-16.0,12.0,1.44,true)
	s.box(Vector3(-19,1.34,-25),Vector3(4.2,0.2,6),s.asphalt,true)
	s.ramp(-19,-34,12.0,1.44,false)
	# Fill the visual void beneath the ramp with sloped retaining walls.
	var side_panels:Material=WorldMaterials.concrete()
	for side in [-1,1]:
		var x:float=-19+float(side)*2.09
		var st:=SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for pair in [[Vector2(-10,0),Vector2(-22,1.43)],[Vector2(-22,1.43),Vector2(-28,1.43)],[Vector2(-28,1.43),Vector2(-40,0)]]:
			var a:Vector2=pair[0];var b:Vector2=pair[1]
			for p in [Vector3(x,0,a.x),Vector3(x,a.y,a.x),Vector3(x,b.y,b.x),Vector3(x,0,a.x),Vector3(x,b.y,b.x),Vector3(x,0,b.x)]:st.add_vertex(p)
		st.generate_normals()
		var wall:=MeshInstance3D.new()
		wall.mesh=st.commit()
		var wm:=side_panels.duplicate() as StandardMaterial3D
		wm.cull_mode=BaseMaterial3D.CULL_DISABLED
		wall.material_override=wm
		s.add_child(wall)
		_line(s,Vector2(x,8),Vector2(x,-10),white,0.10)
		for z in [8,3,-4,-8]:s.cone(x+float(side)*0.55,z)
		var marker_x:float=-19+float(side)*2.35
		s.box(Vector3(marker_x,1.39,-16.7),Vector3(0.10,1.25,0.10),soft_yellow)
		s.box(Vector3(marker_x,1.99,-16.7),Vector3(0.45,0.29,0.08),soft_yellow)
		var stop_text:Label3D=s.line3(Vector3(marker_x,1.99,-16.64),"СТОП",0.0047)
		stop_text.modulate=Color("#222a31")
		stop_text.outline_size=0
	# Stop guide aligned to actual ramp surface height at z=-16.7, with posts
	# outside vehicle and mirror width. It is an instructional reference only.
	s.box(Vector3(-19,0.819,-16.7),Vector3(4.0,0.020,0.13),soft_yellow,false,Vector3(atan(0.12),0,0))
	_board(s,Vector3(-15.9,0,-7.0),0.0,"1","ПОДЪЁМ 12%","Стоп на уклоне")
	_board(s,Vector3(-15.9,0,-43.1),0.0,"2","РАЗВОРОТ →","Следуйте направо")
	# Turn: legal 6.5 m width, two real lanes with dashed dividing line; no
	# ghost cones placed on the driving lane. Curb shoulders remain visible.
	for edge_z in [TURN_BOUNDS.position.y,TURN_BOUNDS.end.y]:
		_line(s,Vector2(-13,edge_z),Vector2(14,edge_z),white,0.12,0.025)
		var outside:float=edge_z+(-0.15 if edge_z< -44 else 0.15)
		_road_edge(s,Vector2(-13,outside),Vector2(14,outside),off,curb)
	for x in range(-12,13,4):
		_line(s,Vector2(x,-44),Vector2(x+2.0,-44),white,0.10)
	_board(s,Vector3(-5.0,0,-39.8),-PI/2,"2","РАЗВОРОТ 6,5 М","Не выезжать за края")
	_arrow(s,Vector2(-15.7,-42.5),Vector2.RIGHT,white)
	_arrow(s,Vector2(-10.5,-42.5),Vector2.RIGHT,white)
	_arrow(s,Vector2(-16.5,-45.5),Vector2.LEFT,white)
	_arrow(s,Vector2(-23.5,-45.5),Vector2.LEFT,white)
	# Return around the outside of the hill before crossing the central area.
	for z in [-34,-25,-14]:
		_arrow(s,Vector2(-27,z),Vector2.DOWN,white)
	for side in [-1,1]:
		var x:float=-27+float(side)*3.25
		_line(s,Vector2(x,-39.0),Vector2(x,-9),white,0.10)
	_board(s,Vector3(-30.8,0,-12.0),PI,"3","ПАРКОВКА 90°","Далее налево")
	for x in [-21,-13,-5,6,13,23]:_arrow(s,Vector2(x,-3.9),Vector2.RIGHT,white)
	# High-contrast approach edges; gaps are deliberate at the hill access,
	# parking opening, and perimeter-road junctions.
	for x_pair in [[-24,-21.5],[-16.5,-4],[4,14.4],[23.0,24.5]]:
		_line(s,Vector2(x_pair[0],-7.9),Vector2(x_pair[1],-7.9),white,0.12)
	for x_pair in [[-24,-21.5],[-16.5,-4],[4,24.5]]:
		_line(s,Vector2(x_pair[0],0.1),Vector2(x_pair[1],0.1),white,0.12)
	# Reverse parking: opening remains driveable at z=-7; adjacent bays make
	# the central 2.5 x 5 m space immediately legible without painted walls.
	for x in [15.0,17.5,20.0,22.5]:_line(s,Vector2(x,-12),Vector2(x,-7),white,0.10)
	_line(s,Vector2(15,-12),Vector2(22.5,-12),white,0.10)
	for x in [15.0,17.5,20.0,22.5]:s.cone(x,-12.32)
	# A painted target numeral on the ground, wholly inside bay; no lane crossing.
	var marker:Label3D=s.line3(Vector3(18.75,0.026,-10.65),"3",0.009)
	marker.rotation.x=-PI/2
	marker.modulate=Color("#a5cfcd")
	marker.outline_size=0
	_board(s,Vector3(18.75,0,-13.1),0.0,"3","ПАРКОВКА 90°","5 × 2,5 м · задним ходом")
	# Numbered low reference stakes are outside the target bay. They are
	# visible in side mirrors and show the actual front/rear boundary plane.
	for x in [17.36,20.14]:
		for z in [-12.17,-6.84]:
			s.box(Vector3(x,0.38,z),Vector3(0.06,0.76,0.06),soft_yellow)
			s.box(Vector3(x,0.58,z),Vector3(0.075,0.13,0.075),white)
	_board(s,Vector3(13.45,0,-8.25),0.0,"3","ЗАДНИЙ ХОД","Центральное место")
	_board(s,Vector3(30.9,0,-2.5),-PI/2,"4","ПАРАЛЛЕЛЬНАЯ →","После выезда направо")
	_training_reference(s)
	# Parallel parking, southbound: right-hand side is WEST (x=24 edge).
	for x in [24.0,26.5]:
		_line(s,Vector2(x,10.25),Vector2(x,17.75),white,0.10)
	for z in [10.25,17.75]:
		_line(s,Vector2(24,z),Vector2(26.5,z),white,0.10)
		s.cone(23.72,z)
	_road_edge(s,Vector2(23.84,10.25),Vector2(23.84,17.75),off,curb)
	for z in [10.25,17.75]:
		s.box(Vector3(23.82,0.45,z),Vector3(0.07,0.90,0.07),soft_yellow)
		s.box(Vector3(23.82,0.65,z),Vector3(0.08,0.13,0.08),white)
	_line(s,Vector2(31.48,1),Vector2(31.48,48),white,0.12)
	_line(s,Vector2(24.4,1),Vector2(24.4,9.3),white,0.12)
	_line(s,Vector2(24.4,18.7),Vector2(24.4,48),white,0.12)
	for z in [2,8,21,30,39,45]:_arrow(s,Vector2(28,z),Vector2.DOWN,white)
	_board(s,Vector3(31.95,0,9),PI,"4","ПАРАЛЛЕЛЬНАЯ","7,5 × 2,5 м · справа")
	_board(s,Vector3(31.75,0,43.0),PI,"5","ВЫЕЗД В ГОРОД","Продолжайте прямо")
	_line(s,Vector2(25,46),Vector2(31,46),soft_yellow,0.18)
	# Small landscaped islands only outside the planned car envelopes.
	for rect in [[Vector2(-9,-25),Vector2(6,7)],[Vector2(-9,18),Vector2(6,11)],[Vector2(14,20),Vector2(8,10)],[Vector2(24,-28),Vector2(9,8)]]:
		_island(s,rect[0],rect[1],grass,curb)
	# Entrance feature, fence and slim light poles: an uncluttered driver-training site.
	_board(s,Vector3(-22.8,0,10.5),0.0,"BD","BRYANSK DRIVE","Учебный автодром",true)
	var fence:Material=WorldMaterials.metal_pole(Color("#657a83"),true)
	for x in [-32.2,32.2]:
		for z in range(-49,50,5):
			s.box(Vector3(x,0.8,z),Vector3(0.065,1.6,0.065),fence)
		for level in [0.35,1.35]:s.box(Vector3(x,level,0),Vector3(0.045,0.055,98),fence)
	for p in [Vector2(-31,-22),Vector2(-31,20),Vector2(31,-22),Vector2(31,27)]:
		s.box(Vector3(p.x,3.0,p.y),Vector3(0.12,6.0,0.12),s.metal)
		var dx:float=-signf(p.x)
		s.box(Vector3(p.x+dx*0.55,5.96,p.y),Vector3(1.1,0.09,0.12),s.metal)
		s.box(Vector3(p.x+dx*1.04,5.91,p.y),Vector3(0.48,0.12,0.24),s.white)
