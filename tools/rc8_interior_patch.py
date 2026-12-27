"""Scoped RC8 cabin geometry patch. Apply to latest vehicle.gd after exterior."""
from pathlib import Path
import sys
p=Path(sys.argv[1] if len(sys.argv)>1 else 'scripts/vehicle.gd')
s=p.read_text(encoding='utf-8')
if 'func _cabin_bevel(' in s: raise SystemExit('RC8 cockpit patch already applied')
a=s.index('func _cabin_pad('); b=s.index('func _make_car()',a)
c=s[a:b]
# Restrict every replacement to cockpit geometry only.
c=c.replace('rounded_box(', '_cabin_bevel(').replace('disc(', '_cabin_disc(')
c=c.replace('sphere.radial_segments=40','sphere.radial_segments=72').replace('sphere.rings=20','sphere.rings=36')
c=c.replace('for i in range(25):','for iteration in range(2):\n\t\tvar refined:Array[Vector2]=[]\n\t\tfor j in range(profiles.size()):\n\t\t\tvar q:=profiles[j]\n\t\t\tvar r:=profiles[(j+1)%profiles.size()]\n\t\t\trefined.append(q.lerp(r,0.22))\n\t\t\trefined.append(q.lerp(r,0.78))\n\t\tprofiles.assign(refined)\n\tfor i in range(49):')
c=c.replace('float(i)/24.0','float(i)/48.0').replace('for i in range(24):','for i in range(48):').replace('for i in [0,24]:','for i in [0,48]:')
c=c.replace('for iteration in range(2):\n\t\tvar smooth_outline','for iteration in range(3):\n\t\tvar smooth_outline')
c=c.replace('Vector2(0.84,-0.019),Vector2(0.96,-0.002),Vector2(1.0,0.012),Vector2(0.94,0.025),Vector2(0.84,0.032)','Vector2(0.84,-0.019),Vector2(0.92,-0.012),Vector2(0.98,-0.002),Vector2(1.0,0.009),Vector2(0.99,0.016),Vector2(0.97,0.022),Vector2(0.94,0.027),Vector2(0.88,0.031),Vector2(0.80,0.033)')
c=c.replace('wheel_torus.rings=64','wheel_torus.rings=96').replace('wheel_torus.ring_segments=24','wheel_torus.ring_segments=36')
c=c.replace('cup_rim.rings=32','cup_rim.rings=64').replace('cup_rim.ring_segments=12','cup_rim.ring_segments=20')
c=c.replace('box(vent,Vector3(0,yy,0.022),Vector3(width,0.004,0.013),lower)','var slat:=_cabin_bevel(vent,Vector3(0,yy,0.022),Vector3(width,0.005,0.016),0.0023,lower)\n\t\t\tslat.rotation.x=-0.16')
c=c.replace('box(vent,Vector3(0,0,0.029),Vector3(0.026,0.009,0.008),silver)','_cabin_bevel(vent,Vector3(0,0,0.032),Vector3(0.026,0.009,0.008),0.003,silver)')
c=c.replace('for j in range(5): _cabin_bevel(console,Vector3(x,0.153+float(j)*0.021,0.105),Vector3(0.151,0.007,0.013),0.003,lower)','for j in range(5):\n\t\t\tvar slat:=_cabin_bevel(console,Vector3(x,0.153+float(j)*0.021,0.105),Vector3(0.151,0.007,0.017),0.003,lower)\n\t\t\tslat.rotation.x=-0.17')
c=c.replace('box(console,Vector3(x,0.185,0.117),Vector3(0.03,0.020,0.008),silver)','_cabin_bevel(console,Vector3(x,0.185,0.117),Vector3(0.03,0.020,0.008),0.003,silver)')
c=c.replace('var boot:=CylinderMesh.new()\n\tboot.top_radius=0.023\n\tboot.bottom_radius=0.085\n\tboot.height=0.096\n\tmesh(shell,boot,Vector3(0.10,0.395,-0.12),vinyl)','_cabin_shift_boot(shell,Vector3(0.10,0.395,-0.12),vinyl)')
c=c.replace('stick.height=0.14','stick.height=0.14\n\tstick.radial_segments=48')
# A small set of explicit moulded geometry beyond tessellation; all below sight lines.
c=c.replace('# Passenger glovebox', '# Passenger glovebox') # anchor unchanged
c=c.replace('# Switch for exterior lights at left of steering column.', '''# Sculpted lower row and socket recess add physical depth to the center stack.
	_cabin_bevel(console,Vector3(0,-0.188,0.086),Vector3(0.30,0.044,0.018),0.009,black)
	_cabin_disc(console,Vector3(0.105,-0.188,0.098),0.013,0.012,silver)
	_cabin_disc(console,Vector3(0.105,-0.188,0.105),0.009,0.006,black)
	_cabin_bevel(console,Vector3(-0.08,-0.188,0.102),Vector3(0.038,0.012,0.008),0.003,gloss)
	# Switch for exterior lights at left of steering column.''')
c=c.replace('beam(back,Vector3(side*0.06,0.26,0),Vector3(side*0.06,0.37,0),0.010,0.010,metal)','''beam(back,Vector3(side*0.06,0.26,0),Vector3(side*0.06,0.37,0),0.010,0.010,metal)
		for j in range(3):
			_cabin_bevel(back,Vector3(0,-0.130+float(j)*0.125,-0.104),Vector3(0.235,0.003,0.003),0.0014,stitch)''')
# Door circular speaker grilles, true inset circular profile and sparse radial apertures (small detail, avoid overlap).
c=c.replace('# Rear door skin stays flush', '''var speaker:=_cabin_disc(shell,Vector3(side*0.667,0.155,-0.35),0.064,0.012,black)
		speaker.rotation.y=-side*PI/2.0
		var grille:=_cabin_disc(shell,Vector3(side*0.659,0.155,-0.35),0.055,0.006,lower)
		grille.rotation.y=-side*PI/2.0
		for j in range(7):
			var yy:float=0.155+(float(j)-3.0)*0.011
			var width:float=2.0*sqrt(maxf(0.0,0.047*0.047-pow(yy-0.155,2.0)))
			_cabin_bevel(shell,Vector3(side*0.655,yy,-0.35),Vector3(0.003,0.003,width),0.001,black)
		# Rear door skin stays flush''')
c=c.replace('for j in range(4): box(pedal,Vector3(0,0.02+float(j)*0.026,0.012),Vector3(0.049,0.004,0.004),rubber_rib)','''_cabin_bevel(pedal,Vector3(0,0.065,-0.017),Vector3(0.024,0.12,0.020),0.007,metal)
		for j in range(6): _cabin_bevel(pedal,Vector3(0,0.018+float(j)*0.017,0.012),Vector3(0.046,0.005,0.004),0.0018,rubber_rib)''')
helper='''# RC8: explicit edge-local bevel sampling, smooth analytic corner normals.
# Unlike uniform cube tessellation, bevel geometry remains resolved on long thin parts.
var _cabin_geometry_cache:Dictionary={}

func _cabin_bevel_coords(half:float,r:float)->PackedFloat32Array:
	var result:=PackedFloat32Array()
	for i in range(7):
		result.append(-half+r*float(i)/6.0)
	if half-r>0.00001: result.append(0.0)
	for i in range(7):
		result.append(half-r+r*float(i)/6.0)
	return result

func _cabin_bevel(parent:Node3D,pos:Vector3,size:Vector3,radius:float,mat:Material)->MeshInstance3D:
	var half:=size*0.5
	var r:=clampf(radius,0.0002,minf(half.x,minf(half.y,half.z))*0.98)
	var key:Vector4=Vector4(size.x,size.y,size.z,r)
	if not _cabin_geometry_cache.has(key):
		var inner:=half-Vector3.ONE*r
		var st:=SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var normals:Array[Vector3]=[Vector3.RIGHT,Vector3.LEFT,Vector3.UP,Vector3.DOWN,Vector3.BACK,Vector3.FORWARD]
		for normal in normals:
			var u:=Vector3.UP if absf(normal.y)<0.5 else Vector3.RIGHT
			var v:=normal.cross(u).normalized()
			var hu:float=absf(u.dot(half))
			var hv:float=absf(v.dot(half))
			var hn:float=absf(normal.dot(half))
			var us:=_cabin_bevel_coords(hu,r)
			var vs:=_cabin_bevel_coords(hv,r)
			for j in range(vs.size()-1):
				for k in range(us.size()-1):
					var coords:Array[Vector2]=[Vector2(us[k],vs[j]),Vector2(us[k],vs[j+1]),Vector2(us[k+1],vs[j+1]),Vector2(us[k],vs[j]),Vector2(us[k+1],vs[j+1]),Vector2(us[k+1],vs[j])]
					for q in coords:
						var raw:=normal*hn+u*q.x+v*q.y
						var base:=raw.clamp(-inner,inner)
						var n:Vector3=(raw-base).normalized()
						st.set_normal(n)
						st.set_uv(Vector2(q.x/hu,q.y/hv)*0.5+Vector2(0.5,0.5))
						st.add_vertex(base+n*r)
		st.index()
		_cabin_geometry_cache[key]=st.commit()
	return mesh(parent,_cabin_geometry_cache[key],pos,mat)

func _cabin_disc(parent:Node3D,pos:Vector3,radius:float,depth:float,mat:Material)->MeshInstance3D:
	# A revolved rounded edge, not a sharp cylinder. Surface normals follow the profile.
	var bevel:=minf(radius*0.24,depth*0.34)
	var profile:Array[Vector2]=[Vector2(0,-depth*0.5),Vector2(radius-bevel,-depth*0.5)]
	for i in range(1,7):
		var angle:float=-PI/2.0+PI/2.0*float(i)/6.0
		profile.append(Vector2(radius-bevel+bevel*cos(angle),-depth*0.5+bevel+bevel*sin(angle)))
	profile.append(Vector2(radius,depth*0.5-bevel))
	for i in range(1,7):
		var angle:float=PI/2.0*float(i)/6.0
		profile.append(Vector2(radius-bevel+bevel*cos(angle),depth*0.5-bevel+bevel*sin(angle)))
	profile.append(Vector2(0,depth*0.5))
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in range(profile.size()-1):
		for k in range(64):
			var a:=TAU*float(k)/64.0
			var b:=TAU*float(k+1)/64.0
			var q:=profile[j]
			var r:=profile[j+1]
			var v0:=Vector3(cos(a)*q.x,sin(a)*q.x,q.y)
			var v1:=Vector3(cos(b)*q.x,sin(b)*q.x,q.y)
			var v2:=Vector3(cos(b)*r.x,sin(b)*r.x,r.y)
			var v3:=Vector3(cos(a)*r.x,sin(a)*r.x,r.y)
			for vv:Vector3 in [v0,v2,v1,v0,v3,v2]:
				st.add_vertex(vv)
	st.generate_normals()
	st.index()
	var out:=mesh(parent,st.commit(),pos,mat)
	# Preserve existing disc() local axes / caller scaling convention.
	out.rotation.x=PI*0.5
	# Mesh was generated in XY, so rotate mesh back in local coordinates.
	var arr:Array=out.mesh.surface_get_arrays(0)
	var vertices:PackedVector3Array=arr[Mesh.ARRAY_VERTEX]
	var normals:PackedVector3Array=arr[Mesh.ARRAY_NORMAL]
	for i in range(vertices.size()):
		vertices[i]=vertices[i].rotated(Vector3.RIGHT,-PI*0.5)
		normals[i]=normals[i].rotated(Vector3.RIGHT,-PI*0.5)
	arr[Mesh.ARRAY_VERTEX]=vertices
	arr[Mesh.ARRAY_NORMAL]=normals
	var rotated:=ArrayMesh.new()
	rotated.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr)
	out.mesh=rotated
	return out

func _cabin_shift_boot(parent:Node3D,pos:Vector3,mat:Material)->void:
	# Pleated vinyl gaiter with softly alternating creases and rounded top collar.
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows:Array[PackedVector3Array]=[]
	for i in range(25):
		var t:float=float(i)/24.0
		var rr:=PackedVector3Array()
		for j in range(64):
			var a:float=TAU*float(j)/64.0
			var wave:float=sin(a*8.0+t*9.0)*sin(PI*t)*0.0075
			var radius:float=lerpf(0.085,0.023,t)+wave+sin(t*TAU*2.7)*sin(PI*t)*0.004
			rr.append(Vector3(cos(a)*radius,-0.048+0.096*t,sin(a)*radius))
		rows.append(rr)
	for i in range(24):
		for j in range(64):
			var k:=(j+1)%64
			for vv:Vector3 in [rows[i][j],rows[i+1][k],rows[i+1][j],rows[i][j],rows[i][k],rows[i+1][k]]:
				st.add_vertex(vv)
	st.generate_normals()
	st.index()
	mesh(parent,st.commit(),pos,mat)

'''
# Keep shared gauge helper's changes limited to the exact function body.
ga=s.index('func gauge('); gb=s.index('# Rounded cuboid',ga)
g=s[ga:gb].replace('dial.radial_segments=48','dial.radial_segments=96')
g=g.replace('ring.outer_radius=diam*0.51','ring.outer_radius=diam*0.51\n\tring.rings=96\n\tring.ring_segments=24')
g=g.replace('center.height=0.012','center.height=0.012\n\tcenter.radial_segments=32\n\tcenter.rings=16')
s=s[:a]+helper+c+s[b:]
s=s[:ga]+g+s[gb:]
p.write_text(s,encoding='utf-8')
print('RC8 cabin geometry applied:',p)
