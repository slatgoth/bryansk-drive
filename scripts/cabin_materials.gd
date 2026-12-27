extends RefCounted
## Godot StandardMaterial3D PBR: dielectric materials stay metallic=0, steel
## is metallic=1, and roughness textures encode absolute roughness. The
## object-local triplanar projection sticks to moving procedural parts.
const PATH := "res://assets/textures/vehicle_interior/"

static func finish(mat:StandardMaterial3D,id:String,repeats_per_m:float,normal_strength:float,use_roughness_map:bool=true)->StandardMaterial3D:
	var color_path:=PATH+id+"_color.jpg"
	var rough_path:=PATH+id+"_roughness.jpg"
	var normal_path:=PATH+id+"_normalgl.jpg"
	if not ResourceLoader.exists(color_path):return mat
	mat.albedo_texture=load(color_path) as Texture2D
	mat.uv1_triplanar=true
	mat.uv1_world_triplanar=false
	mat.uv1_scale=Vector3.ONE*repeats_per_m
	mat.uv1_triplanar_sharpness=4.0
	mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if use_roughness_map and ResourceLoader.exists(rough_path):
		# The RC4 asset derivative already contains measured-looking absolute
		# roughness values. A second scalar would unintentionally reduce them.
		mat.roughness=1.0
		mat.roughness_texture=load(rough_path) as Texture2D
		mat.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_RED
	if normal_strength>0.0 and ResourceLoader.exists(normal_path):
		mat.normal_enabled=true
		mat.normal_texture=load(normal_path) as Texture2D
		mat.normal_scale=normal_strength
	return mat

static func solid(name:String,color:Color,roughness:float,metallic:float=0.0)->StandardMaterial3D:
	var m:=StandardMaterial3D.new()
	m.resource_name=name
	m.albedo_color=color
	m.roughness=roughness
	m.metallic=metallic
	# Standard dielectric Fresnel baseline, rather than arbitrary metal mix.
	m.metallic_specular=0.5
	return m

static func make(name:String,color:Color,roughness:float,id:String,repeats_per_m:float,normal_strength:float,use_roughness_map:bool=true)->StandardMaterial3D:
	return finish(solid(name,color,roughness),id,repeats_per_m,normal_strength,use_roughness_map)
