"""RC8 geometrical detail patch. Run once from project root, after preserving old build.
Touches only accessory definitions and exact prior wheel assembly passage.
"""
from pathlib import Path
import re
p=Path("scripts/vehicle.gd")
s=p.read_text(encoding="utf-8-sig")
def replace_func(name, body):
 global s
 pattern=rf"^func {name}\([^\n]*\n(?:(?!^func ).*\n)*?(?=^func |\Z)"
 m=re.search(pattern,s,re.M)
 if not m: raise ValueError(f"{name} not found")
 s=s[:m.start()]+body.strip()+"\n\n"+s[m.end():]

replace_func("tire_mesh", r"""
func tire_mesh(parent:Node3D,mat:Material) -> void:
	# Round 175/65 tyre: bead, bulged sidewall, rolled shoulder, three shallow
	# circumferential grooves. The outside diameter is still the physics radius.
	var r:=wheel_radius
	var profile:Array[Vector2]=[
		Vector2(-0.080,0.178),Vector2(-0.085,0.194),Vector2(-0.088,0.218),
		Vector2(-0.0878,0.242),Vector2(-0.085,0.260),Vector2(-0.080,0.272),
		Vector2(-0.070,0.282),Vector2(-0.057,r-0.001),Vector2(-0.045,r),
		Vector2(-0.035,r),Vector2(-0.032,r-0.0026),Vector2(-0.026,r-0.0026),Vector2(-0.023,r),
		Vector2(-0.006,r),Vector2(-0.003,r-0.0028),Vector2(0.003,r-0.0028),Vector2(0.006,r),
		Vector2(0.023,r),Vector2(0.026,r-0.0026),Vector2(0.032,r-0.0026),Vector2(0.035,r),
		Vector2(0.045,r),Vector2(0.057,r-0.001),Vector2(0.070,0.282),Vector2(0.080,0.272),
		Vector2(0.085,0.260),Vector2(0.0878,0.242),Vector2(0.088,0.218),Vector2(0.085,0.194),Vector2(0.080,0.178)]
	# Preserve atlas's sidewall (.0-.35 and .65-1) vs tread (.35-.65) mapping.
	var uv_profile:Array[float]=[0.0,0.07,0.14,0.21,0.25,0.29,0.35,0.39,0.41,0.43,0.437,0.447,0.454,0.48,0.493,0.507,0.52,0.546,0.553,0.563,0.57,0.59,0.61,0.65,0.71,0.75,0.79,0.86,0.93,1.0]
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const SEGMENTS:=128
	for j in range(profile.size()-1):
		for k in range(SEGMENTS):
			var indices:Array[Vector2i]=[Vector2i(j,k),Vector2i(j+1,k),Vector2i(j+1,k+1),Vector2i(j,k),Vector2i(j+1,k+1),Vector2i(j,k+1)]
			for idx in indices:
				var q:=profile[idx.x]
				var a:=TAU*float(idx.y)/SEGMENTS
				var tangent:Vector2=(profile[mini(idx.x+1,profile.size()-1)]-profile[maxi(idx.x-1,0)]).normalized()
				var normal:=Vector3(-tangent.y,tangent.x*cos(a),tangent.x*sin(a)).normalized()
				st.set_normal(normal)
				st.set_uv(Vector2(float(idx.y)/SEGMENTS,uv_profile[idx.x]))
				st.add_vertex(Vector3(q.x,cos(a)*q.y,sin(a)*q.y))
	st.generate_tangents()
	var m:=mat.duplicate() as StandardMaterial3D
	m.cull_mode=BaseMaterial3D.CULL_DISABLED
	var tire:=mesh(parent,st.commit(),Vector3.ZERO,m)
	tire.name="RC8_RoundedTire"
""")

replace_func("_fl_wheel_face",r"""
func _fl_wheel_face(parent:Node3D,side:float,lo:float,hi:float,x:float,mat:Material) -> void:
	# A rolled annular lip with rounded edge and shallow relief, not a flat disk.
	var thick:=minf((hi-lo)*0.25,0.0038)
	var profile:Array[Vector2]=[Vector2(lo,x-thick*0.65),Vector2(lo+thick*0.30,x+thick*0.18),Vector2(lo+thick,x+thick*0.7),Vector2(hi-thick,x+thick*0.7),Vector2(hi-thick*0.30,x+thick*0.18),Vector2(hi,x-thick*0.65)]
	_fl_axial_profile(parent,side,profile,mat,"RC8_RimLip")

func _fl_axial_profile(parent:Node3D,side:float,profile:Array[Vector2],mat:Material,label:String) -> MeshInstance3D:
	# Profile coordinates = radius and outward axial position.
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const SEGMENTS:=96
	for j in range(profile.size()-1):
		for k in range(SEGMENTS):
			var indices:Array[Vector2i]=[Vector2i(j,k),Vector2i(j+1,k),Vector2i(j+1,k+1),Vector2i(j,k),Vector2i(j+1,k+1),Vector2i(j,k+1)]
			for idx in indices:
				var p:=profile[idx.x]
				var a:=TAU*float(idx.y)/SEGMENTS
				var tangent:Vector2=(profile[mini(idx.x+1,profile.size()-1)]-profile[maxi(idx.x-1,0)]).normalized()
				st.set_normal(Vector3(side*tangent.x,-tangent.y*cos(a),-tangent.y*sin(a)).normalized())
				st.set_uv(Vector2(0.5+cos(a)*p.x*2.7,0.5+sin(a)*p.x*2.7))
				st.add_vertex(Vector3(side*p.y,cos(a)*p.x,sin(a)*p.x))
	st.generate_tangents()
	var dm:=mat.duplicate() as StandardMaterial3D
	dm.cull_mode=BaseMaterial3D.CULL_DISABLED
	var part:=mesh(parent,st.commit(),Vector3.ZERO,dm)
	part.name=label
	return part

func _fl_wheel_cylinder(parent:Node3D,pos:Vector3,radius:float,length:float,mat:Material) -> MeshInstance3D:
	var model:=CylinderMesh.new()
	model.top_radius=radius
	model.bottom_radius=radius
	model.height=length
	model.radial_segments=96 if radius>0.04 else 32
	var part:=mesh(parent,model,pos,mat)
	part.rotation.z=PI/2.0
	return part
""")
replace_func("_fl_wheel_spokes",r"""
func _fl_wheel_spokes(parent:Node3D,side:float,mat:Material) -> void:
	# Eight moulded wheel-cover spokes, curved inwards at the hub and arched
	# towards the outer rim. Each 3D spoke has a bevel and a physical thickness.
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var radii:Array[float]=[0.041,0.053,0.073,0.096,0.120,0.140,0.157,0.166]
	var widths:Array[float]=[0.013,0.018,0.019,0.018,0.018,0.019,0.016,0.012]
	for k in range(8):
		var a:=TAU*float(k)/8.0
		var forward:=Vector2(cos(a),sin(a))
		var tangent:=Vector2(-forward.y,forward.x)
		var rings:Array[PackedVector3Array]=[]
		for j in radii.size():
			var u:=float(j)/float(radii.size()-1)
			var centre:=forward*radii[j]+tangent*(0.0035*sin(PI*u))
			var axial:=lerpf(0.080,0.091,u)+sin(PI*u)*0.003
			var ring:=PackedVector3Array()
			for q in range(12):
				var t:=TAU*float(q)/12.0
				var point:=centre+tangent*(cos(t)*widths[j])
				ring.append(Vector3(side*(axial+sin(t)*0.005),point.x,point.y))
			rings.append(ring)
		for j in range(rings.size()-1):
			for q in range(12):
				var n:=(q+1)%12
				for point:Vector3 in [rings[j][q],rings[j+1][q],rings[j+1][n],rings[j][q],rings[j+1][n],rings[j][n]]:
					st.set_uv(Vector2(point.y*3.0+0.5,point.z*3.0+0.5))
					st.add_vertex(point)
	st.generate_normals()
	st.generate_tangents()
	var dm:=mat.duplicate() as StandardMaterial3D
	dm.cull_mode=BaseMaterial3D.CULL_DISABLED
	var spokes:=mesh(parent,st.commit(),Vector3.ZERO,dm)
	spokes.name="RC8_SculptedWheelSpokes"

func _fl_wheel_detail(carrier:Node3D,pivot:Node3D,side:float,index:int,wheel_silver:Material,wheel_dark:Material,trim:Material) -> void:
	# Hollow wheel barrel allows actual brake geometry to show through spokes.
	_fl_axial_profile(pivot,side,[Vector2(0.174,-0.080),Vector2(0.170,-0.075),Vector2(0.167,0.059),Vector2(0.171,0.078),Vector2(0.176,0.086)],wheel_dark,"RC8_WheelBarrel")
	var steel:=material(Color(0.34,0.35,0.36),0.48,0.70)
	var black_steel:=material(Color(0.14,0.15,0.16),0.75,0.25)
	if index<2:
		_fl_wheel_cylinder(pivot,Vector3(side*0.028,0,0),0.127,0.022,steel)
		_fl_axial_profile(pivot,side,[Vector2(0.070,0.040),Vector2(0.073,0.041),Vector2(0.124,0.041),Vector2(0.127,0.039)],steel,"RC8_BrakeRotorSweptFace")
		# Caliper on steering carrier, not rotating with wheel.
		var caliper:=rounded_box(carrier,Vector3(side*0.028,0.111,0.031),Vector3(0.062,0.052,0.067),0.011,black_steel)
		caliper.name="RC8_FrontBrakeCaliper"
		caliper.rotation.x=-0.26
	else:
		# Rear drum, appropriate to the Granta; no fictitious rear-disc caliper.
		_fl_wheel_cylinder(pivot,Vector3(side*0.023,0,0),0.104,0.060,black_steel)
		_fl_wheel_face(pivot,side,0.094,0.104,0.054,steel)
	_fl_wheel_face(pivot,side,0.158,0.177,0.089,wheel_silver)
	_fl_wheel_spokes(pivot,side,wheel_silver)
	_fl_wheel_cylinder(pivot,Vector3(side*0.078,0,0),0.062,0.027,wheel_silver)
	_fl_wheel_face(pivot,side,0.035,0.060,0.092,wheel_silver)
	_fl_wheel_cylinder(pivot,Vector3(side*0.095,0,0),0.027,0.009,wheel_dark)
	for j in range(4):
		var a:=TAU*float(j)/4.0
		var pos:=Vector3(side*0.096,0.045*cos(a),0.045*sin(a))
		_fl_wheel_cylinder(pivot,pos,0.009,0.008,trim)
	# Fitted valve stem; tiny detail only, no tire collider change.
	var valve:=rounded_box(pivot,Vector3(side*0.090,0.150,0.073),Vector3(0.012,0.023,0.013),0.003,trim)
	valve.rotation.x=-0.45
""")

replace_func("_build_wipers",r"""
func _build_wipers(shell:Node3D,black:Material) -> void:
	# Local X along glass width, Y along its rake, negative Z off the exterior.
	var metal_arm:=material(Color("#303337"),0.54,0.23)
	var rubber:=material(Color("#121417"),0.96)
	for i in range(2):
		var carrier:=Node3D.new()
		shell.add_child(carrier)
		carrier.position=Vector3(-0.49+0.55*float(i),0.559,-0.934)
		carrier.rotation.x=atan2(0.45,0.60)
		var pivot:=Node3D.new()
		carrier.add_child(pivot)
		wiper_pivots.append(pivot)
		pivot.rotation.z=deg_to_rad(3.0)
		var length:float=0.33 if i==0 else 0.30
		var blade:float=0.39 if i==0 else 0.35
		var arm_points:Array[Vector3]=[Vector3(0,0,-0.012),Vector3(length*0.16,0,-0.018),Vector3(length*0.39,0.001,-0.017),Vector3(length*0.65,0.006,-0.012),Vector3(length*0.86,0.012,-0.008),Vector3(length,0.017,-0.005)]
		_acc_wiper_sweep(pivot,arm_points,[0.012,0.012,0.010,0.007,0.005,0.004],[0.009,0.008,0.007,0.005,0.004,0.004],metal_arm,"RC8_WiperArm")
		rounded_box(pivot,Vector3(length+0.005,0.017,-0.006),Vector3(0.037,0.022,0.019),0.006,black)
		var blade_pts:Array[Vector3]=[]
		var widths:Array[float]=[]
		var depths:Array[float]=[]
		for k in range(13):
			var u:=float(k)/12.0
			blade_pts.append(Vector3(length+0.005+blade*(u-0.5),0.017+0.003*sin(PI*u),0.001+0.004*cos(PI*(u-0.5))))
			widths.append(lerpf(0.003,0.009,sin(PI*u)))
			depths.append(lerpf(0.003,0.006,sin(PI*u)))
		_acc_wiper_sweep(pivot,blade_pts,widths,depths,black,"RC8_CurvedWiperSpoiler")
		for j in blade_pts.size():blade_pts[j]+=Vector3(0,0,0.007)
		for j in widths.size():widths[j]*=0.48;depths[j]*=0.60
		_acc_wiper_sweep(pivot,blade_pts,widths,depths,rubber,"RC8_WiperRubber")
		disc(carrier,Vector3(0,0,-0.011),0.020,0.024,metal_arm)

func _acc_wiper_sweep(parent:Node3D,points:Array[Vector3],widths:Array,depths:Array,mat:Material,label:String) -> void:
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const SEGMENTS:=12
	for j in range(points.size()-1):
		for k in range(SEGMENTS):
			var pairs:Array[Vector2i]=[Vector2i(j,k),Vector2i(j+1,k),Vector2i(j+1,k+1),Vector2i(j,k),Vector2i(j+1,k+1),Vector2i(j,k+1)]
			for q in pairs:
				var a:=TAU*float(q.y)/SEGMENTS
				st.set_normal(Vector3(0,cos(a),sin(a)))
				st.add_vertex(points[q.x]+Vector3(0,cos(a)*float(widths[q.x]),sin(a)*float(depths[q.x])))
	# Closed rounded end faces; avoid hollow geometry at blade tips.
	for end in [0,points.size()-1]:
		for k in range(SEGMENTS):
			var a:=TAU*float(k)/SEGMENTS
			var b:=TAU*float(k+1)/SEGMENTS
			for point:Vector3 in [points[end],points[end]+Vector3(0,cos(a)*float(widths[end]),sin(a)*float(depths[end])),points[end]+Vector3(0,cos(b)*float(widths[end]),sin(b)*float(depths[end]))]:
				st.set_normal(Vector3.LEFT if end==0 else Vector3.RIGHT)
				st.add_vertex(point)
	var dm:=mat.duplicate() as StandardMaterial3D
	dm.cull_mode=BaseMaterial3D.CULL_DISABLED
	var part:=mesh(parent,st.commit(),Vector3.ZERO,dm)
	part.name=label
""")
replace_func("_mirror_glass",r"""
func _acc_mirror_outline(dims:Vector2,side:float) -> PackedVector2Array:
	var pts:=PackedVector2Array()
	var half:=dims*0.5
	var corner:=minf(half.y*0.48,0.027)
	for j in range(4):
		var centre:=Vector2((half.x-corner)*(1.0 if j in [0,3] else -1.0),(half.y-corner)*(1.0 if j in [0,1] else -1.0))
		for k in range(13):
			var a:=float(j)*PI/2.0+float(k)*PI/24.0
			var pt:=centre+Vector2(cos(a),sin(a))*corner
			# Side mirror has slightly downturned outboard edge, unlike centre mirror.
			var outboard:=pt.x/maxf(half.x,0.001)*side
			pt.y=pt.y*(1.0-0.11*outboard)-0.005*outboard
			pts.append(pt)
	return pts

func _acc_mirror_loft(mount:Node3D,rings:Array[Vector3],side:float,mat:Material,label:String,cap:bool=false) -> void:
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var contours:Array[PackedVector2Array]=[]
	for ring in rings:contours.append(_acc_mirror_outline(Vector2(ring.x,ring.y),side))
	for j in range(rings.size()-1):
		for k in range(contours[j].size()):
			var n:=(k+1)%contours[j].size()
			for idx:Vector2i in [Vector2i(j,k),Vector2i(j+1,k),Vector2i(j+1,n),Vector2i(j,k),Vector2i(j+1,n),Vector2i(j,n)]:
				var pt:=contours[idx.x][idx.y]
				st.set_uv(Vector2(0.5+pt.x*4.0,0.5-pt.y*7.0))
				st.add_vertex(Vector3(pt.x,pt.y,rings[idx.x].z))
	if cap:
		var c:=contours[0]
		for k in range(c.size()):
			for pt:Vector2 in [Vector2.ZERO,c[k],c[(k+1)%c.size()]]:
				st.set_uv(Vector2(0.5+pt.x*4.0,0.5-pt.y*7.0))
				st.add_vertex(Vector3(pt.x,pt.y,rings[0].z))
	st.generate_normals()
	st.generate_tangents()
	var dm:=mat.duplicate() as StandardMaterial3D
	dm.cull_mode=BaseMaterial3D.CULL_DISABLED
	var part:=mesh(mount,st.commit(),Vector3.ZERO,dm)
	part.name=label

func _mirror_glass(mount:Node3D,dims:Vector2,mat:Material) -> void:
	# Slight geometric curvature, retaining original viewport UV mapping and
	# rear-facing imagery. Multiple radial rings keep reflection from appearing flat.
	var side:=signf(mount.position.x)
	var perimeter:=_acc_mirror_outline(dims,side)
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const RINGS:=6
	for j in range(RINGS):
		for k in range(perimeter.size()):
			var n:=(k+1)%perimeter.size()
			for idx:Vector2i in [Vector2i(j,k),Vector2i(j+1,n),Vector2i(j+1,k),Vector2i(j,k),Vector2i(j,n),Vector2i(j+1,n)]:
				# At radius zero use one triangle rather than two degenerate ones.
				if j==0 and idx.x==0 and idx.y==n:continue
				var rad:=float(idx.x)/RINGS
				var pt:=perimeter[idx.y]*rad
				var z:=0.020+0.0018*(1.0-rad*rad)
				st.set_normal(Vector3(0.0036*pt.x/(dims.x*dims.x*0.25),0.0036*pt.y/(dims.y*dims.y*0.25),1).normalized())
				st.set_uv(Vector2(0.5-pt.x/dims.x,0.5-pt.y/dims.y))
				st.add_vertex(Vector3(pt.x,pt.y,z))
	var glass:=mesh(mount,st.commit(),Vector3.ZERO,mat)
	glass.name="RC8_CurvedLiveMirror"
	glass.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
""")
# Fix radial fan branch: generate exactly 3 vertices instead of accidental incomplete triangle.
s=s.replace('''			for idx:Vector2i in [Vector2i(j,k),Vector2i(j+1,n),Vector2i(j+1,k),Vector2i(j,k),Vector2i(j,n),Vector2i(j+1,n)]:
				# At radius zero use one triangle rather than two degenerate ones.
				if j==0 and idx.x==0 and idx.y==n:continue''','''			var indices:Array[Vector2i]=[Vector2i(j,k),Vector2i(j+1,n),Vector2i(j+1,k)]
			if j>0:indices.append_array([Vector2i(j,k),Vector2i(j,n),Vector2i(j+1,n)])
			for idx in indices:''')
# Keep existing live viewport/camera creation and all placement/animation logic.
old='''	rounded_box(mount,Vector3(0,0,-0.036),Vector3(dims.x+0.039,dims.y+0.030,0.098 if not is_centre else 0.070),0.022,black)
	rounded_box(mount,Vector3(0,0,0.008),Vector3(dims.x+0.018,dims.y+0.017,0.018),0.018,rim)'''
new='''	var side:=signf(pos.x)
	var depth:=0.085 if not is_centre else 0.053
	_acc_mirror_loft(mount,[Vector3(dims.x*0.62,dims.y*0.65,-depth),Vector3(dims.x*0.86,dims.y*0.86,-depth*0.91),Vector3(dims.x+0.005,dims.y+0.007,-depth*0.65),Vector3(dims.x+0.029,dims.y+0.025,-depth*0.25),Vector3(dims.x+0.030,dims.y+0.024,0.005),Vector3(dims.x+0.023,dims.y+0.019,0.017)],side,black,"RC8_MirrorHousing",true)
	_acc_mirror_loft(mount,[Vector3(dims.x+0.023,dims.y+0.019,0.017),Vector3(dims.x+0.017,dims.y+0.014,0.024),Vector3(dims.x+0.003,dims.y+0.003,0.024),Vector3(dims.x,dims.y,0.020)],side,rim,"RC8_MirrorRecessedLip")'''
assert s.count(old)==1,"mirror block not found/ambiguous"
s=s.replace(old,new)
old='''		tire_mesh(pivot,rubber)
		cylinder(pivot,Vector3.ZERO,0.177,0.163,wheel_dark)
		cylinder(pivot,Vector3(outer_side*0.079,0,0),0.165,0.018,exterior_black)
		_fl_wheel_face(pivot,outer_side,0.160,0.177,0.091,wheel_silver)
		_fl_wheel_spokes(pivot,outer_side,wheel_silver)
		cylinder(pivot,Vector3(outer_side*0.078,0,0),0.063,0.027,wheel_silver)
		cylinder(pivot,Vector3(outer_side*0.093,0,0),0.032,0.009,wheel_dark)
		for j in range(4):
			var angle:=TAU*float(j)/4.0
			cylinder(pivot,Vector3(outer_side*0.094,0.049*cos(angle),0.049*sin(angle)),0.008,0.009,trim)
		_fl_wheel_face(pivot,outer_side,0.229,0.234,0.089,wheel_dark)'''
new='''		tire_mesh(pivot,rubber)
		_fl_wheel_detail(carrier,pivot,outer_side,i,wheel_silver,wheel_dark,trim)'''
assert s.count(old)==1,"wheel assembly block not found/ambiguous"
s=s.replace(old,new)
if "_cabin_geometry_cache" in s and "var _cabin_geometry_cache:" not in s:
 s=s.replace("func _cabin_bevel_coords(","var _cabin_geometry_cache:Dictionary={}\n\nfunc _cabin_bevel_coords(",1)
p.write_text(s,encoding="utf-8")
print("RC8 detail patch applied; tire, rim/spokes/brakes, mirror loft/glass, wiper geometry.")
