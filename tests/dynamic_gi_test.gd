extends SceneTree
const GI=preload("res://scripts/dynamic_gi.gd")
var failures:=0
func check(label:String,ok:bool)->void:
	print("DYNAMIC GI ",label,"=",ok)
	if not ok:failures+=1
func mesh(parent:Node,mat:Material=null)->MeshInstance3D:
	var g:=MeshInstance3D.new();g.mesh=BoxMesh.new();g.material_override=mat;parent.add_child(g);return g
func _initialize()->void:
	_run.call_deferred()
func _run()->void:
	var world:=Node3D.new();root.add_child(world)
	var wall:=mesh(world)
	var glassmat:=StandardMaterial3D.new();glassmat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	var window:=mesh(world,glassmat)
	var brightmat:=StandardMaterial3D.new();brightmat.emission_enabled=true
	var bulb:=mesh(world,brightmat)
	var roadmat:=StandardMaterial3D.new();roadmat.resource_name="World / high contrast road paint"
	var roadline:=mesh(world,roadmat)
	var guide:=Node3D.new();guide.name="TrainingReference";world.add_child(guide);var guide_mesh:=mesh(guide)
	var npc:=Node3D.new();world.add_child(npc);var npcmesh:=mesh(npc)
	var body:=AnimatableBody3D.new();npc.add_child(body);body.collision_layer=1
	var player:=RigidBody3D.new();player.name="PlayerCar";world.add_child(player)
	var player_mesh:=mesh(player);player_mesh.layers=4
	var player_glass:=mesh(player,glassmat);player_glass.layers=2
	var spot:=SpotLight3D.new();player.add_child(spot);spot.light_cull_mask=1
	var fill:=OmniLight3D.new();player.add_child(fill)
	var sun:=DirectionalLight3D.new();world.add_child(sun)
	var stats:=GI.prepare_world(world)
	check("static_opaque",wall.gi_mode==GeometryInstance3D.GI_MODE_STATIC)
	check("transparent_emissive_markers_excluded",window.gi_mode==0 and bulb.gi_mode==0 and roadline.gi_mode==0 and guide_mesh.gi_mode==0 and player_glass.gi_mode==0)
	check("dynamic_actor_layer8_collision_unchanged",npcmesh.gi_mode==GeometryInstance3D.GI_MODE_DYNAMIC and npcmesh.layers==8 and body.collision_layer==1)
	check("player_receives_not_static_layer_preserved",player_mesh.gi_mode==GeometryInstance3D.GI_MODE_DYNAMIC and player_mesh.layers==4 and player_glass.layers==2)
	check("dynamic_headlights_cabin_fill_excluded",spot.light_bake_mode==Light3D.BAKE_DYNAMIC and absf(spot.light_indirect_energy-0.42)<0.001 and spot.light_cull_mask==9 and fill.light_bake_mode==Light3D.BAKE_DISABLED and fill.light_indirect_energy==0.0)
	check("sun_dynamic_bounce",sun.light_bake_mode==Light3D.BAKE_DYNAMIC)
	check("inventory",stats.static==1 and stats.dynamic==2 and stats.excluded==5 and stats.npc_visual_layer8==1)
	var p:=GI.quality_profile(GI.BALANCED)
	check("balanced_profile",p.sdfgi and not p.ssil and p.cascades==3 and absf(p.cell_size-0.30)<0.001 and p.bounce>0.0)
	check("fast_screen_space_not_sdfgi",GI.quality_profile(GI.FAST).ssil and not GI.quality_profile(GI.FAST).sdfgi)
	var env:=Environment.new()
	var off:=GI.configure(env,GI.OFF)
	check("true_off",not env.sdfgi_enabled and not env.ssil_enabled)
	var result:=GI.configure(env,GI.HIGH)
	check("renderer_aware",env.sdfgi_enabled==GI.supported() and env.ssil_enabled==GI.supported())
	GI.configure(env,GI.OFF)
	quit(0 if failures==0 else 1)
