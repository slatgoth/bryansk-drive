extends RefCounted
## Reusable, imported PBR exterior assets: see data/VEHICLE_EXTERIOR_TEXTURES.md.
## Material factory only, no geometry, collision or simulation state. RC5:
## roughness and metallic maps are LINEAR data; albedo/emission are color.
## Godot multiplies scalar roughness and metallic by their respective textures.
const PATH="res://assets/textures/vehicle_exterior/"
static var cached:Dictionary={}
static func texture(name:String)->Texture2D:
	if not cached.has(name):cached[name]=load(PATH+name) as Texture2D
	return cached[name] as Texture2D
static func base(color:Color,roughness:float,metallic:float)->StandardMaterial3D:
	var m:=StandardMaterial3D.new();m.albedo_color=color;m.roughness=roughness;m.metallic=metallic
	# Standard PBR lobe; .5 is Godot's ordinary dielectric specular control.
	m.metallic_specular=0.5
	m.diffuse_mode=BaseMaterial3D.DIFFUSE_BURLEY;m.specular_mode=BaseMaterial3D.SPECULAR_SCHLICK_GGX
	m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m
static func mapped(m:StandardMaterial3D,color_file:String,normal_file:String,roughness_file:String,scale:float,normal_strength:float,triplanar:=true)->StandardMaterial3D:
	m.albedo_texture=texture(color_file)
	m.normal_texture=texture(normal_file);m.normal_enabled=m.normal_texture!=null;m.normal_scale=normal_strength
	m.roughness_texture=texture(roughness_file);m.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_RED
	m.uv1_triplanar=triplanar;m.uv1_world_triplanar=false;m.uv1_scale=Vector3.ONE*scale
	m.uv1_triplanar_sharpness=3.0
	return m
static func paint(color:Color)->StandardMaterial3D:
	# Car paint is largely a coated dielectric; 0.18 represents unresolved
	# metallic flakes mixed with pigment, not bare sheet metal. The .34 roughness
	# is calibrated in the texture itself, so scalar stays 1.0. Clearcoat is a
	# separate narrower lobe with restrained strength rather than a mirror shine.
	var m:=mapped(base(color,1.0,0.18),"PaintFlake_Color.png","PaintFlake_NormalGL.png","PaintFlake_Roughness_RC5.png",20.0,0.065)
	m.resource_name="PBR / automotive metallic-flake clearcoat"
	m.clearcoat_enabled=true;m.clearcoat=0.42;m.clearcoat_roughness=0.24
	return m
static func trim(color:Color=Color.WHITE)->StandardMaterial3D:
	var m:=mapped(base(color,1.0,0.0),"Plastic012A_1K-JPG_Color.jpg","Plastic012A_1K-JPG_NormalGL.jpg","Plastic012A_MatteRoughness_RC5.png",5.0,0.12)
	m.resource_name="PBR / matte exterior polymer"
	return m
static func gloss_trim(color:Color=Color.WHITE)->StandardMaterial3D:
	var m:=mapped(base(color,1.0,0.0),"Plastic006_1K-JPG_Color.jpg","Plastic006_1K-JPG_NormalGL.jpg","Plastic006_1K-JPG_Roughness.jpg",6.0,0.10)
	m.resource_name="PBR / smooth exterior polymer"
	return m
static func metal(color:Color=Color("#c5cbd1"))->StandardMaterial3D:
	# Conductive exposed metal finish. The actual source metallic map is near 1;
	# keep its map and scalar, and calibrate the unrealistically slick .055
	# source roughness upward to a restrained real-world satin/chrome approximation.
	var m:=mapped(base(color,1.0,1.0),"Metal050A_1K-JPG_Color.jpg","Metal050A_1K-JPG_NormalGL.jpg","Metal050A_SatinRoughness_RC5.png",3.0,0.045)
	m.metallic_texture=texture("Metal050A_1K-JPG_Metalness.jpg");m.metallic_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_RED
	m.resource_name="PBR / metallic satin trim"
	return m
static func reflector(color:Color)->StandardMaterial3D:
	# True metallic lamp reflector, distinct from the dielectric covering lens.
	var m:=metal(color);m.roughness=0.78;m.resource_name="PBR / metallic optical reflector"
	return m
static func wheel_finish(color:Color=Color("#c5cbd1"))->StandardMaterial3D:
	# Factory-type silver coated wheel cover, not a bare polished aluminum rim.
	# Approximate unresolved metallic pigment within a dielectric coating; no
	# bare-metal map because this surface is paint/plastic rather than a conductor.
	var m:=mapped(base(color,1.0,0.16),"Metal050A_1K-JPG_Color.jpg","Metal050A_1K-JPG_NormalGL.jpg","Metal050A_CoatedWheelRoughness_RC5.png",3.0,0.045)
	m.resource_name="PBR / coated wheel finish"
	m.clearcoat_enabled=true;m.clearcoat=0.16;m.clearcoat_roughness=0.34
	return m
static func rubber()->StandardMaterial3D:
	var m:=mapped(base(Color("#b4b4b4"),1.0,0.0),"Rubber001_1K-JPG_Color.jpg","Rubber001_1K-JPG_NormalGL.jpg","Rubber001_MatteRoughness_RC5.png",7.0,0.10)
	m.resource_name="PBR / generic molded rubber"
	return m
static func tire()->StandardMaterial3D:
	# Player tire UV already covers the circumference and complete profile.
	var m:=mapped(base(Color.WHITE,1.0,0.0),"TireRoad_Color.png","TireRoad_NormalGL.png","TireRoad_Roughness.png",1.0,0.67,false)
	m.resource_name="PBR / rubber tire tread"
	return m
static func lens(color:Color,rough_target:=0.24,metallic:=0.0)->StandardMaterial3D:
	# Existing lens patches approximate smooth transparent polymer over an opaque
	# light housing. Optical fluting is mapped; it remains a dielectric finish.
	# The source roughness average is .358: scale deliberately to target mean.
	var m:=mapped(base(color,clampf(rough_target/0.358,0.0,1.0),metallic),"Optic_Color.png","Optic_NormalGL.png","Optic_Roughness.png",4.0,0.13)
	m.resource_name="PBR / dielectric lamp lens"
	return m
static func emitter(color:Color,energy:float)->StandardMaterial3D:
	# Preserve the legacy light intensities and visible-state switching. A neutral
	# pattern weakly modulates color/emission instead of making a matte flat sticker.
	var m:=lens(color,0.24,0.0);m.resource_name="PBR / switched lamp emissive zone"
	m.emission_enabled=true;m.emission=color;m.emission_energy_multiplier=energy
	m.emission_texture=texture("Optic_Color.png");m.emission_operator=BaseMaterial3D.EMISSION_OP_MULTIPLY
	m.cull_mode=BaseMaterial3D.CULL_DISABLED
	return m
static func window(color:Color)->StandardMaterial3D:
	# Glass is a dielectric, not metal. Built-in Schlick-Fresnel response supplies
	# grazing-angle highlights; one smooth surface, no duplicate clearcoat lobe.
	# Constant modest alpha is a deliberate optical approximation favoring readable
	# roads and mirrors on Compatibility: no fake distortion or opaque dirt.
	var m:=base(color,0.11,0.0);m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	m.clearcoat_enabled=false;m.resource_name="PBR / transparent safety glazing"
	return m
