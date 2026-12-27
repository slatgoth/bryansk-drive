extends SceneTree
func _initialize()->void:_test.call_deferred()
func _test()->void:
	var car=load("res://scripts/vehicle.gd").new()
	root.add_child(car)
	car.freeze=true
	car.handbrake=true
	await process_frame
	var p=car.panels
	if p==null:
		print("NO PANELS");quit(1);return
	var ok:bool=p.support_links.size()==7
	for id in ["hood","trunk"]:ok=ok and p.set_open(id,true)
	for j in range(90):p.update(1.0/60)
	var max_err:=0.0
	for link in p.support_links:
		var a:Node3D=p.panel_anchors[link.id]
		var expected:Vector3=p.bay_root.to_local(a.to_global(link.upper))
		var rod:MeshInstance3D=link.rod
		var actual:Vector3=rod.position+rod.basis.y*0.5
		max_err=maxf(max_err,expected.distance_to(actual))
	ok=ok and max_err<0.00001
	p.close_all(true)
	var close_err:=0.0
	for link in p.support_links:
		var actual:Vector3=link.rod.position+link.rod.basis.y*0.5
		close_err=maxf(close_err,actual.distance_to(link.upper))
	ok=ok and close_err<0.00001
	car.running=true;car.rpm=1700
	var old:float=p.fan_pivot.rotation.z
	p.update(0.10)
	ok=ok and p.fan_speed>0.0 and absf(p.fan_pivot.rotation.z-old)>0.01
	car.running=false
	p.update(1.0)
	ok=ok and p.fan_speed==0.0
	print("LINKS=",p.support_links.size()," OPEN_ENDPOINT_ERR=",max_err," CLOSED_ENDPOINT_ERR=",close_err," FAN_STOP=",p.fan_speed," RESULT=",ok)
	quit(0 if ok else 1)
