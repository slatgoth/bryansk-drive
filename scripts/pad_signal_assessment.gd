extends RefCounted
## Conservative pad-direction evidence for PDD 8.1 / 8.2. It is not a generic
## steering-angle rule: only named manoeuvres having a proven direction are scored.
## Thresholds for physical observation are simulator thresholds, NOT legal time/distance limits.
const LABELS:Dictionary={"turn":"Начальный левый поворот при развороте","parking_left":"Въезд задним ходом на место слева","parking_right":"Въезд задним ходом на место справа","exit_left_turn":"Поворот налево при выезде из бокса","exit_left_merge":"Выезд из парковочного места влево"}
var context:String=""
var episode:String=""
var expected:int=0
var have_sample:=false
var previous_pos:=Vector2.ZERO
var previous_heading:=Vector2.ZERO
var previous_indicator:=0
var anchor_pos:=Vector2.ZERO
var anchor_heading:=Vector2.ZERO
var candidate:=false
var confirmed:=false
var ever_correct:=false
var timely:=false
var progress:=0.0
var travel:=0.0
var off_at:float=-1.0
var off_rotation:=0.0
var early_off:=false
var evaluated:=false
var full_completed:=false
var post_seconds:=0.0
var post_distance:=0.0
var post_event:=false
var stable_time:=0.0

func begin(kind:String,id:String)->void:
	context=kind
	episode=id
	expected=1 if kind=="parking_right" else (-1 if LABELS.has(kind) else 0)
	have_sample=false
	candidate=false
	confirmed=false
	ever_correct=false
	timely=false
	progress=0.0
	travel=0.0
	off_at=-1.0
	off_rotation=0.0
	early_off=false
	evaluated=false
	full_completed=false
	post_seconds=0.0
	post_distance=0.0
	post_event=false
	stable_time=0.0

func _event(code:String)->Dictionary:
	return {"code":code,"episode":"pad-signal:"+episode,"facts":{"confirmed":true,"context":LABELS.get(context,context),"expected_indicator":expected,"actual_direction_confirmed":true,"progress":progress,"travel_m":travel,"thresholds_simulated":true}}

func finish()->Array[Dictionary]:
	var events:Array[Dictionary]=[]
	if not evaluated:
		evaluated=true
		if confirmed:
			if not ever_correct:events.append(_event("4.2"))
			else:
				if not timely:events.append(_event("6.1.1"))
				if early_off:events.append(_event("6.1.2"))
	return events

func _is_turn()->bool:
	return context in ["turn","exit_left_turn"]

func observe(sample:Dictionary,dt:float)->Array[Dictionary]:
	var events:Array[Dictionary]=[]
	if expected==0:return events
	var pos:Vector2=sample.get("position",Vector2.ZERO)
	var heading:Vector2=sample.get("heading",Vector2.ZERO)
	if heading.length()<0.5:return events
	heading=heading.normalized()
	var indicator:int=int(sample.get("indicator",0))
	var forward:float=float(sample.get("forward_speed",0.0))
	var gear:int=int(sample.get("gear",0))
	var completed_now:bool=bool(sample.get("completed",false))
	var already_completed:bool=full_completed
	if not have_sample:
		have_sample=true
		previous_pos=pos
		previous_heading=heading
		previous_indicator=indicator
		anchor_pos=pos
		anchor_heading=heading
		return events
	var delta:=pos-previous_pos
	var angular:=previous_heading.angle_to(heading)
	var moved:=delta.length()
	var turn_delta:=maxf(0.0,-angular)
	var directed_delta:float=turn_delta if _is_turn() else (-delta.y if context=="parking_left" else (-delta.x if context=="parking_right" else delta.x))
	# Ignore numerical movement, steering without motion, and straight reversing.
	var compatible:bool=(gear>0 and forward>0.10) if _is_turn() or context=="exit_left_merge" else (gear==-1 and forward< -0.10)
	# In reverse the front swings opposite the parking side before centre
	# translation becomes apparent. Actual heading rotation, not static steering,
	# marks onset; confirmation still requires measured lateral progress.
	var directed_rotation:float=angular if context=="parking_left" else (-angular if context=="parking_right" else turn_delta)
	var actual_onset:bool=directed_delta>0.0004 or (context in ["parking_left","parking_right"] and directed_rotation>0.0004)
	if not candidate and not evaluated and compatible and moved>0.001 and actual_onset:
		candidate=true
		timely=previous_indicator==expected
		ever_correct=timely or indicator==expected
		anchor_pos=previous_pos
		anchor_heading=previous_heading
	if candidate and not evaluated:
		if compatible:
			travel+=moved
			if _is_turn():
				progress=maxf(progress,maxf(0.0,-anchor_heading.angle_to(heading)))
			elif context=="parking_left":
				progress=maxf(progress,anchor_pos.y-pos.y)
			elif context=="parking_right":
				progress=maxf(progress,anchor_pos.x-pos.x)
			else:
				progress=maxf(progress,pos.x-anchor_pos.x)
			if progress>= (0.18 if _is_turn() else 0.30) and travel>=0.25:confirmed=true
			if ever_correct and indicator!=expected:
				if off_at<0.0:
					off_at=progress
					off_rotation=0.0
				off_rotation+=maxf(0.0,directed_rotation)
				# Parking auto-cancel at the end of yaw is not scored just because
				# straight reversing continues into the space.
				if context in ["parking_left","parking_right"]:
					if off_rotation>0.15 and progress-off_at>0.20:early_off=true
				elif progress-off_at> (0.20 if _is_turn() else 0.42):early_off=true
			else:
				off_at=-1.0
				off_rotation=0.0
			ever_correct=ever_correct or indicator==expected
			if context=="exit_left_turn" and progress>0.8 and absf(angular)/maxf(dt,0.001)<0.10:stable_time+=dt
			elif context=="exit_left_merge" and progress>1.0 and absf(angular)/maxf(dt,0.001)<0.10:stable_time+=dt
			else:stable_time=0.0
		# This first clearly directed segment ends on changing motion direction;
		# do not invent repeated penalties for correction segments within one parking/U-turn.
		var segment_ended:bool=(context=="turn" and gear==-1) or (context in ["parking_left","parking_right"] and gear>0) or (context in ["exit_left_turn","exit_left_merge"] and stable_time>0.45)
		if completed_now or segment_ended:
			if segment_ended and not confirmed and not completed_now:
				# A preparatory correction has not proven a directional manoeuvre.
				candidate=false
				ever_correct=false
				timely=false
				progress=0.0
				travel=0.0
				off_at=-1.0
				off_rotation=0.0
				early_off=false
				stable_time=0.0
			else:
				events.append_array(finish())
				if segment_ended and context in ["exit_left_turn","exit_left_merge"]:full_completed=true
	if completed_now:
		if not evaluated:events.append_array(finish())
		full_completed=true
	if full_completed and already_completed and confirmed and ever_correct and not post_event:
		if indicator==expected:
			if context not in ["parking_left","parking_right"] and absf(angular)/maxf(dt,0.001)>0.12:
				# A new direction change might need that signal; cannot confirm that
				# it was simply left on after the previous manoeuvre.
				post_event=true
				previous_pos=pos
				previous_heading=heading
				previous_indicator=indicator
				return events
			post_seconds+=maxf(0.0,dt)
			post_distance+=moved
			# Allow telemetry sampling/automatic cancellation at completion; no
			# claim that the statute provides a fixed one-second grace period.
			if post_seconds>1.0 and (context in ["parking_left","parking_right"] or post_distance>0.5):
				post_event=true
				events.append(_event("6.1.3"))
		else:
			# Once extinguished, a later signal may be for the next manoeuvre.
			post_event=true
	previous_pos=pos
	previous_heading=heading
	previous_indicator=indicator
	return events
