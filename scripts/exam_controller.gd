extends RefCounted
## Pure event-driven category B trainer. No dependency on scene or vehicle physics.
## All legal context (sign applicability, right-of-way, safe exceptions) is supplied by caller.
signal task_changed(task: Dictionary)
signal violation_added(entry: Dictionary)
signal exam_finished(result: Dictionary)
const RULES_PATH = "res://data/exam_rules.json"

var rules: Dictionary = {}
var current_task: Dictionary = {}
var points: int = 0
var status: String = "idle"
var elapsed: float = 0.0
var route: Array = []
var unavailable: Array = []
var checked: Dictionary = {}
var journal: Array = []
var attempts: Dictionary = {}
var _episodes: Dictionary = {}
var _conditions: Dictionary = {}
var _serial: int = 0
var _moving: bool = false
var _previous_engine: Variant = null
var _signal_sessions: Dictionary = {}
var _partial: bool = false

func _init() -> void:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(RULES_PATH).strip_edges().trim_prefix("\ufeff"))
	if parsed is Dictionary:
		rules = parsed

func begin(custom_route: Array = [], absent: Array = []) -> bool:
	if rules.is_empty():
		push_error("Exam rules not loaded")
		return false
	for id in absent:
		if not rules.skills.has(id) or not bool(rules.skills[id].conditional):
			push_warning("Only conditionally assessed skills may be marked unavailable: "+str(id))
			return false
	for id in custom_route:
		if not rules.skills.has(id):
			push_warning("Unknown route skill "+str(id))
			return false
	points=0
	elapsed=0.0
	checked.clear()
	journal.clear()
	attempts.clear()
	_episodes.clear()
	_conditions.clear()
	_signal_sessions.clear()
	_previous_engine=null
	_moving=false
	_serial=0
	unavailable=absent.duplicate()
	route=custom_route.duplicate() if not custom_route.is_empty() else rules.sequence.duplicate()
	_partial=false
	for id in rules.skills:
		if not route.has(id) and not unavailable.has(id):
			_partial=true
	status="running"
	_next_task()
	return true

func _next_task() -> void:
	current_task={}
	if status!="running": return
	for id in route:
		if not checked.has(id) and not unavailable.has(id):
			current_task=rules.skills[id].duplicate(true)
			current_task["id"]=id
			current_task["attempt"]=int(attempts.get(id,0))+1
			task_changed.emit(current_task.duplicate(true))
			return
	status="training_complete" if _partial else "passed"
	exam_finished.emit(report())

func task_command() -> String:
	return str(current_task.get("command",""))

func violation(code: String, episode: String, facts: Dictionary = {}) -> bool:
	if status!="running" or not rules.violations.has(code) or episode.is_empty(): return false
	# Explicit event owner chooses an episode. It can span many physics frames.
	if facts.has("confirmed") and not bool(facts.confirmed): return false
	if bool(facts.get("allowed_exception",false)): return false
	var key: String=code+"|"+episode
	if _episodes.has(key): return false
	_episodes[key]=true
	var rule: Dictionary=rules.violations[code]
	var entry: Dictionary={"code":code,"title":rule.title,"refs":rule.refs,"points":int(rule.points),"fatal":bool(rule.fatal),"episode":episode,"time_s":elapsed,"facts":facts.duplicate(true)}
	journal.append(entry)
	points+=int(rule.points)
	violation_added.emit(entry.duplicate(true))
	if bool(rule.fatal) or points>=int(rules.threshold):
		status="failed"
		current_task={}
		exam_finished.emit(report())
	return true

func _event_id(prefix: String) -> String:
	_serial+=1
	return prefix+":"+str(_serial)

func _condition(code: String, active: bool, facts: Dictionary) -> void:
	if active and not bool(_conditions.get(code,false)):
		violation(code,_event_id(code),facts)
	_conditions[code]=active

## Snapshot fields are optional, but absence never certifies a legal event.
## speed_kmh, speed_limit_kmh (verified legal limit), belt, handbrake, engine_running,
## intentional_engine_off, position; use exact actual speed, not UI rounded speed.
## route_events: [{code, episode, facts:{confirmed:true, ...}}] for geometry/context.
## signal_required: -1 left, +1 right; signal_episode stable; signal_phase "start"/"during"/"end";
## indicator -1/0/1/2; signal_was_timely and signal_after_end are verified by route adapter.
func observe(snapshot: Dictionary, dt: float) -> void:
	if status!="running": return
	elapsed+=maxf(0.0,dt)
	var facts: Dictionary={}
	for key in ["position","speed_kmh","speed_limit_kmh","zone"]:
		if snapshot.has(key): facts[key]=snapshot[key]
	var speed: float=absf(float(snapshot.get("speed_kmh",0.0)))
	var moving_now: bool=speed>0.8 if snapshot.has("speed_kmh") else _moving
	if snapshot.has("belt") and snapshot.has("speed_kmh"):
		_condition("3.1",moving_now and not bool(snapshot.belt),facts)
	if snapshot.has("speed_limit_kmh") and snapshot.has("speed_kmh"):
		var limit: float=float(snapshot.speed_limit_kmh)
		# 0.05 km/h floating-point tolerance, NOT administrative +20 km/h threshold.
		_condition("2.13",limit>0.0 and speed>limit+0.05,facts)
	else:
		_conditions["2.13"]=false
	if moving_now and not _moving and snapshot.has("handbrake") and bool(snapshot.handbrake):
		violation("6.3.5",_event_id("start"),facts)
	if snapshot.has("engine_running"):
		var running: bool=bool(snapshot.engine_running)
		if _previous_engine==true and not running and not bool(snapshot.get("intentional_engine_off",false)):
			violation("6.3.6",_event_id("stall"),facts)
		_previous_engine=running
	_moving=moving_now
	if snapshot.has("signal_episode") and snapshot.has("signal_required") and snapshot.has("indicator"):
		_observe_signal(snapshot,facts)
	for e in snapshot.get("route_events",[]):
		if e is Dictionary and e.has("code") and e.has("episode"):
			var evidence: Dictionary=e.get("facts",{})
			if bool(evidence.get("confirmed",false)):
				violation(str(e.code),str(e.episode),evidence)

func _observe_signal(s: Dictionary, facts: Dictionary) -> void:
	var required: int=int(s.signal_required)
	if abs(required)!=1: return
	var id: String=str(s.signal_episode)
	if id.is_empty(): return
	var phase: String=str(s.get("signal_phase",""))
	var correct: bool=int(s.indicator)==required
	if not _signal_sessions.has(id):
		_signal_sessions[id]={"ever":false,"late":false,"early_off":false,"ended":false,"last":false}
	var entry: Dictionary=_signal_sessions[id]
	if bool(entry.ended): return
	if phase=="start":
		if correct:
			entry.ever=true
			entry.late=s.has("signal_was_timely") and not bool(s.signal_was_timely)
	elif phase=="during":
		if correct and not bool(entry.ever):
			entry.late=true
		if not correct and bool(entry.last):
			entry.early_off=true
		entry.ever=bool(entry.ever) or correct
	elif phase=="end":
		entry.ever=bool(entry.ever) or correct
		if not bool(entry.ever):
			violation("4.2",id,facts)
		else:
			if bool(entry.late): violation("6.1.1",id,facts)
			if bool(entry.early_off): violation("6.1.2",id,facts)
			if bool(s.get("signal_after_end",false)): violation("6.1.3",id,facts)
		entry.ended=true
	entry.last=correct

## Mark a skill checked only from explicit, objective route evidence.
## Manœuvre skills require maneuver_result to enforce the Annex 8 criteria.
func complete_skill(id: String, evidence: Dictionary = {}) -> bool:
	if status!="running" or str(current_task.get("id",""))!=id or not bool(evidence.get("confirmed",false)): return false
	if rules.maneuvers.has(id): return false
	return _mark_checked(id,evidence)

func _mark_checked(id: String, evidence: Dictionary) -> bool:
	if status!="running" or str(current_task.get("id",""))!=id: return false
	checked[id]={"time_s":elapsed,"evidence":evidence.duplicate(true)}
	_next_task()
	return true

func _has_fields(e: Dictionary, names: Array) -> bool:
	for n in names:
		if not e.has(n): return false
	return true

## Called once per completed/aborted attempt, with measured criteria from the world.
## A criterion violation scores one exam-sheet entry for that attempt and allows retry;
## the official rules permit a repeat. General traffic errors are independent.
func maneuver_result(id: String, evidence: Dictionary) -> Dictionary:
	if status!="running" or str(current_task.get("id",""))!=id or not rules.maneuvers.has(id):
		return {"accepted":false,"reason":"Not active maneuver"}
	if not bool(evidence.get("confirmed",false)):
		return {"accepted":false,"reason":"Unconfirmed attempt"}
	var failures: Array[String]=[]
	if id=="1.1" or id=="1.2":
		if not _has_fields(evidence,["reverse_engagements","body_inside","stopped","boundary_violation"]):
			return {"accepted":false,"reason":"Missing parking evidence"}
		if int(evidence.reverse_engagements)<1: failures.append("No reverse gear used")
		if int(evidence.reverse_engagements)>2: failures.append("More than two reverse gear engagements")
		if not bool(evidence.body_inside): failures.append("Body not within final parking boundaries")
		if not bool(evidence.stopped): failures.append("Did not secure stationary vehicle")
		if bool(evidence.boundary_violation): failures.append("Prohibited boundary crossing during maneuver")
		if id=="1.2":
			if not evidence.has("right_boundary_contacts"): return {"accepted":false,"reason":"Missing right boundary contacts"}
			if int(evidence.right_boundary_contacts)>1: failures.append("Two or more right boundary contacts")
	elif id=="1.3":
		if not _has_fields(evidence,["reverse_engagements","wheel_left_road","opposite_direction"]):
			return {"accepted":false,"reason":"Missing turn evidence"}
		if int(evidence.reverse_engagements)<1 or int(evidence.reverse_engagements)>2: failures.append("Reverse gear count outside 1–2")
		if bool(evidence.wheel_left_road): failures.append("Wheel left carriageway")
		if not bool(evidence.opposite_direction): failures.append("Did not continue in opposite direction")
	elif id=="1.4":
		if not _has_fields(evidence,["all_wheels_on_slope","stopped","brake_secured","braked_after_start","intervention","continued_forward"]):
			return {"accepted":false,"reason":"Missing hill evidence"}
		if not bool(evidence.all_wheels_on_slope) or not bool(evidence.stopped) or not bool(evidence.brake_secured):
			failures.append("Required fixed stop on slope not achieved")
		if bool(evidence.braked_after_start): failures.append("Used brake after moving on slope")
		if bool(evidence.intervention): failures.append("Examiner intervention to halt rollback")
		if not bool(evidence.continued_forward): failures.append("Did not continue straight")
		if bool(evidence.get("danger_intervention",false)):
			violation("2.1",_event_id(id),evidence)
			return {"accepted":true,"success":false,"retry":false,"failures":failures}
		if bool(evidence.get("uncontrolled_rollback",false)) and failures.is_empty():
			violation("6.3.7",_event_id(id),evidence)
	if failures.is_empty():
		_mark_checked(id,evidence)
		return {"accepted":true,"success":true,"retry":false}
	var count: int=int(attempts.get(id,0))+1
	attempts[id]=count
	var facts: Dictionary=evidence.duplicate(true)
	facts["criteria_failed"]=failures
	violation(str(rules.maneuvers[id].code),id+":attempt:"+str(count),facts)
	if status=="running":
		current_task["attempt"]=count+1
		task_changed.emit(current_task.duplicate(true))
	return {"accepted":true,"success":false,"retry":status=="running","failures":failures}

func refuse() -> void:
	violation("2.7",_event_id("refuse"),{"confirmed":true})

func suspend_technical() -> void:
	if status=="running": status="suspended"

func resume_technical() -> void:
	if status=="suspended": status="running"

func report() -> Dictionary:
	var result_label: String = "НЕ ЗАВЕРШЁН"
	match status:
		"passed": result_label="СДАЛ"
		"failed": result_label="НЕ СДАЛ"
		"training_complete": result_label="ТРЕНИРОВКА ЗАВЕРШЕНА"
		"suspended": result_label="ПРИОСТАНОВЛЕН"
	return {"status":status,"result":result_label,"points":points,"elapsed_s":elapsed,"checked":checked.duplicate(true),"unavailable":unavailable.duplicate(),"route":route.duplicate(),"partial":_partial,"journal":journal.duplicate(true),"current_task":current_task.duplicate(true),"edition_as_of":rules.get("edition_as_of","")}
