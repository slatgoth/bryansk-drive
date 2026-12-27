extends SceneTree
const PBR=preload("res://scripts/exterior_materials.gd")
func _initialize()->void:call_deferred("run")
func run()->void:
	var paint:=PBR.paint(Color("#53606c"));var trim:=PBR.trim();var metal:=PBR.metal();var wheel:=PBR.wheel_finish();var tire:=PBR.tire();var rubber:=PBR.rubber();var lens:=PBR.lens(Color.WHITE);var glass:=PBR.window(Color(0.53,0.69,0.73,0.085));var emit:=PBR.emitter(Color("#ff3039"),2.5)
	var ok:=true
	for m:StandardMaterial3D in [paint,trim,metal,wheel,tire,rubber,lens,emit]:
		ok=ok and m.albedo_texture!=null and m.normal_texture!=null and m.roughness_texture!=null
		print("PBR ",m.resource_name," roughness_scalar=",m.roughness," rough_map=",m.roughness_texture.resource_path if m.roughness_texture else "MISSING"," metallic=",m.metallic," metal_map=",m.metallic_texture.resource_path if m.metallic_texture else "none"," coat=",m.clearcoat if m.clearcoat_enabled else 0.0," specular=",m.metallic_specular)
	ok=ok and paint.roughness==1.0 and absf(paint.metallic-.18)<.001 and trim.metallic==0.0 and metal.metallic_texture!=null and metal.metallic==1.0 and wheel.metallic<.25 and rubber.metallic==0.0 and tire.metallic==0.0 and glass.metallic==0.0 and glass.transparency==BaseMaterial3D.TRANSPARENCY_ALPHA and emit.emission_enabled and absf(emit.emission_energy_multiplier-2.5)<.001
	print("EXTERIOR_PBR_CHECK pass=",ok)
	quit(0 if ok else 1)
