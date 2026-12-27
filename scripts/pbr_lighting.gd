extends RefCounted
## Analytic atmospheric daylight and physically motivated sun spectrum.
## Relative light intensities remain game-tuned, not lux-calibrated.
## The RC5 panorama is kept as an offline fallback/reference, not mixed into
## analytic sky (which would add a second, incorrectly positioned sun).
const HDR_PATH:="res://assets/lighting/kloppenheim_03_puresky_2k.hdr"
const SUN_KELVIN:=5800.0
const MOON_KELVIN:=4300.0
static var day_sky:Sky
static var night_sky:Sky
static var hdr_sky:Sky
static var uses_hdr:=false

# Correlated temperature to linear XYZ/sRGB using CIE 1960 approximation.
# Same mathematical method described in Filament direct lighting docs and
# Godot's MIT light_3d.cpp; manual conversion preserves the sim's relative
# light units instead of globally switching headlights/camera to lux.
static func kelvin_color(kelvin:float)->Color:
	var t:=clampf(kelvin,1000.0,15000.0)
	var t2:=t*t
	var u:float=(0.860117757+1.54118254e-4*t+1.28641212e-7*t2)/(1.0+8.42420235e-4*t+7.08145163e-7*t2)
	var v:float=(0.317398726+4.22806245e-5*t+4.20481691e-8*t2)/(1.0-2.89741816e-5*t+1.61456053e-7*t2)
	var d:=1.0/(2.0*u-8.0*v+4.0)
	var x:=3.0*u*d
	var y:=2.0*v*d
	var xyz:=Vector3(x/maxf(y,0.00001),1.0,(1.0-x-y)/maxf(y,0.00001))
	var rgb:=Vector3(3.2404542*xyz.x-1.5371385*xyz.y-0.4985314*xyz.z,-0.9692660*xyz.x+1.8760108*xyz.y+0.0415560*xyz.z,0.0556434*xyz.x-0.2040259*xyz.y+1.0572252*xyz.z)
	rgb/=maxf(0.00001,maxf(rgb.x,maxf(rgb.y,rgb.z)))
	return Color(clampf(rgb.x,0,1),clampf(rgb.y,0,1),clampf(rgb.z,0,1)).linear_to_srgb()

static func _night()->Sky:
	var sky:=Sky.new()
	sky.radiance_size=Sky.RADIANCE_SIZE_128
	var mat:=ProceduralSkyMaterial.new()
	mat.sky_top_color=Color("#101b32")
	mat.sky_horizon_color=Color("#303c55")
	mat.ground_bottom_color=Color("#202532")
	mat.ground_horizon_color=Color("#242d3e")
	mat.sun_angle_max=3.0
	mat.sun_curve=0.12
	sky.sky_material=mat
	return sky

static func _initialize_skies()->void:
	if day_sky!=null and night_sky!=null:return
	day_sky=Sky.new()
	day_sky.radiance_size=Sky.RADIANCE_SIZE_128
	var physical:=PhysicalSkyMaterial.new()
	physical.rayleigh_coefficient=2.0
	physical.rayleigh_color=Color(0.3,0.405,0.6)
	physical.mie_coefficient=0.0045
	physical.mie_color=Color(0.69,0.729,0.812)
	physical.mie_eccentricity=0.8
	physical.turbidity=3.2
	physical.ground_color=Color(0.13,0.13,0.115)
	physical.sun_disk_scale=1.0
	physical.energy_multiplier=1.10
	physical.use_debanding=true
	day_sky.sky_material=physical
	night_sky=_night()
	if ResourceLoader.exists(HDR_PATH):
		var tex:=load(HDR_PATH) as Texture2D
		if tex!=null:
			hdr_sky=Sky.new()
			hdr_sky.radiance_size=Sky.RADIANCE_SIZE_128
			var pano:=PanoramaSkyMaterial.new()
			pano.panorama=tex
			pano.energy_multiplier=0.76
			hdr_sky.sky_material=pano
			uses_hdr=true

static func configure(env:Environment,sun:DirectionalLight3D,night:bool)->void:
	_initialize_skies()
	env.background_mode=Environment.BG_SKY
	env.sky=night_sky if night else day_sky
	env.sky_rotation=Vector3.ZERO
	env.reflected_light_source=Environment.REFLECTION_SOURCE_SKY
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("#839acb") if night else Color("#e2ebf5")
	env.ambient_light_energy=0.13 if night else 0.52
	env.ambient_light_sky_contribution=0.18 if night else 0.72
	env.tonemap_mode=Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure=1.05 if night else 1.0
	env.tonemap_white=4.0
	env.fog_enabled=true
	env.fog_light_color=Color("#25334a") if night else Color("#aabcca")
	env.fog_density=0.00055 if night else 0.00062
	env.fog_sky_affect=0.08
	env.fog_aerial_perspective=0.03 if night else 0.24
	env.fog_sun_scatter=0.0 if night else 0.12
	sun.rotation_degrees=Vector3(-44,-33,0) if night else Vector3(-58.7,-36.0,0)
	sun.light_energy=0.08 if night else 1.05
	sun.light_temperature=MOON_KELVIN if night else SUN_KELVIN
	sun.light_color=kelvin_color(sun.light_temperature)
	# Angular diameter of solar disk, degrees; physically-inspired penumbra in Forward+.
	sun.light_angular_distance=0.52 if night else 0.53
	sun.light_indirect_energy=1.0
	sun.light_bake_mode=Light3D.BAKE_DYNAMIC
