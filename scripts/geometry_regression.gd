extends Node
## Export-callable geometry checks. No change to gameplay/physics.
func run(scene:Node)->void:
	await get_tree().physics_frame
	var car=scene.car
	var triangles:=0
	var meshes:=0
	var invalid:=0
	var duplicates:Dictionary={}
	for n in car.find_children("*","MeshInstance3D",true,false):
		var mesh:Mesh=n.mesh
		if mesh==null:continue
		meshes+=1
		var id:=mesh.get_instance_id()
		if duplicates.has(id):
			triangles+=int(duplicates[id])
			continue
		var t:=0
		for k in mesh.get_surface_count():
			var a:=mesh.surface_get_arrays(k)
			if a.is_empty():continue
			var vs=a[Mesh.ARRAY_VERTEX]
			var ns=a[Mesh.ARRAY_NORMAL]
			var ix=a[Mesh.ARRAY_INDEX]
			if vs==null:continue
			for v:Vector3 in vs:
				if not v.is_finite():invalid+=1
			if ns!=null:
				for v:Vector3 in ns:
					if not v.is_finite():invalid+=1
			t+=int((ix.size() if ix!=null and ix.size()>0 else vs.size())/3.0)
		duplicates[id]=t
		triangles+=t
	var rich:bool=triangles>=250000 and meshes>450
	var accessories:bool=car.wheel_visuals.size()==4 and car.mirror_views.size()==3 and car.wiper_pivots.size()==2
	var dimensions:bool=absf(car.wheelbase-2.476)<0.001 and absf(car.wheel_radius-0.289)<0.001 and absf(car.track-1.430)<0.001
	var world:bool=preload("res://scripts/world_geometry.gd").canopy().get_faces().size()/3>=2000 and preload("res://scripts/world_geometry.gd").sedan_body().get_faces().size()/3>=250
	var ok:bool=rich and invalid==0 and accessories and dimensions and world
	print("GEOMETRY REGRESSION triangles=",triangles," meshes=",meshes," unique=",duplicates.size()," invalid=",invalid," accessories=",accessories," dimensions=",dimensions," world=",world," passed=",ok)
	get_tree().quit(0 if ok else 1)
