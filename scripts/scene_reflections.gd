extends Node3D
## RC6 scene reflections: built-in Godot Forward+ SSR, limited static probes,
## and the existing day/night sky fallback. This is NOT hardware ray tracing.
## No physics, scene geometry, camera positions or per-frame probe movement.
const CAPTURE_STATIC_WORLD:=1 # Layer 1: static world; excludes live player 2/4 and NPC 8.
const RECEIVER_MASK:=1|4|8   # World/wet road, external body/glazing tag 4, NPCs 8.
const QUALITY_PROFILES:Dictionary={
	"off":{"steps":0,"depth":0.20,"probes":false},
	"fast":{"steps":24,"depth":0.22,"probes":false},
	"balanced":{"steps":48,"depth":0.20,"probes":true},
	"high":{"steps":64,"depth":0.18,"probes":true},
}
var scene_environment:Environment
var quality:String="balanced"
var city_zone:=false
var city_origin:=Vector3.ZERO
var night:=false
var probes:Array[ReflectionProbe]=[]
var refresh_generation:=0
var probe_builds:=0

func configure(env:Environment,profile:String="balanced")->void:
	var chosen:=profile if QUALITY_PROFILES.has(profile) else "balanced"
	var changed:=scene_environment!=env or quality!=chosen
	scene_environment=env
	quality=chosen
	_apply_ssr()
	if changed:_request_probe_refresh()

func set_quality(profile:String)->bool:
	if not QUALITY_PROFILES.has(profile):return false
	configure(scene_environment,profile)
	return true

func set_zone(in_city:bool,origin:Vector3=Vector3.ZERO)->void:
	var target_origin:=origin if in_city else Vector3.ZERO
	if city_zone==in_city and city_origin.is_equal_approx(target_origin):return
	city_zone=in_city;city_origin=target_origin
	# The old zone is immediately removed; build new bounded volumes only after
	# city.set_active(true) and static meshes enter the tree in the caller.
	_request_probe_refresh()

func set_night(on:bool)->void:
	if night==on:return
	night=on
	# A cached sunny cubemap would leak daylight at night. Remove it immediately;
	# the active dark sky and screen-space reflection remain as fallbacks. Day
	# probes are captured once again only when daytime resumes.
	_request_probe_refresh()

func supported_ssr()->bool:
	return RenderingServer.get_current_rendering_method()=="forward_plus"

func _apply_ssr()->void:
	if scene_environment==null:return
	var config:Dictionary=QUALITY_PROFILES[quality]
	var steps:int=int(config.steps)
	scene_environment.ssr_enabled=steps>0 and supported_ssr()
	scene_environment.ssr_max_steps=maxi(1,steps)
	scene_environment.ssr_depth_tolerance=float(config.depth)
	scene_environment.ssr_fade_in=0.15
	scene_environment.ssr_fade_out=2.0
	# Existing active HDR day sky / dark night sky supplies off-screen fallback;
	# SSR does not replace it or the actual rear/side mirror viewports.
	scene_environment.reflected_light_source=Environment.REFLECTION_SOURCE_SKY

func _request_probe_refresh()->void:
	refresh_generation+=1
	_clear_probes()
	if is_inside_tree() and scene_environment!=null:
		_refresh_probes.call_deferred(refresh_generation)

func _clear_probes()->void:
	for probe:ReflectionProbe in probes:
		if is_instance_valid(probe):
			probe.visible=false
			if probe.get_parent()==self:remove_child(probe)
			probe.queue_free()
	probes.clear()

func _refresh_probes(ticket:int)->void:
	if ticket!=refresh_generation or not is_inside_tree() or scene_environment==null:return
	# This intentionally leaves the fallback on non-Forward+ renderers, on fast,
	# and at night. Probes are not a requirement for using the simulator.
	if night or not supported_ssr() or not bool(QUALITY_PROFILES[quality].probes):return
	if city_zone:
		# Known local coordinates from the existing OSM driveable map. The two
		# boxes cover the starting block and one dense training intersection,
		# not the whole 3km district or all of the exam route.
		_add_probe("CityStartReflection",city_origin+Vector3(-52,2.4,29),Vector3(52,12,56),85.0)
		_add_probe("CityProspectReflection",city_origin+Vector3(-1380,2.7,787),Vector3(64,14,60),98.0)
	else:
		# Local static scenery near hill and parking exercises. Positions are
		# fixed in training world coordinates, never attached to the player.
		_add_probe("HillAreaReflection",Vector3(-19,2.4,-13),Vector3(38,10,42),74.0)
		_add_probe("ParkingAreaReflection",Vector3(22,2.4,12),Vector3(38,10,38),74.0)
	probe_builds+=1

func _add_probe(label:String,at:Vector3,box_size:Vector3,distance:float)->void:
	var probe:=ReflectionProbe.new()
	probe.name=label
	probe.update_mode=ReflectionProbe.UPDATE_ONCE
	probe.size=box_size
	probe.max_distance=distance
	probe.blend_distance=5.0
	probe.intensity=0.78
	probe.interior=false # retain sky radiance
	probe.box_projection=false # open outdoor block, not rectangular room
	probe.enable_shadows=false # no six extra shadow passes on capture
	probe.mesh_lod_threshold=2.0
	probe.ambient_mode=ReflectionProbe.AMBIENT_ENVIRONMENT # match existing light
	probe.cull_mask=CAPTURE_STATIC_WORLD
	probe.reflection_mask=RECEIVER_MASK
	# Set final local transform before adding it; no subsequent transform updates
	# (changing transform would trigger UPDATE_ONCE recapture).
	probe.position=to_local(at)
	add_child(probe)
	probes.append(probe)

func status()->Dictionary:
	return {
		"profile":quality,
		"renderer":RenderingServer.get_current_rendering_method(),
		"ssr":scene_environment!=null and scene_environment.ssr_enabled,
		"steps":scene_environment.ssr_max_steps if scene_environment!=null else 0,
		"sky_fallback":scene_environment!=null and scene_environment.reflected_light_source==Environment.REFLECTION_SOURCE_SKY,
		"zone":"city" if city_zone else "pad",
		"night":night,
		"probe_count":probes.size(),
		"probe_builds":probe_builds,
		"capture_mask":CAPTURE_STATIC_WORLD,
		"receiver_mask":RECEIVER_MASK,
	}
