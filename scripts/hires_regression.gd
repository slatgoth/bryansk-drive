extends Node
const TextureQuality=preload("res://scripts/texture_quality.gd")
func run(scene:Node)->void:
	await get_tree().physics_frame
	# Full scene includes world and actual textures assigned to both cars and objects.
	scene._enter_city(false)
	await get_tree().physics_frame
	var high:=TextureQuality.apply(scene,"high")
	var high_ok:bool=int(high.get("high_maps",0))>=15 and int(high.get("failed",1))==0
	var high_sizes:=true
	for path in high.get("paths",{}):
		if str(path).begins_with(TextureQuality.HIGH):
			var dims:Vector2i=high.paths[path]
			high_sizes=high_sizes and maxi(dims.x,dims.y)>=4096
	var ultra:=TextureQuality.apply(scene,"ultra")
	var ultra_ok:bool=int(ultra.get("ultra_maps",0))>=1 and int(ultra.get("failed",1))==0
	var ultra_sizes:=true
	for path in ultra.get("paths",{}):
		if str(path).begins_with(TextureQuality.ULTRA):
			var dims:Vector2i=ultra.paths[path]
			ultra_sizes=ultra_sizes and maxi(dims.x,dims.y)>=8192
	var fast:=TextureQuality.apply(scene,"fast")
	var revert_ok:bool=int(fast.get("high_maps",1))==0 and int(fast.get("ultra_maps",1))==0 and int(fast.get("base_maps",0))>=15 and int(fast.get("failed",1))==0
	var back:=TextureQuality.apply(scene,"high")
	var repeat_ok:bool=back.high_maps==high.high_maps and back.failed==0
	var domain_ok:bool=int(high.groups.get("vehicle_exterior/4k",0))>=3 and int(high.groups.get("vehicle_interior/4k",0))>=3 and int(high.groups.get("world/4k",0))>=3
	var ok:bool=high_ok and high_sizes and ultra_ok and ultra_sizes and revert_ok and repeat_ok and domain_ok
	print("HIRES TEST high=",high.high_maps," groups=",high.groups," 4k=",high_sizes," ultra=",ultra.ultra_maps," 8k=",ultra_sizes," revert=",revert_ok," repeat=",repeat_ok," domains=",domain_ok," passed=",ok)
	get_tree().quit(0 if ok else 1)
