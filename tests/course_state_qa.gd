extends SceneTree
# Independent transition test. Poses are supplied by test fixtures, not a physical drive.
const Pad=preload("res://scripts/pad_assessment.gd")
var failures:int=0
var s:Node

func _initialize()->void:_run.call_deferred()

func check(ok:bool,label:String)->void:
	print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1

func mechanical()->Dictionary:
	var c=s.car
	return {"running":c.running,"gear":c.gear,"omega":c.omega,"clutch_temp":c.clutch_temp,"belt":c.belt,"handbrake":c.handbrake,"light":c.light_mode,"indicator":c.indicator,"wipers":c.wiper_mode,"clutch_cmd":c.clutch_cmd,"throttle_cmd":c.throttle_cmd,"brake_cmd":c.brake_cmd}

func pose_state()->Dictionary:
	var result:=mechanical()
	result["pose"]=s.car.global_transform
	return result

func fixture(p:Vector3,yaw:float)->void:
	s.car.global_transform=Transform3D(Basis(Vector3.UP,yaw),p)
	s.car.linear_velocity=Vector3.ZERO
	s.car.angular_velocity=Vector3.ZERO

func walk_transit(target:int)->bool:
	if not s.exam_transit or s.exam_target_stage!=target:return false
	var valid:=true
	var points:Array=s.exam_waypoints.duplicate()
	for p in points:
		fixture(p,Pad.HEADINGS[target] if target<4 else PI)
		var prev:=pose_state()
		s._update_exam_transit(0.01)
		valid=valid and (prev==pose_state() if target<4 or s.exam_transit else true)
	return valid

func parked_pose(stage:int)->void:
	var p:=Vector3(18.75,0.67,-9.5) if stage==2 else Vector3(25.25,0.67,14)
	fixture(p,PI)
	s.car.gear=-1
	s.car.brake=0.8
	s.car.brake_cmd=0.8
	s.car.handbrake=true
	s.pad_assessment.started=true
	s.pad_assessment.reverse_count=1
	s.pad_assessment.reverse_moved=true
	s.pad_assessment.completed=true

func _run()->void:
	s=load("res://main.tscn").instantiate()
	root.add_child(s)
	await create_timer(0.65).timeout
	s._start_exam()
	var c=s.car
	c.control_override=true
	c.running=true
	c.gear=1
	c.omega=117.0
	c.clutch_temp=51.0
	c.belt=true
	c.handbrake=false
	c.light_mode=2
	c.indicator=1
	c.wiper_mode=1
	c.clutch_cmd=0.58
	c.throttle_cmd=0.12
	c.brake_cmd=0.07
	check(s.exam_active and s.pad_assessment.stage==0,"Fresh exam spawns hill")
	var disabled:=true
	for actor in s.npc_paths:
		disabled=disabled and actor.collision_layer==0 and not actor.visible
	check(disabled,"Unrelated NPC traffic disabled during pad exam")
	fixture(Vector3(-19,2.1,-25),0)
	s.pad_assessment.started=true
	s.pad_assessment.stopped_on_slope=true
	s.pad_assessment.uphill_started=true
	s.pad_assessment.completed=true
	var prev:=pose_state()
	s._evaluate_pad_attempt()
	check(prev==pose_state() and s.exam_transit and s.examination.checked.has("1.4"),"Hill success leaves physical/mechanical state unchanged")
	s._confirm_exam()
	check(prev==pose_state() and s.exam_transit and s.exam_target_stage==1,"F10 cannot skip approach")
	check(walk_transit(1) and s.pad_assessment.active and s.pad_assessment.stage==1,"Turn approach arms in place, no reset")
	fixture(Vector3(-14,0.67,-45.5),PI/2)
	s.pad_assessment.started=true
	s.pad_assessment.reverse_count=1
	s.pad_assessment.reverse_moved=true
	s.pad_assessment.turn_forward_started=true
	s.pad_assessment.opposite_travel=2
	s.pad_assessment.completed=true
	prev=pose_state()
	s._evaluate_pad_attempt()
	check(prev==pose_state() and s.exam_transit and s.examination.checked.has("1.3"),"Turn success preserves complete driver state")
	check(walk_transit(2) and s.pad_assessment.active and s.pad_assessment.stage==2,"90-degree approach arms in place")
	# Wrong attempt gets retry via actual navigation, not teleport.
	s.pad_assessment.started=true
	s.pad_assessment.reverse_moved=true
	s.pad_assessment.reverse_count=3
	c.brake=0.9
	c.brake_cmd=0.9
	prev=pose_state()
	s._evaluate_pad_attempt()
	check(prev==pose_state() and s.exam_transit and s.exam_target_stage==2 and s.examination.points==3,"Failed attempt preserves state and schedules same zone")
	check(walk_transit(2) and s.pad_assessment.active and s.pad_assessment.stage==2,"Retry approach arms only on arrival")
	parked_pose(2)
	prev=pose_state()
	s._confirm_exam()
	check(prev==pose_state() and s.exam_transit and s.examination.checked.has("1.1"),"F10 parked 90-degree report does not reset gear or pose")
	# Driver selects forward gear/releases handbrake to exit bay.
	c.gear=1
	c.handbrake=false
	check(walk_transit(3) and s.pad_assessment.active and s.pad_assessment.stage==3,"Parallel approach arms in place")
	parked_pose(3)
	prev=pose_state()
	s._confirm_exam()
	check(prev==pose_state() and s.exam_transit and s.examination.checked.has("1.2"),"Parallel report preserves complete driver state")
	c.gear=1
	c.handbrake=false
	c.brake=0.9
	c.brake_cmd=0.9
	var gate_points:Array=s.exam_waypoints.duplicate()
	var interim_ok:=true
	for i in range(gate_points.size()-1):
		fixture(gate_points[i],PI)
		prev=pose_state()
		s._update_exam_transit(0.01)
		interim_ok=interim_ok and prev==pose_state() and not s.city_active
	check(interim_ok,"Gate connector approaches are not teleports")
	fixture(Pad.EXIT_POINT,PI)
	c.brake=0.0
	c.brake_cmd=0.0
	c.handbrake=false
	s._update_exam_transit(0.01)
	check(not s.city_active and s.exam_transit,"Exit gate requires secured stop")
	c.brake=0.9
	c.brake_cmd=0.9
	var mecha:=mechanical()
	s._update_exam_transit(0.01)
	check(s.city_active and s.exam_transfer_count==1 and not s.exam_transit and mechanical()==mecha,"Separate OSM map transfer only once at secured gate; mechanical state survives")
	check(s.examination.checked.size()==4 and s.examination.points==3,"All four pad skills retained across transfer")
	print("INDEPENDENT COURSE STATE QA failures=",failures)
	quit(1 if failures>0 else 0)
