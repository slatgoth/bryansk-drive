extends SceneTree
const Signals=preload("res://scripts/pad_signal_assessment.gd")
const Exam=preload("res://scripts/exam_controller.gd")
var failures:int=0

func check(name:String,ok:bool)->void:
	print("PAD SIGNAL ",name,"=",ok)
	if not ok:failures+=1

func sample(s,position:Vector2,heading:Vector2,indicator:int,gear:int,forward:float,done:=false,dt:=0.1)->Array:
	return s.observe({"position":position,"heading":heading,"indicator":indicator,"gear":gear,"forward_speed":forward,"completed":done},dt)

func codes(events:Array)->Array:
	var out:Array=[]
	for e in events:out.append(e.code)
	return out

func replay_turn(signal_mode:String)->Array:
	var s=Signals.new()
	s.begin("turn","turn:"+signal_mode)
	var events:Array=[]
	var indicator:int=-1 if signal_mode in ["correct","early","left_on"] else 0
	events.append_array(sample(s,Vector2.ZERO,Vector2.RIGHT,indicator,1,0))
	for i in range(1,11):
		if signal_mode=="late" and i>=3:indicator=-1
		if signal_mode=="early" and i>=4:indicator=0
		var h:=Vector2.RIGHT.rotated(-0.09*float(i))
		events.append_array(sample(s,Vector2(i*0.09,-i*0.08),h,indicator,1,1.0))
	# Gear reversal ends the first physical turn; full U-turn evaluated later.
	events.append_array(sample(s,Vector2(0.9,-0.8),Vector2.RIGHT.rotated(-0.9),indicator,-1,0.0))
	if signal_mode!="left_on":indicator=0
	events.append_array(sample(s,Vector2(-1,-1),Vector2.LEFT,indicator,1,0.8,true))
	if signal_mode=="left_on":
		for i in range(12):
			events.append_array(sample(s,Vector2(-1.0-i*0.10,-1),Vector2.LEFT,indicator,1,1.0,true))
	return events

func replay_parking(kind:String,signal_mode:String)->Array:
	var s=Signals.new()
	s.begin(kind,kind+signal_mode)
	var events:Array=[]
	var expected:=1 if kind=="parking_right" else -1
	var indicator:int=expected if signal_mode in ["correct","early","cancel_on_straight"] else 0
	var h:=Vector2.DOWN if kind=="parking_right" else Vector2.RIGHT
	events.append_array(sample(s,Vector2.ZERO,h,indicator,-1,0))
	for i in range(1,15):
		if signal_mode=="late" and i>=3:indicator=expected
		if signal_mode=="early" and i>=4:indicator=0
		# Yaw precedes body-centre lateral excursion.
		var side:=Vector2(-maxf(0,float(i-3))*0.10,-i*0.10) if kind=="parking_right" else Vector2(-i*0.10,-maxf(0,float(i-3))*0.10)
		var rot:=float(i)*0.065*(-1 if kind=="parking_right" else 1)
		events.append_array(sample(s,side,h.rotated(rot),indicator,-1,-1.0))
	if signal_mode=="cancel_on_straight":
		indicator=0
		for i in range(15,24):
			var side:=Vector2(-maxf(0,float(i-3))*0.10,-i*0.10) if kind=="parking_right" else Vector2(-i*0.10,-maxf(0,float(i-3))*0.10)
			events.append_array(sample(s,side,h.rotated(14*0.065*(-1 if kind=="parking_right" else 1)),0,-1,-1.0))
	else:indicator=0
	events.append_array(sample(s,Vector2(-2,-2),h,indicator,0,0,true))
	return events

func replay_exit(kind:String,indicator:int)->Array:
	var s=Signals.new()
	s.begin(kind,"exit"+str(indicator))
	var events:Array=[]
	events.append_array(sample(s,Vector2.ZERO,Vector2.DOWN,indicator,1,0.0))
	for i in range(1,15):
		var h:=Vector2.DOWN.rotated(-float(i)*0.07)
		events.append_array(sample(s,Vector2(i*0.11,i*0.10),h,indicator,1,1.2))
	events.append_array(s.finish())
	return events

func _initialize()->void:
	check("turn_correct",codes(replay_turn("correct")).is_empty())
	check("turn_missing",codes(replay_turn("missing"))==["4.2"])
	check("turn_late",codes(replay_turn("late"))==["6.1.1"])
	check("turn_early",codes(replay_turn("early"))==["6.1.2"])
	check("turn_left_on",codes(replay_turn("left_on"))==["6.1.3"])
	for kind in ["parking_left","parking_right"]:
		check(kind+"_correct",codes(replay_parking(kind,"correct")).is_empty())
		check(kind+"_missing",codes(replay_parking(kind,"missing"))==["4.2"])
		check(kind+"_late",codes(replay_parking(kind,"late"))==["6.1.1"])
		check(kind+"_early",codes(replay_parking(kind,"early"))==["6.1.2"])
		check(kind+"_auto_cancel_straight",codes(replay_parking(kind,"cancel_on_straight")).is_empty())
	for kind in ["exit_left_turn","exit_left_merge"]:
		check(kind+"_correct",codes(replay_exit(kind,-1)).is_empty())
		check(kind+"_missing",codes(replay_exit(kind,0))==["4.2"])
	var s=Signals.new()
	s.begin("parking_left","straight-reverse")
	var events:Array=[]
	events.append_array(sample(s,Vector2.ZERO,Vector2.RIGHT,0,-1,0))
	for i in range(1,15):events.append_array(sample(s,Vector2(-i*0.15,0),Vector2.RIGHT,0,-1,-1.0))
	events.append_array(s.finish())
	check("straight_reverse_no_direction",events.is_empty())
	s.begin("","ordinary_curve")
	events.clear()
	for i in range(12):events.append_array(sample(s,Vector2(i*0.15,i*0.2),Vector2.RIGHT.rotated(i*0.08),0,1,1.2))
	check("unclassified_curve_no_penalty",events.is_empty())
	var exam=Exam.new()
	exam.begin(["1.3"])
	for event in replay_turn("missing"):
		exam.violation(event.code,event.episode,event.facts)
		exam.violation(event.code,event.episode,event.facts)
	check("one_event_three_points",exam.points==3 and exam.journal.size()==1)
	quit(0 if failures==0 else 1)
