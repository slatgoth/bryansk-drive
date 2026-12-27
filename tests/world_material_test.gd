extends SceneTree
const World=preload("res://scripts/world_materials.gd")
var failures:=0
func check(label:String,ok:bool)->void:
	print("WORLD PBR ",label,"=",ok)
	if not ok:failures+=1
func _initialize()->void:
	World.set_surface_appearance("dry")
	var road:StandardMaterial3D=World.road(Color(0.95,0.96,0.98))
	var roof:StandardMaterial3D=World.asphalt(true)
	var curb:StandardMaterial3D=World.concrete()
	var paint:StandardMaterial3D=World.marking(Color("#e1e4e0"))
	var pole:StandardMaterial3D=World.metal_pole()
	var fence:StandardMaterial3D=World.metal_pole(Color("#657a83"),true)
	var facade:StandardMaterial3D=World.facade("facade_brick",Color.WHITE)
	var glass:StandardMaterial3D=World.glass(Color(0.4,0.6,0.7,0.35))
	var dry_color:Color=road.albedo_color
	var dry_normal:float=road.normal_scale
	var dry_roughness:float=road.roughness
	var roof_color:Color=roof.albedo_color
	var paint_color:Color=paint.albedo_color
	check("dry_road_scan_maps",road.albedo_texture!=null and road.normal_enabled and road.normal_texture!=null and road.roughness_texture!=null and road.roughness_texture.resource_path.ends_with("roughness_dry.jpg") and road.metallic==0.0 and road.roughness==1.0 and road.uv1_world_triplanar)
	check("curb_calibrated_map",curb.roughness_texture!=null and curb.roughness_texture.resource_path.ends_with("roughness_curb.jpg") and curb.roughness==1.0 and curb.metallic==0.0)
	check("marking_matte_highcontrast",paint.albedo_texture==null and paint.roughness_texture==null and absf(paint.roughness-0.77)<0.001 and paint.metallic==0)
	check("galvanized_not_mirror",pole.roughness_texture==null and pole.roughness>=0.60 and pole.metallic>0.75)
	check("painted_pole_dielectric",fence.roughness_texture==null and fence.roughness>=0.70 and fence.metallic<0.10)
	check("facade_windows_map",facade.roughness_texture!=null and facade.normal_enabled and not facade.uv1_triplanar and facade.metallic==0)
	check("glass_dielectric",glass.transparency==BaseMaterial3D.TRANSPARENCY_ALPHA and glass.metallic==0 and glass.roughness<0.2)
	World.set_surface_appearance("wet")
	check("wet_material_only",road.roughness<dry_roughness and road.normal_scale<dry_normal and road.albedo_color.r<dry_color.r and road.metallic==0 and roof.albedo_color==roof_color and paint.albedo_color==paint_color)
	var new_city_road:StandardMaterial3D=World.road(Color.WHITE)
	check("late_created_road_wet",absf(new_city_road.roughness-0.55)<0.001 and new_city_road.albedo_color.r<0.8)
	World.set_surface_appearance("dry")
	check("dry_restore",road.albedo_color==dry_color and road.normal_scale==dry_normal and road.roughness==dry_roughness and absf(new_city_road.roughness-1.0)<0.001)
	World.set_surface_appearance("wet")
	World.set_surface_appearance("snow")
	check("snow_grip_only",World.get_surface_appearance()=="dry" and road.albedo_color==dry_color and road.roughness==dry_roughness)
	World.set_surface_appearance("wet")
	World.set_surface_appearance("ice")
	check("ice_grip_only",World.get_surface_appearance()=="dry" and road.albedo_color==dry_color)
	quit(0 if failures==0 else 1)
