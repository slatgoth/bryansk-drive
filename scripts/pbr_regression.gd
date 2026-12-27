extends Node
## Export-callable RC5 verification of imported PBR data, day/night sky switching,
## and reversible wet appearance. Does not modify external settings.
const Lighting=preload("res://scripts/pbr_lighting.gd")
const Exterior=preload("res://scripts/exterior_materials.gd")
const World=preload("res://scripts/world_materials.gd")
const Cabin=preload("res://scripts/cabin_materials.gd")
func run(scene:Node)->void:
	await get_tree().physics_frame
	var day:Sky=scene.ambient_env.sky
	var day_ok:bool=Lighting.uses_hdr and day.sky_material is PhysicalSkyMaterial and scene.ambient_env.reflected_light_source==Environment.REFLECTION_SOURCE_SKY
	if day_ok:
		var pano:PanoramaSkyMaterial=Lighting.hdr_sky.sky_material
		day_ok=pano.panorama!=null and pano.panorama.get_width()==2048 and pano.panorama.get_height()==1024
	scene.set_night(true)
	var night_ok:bool=scene.night_mode and scene.ambient_env.sky!=day and scene.ambient_env.sky.sky_material is ProceduralSkyMaterial and scene.sun_node.light_energy<0.15
	scene.set_night(false)
	night_ok=night_ok and scene.ambient_env.sky==day and not scene.night_mode
	var paint:=Exterior.paint(Color("#4b5969"))
	var metal:=Exterior.metal()
	var rubber:=Exterior.rubber()
	var glass:=Exterior.window(Color(0.9,0.95,1.0,0.15))
	var pbr_ok:bool=paint.albedo_texture!=null and paint.normal_texture!=null and paint.roughness_texture!=null and paint.roughness==1.0 and paint.clearcoat_enabled and metal.metallic_texture!=null and metal.metallic==1.0 and rubber.metallic==0.0 and rubber.roughness_texture!=null and glass.metallic==0.0 and glass.transparency==BaseMaterial3D.TRANSPARENCY_ALPHA
	var cabin:=Cabin.make("RC5 test",Color.WHITE,1.0,"fabric",4.0,0.2)
	pbr_ok=pbr_ok and cabin.metallic==0.0 and cabin.normal_texture!=null and cabin.roughness_texture!=null and cabin.roughness==1.0
	var dry:StandardMaterial3D=scene.asphalt
	var old_rough:float=dry.roughness
	var old_color:Color=dry.albedo_color
	var old_friction:float=scene.car.surface_mu_scale
	World.set_surface_appearance("wet")
	var wet_ok:bool=dry.roughness<old_rough and dry.albedo_color.r<old_color.r and dry.metallic==0.0 and scene.car.surface_mu_scale==old_friction
	var new_road:=World.road(Color.WHITE)
	wet_ok=wet_ok and new_road.roughness<1.0
	World.set_surface_appearance("dry")
	wet_ok=wet_ok and is_equal_approx(dry.roughness,old_rough) and dry.albedo_color==old_color and is_equal_approx(new_road.roughness,1.0)
	print("PBR REGRESSION physical_sky_and_HDRI_reference=",day_ok," night_restore=",night_ok," materials=",pbr_ok," wet_dry=",wet_ok)
	get_tree().quit(0 if day_ok and night_ok and pbr_ok and wet_ok else 1)
