extends RefCounted
## Offline CC0 world materials. Actual maps and provenance under assets/textures/world.
## World-space triplanar scale means one tile = documented physical scan size;
## keeps material consistent on large, rotated and sloping geometry without collision changes.
const ROOT="res://assets/textures/world/"
const ExteriorMaterials=preload("res://scripts/exterior_materials.gd")
const TILE_M:Dictionary={
	"asphalt_02":3.0,"clean_asphalt":2.10,"concrete_floor_01":2.0,
	"concrete_pavement_02":1.8,"grass_ground":2.51,"brick_wall_001":3.0,"grey_plaster":1.0,"bark_brown_01":1.0
}
static var _textures:Dictionary={}
static var _roads:Array[Dictionary]=[]
static var _surface_appearance:String="dry"

static func _tex(id:String,role:String)->Texture2D:
	var path:=ROOT+id+"_"+role+".jpg"
	if _textures.has(path):return _textures[path]
	var texture:Texture2D=null
	if ResourceLoader.exists(path):
		texture=load(path) as Texture2D
	if texture!=null:_textures[path]=texture
	return texture

static func pbr(id:String,tint:Color=Color.WHITE,strength:float=0.45,world_mapping:=true,tile_override:=0.0)->StandardMaterial3D:
	var m:=StandardMaterial3D.new()
	m.resource_name="World / "+id
	m.albedo_color=tint
	# The texture is a scalar multiplier in Godot; use 1.0 for the measured
	# roughness map, not another arbitrary low multiplier.
	m.roughness=1.0
	m.metallic=0.0
	m.metallic_specular=0.45
	m.albedo_texture=_tex(id,"albedo")
	var normal:=_tex(id,"normal")
	if normal!=null:
		m.normal_enabled=true
		m.normal_texture=normal
		m.normal_scale=strength
	var rough:=_tex(id,"roughness")
	if id=="clean_asphalt":
		var dry_rough:=_tex(id,"roughness_dry")
		if dry_rough!=null:rough=dry_rough
	elif id=="concrete_floor_01":
		var curb_rough:=_tex(id,"roughness_curb")
		if curb_rough!=null:rough=curb_rough
	if rough!=null:
		m.roughness_texture=rough
		m.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_RED
	m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.texture_repeat=true
	m.uv1_triplanar=world_mapping
	if world_mapping:
		m.uv1_world_triplanar=true
		m.uv1_triplanar_sharpness=6.0
		var tile:float=tile_override if tile_override>0.0 else float(TILE_M.get(id,1.0))
		m.uv1_scale=Vector3.ONE/maxf(0.05,tile)
	var fallback:Dictionary={"asphalt_02":Color("#555859"),"clean_asphalt":Color("#44494a"),"concrete_floor_01":Color("#9a9590"),"concrete_pavement_02":Color("#a9a7a4"),"grass_ground":Color("#647653"),"grey_plaster":Color("#b2b0a7"),"brick_wall_001":Color("#9e7661"),"bark_brown_01":Color("#635748")}
	if m.albedo_texture==null:m.albedo_color=tint*fallback.get(id,Color("#b0b0aa"))
	return m

static func asphalt(clean:=false)->StandardMaterial3D:
	# Non-driving asphalt (roofing); it is deliberately not in the wet-road registry.
	var m:=pbr("clean_asphalt" if clean else "asphalt_02",Color(0.97,0.985,1.0),0.54 if clean else 0.43)
	m.metallic_specular=0.43
	return m

static func road(tint:Color=Color.WHITE)->StandardMaterial3D:
	var m:=pbr("clean_asphalt",tint,0.58)
	m.resource_name="World / road asphalt"
	m.metallic_specular=0.34
	var entry:Dictionary={"ref":weakref(m),"dry_tint":m.albedo_color,"dry_normal":m.normal_scale,"dry_roughness":m.roughness,"dry_specular":m.metallic_specular}
	_roads.append(entry)
	_apply_road_appearance(entry)
	return m

static func _apply_road_appearance(entry:Dictionary)->void:
	var m:StandardMaterial3D=entry.ref.get_ref()
	if m==null:return
	var color:Color=entry.dry_tint
	var wet:bool=_surface_appearance=="wet"
	# One-layer wet dielectric approximation: darkened diffuse, smoother water
	# film at grazing angle. Preserve map pattern and all physical contacts.
	m.albedo_color=Color(color.r*0.76,color.g*0.78,color.b*0.80,color.a) if wet else color
	m.roughness=float(entry.dry_roughness)*(0.55 if wet else 1.0)
	m.normal_scale=float(entry.dry_normal)*(0.67 if wet else 1.0)
	m.metallic_specular=0.40 if wet else float(entry.dry_specular)
	m.metallic=0.0

static func set_surface_appearance(mode:String)->void:
	# Snow and ice remain friction-only scenarios until suitable surface scans exist.
	_surface_appearance="wet" if mode=="wet" else "dry"
	var live:Array[Dictionary]=[]
	for entry in _roads:
		if entry.ref.get_ref()!=null:
			_apply_road_appearance(entry)
			live.append(entry)
	_roads=live

static func get_surface_appearance()->String:
	return _surface_appearance

static func concrete()->StandardMaterial3D:
	var m:=pbr("concrete_floor_01",Color(0.91,0.99,1.10),0.48)
	m.metallic_specular=0.38
	return m

static func paving()->StandardMaterial3D:
	var m:=pbr("concrete_pavement_02",Color(0.96,1.0,1.04),0.58)
	m.metallic_specular=0.41
	return m

static func ground()->StandardMaterial3D:
	var m:=pbr("grass_ground",Color(0.76,1.0,0.86),0.52)
	m.metallic_specular=0.24
	return m

static func marking(color:Color)->StandardMaterial3D:
	# Keep pigment contrast: no dark albedo modulation or damaged line mask.
	# Very shallow real surface grain and roughness only.
	var m:=pbr("concrete_floor_01",color,0.075,true,0.85)
	m.resource_name="World / high contrast road paint"
	m.albedo_color=color
	m.albedo_texture=null
	m.roughness_texture=null
	m.roughness=0.77
	m.metallic_specular=0.38
	return m

static func plain_wall(tint:Color,brick:=false)->StandardMaterial3D:
	var m:=pbr("brick_wall_001" if brick else "grey_plaster",tint,0.45 if not brick else 0.62)
	m.metallic_specular=0.40
	return m

static func facade(id:String,tint:Color)->StandardMaterial3D:
	# City walls already have floor-module UV, 3.2m horizontally and 3.1m vertically.
	# Generated module comprises real CC0 wall substrate and original synthetic window overlays.
	var m:=pbr(id,tint,0.52,false)
	m.metallic_specular=0.45
	m.cull_mode=BaseMaterial3D.CULL_DISABLED
	return m


static func bark()->StandardMaterial3D:
	var m:=pbr("bark_brown_01",Color(0.94,0.96,1.0),0.57)
	m.metallic_specular=0.25
	return m

static func metal_pole(tint:Color=Color("#9da4a5"),painted:=false)->StandardMaterial3D:
	# Reuse licensed vehicle exterior Metal050A maps, treated as weathered neutral
	# metal with an approximate half-metre detail scale and shallow relief.
	var m:=ExteriorMaterials.metal(tint)
	m.resource_name="World / galvanized neutral pole"
	m.uv1_world_triplanar=true
	m.uv1_scale=Vector3.ONE*2.0
	m.normal_scale=0.12
	# Metal050A roughness is polished (~0.055), so multiplying it by .84
	# would yield mirror-like galvanized poles. Retain scanned albedo/normal
	# but use a weathered scalar appropriate to the actual fixture.
	m.roughness_texture=null
	m.metallic=0.05 if painted else 0.82
	m.roughness=0.74 if painted else 0.66
	m.metallic_specular=0.40 if painted else 0.50
	return m

static func glass(tint:Color,transparent:=true)->StandardMaterial3D:
	var m:=StandardMaterial3D.new()
	m.resource_name="World / architectural dielectric glass"
	m.albedo_color=tint
	m.metallic=0.0
	m.metallic_specular=0.50
	m.roughness=0.15 if transparent else 0.21
	if transparent:
		m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode=BaseMaterial3D.CULL_DISABLED
	return m

static var foliage_micro:ImageTexture
static func _foliage_microtexture()->ImageTexture:
	# Hand-built seamless microtexture: overlapping oval leaf silhouettes, dark
	# contact pockets, pale midribs; no external recording/photograph or asset.
	if foliage_micro!=null:return foliage_micro
	const size:=256
	var image:=Image.create(size,size,false,Image.FORMAT_RGB8)
	var random:=RandomNumberGenerator.new();random.seed=17630
	image.fill(Color(.50,.57,.45))
	for j in range(220):
		var cx:=random.randi_range(0,size-1)
		var cy:=random.randi_range(0,size-1)
		var length:=random.randf_range(8.0,19.0)
		var width:=length*random.randf_range(.33,.51)
		var a:=random.randf_range(0.0,TAU)
		var ca:=cos(a);var sa:=sin(a)
		var tint:=random.randf_range(.60,1.0)
		var green:=random.randf_range(.92,1.0)
		var radius:=ceili(length)
		for dy in range(-radius,radius+1):
			for dx in range(-radius,radius+1):
				var u:float=(float(dx)*ca+float(dy)*sa)/length
				var v:float=(-float(dx)*sa+float(dy)*ca)/width
				# Pointed leaf profile; fine serration and lighter central vein.
				if absf(u)>1.0:continue
				var edge:float=(1.0-absf(u))*1.16+.055*sin(u*39.0)
				if absf(v)>edge:continue
				var shade:=tint*(.82+.14*(1.0-absf(v))+0.04*u)
				if absf(v)<.07:shade=minf(1.0,shade+.12)
				var col:=Color(shade*.94,shade*green,shade*.82)
				image.set_pixel(posmod(cx+dx,size),posmod(cy+dy,size),col)
	image.generate_mipmaps()
	foliage_micro=ImageTexture.create_from_image(image)
	return foliage_micro
static func foliage(tint:Color)->StandardMaterial3D:
	var m:=StandardMaterial3D.new()
	m.resource_name="World / textured leaf cluster"
	m.albedo_color=tint.lightened(.20)
	m.albedo_texture=_foliage_microtexture()
	m.vertex_color_use_as_albedo=true
	m.vertex_color_is_srgb=true
	m.uv1_triplanar=true
	m.uv1_scale=Vector3.ONE*2.7
	m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.cull_mode=BaseMaterial3D.CULL_DISABLED
	m.metallic=0.0
	m.roughness=0.90
	m.metallic_specular=0.28
	return m
