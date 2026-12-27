extends SceneTree
const Vehicle=preload("res://scripts/vehicle.gd")
var meshes:=0
var triangles:=0
var degenerate:=0
var nonfinite:=0
var counts:={}
func _initialize()->void:
	call_deferred("_test")
func _test()->void:
	var v:=Vehicle.new()
	root.add_child(v)
	v.freeze=true
	visit(v)
	print("V10 exterior detail meshes=",meshes," triangles=",triangles," degenerate=",degenerate," nonfinite=",nonfinite)
	print(counts)
	print("headlamps arrays ",[v.front_low.size(),v.front_high.size(),v.front_position.size(),v.blink_parts.size(),v.brake_lights.size(),v.rear_position.size(),v.reverse_lights.size()])
	print("mirrors ",v.mirror_views.size()," wipers ",v.wiper_pivots.size()," wheel carriers ",v.wheel_visuals.size())
	var good:=degenerate==0 and nonfinite==0 and v.mirror_views.size()==3 and v.wiper_pivots.size()==2 and v.wheel_visuals.size()==4 and v.front_low.size()==2 and v.front_high.size()==2 and v.blink_parts.size()==4 and triangles>10000
	v.queue_free()
	await process_frame
	quit(0 if good else 1)
func visit(node:Node)->void:
	if node is MeshInstance3D and str(node.name).begins_with("V10_"):
		var m:=node as MeshInstance3D
		var faces:=m.mesh.get_faces()
		var count:=faces.size()/3
		triangles+=count
		meshes+=1
		var label:=str(node.name).split("@")[0]
		counts[label]=int(counts.get(label,0))+count
		for i in range(0,faces.size(),3):
			if not faces[i].is_finite() or not faces[i+1].is_finite() or not faces[i+2].is_finite():nonfinite+=1
			if (faces[i+1]-faces[i]).cross(faces[i+2]-faces[i]).length_squared()<1e-20:degenerate+=1
	for child in node.get_children():visit(child)
