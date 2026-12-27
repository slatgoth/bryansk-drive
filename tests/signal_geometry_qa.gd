extends SceneTree
# Independent real geometry + signal code replay, not dynamic driving.
const SignalDetector=preload("res://scripts/pad_signal_assessment.gd")
const Exam=preload("res://scripts/exam_controller.gd")
const Pad=preload("res://scripts/pad_assessment.gd")
class MockCar extends Node3D:
	var gear:int=-1
	var brake:float=0.0
	var handbrake:bool=false
	var speed:float=0.0
	var forward:float=0.0
	var wheel_visuals:Array[Node3D]=[]
	var wheel_mounts:Array[Vector3]=[Vector3(-0.715,0,-1.238),Vector3(0.715,0,-1.238),Vector3(-0.707,0,1.238),Vector3(0.707,0,1.238)]
	func speed_kmh()->float:return speed
	func forward_speed()->float:return forward
var failures:int=0
var detector
var ex
var pose:=Vector3.ZERO
var signal_mode:=0
var tick:=0
var required:int=-1
var world:Node=null

func _initialize()->void:_run.call_deferred()

func check(ok:bool,label:String)->void:
	print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1

func begin(kind:String,mode:int,expected:int)->void:
	detector=SignalDetector.new()
	ex=Exam.new()
	ex.begin(["1.4"])
	detector.begin(kind,"qa-"+kind)
	signal_mode=mode
	required=expected
	tick=0
	if world!=null:
		world.exam_active=true
		world.exam_transit=false
		world.city_active=false
		world.examination=Exam.new()
		world.examination.begin(["1.4"])
		ex=world.examination
		world.pad_signals.begin("","")
		world.pad_assessment.begin(1 if kind=="turn" else (2 if kind=="parking_left" else (3 if kind=="parking_right" else 0)))

func signal_value()->int:
	match signal_mode:
		1:return required
		2:return -required
		3:return required if tick>12 else 0
		4:return required if tick<12 else 0
		5:return 2
	return 0

func sample(rear:Vector3,gear:int,completed:=false,stationary:=false,forced:int=99)->void:
	pose=rear
	var h:=rear.z
	var f:=Vector2(cos(h),sin(h))
	var center:=Vector2(rear.x,rear.y)+f*1.238
	var indicator:=signal_value() if forced==99 else forced
	if world!=null:
		var c=world.car
		c.global_transform=Transform3D(Basis(Vector3.UP,atan2(-f.x,-f.y)),Vector3(center.x,0.67,center.y))
		c.gear=gear
		c.indicator=indicator
		c.linear_velocity=Vector3(f.x,0,f.y)*(0.0 if stationary else float(signi(gear))*0.55)
		world.pad_assessment.completed=completed
		world._tick_pad_signals(0.05)
		tick+=1
		return
	var was_candidate:bool=detector.candidate
	var events:Array=detector.observe({"position":center,"heading":f,"indicator":indicator,"forward_speed":0.0 if stationary else float(signi(gear))*0.55,"gear":gear,"completed":completed},0.05)
	if detector.candidate and not was_candidate:print("CANDIDATE ",detector.context," mode=",signal_mode," tick=",tick)
	for e in events:ex.violation(e.code,e.episode,e.facts)
	tick+=1

func arc(rear:Vector3,angle:float,radius:float,gear:int)->Vector3:
	var h0:float=rear.z
	var n:=ceili(absf(angle)/deg_to_rad(0.5))
	var next:=rear
	for k in range(n+1):
		var h:=h0+angle*float(k)/float(n)
		next=Vector3(rear.x+radius*(sin(h)-sin(h0)),rear.y-radius*(cos(h)-cos(h0)),h)
		sample(next,gear)
	return next

func straight(rear:Vector3,dist:float,gear:int)->Vector3:
	var n:=maxi(1,ceili(absf(dist)/0.05))
	var next:=rear
	for k in range(n+1):
		var d:=dist*float(k)/float(n)
		next=rear+Vector3(cos(rear.z)*d,sin(rear.z)*d,0)
		sample(next,gear)
	return next

func codes()->Array:
	var out:Array=[]
	for entry in ex.journal:out.append(entry.code)
	return out

func end_path(rear:Vector3)->void:
	sample(rear,0,true,true,0)
	for i in range(8):sample(rear,0,true,true,0)
	for e in detector.finish():ex.violation(e.code,e.episode,e.facts)

func test_turn(mode:int,expected:Array)->void:
	begin("turn",mode,-1)
	var R:=2.476/tan(0.50)
	var p:=Vector3(-11.238,-42.5,0)
	p=arc(p,deg_to_rad(-53),-R,1)
	p=arc(p,deg_to_rad(-40),R,-1)
	p=arc(p,deg_to_rad(-87),-R,1)
	p=straight(p,2,1)
	end_path(p)
	check(codes()==expected,"Turn mode %d codes %s expected %s"%[mode,codes(),expected])

func test_parking(mode:int,expected:Array,parallel:bool)->void:
	begin("parking_right" if parallel else "parking_left",mode,1 if parallel else -1)
	var p:Vector3
	if parallel:
		var r1:=2.476/tan(0.31455219656)
		var r2:=2.476/tan(0.44307027549)
		p=Vector3(28.14878967047,21.42009963843-1.238,PI/2)
		var ang:=acos(1.0-(p.x-24.95602538232)/(r1+r2))
		p=arc(p,-ang,r1,-1)
		p=arc(p,ang,-r2,-1)
	else:
		var R:=2.476/tan(0.50)
		p=Vector3(18.75+R,-3.9,0)
		p=arc(p,PI/2,-R,-1)
		p=straight(p,-9.5-1.238-p.y,-1)
	end_path(p)
	check(codes()==expected,"%s mode %d codes %s expected %s"%["Parallel" if parallel else "90-degree",mode,codes(),expected])

func test_fixation()->void:
	var car:=MockCar.new()
	root.add_child(car)
	var pad=Pad.new()
	pad.begin(2)
	car.rotation.y=PI
	car.position=Vector3(18.75,0.67,-9.5)
	pad.reverse_moved=true
	pad.reverse_count=1
	pad.started=true
	pad.observe(car,0.8)
	check(not pad.completed and not pad.current_evidence(car).body_inside,"Parked pose without fixation not accepted")
	car.brake=0.6
	pad.observe(car,0.8)
	check(pad.completed and pad.valid() and pad.current_evidence(car).stopped,"Foot brake alone accepted for brief fixation")
	car.brake=0.0
	pad.observe(car,0.1)
	check(not pad.completed and not pad.current_evidence(car).stopped,"Releasing both brakes before report invalidates provisional success")
	car.handbrake=true
	pad.observe(car,0.8)
	check(pad.completed and pad.valid(),"Parking brake accepted for fixation")
	car.rotation.y=0.0
	pad.observe(car,0.1)
	check(not pad.current_evidence(car).body_inside,"Opposite parked orientation cannot pass through stale F10 evidence")
	car.free()

func _run()->void:
	test_fixation()
	test_turn(0,["4.2"])
	test_turn(1,[])
	test_turn(2,["4.2"])
	test_turn(5,["4.2"])
	test_turn(3,["6.1.1"])
	test_turn(4,["6.1.2"])
	for parallel in [false,true]:
		test_parking(0,["4.2"],parallel)
		test_parking(1,[],parallel)
		test_parking(2,["4.2"],parallel)
		test_parking(5,["4.2"],parallel)
		test_parking(3,["6.1.1"],parallel)
		test_parking(4,["6.1.2"],parallel)
	begin("turn",0,-1)
	var p:=Vector3(-11.238,-42.5,0)
	for i in range(30):
		p.z=-float(i)*0.03
		# Stationary center pose, change only orientation sample.
		var q:=Vector2(cos(p.z),sin(p.z))
		var events:Array=detector.observe({"position":Vector2(-10,-42.5),"heading":q,"indicator":0,"forward_speed":0.0,"gear":1,"completed":false},0.05)
		for e in events:ex.violation(e.code,e.episode,e.facts)
	for e in detector.finish():ex.violation(e.code,e.episode,e.facts)
	check(codes().is_empty(),"Steering/orientation without movement never 4.2")
	begin("",0,-1)
	straight(Vector3(-19,-16,-PI/2),5,1)
	end_path(pose)
	check(codes().is_empty(),"Straight hill with no directional context never 4.2")
	begin("parking_left",0,-1)
	straight(Vector3(25,-3.9,0),-3.0,-1)
	end_path(pose)
	check(codes().is_empty(),"Straight reversing alongside bay does not create false 4.2")
	print("Now exercising actual main.gd signal-to-journal adapter")
	world=load("res://main.tscn").instantiate()
	root.add_child(world)
	await create_timer(0.65).timeout
	world._start_exam()
	test_turn(0,["4.2"])
	test_turn(1,[])
	test_turn(2,["4.2"])
	for parallel in [false,true]:
		test_parking(0,["4.2"],parallel)
		test_parking(1,[],parallel)
		test_parking(2,["4.2"],parallel)
		test_parking(3,["6.1.1"],parallel)
		test_parking(4,["6.1.2"],parallel)
	begin("",0,-1)
	straight(Vector3(-19,-16,-PI/2),5,1)
	end_path(pose)
	check(codes().is_empty(),"Integrated main: straight hill yields no false signals")
	print("SIGNAL GEOMETRY QA failures=",failures)
	quit(1 if failures>0 else 0)




