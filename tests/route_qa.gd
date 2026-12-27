extends SceneTree
const Guide=preload("res://scripts/route_guide.gd")
const Pad=preload("res://scripts/pad_assessment.gd")
const Exam=preload("res://scripts/exam_controller.gd")
var failures:int=0
class MockCar extends Node3D:
	var gear:int=0
	var brake:float=0.0
	var handbrake:bool=false
	var speed:float=0.0
	var forward:float=0.0
	var wheel_visuals:Array[Node3D]=[]
	var wheel_mounts:Array[Vector3]=[Vector3(-0.715,0,-1.238),Vector3(0.715,0,-1.238),Vector3(-0.707,0,1.238),Vector3(0.707,0,1.238)]
	func speed_kmh()->float:return speed
	func forward_speed()->float:return forward

func check(ok:bool, message:String)->void:
	print(("PASS " if ok else "FAIL ")+message)
	if not ok:failures+=1

func _initialize()->void:
	_run.call_deferred()

# Analytic low-speed rear-axle pose replay: a geometric fixture, NOT a dynamic drive.
func _pose(car, pad, rear:Vector3, gear:int, moving:bool=true)->void:
	var h:float=rear.z
	var f:=Vector2(cos(h),sin(h))
	car.position=Vector3(rear.x+1.238*f.x,0.67,rear.y+1.238*f.y)
	car.rotation.y=atan2(-f.x,-f.y)
	car.gear=gear
	car.speed=2.0 if moving else 0.0
	car.forward=float(signi(gear))*0.55 if moving else 0.0
	car.brake=0.0 if moving else 1.0
	pad.observe(car,0.1 if moving else 0.7)

func _arc(car,pad,rear:Vector3,angle:float,radius:float,gear:int)->Vector3:
	var h0:float=rear.z
	var n:=ceili(absf(angle)/deg_to_rad(0.5))
	var next:=rear
	for k in range(n+1):
		var h:=h0+angle*float(k)/float(n)
		next=Vector3(rear.x+radius*(sin(h)-sin(h0)),rear.y-radius*(cos(h)-cos(h0)),h)
		_pose(car,pad,next,gear)
	return next

func _straight(car,pad,rear:Vector3,dist:float,gear:int)->Vector3:
	var n:=maxi(1,ceili(absf(dist)/0.05))
	var next:=rear
	for k in range(n+1):
		var d:=dist*float(k)/float(n)
		next=rear+Vector3(cos(rear.z)*d,sin(rear.z)*d,0)
		_pose(car,pad,next,gear)
	return next
func _run()->void:
	var guide=Guide.new()
	if not guide.load_route():
		check(false,"Load route")
		quit(1)
		return
	check(guide.path.size()==89,"89 points")
	var backwards:=false
	var previous_progress:=0.0
	for i in range(1,guide.path.size()):
		var a:Vector2=guide.point(i-1)
		var b:Vector2=guide.point(i)
		var heading:Vector2=(b-a).normalized()
		var count:int=maxi(1,ceili(a.distance_to(b)/2.0))
		for s in range(count+1):
			guide.update(a.lerp(b,float(s)/float(count)),heading)
			if guide.progress_m<previous_progress:backwards=true
			previous_progress=guide.progress_m
	check(guide.completed,"Guide reaches completion with dense 2m samples along every edge")
	check(not backwards,"Guide progress never decreases")
	check(guide.passed_events.size()==guide.stages.size(),"All stages emitted once")
	check(absf(guide.length_m-guide.progress_m)<0.05,"Guide final reported progress equals full route length (got %.2f of %.2f)"%[guide.progress_m,guide.length_m])
	var events:int=guide.passed_events.size()
	guide.update(guide.point(guide.path.size()-1),Vector2.RIGHT)
	check(guide.passed_events.size()==events,"No duplicate events after completion")
	guide.reset()
	var limit:int=guide.next_index
	guide.update(guide.point(guide.path.size()-1),Vector2.RIGHT)
	check(not guide.completed and guide.next_index==limit,"Jump across city cannot complete route")
	guide.reset()
	var start:=guide.point(1)
	var end:=guide.point(2)
	guide.update(start,-(end-start).normalized())
	check(guide.next_index==2,"Stationary start does not advance first segment")
	guide.reset()
	for i in range(1,guide.path.size()):
		var a:Vector2=guide.point(i-1)
		var b:Vector2=guide.point(i)
		var heading:Vector2=(b-a).normalized()
		var lateral:Vector2=Vector2(-heading.y,heading.x)*1.6
		var count:int=maxi(1,ceili(a.distance_to(b)/2.0))
		for s in range(count+1):
			guide.update(a.lerp(b,float(s)/float(count))+lateral,heading)
	check(guide.completed and guide.passed_events.size()==guide.stages.size(),"Guide completes with 1.6m lane-centre offset")
	var car:=MockCar.new()
	root.add_child(car)
	var pad=Pad.new()
	pad.begin(0)
	car.position=Vector3(-19,0.67,-16)
	car.speed=0
	car.forward=0
	car.brake=1
	pad.observe(car,0.7)
	check(pad.stopped_on_slope,"Hill accepts foot brake")
	car.position.z=-18
	car.speed=5
	car.forward=1.4
	car.brake=0
	pad.observe(car,0.1)
	car.position.z=-24.5
	pad.observe(car,0.1)
	check(pad.completed and pad.valid(),"Hill completed with forward restart")
	pad.begin(1)
	var radius:=2.476/tan(0.50)
	var turn_rear:=Vector3(-11.238,-42.5,0.0)
	turn_rear=_arc(car,pad,turn_rear,deg_to_rad(-53),-radius,1)
	turn_rear=_arc(car,pad,turn_rear,deg_to_rad(-40),radius,-1)
	turn_rear=_arc(car,pad,turn_rear,deg_to_rad(-87),-radius,1)
	turn_rear=_straight(car,pad,turn_rear,2.0,1)
	check(pad.completed and pad.valid() and pad.reverse_count==1 and not pad.crossed,"Limited turn: sampled feasible geometric forward-reverse-forward path")
	pad.begin(2)
	car.rotation.y=0.0
	car.position=Vector3(28,0.67,-8.5)
	car.speed=2
	car.forward=0.55
	car.gear=1
	pad.observe(car,0.1)
	check(not pad.crossed,"90-degree parking: car outside selected bay, no boundary segment touched")
	pad.begin(3)
	car.position=Vector3(25.25,0.67,4.0)
	car.speed=2
	car.forward=0.55
	car.gear=1
	pad.observe(car,0.1)
	check(not pad.crossed,"Parallel parking: car far before bay, no boundary segment touched")
	pad.begin(2)
	var bay_rear:=Vector3(18.75+radius,-3.9,0)
	bay_rear=_arc(car,pad,bay_rear,PI/2,-radius,-1)
	bay_rear=_straight(car,pad,bay_rear,-9.5-1.238-bay_rear.y,-1)
	_pose(car,pad,bay_rear,-1,false)
	check(pad.completed and pad.valid() and pad.reverse_count==1,"90-degree parking: sampled reverse arc then straight path")
	pad.begin(3)
	var pp1:=2.476/tan(0.31455219656)
	var pp2:=2.476/tan(0.44307027549)
	var parallel_rear:=Vector3(28.14878967047,21.42009963843-1.238,PI/2)
	var arc_angle:=acos(1.0-(parallel_rear.x-24.95602538232)/(pp1+pp2))
	parallel_rear=_arc(car,pad,parallel_rear,-arc_angle,pp1,-1)
	parallel_rear=_arc(car,pad,parallel_rear,arc_angle,-pp2,-1)
	_pose(car,pad,parallel_rear,-1,false)
	check(pad.completed and pad.valid() and pad.reverse_count==1 and pad.right_touches==0,"Parallel parking path: "+str(pad.current_evidence(car)))
	var ex=Exam.new()
	ex.begin(["1.4"])
	check(not ex.maneuver_result("1.4",{"confirmed":true}).accepted,"Exam controller rejects missing objective evidence")
	car.free()
	print("ROUTE QA failures=",failures)
	quit(1 if failures>0 else 0)




