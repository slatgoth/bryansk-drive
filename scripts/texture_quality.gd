extends RefCounted
## Final release: swap only imported native source textures; leave meshes, UV,
## scalar PBR parameters, live mirrors, shaders, physics and source assets intact.
const BASE:="res://assets/textures/"
const HIGH:="res://assets/textures_high/"
const ULTRA:="res://assets/textures_ultra/"
const META:=&"drivelab_original_texture_paths"
const SLOTS:=[&"albedo_texture",&"normal_texture",&"roughness_texture",&"metallic_texture",&"ao_texture",&"emission_texture",&"height_texture"]
static var last_status:Dictionary={}

static func _select(path:String,profile:String)->String:
	if not path.begins_with(BASE):return path
	var rel:=path.trim_prefix(BASE)
	if profile=="ultra" and ResourceLoader.exists(ULTRA+rel):return ULTRA+rel
	if profile in ["high","ultra"] and ResourceLoader.exists(HIGH+rel):return HIGH+rel
	return path

static func _materials(node:Node)->Array[BaseMaterial3D]:
	var found:Dictionary={}
	# Mesh surfaces may share an original material across hundreds of instances.
	# Keep one entry per material instance; MultiMesh uses its material once.
	for n in node.find_children("*","GeometryInstance3D",true,false):
		var candidates:Array[Material]=[]
		if n.material_override!=null:candidates.append(n.material_override)
		if n.material_overlay!=null:candidates.append(n.material_overlay)
		if n.material_override==null:
			if n is MeshInstance3D and n.mesh!=null:
				for k in n.mesh.get_surface_count():
					var m:Material=n.get_active_material(k)
					if m!=null:candidates.append(m)
			elif n is MultiMeshInstance3D and n.multimesh!=null and n.multimesh.mesh!=null:
				for k in n.multimesh.mesh.get_surface_count():
					var m:Material=n.multimesh.mesh.surface_get_material(k)
					if m!=null:candidates.append(m)
		for material:Material in candidates:
			if material is BaseMaterial3D:found[material.get_instance_id()]=material
	var list:Array[BaseMaterial3D]=[]
	for m in found.values():list.append(m)
	return list

static func apply(node:Node,profile:String)->Dictionary:
	if node==null:return {}
	var loaded:Dictionary={}
	var paths:Dictionary={}
	var replaced:=0
	var missing:=0
	var materials:=_materials(node)
	for m:BaseMaterial3D in materials:
		var original:Dictionary=m.get_meta(META,{})
		# Store path strings, not extra Texture references. When changing profile
		# the obsolete 4K/8K resource can be freed when no longer referenced.
		for prop: StringName in SLOTS:
			if not original.has(prop):
				var current:Texture2D=m.get(prop) as Texture2D
				if current!=null and current.resource_path.begins_with(BASE):original[prop]=current.resource_path
		if original.is_empty():continue
		m.set_meta(META,original)
		for prop: StringName in original:
			var base_path:String=original[prop]
			var target:=_select(base_path,profile)
			var old:Texture2D=m.get(prop) as Texture2D
			var tex:Texture2D=old
			if old==null or old.resource_path!=target:
				if not loaded.has(target):loaded[target]=load(target) as Texture2D
				tex=loaded[target] as Texture2D
				if tex==null:
					missing+=1
					continue
				m.set(prop,tex)
				replaced+=1
			if tex!=null:paths[tex.resource_path]=Vector2i(tex.get_width(),tex.get_height())
	var count4:=0
	var count8:=0
	var base_count:=0
	var groups:Dictionary={}
	for p in paths:
		var size:Vector2i=paths[p]
		var group:String="base"
		if p.begins_with(HIGH):group="4k";count4+=1
		elif p.begins_with(ULTRA):group="8k";count8+=1
		else:base_count+=1
		var relative:String=p.replace(BASE,"").replace(HIGH,"").replace(ULTRA,"")
		var domain:String=relative.get_slice("/",0)
		var key:String=domain+"/"+group
		groups[key]=int(groups.get(key,0))+1
	last_status={"profile":profile,"materials":materials.size(),"changed_slots":replaced,"base_maps":base_count,"high_maps":count4,"ultra_maps":count8,"failed":missing,"groups":groups,"paths":paths}
	return last_status.duplicate(true)

static func status()->Dictionary:
	return last_status.duplicate(true)
