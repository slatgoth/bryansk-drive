extends Node
## Export-callable profile and lighting assertions. Headless checks actual
## fallback; with display, checks actual SDFGI/SSR switches, not hardware RT.
const GI=preload("res://scripts/dynamic_gi.gd")
const Lighting=preload("res://scripts/pbr_lighting.gd")
func run(scene:Node)->void:
	await get_tree().physics_frame
	var tag_ok:bool=int(scene.gi_world_status.get("static",0))>0 and int(scene.gi_world_status.get("dynamic",0))>0 and int(scene.gi_world_status.get("headlights",0))>0
	var sky:Sky=scene.ambient_env.sky
	var physical_ok:bool=sky.sky_material is PhysicalSkyMaterial and absf(scene.sun_node.light_temperature-Lighting.SUN_KELVIN)<1 and scene.sun_node.light_color.r>scene.sun_node.light_color.b
	if physical_ok:
		var sm:PhysicalSkyMaterial=sky.sky_material
		physical_ok=sm.rayleigh_coefficient>0 and sm.mie_coefficient>0 and sm.turbidity>1.0 and scene.ambient_env.fog_aerial_perspective>0
	var supported:bool=GI.supported()
	var profile_ok:bool=scene.set_graphics_profile("fast",false) and not scene.ambient_env.sdfgi_enabled and (scene.ambient_env.ssil_enabled==supported)
	profile_ok=profile_ok and scene.set_graphics_profile("balanced",false) and (scene.ambient_env.sdfgi_enabled==supported)
	profile_ok=profile_ok and scene.set_graphics_profile("high",false) and (scene.ambient_env.sdfgi_enabled==supported)
	var reflect_ok:bool=scene.scene_reflections.status().sky_fallback and scene.scene_reflections.status().ssr==scene.scene_reflections.supported_ssr()
	var mirror_ok:bool=scene.car.mirror_cams.size()==3
	for cam in scene.car.mirror_cams:
		var env:Environment=cam.environment
		mirror_ok=mirror_ok and env!=null and not env.sdfgi_enabled and not env.ssr_enabled and not env.ssil_enabled and env.sky==scene.ambient_env.sky
	scene.set_night(true)
	var night_ok:bool=scene.ambient_env.sky!=sky and scene.ambient_env.sky.sky_material is ProceduralSkyMaterial and scene.scene_reflections.status().night
	scene.set_night(false)
	night_ok=night_ok and scene.ambient_env.sky==sky
	scene.set_graphics_profile("fast",false)
	print("GI REGRESSION physical_sky=",physical_ok," static_dynamic_tags=",tag_ok," profiles=",profile_ok," ssr_fallback=",reflect_ok," mirrors=",mirror_ok," night=",night_ok," actual_forward_plus=",supported)
	get_tree().quit(0 if physical_ok and tag_ok and profile_ok and reflect_ok and mirror_ok and night_ok else 1)
