extends SceneTree
const Suspension=preload("res://scripts/vehicle_suspension_visual.gd")
class FakeCar extends Node3D:
	var wheel_mounts:Array[Vector3]=[Vector3(-.715,.10,-1.238),Vector3(.715,.10,-1.238),Vector3(-.707,.10,1.238),Vector3(.707,.10,1.238)]
	var wheel_visuals:Array[Node3D]=[]
	func _ready()->void:
		for p in wheel_mounts:
			var wheel:=Node3D.new();add_child(wheel);wheel.position=p-Vector3.UP*.40;wheel_visuals.append(wheel)
var failures:=0
func check(ok:bool,label:String)->void:
	print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1
func _initialize()->void:
	call_deferred("_test")
func _test()->void:
	var car:=FakeCar.new()
	root.add_child(car)
	var visual:=Suspension.new()
	car.add_child(visual)
	visual.setup(car)
	check(visual.status().initialized and visual.corners.size()==4,"four suspension corners")
	check(visual.corners[0].has("halfshaft") and not visual.corners[2].has("halfshaft"),"front drive/CV only, rear beam")
	var baseline:Array=visual.status().corners
	for i in range(4):car.wheel_visuals[i].position=car.wheel_mounts[i]-Vector3.UP*.10
	visual.update_visuals()
	var bump:Array=visual.status().corners
	for i in range(4):car.wheel_visuals[i].position=car.wheel_mounts[i]-Vector3.UP*.56
	visual.update_visuals()
	var droop:Array=visual.status().corners
	for i in range(4):
		check(is_equal_approx(bump[i].travel,.10) and is_equal_approx(droop[i].travel,.56),"corner %d follows actual solver travel"%i)
		check(bump[i].shock_length<baseline[i].shock_length and baseline[i].shock_length<droop[i].shock_length,"corner %d telescopes"%i)
		check(bump[i].spring_length>0.08 and bump[i].spring_length<baseline[i].spring_length and baseline[i].spring_length<droop[i].spring_length,"corner %d spring compresses"%i)
	var tie_before:Vector3=visual.corners[0].tie.position
	car.wheel_visuals[0].rotation.y=0.56
	car.wheel_visuals[1].rotation.y=0.40
	visual.update_visuals()
	check(absf(visual.status().corners[0].steer-.56)<.00001 and tie_before.distance_to(visual.corners[0].tie.position)>.02,"front steering follows Ackermann carriers")
	car.wheel_visuals[2].position=car.wheel_mounts[2]-Vector3.UP*.10
	visual.update_visuals()
	check(absf(visual.beam_cross.quaternion.get_angle()-PI/2.0)>.05,"rear beam tilts with asymmetric travel")
	var true_mid:Vector3=(visual.corners[2].joint.position+visual.corners[3].joint.position)*.5+Vector3(0,.018,-.22)
	check(visual.beam_cross.position.distance_to(true_mid)<.001,"rear beam aligns both trailing-arm endpoints")
	var m:=0
	var finite:=true
	for n in visual.find_children("*","MeshInstance3D",true,false):
		m+=1
		finite=finite and n.position.is_finite() and n.scale.is_finite() and n.scale.y>0.0
	check(m>60 and finite,"all %d visual parts finite, no physics nodes"%m)
	print("BUMP ",bump)
	print("DROOP ",droop)
	car.queue_free()
	await process_frame
	quit(failures)
