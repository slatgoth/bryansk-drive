extends RefCounted
## Shared, original decorative world meshes; no collision or lane geometry changes.
static var _cache:Dictionary={}
static func cylinder(radial:int=24,top:float=.5,bottom:float=.5)->CylinderMesh:
	var key:="cyl_%d_%.3f_%.3f"%[radial,top,bottom]
	if not _cache.has(key):
		var m:=CylinderMesh.new()
		m.top_radius=top;m.bottom_radius=bottom;m.height=1.0;m.radial_segments=radial;m.rings=1
		_cache[key]=m
	return _cache[key]
static func sphere(radial:int=24,rings:int=12)->SphereMesh:
	var key:="sphere_%d_%d"%[radial,rings]
	if not _cache.has(key):
		var m:=SphereMesh.new()
		m.radius=.5;m.height=1;m.radial_segments=radial;m.rings=rings
		_cache[key]=m
	return _cache[key]
static func _lobe_point(center:Vector3,size:Vector3,dir:Vector3,noise:FastNoiseLite)->Vector3:
	# Two scales of deterministic radial perturbation break the smooth sphere.
	var wobble:=1.0+noise.get_noise_3dv(dir*5.7)*.23+noise.get_noise_3dv(dir*15.3)*.10
	return center+dir*size*.5*wobble
static func _leaf_triangle(st:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,color:Color,n:Vector3)->void:
	for p:Vector3 in [a,b,c]:
		st.set_normal(n)
		st.set_color(color)
		st.set_uv(Vector2(p.x*3.0,p.z*3.0))
		st.add_vertex(p)
static func canopy(variant:int=0)->ArrayMesh:
	# One shared mesh per species-like variant: a textured, irregular crown with
	# individual folded leaf blades on exposed surfaces. No alpha-cutout billboards.
	var key:="canopy_%d"%variant
	if _cache.has(key):return _cache[key]
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var parts:Array=[
		[Vector3(0,.01,0),Vector3(.66,.79,.64)],
		[Vector3(-.25,-.08,-.04),Vector3(.44,.55,.44)],
		[Vector3(.24,-.05,-.05),Vector3(.42,.58,.49)],
		[Vector3(-.05,-.10,.24),Vector3(.50,.54,.42)],
		[Vector3(.03,-.01,-.24),Vector3(.48,.56,.47)],
		[Vector3(-.17,.23,.09),Vector3(.44,.49,.42)],
		[Vector3(.17,.24,-.09),Vector3(.43,.48,.42)],
		[Vector3(.02,.34,.03),Vector3(.34,.32,.40)],
		[Vector3(.23,.05,.19),Vector3(.40,.43,.43)],
		[Vector3(-.23,.04,-.20),Vector3(.42,.44,.40)]
	]
	var prototype:=sphere(12,6)
	var mesh_arrays:Array=prototype.surface_get_arrays(0)
	var vertices:PackedVector3Array=mesh_arrays[Mesh.ARRAY_VERTEX]
	var indices:PackedInt32Array=mesh_arrays[Mesh.ARRAY_INDEX]
	var rng:=RandomNumberGenerator.new();rng.seed=522317+variant*12239
	var noise:=FastNoiseLite.new();noise.frequency=1.0;noise.seed=41937+variant*113
	for i in range(parts.size()):
		var pair:Array=parts[i]
		var center:Vector3=pair[0]
		var size:Vector3=pair[1]
		if variant!=0:
			center*=Vector3(.91,1.05,1.04)
			size*=Vector3(.98,1.03,.96)
		var rot:=Basis.from_euler(Vector3(.11*sin(float(i)),float(i)*.67,.17*cos(float(i))))
		for idx:int in indices:
			var dir:Vector3=(rot*vertices[idx]).normalized()
			var p:=_lobe_point(center,size,dir,noise)
			var n:Vector3=(dir/size).normalized()
			# Vertex shade follows actual lobe height and finer deterministic noise.
			var light:float=clampf(.78+.18*dir.y+noise.get_noise_3dv(p*33)*.22,.48,1.0)
			st.set_color(Color(light*.91,light,light*.78))
			st.set_normal(n)
			st.set_uv(Vector2(p.x*3.0,p.z*3.0))
			st.add_vertex(p)
		# 36 miniature folded blades per lobe, placed slightly above the crown;
		# some hidden within adjacent lobes, giving a ragged real silhouette.
		for j:int in range(36):
			var dir:=Vector3(rng.randf_range(-1,1),rng.randf_range(-.95,1),rng.randf_range(-1,1)).normalized()
			if dir.length_squared()<.2:continue
			var p:=_lobe_point(center,size,dir,noise)+dir*rng.randf_range(.006,.026)
			var tangent:=dir.cross(Vector3.UP).normalized()
			if tangent.length_squared()<.5:tangent=dir.cross(Vector3.RIGHT).normalized()
			var b:=dir.cross(tangent).normalized()
			var angle:=rng.randf_range(0,TAU)
			var axis:=tangent*cos(angle)+b*sin(angle)
			var side:=axis.cross(dir).normalized()
			var length:=rng.randf_range(.028,.057)
			var width:=length*rng.randf_range(.23,.42)
			var tip:=p+axis*length*.58+dir*.009
			var base:=p-axis*length*.42
			var ridge:=p+dir*.008
			var lhs:=p-side*width
			var rhs:=p+side*width
			var tint:=rng.randf_range(.72,1.0)
			var col:=Color(tint*rng.randf_range(.77,.96),tint,tint*rng.randf_range(.57,.84))
			_leaf_triangle(st,base,lhs,ridge,col.darkened(.10),dir)
			_leaf_triangle(st,lhs,tip,ridge,col,dir)
			_leaf_triangle(st,base,ridge,rhs,col.darkened(.13),dir)
			_leaf_triangle(st,ridge,tip,rhs,col,dir)
	_cache[key]=st.commit()
	return _cache[key]
static func visual(parent:Node3D,mesh:Mesh,mat:Material,p:Vector3,size:Vector3=Vector3.ONE,rot:Vector3=Vector3.ZERO)->MeshInstance3D:
	var i:=MeshInstance3D.new();i.mesh=mesh;i.material_override=mat
	parent.add_child(i);i.position=p;i.scale=size;i.rotation=rot
	return i
static func branch_transform(start:Vector3,end:Vector3,diameter:float)->Transform3D:
	var delta:=end-start
	var b:=Basis(Quaternion(Vector3.UP,delta.normalized())).scaled_local(Vector3(diameter,delta.length(),diameter))
	return Transform3D(b,(start+end)*.5)
static func _face(st:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,d:Vector3,center:Vector3)->void:
	var cross:Vector3=(b-a).cross(c-a)
	if cross.length_squared()<.00000001:return
	var outward:=cross.normalized()
	var reverse:=outward.dot((a+b+c+d)*.25-center)>0
	if not reverse:outward=-outward
	var verts:Array=[a,c,b,a,d,c] if reverse else [a,b,c,a,c,d]
	if c==d:verts.resize(3)
	for i in range(verts.size()):
		st.set_normal(outward)
		st.set_uv(Vector2(float(i%3==1),float(i%3==2)))
		st.add_vertex(verts[i])
static func _car_ring(z:float,half:float,low:float,top:float)->Array[Vector3]:
	return [Vector3(-half*.80,low,z),Vector3(-half,low+.10,z),Vector3(-half,top-.10,z),Vector3(-half*.88,top,z),Vector3(half*.88,top,z),Vector3(half,top-.10,z),Vector3(half,low+.10,z),Vector3(half*.80,low,z)]
static func sedan_body()->ArrayMesh:
	if _cache.has("sedan_body"):return _cache.sedan_body
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings:Array=[]
	# Cross-section at wheel shoulders includes a real arch opening.
	for z:float in [-2.01,-1.83,-1.58,-1.49,-1.39,-1.22,-1.05,-.95,-.86,0,.86,.95,1.05,1.22,1.39,1.49,1.58,1.85,2.01]:
		var edge:float=absf(z)
		var half:=lerpf(.86,.70,smoothstep(1.62,2.01,edge))
		var low:=.30+0.04*smoothstep(1.65,2.01,edge)
		var arch_dist:=absf(edge-1.22)
		if arch_dist<.36:low=maxf(low,.31+sqrt(maxf(0,.36*.36-arch_dist*arch_dist)))
		var top:=lerpf(.97,.80,smoothstep(1.35,2.01,edge))
		rings.append(_car_ring(z,half,low,top))
	for j in range(rings.size()-1):
		var a:Array=rings[j];var b:Array=rings[j+1]
		for k in range(a.size()):
			var n:=(k+1)%a.size()
			_face(st,a[k],b[k],b[n],a[n],Vector3(0,.64,(a[k].z+b[k].z)*.5))
	for pair in [[0,-1.],[rings.size()-1,1.]]:
		var r:Array=rings[int(pair[0])]
		var ctr:=Vector3(0,.60,r[0].z)
		for k in range(r.size()):
			_face(st,r[k],r[(k+1)%r.size()],ctr,ctr,Vector3(0,.60,r[0].z-float(pair[1])*.1))
	_cache.sedan_body=st.commit()
	return _cache.sedan_body
static func sedan_glass()->ArrayMesh:
	if _cache.has("sedan_glass"):return _cache.sedan_glass
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var b:Array[Vector3]=[Vector3(-.73,.91,-1.0),Vector3(.73,.91,-1.0),Vector3(.72,.97,1.20),Vector3(-.72,.97,1.20)]
	var t:Array[Vector3]=[Vector3(-.58,1.44,-.58),Vector3(.58,1.44,-.58),Vector3(.56,1.44,.68),Vector3(-.56,1.44,.68)]
	for k in range(4):_face(st,b[k],b[(k+1)%4],t[(k+1)%4],t[k],Vector3(0,1.12,0))
	_face(st,t[0],t[1],t[2],t[3],Vector3(0,1.12,0))
	_cache.sedan_glass=st.commit()
	return _cache.sedan_glass
static func sedan_visual(parent:Node3D,paint:Material,glass:Material,rubber:Material,metal:Material,lamp:Material,red:Material)->void:
	visual(parent,sedan_body(),paint,Vector3.ZERO)
	visual(parent,sedan_glass(),glass,Vector3.ZERO)
	var roof:=BoxMesh.new();roof.size=Vector3(1.15,.06,1.27)
	visual(parent,roof,paint,Vector3(0,1.45,.05))
	var wheel_mesh:=cylinder(32)
	for side:float in [-1,1]:
		for z:float in [-1.22,1.22]:
			visual(parent,wheel_mesh,rubber,Vector3(side*.79,.31,z),Vector3(.62,.20,.62),Vector3(0,0,PI/2))
			visual(parent,wheel_mesh,metal,Vector3(side*.897,.31,z),Vector3(.39,.025,.39),Vector3(0,0,PI/2))
		var ll:=BoxMesh.new();ll.size=Vector3(.40,.15,.035)
		visual(parent,ll,lamp,Vector3(side*.48,.74,-2.015))
		var rr:=BoxMesh.new();rr.size=Vector3(.31,.18,.035)
		visual(parent,rr,red,Vector3(side*.53,.77,2.015))
