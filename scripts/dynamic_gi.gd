extends RefCounted
## Built-in real-time indirect lighting (Godot 4.8 Forward+).
## SDFGI is camera-following and handles dynamic lights, not dynamic occluders
## or dynamic emissive surfaces. SSIL supplies only nearby screen-space bounce.
const OFF:=-1
const FAST:=0
const ECONOMY:=1
const BALANCED:=2
const HIGH:=3
const DYNAMIC_VISUAL_LAYER:=8
static var _last_quality:Dictionary={}

static func supported()->bool:
	# Do not advertise GI on Compatibility/Mobile or headless dummy rendering.
	return DisplayServer.get_name()!="headless" and RenderingServer.get_current_rendering_method()=="forward_plus"

static func quality_profile(level:int,night:bool=false)->Dictionary:
	# Bias and energy calibrated against light leaks in thin road/floor meshes.
	# Half-res is independent of the number of cascades and is expensive at full resolution.
	var n:=clampi(level,OFF,HIGH)
	var p:Dictionary={"level":n,"label":"Выкл.","sdfgi":false,"ssil":false,"cascades":1,"cell_size":0.4,"occlusion":false,"bounce":0.0,"energy":0.0,"rays":RenderingServer.ENV_SDFGI_RAY_COUNT_8,"update":RenderingServer.ENV_SDFGI_UPDATE_LIGHT_IN_16_FRAMES,"half_resolution":true}
	match n:
		FAST:
			p.label="Быстро • локальный SSIL"
			p.ssil=true
			p["ssil_intensity"]=0.24 if night else 0.32
			p["ssil_radius"]=1.3
		ECONOMY:
			p.label="Экономия • SDFGI"
			p.sdfgi=true
			p.cascades=2
			p.cell_size=0.40
			p.bounce=0.24
			p.energy=0.72 if night else 0.82
		BALANCED:
			p.label="Баланс • SDFGI"
			p.sdfgi=true
			p.cascades=3
			p.cell_size=0.30
			p.bounce=0.32
			p.energy=0.85 if night else 1.0
			p.occlusion=true
			p.rays=RenderingServer.ENV_SDFGI_RAY_COUNT_16
			p.update=RenderingServer.ENV_SDFGI_UPDATE_LIGHT_IN_8_FRAMES
		HIGH:
			p.label="Высокое • SDFGI + SSIL"
			p.sdfgi=true
			p.ssil=true
			p.cascades=4
			p.cell_size=0.22
			p.bounce=0.40
			p.energy=0.92 if night else 1.0
			p.occlusion=true
			p.rays=RenderingServer.ENV_SDFGI_RAY_COUNT_32
			p.update=RenderingServer.ENV_SDFGI_UPDATE_LIGHT_IN_4_FRAMES
			p["ssil_intensity"]=0.30 if night else 0.38
			p["ssil_radius"]=1.6
	return p

static func configure(env:Environment,level:int,night:bool=false)->Dictionary:
	var p:=quality_profile(level,night)
	p["supported"]=supported()
	p["renderer"]=str(RenderingServer.get_current_rendering_method())
	if env==null:
		p["sdfgi"]=false
		p["ssil"]=false
		p["label"]="Нет Environment"
		_last_quality=p
		return p
	# These flags only affect indirect lighting. Ambient, direct lights,
	# exposure and reflection settings remain the existing lighting system's responsibility.
	if not bool(p.supported):
		env.sdfgi_enabled=false
		env.ssil_enabled=false
		p.sdfgi=false
		p.ssil=false
		p.label="GI недоступно в текущем рендерере"
		_last_quality=p
		return p
	# Configure before enabling. Do not toggle SDFGI every frame.
	env.sdfgi_cascades=int(p.cascades)
	env.sdfgi_min_cell_size=float(p.cell_size)
	env.sdfgi_y_scale=Environment.SDFGI_Y_SCALE_75_PERCENT
	env.sdfgi_use_occlusion=bool(p.occlusion)
	env.sdfgi_bounce_feedback=float(p.bounce)
	env.sdfgi_read_sky_light=true
	env.sdfgi_energy=float(p.energy)
	env.sdfgi_normal_bias=1.1
	env.sdfgi_probe_bias=1.1
	RenderingServer.gi_set_use_half_resolution(bool(p.half_resolution))
	RenderingServer.environment_set_sdfgi_ray_count(int(p.rays))
	RenderingServer.environment_set_sdfgi_frames_to_converge(RenderingServer.ENV_SDFGI_CONVERGE_IN_30_FRAMES)
	RenderingServer.environment_set_sdfgi_frames_to_update_light(int(p.update))
	env.sdfgi_enabled=bool(p.sdfgi)
	env.ssil_intensity=float(p.get("ssil_intensity",0.30))
	env.ssil_radius=float(p.get("ssil_radius",1.3))
	env.ssil_sharpness=0.90
	env.ssil_normal_rejection=1.0
	env.ssil_enabled=bool(p.ssil)
	# Report actual values read from Environment, not merely requested ones.
	p["actual_cascades"]=env.sdfgi_cascades
	p["actual_cell_size"]=env.sdfgi_min_cell_size
	p["max_distance_m"]=env.sdfgi_max_distance
	p["sdfgi"]=env.sdfgi_enabled
	p["ssil"]=env.ssil_enabled
	_last_quality=p.duplicate(true)
	return p

static func status()->Dictionary:
	return _last_quality.duplicate(true)

static func _material_excluded(mat:Material)->bool:
	if mat==null:return false # default opaque mesh
	# Arbitrary custom spatial shaders may emit or write ALPHA; exclude unless known opaque.
	if not mat is BaseMaterial3D:return true
	var base:=mat as BaseMaterial3D
	if base.transparency!=BaseMaterial3D.TRANSPARENCY_DISABLED or base.albedo_color.a<0.98:return true
	if base.shading_mode==BaseMaterial3D.SHADING_MODE_UNSHADED or base.emission_enabled:return true
	if "road paint" in base.resource_name.to_lower():return true
	return false

static func _opaque_geometry(g:GeometryInstance3D)->bool:
	if g.transparency>0.0 or not (g is MeshInstance3D or g is MultiMeshInstance3D):return false
	if g.material_override!=null:return not _material_excluded(g.material_override)
	if g.material_overlay!=null and _material_excluded(g.material_overlay):return false
	var mesh:Mesh=null
	if g is MeshInstance3D:mesh=g.mesh
	elif g is MultiMeshInstance3D and g.multimesh!=null:mesh=g.multimesh.mesh
	if mesh==null:return false
	for i in range(mesh.get_surface_count()):
		var mat:Material=mesh.surface_get_material(i)
		if g is MeshInstance3D and g.get_surface_override_material(i)!=null:mat=g.get_surface_override_material(i)
		if _material_excluded(mat):return false
	return true

static func _walk(node:Node,actor:bool,player:bool,exclude:bool,counts:Dictionary)->void:
	var name_str:=str(node.name)
	var is_player:bool=player or (node is RigidBody3D and node.has_method("speed_kmh")) or name_str=="PlayerCar"
	var is_actor:bool=actor or is_player or node is CharacterBody3D or node is RigidBody3D or node is AnimatableBody3D or bool(node.get_meta("gi_dynamic_actor",false))
	# Existing city NPCs are Node3D with an AnimatableBody3D sibling of the visual meshes.
	# Static collision parents never meet this rule.
	if not is_actor and node is Node3D:
		for child in node.get_children():
			if child is AnimatableBody3D:
				is_actor=true
				break
	var is_excluded:bool=exclude or bool(node.get_meta("gi_exclude",false)) or name_str in ["TrainingReference","ExamWaypoint","MirrorGlass"]
	if node is GeometryInstance3D:
		var g:=node as GeometryInstance3D
		# Exterior transparent glazing receives local reflection probes on layer4;
		# layer2 remains for existing player visibility, static captures/mirrors
		# use layer1|8 and still omit player surfaces.
		if is_player and g.material_override!=null and g.material_override.resource_name=="PBR / transparent safety glazing":
			g.layers=g.layers|4
		if is_actor and not is_player and not is_excluded and (g is MeshInstance3D or g is MultiMeshInstance3D):
			# Visual layer only. Physics CollisionObject3D layers/masks are untouched.
			g.layers=DYNAMIC_VISUAL_LAYER
			counts["npc_visual_layer8"]=int(counts.npc_visual_layer8)+1
		if is_excluded or not _opaque_geometry(g):
			g.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
			counts["excluded"]=int(counts.excluded)+1
		elif is_actor:
			# SDFGI treats DYNAMIC same as DISABLED: receiving indirect/reflections,
			# never a stale static occluder. Also semantic for other GI methods.
			g.gi_mode=GeometryInstance3D.GI_MODE_DYNAMIC
			counts["dynamic"]=int(counts.dynamic)+1
		else:
			g.gi_mode=GeometryInstance3D.GI_MODE_STATIC
			counts["static"]=int(counts.static)+1
	elif node is DirectionalLight3D:
		# Day/night changes existing sun energy, color and direction, hence dynamic light.
		node.light_bake_mode=Light3D.BAKE_DYNAMIC
		counts["lights"]=int(counts.lights)+1
	elif is_player and node is SpotLight3D:
		# Real moving headlights contribute limited indirect energy; also illuminate layer8 NPC.
		node.light_bake_mode=Light3D.BAKE_DYNAMIC
		node.light_indirect_energy=0.42
		node.light_cull_mask=node.light_cull_mask|DYNAMIC_VISUAL_LAYER
		counts["headlights"]=int(counts.headlights)+1
	elif is_player and node is OmniLight3D:
		# Local cabin fill is a purely legibility light, not a physical secondary source.
		node.light_bake_mode=Light3D.BAKE_DISABLED
		node.light_indirect_energy=0.0
		counts["excluded_lights"]=int(counts.excluded_lights)+1
	for child in node.get_children():
		# Mirror viewports have their own reduced environment, managed by the car.
		if child is SubViewport:continue
		_walk(child,is_actor,is_player,is_excluded,counts)

static func prepare_world(node:Node)->Dictionary:
	var counts:Dictionary={"static":0,"dynamic":0,"excluded":0,"npc_visual_layer8":0,"lights":0,"headlights":0,"excluded_lights":0}
	if node!=null:_walk(node,false,false,false,counts)
	return counts
