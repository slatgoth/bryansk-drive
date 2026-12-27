extends RefCounted
# Objective pad measurements; supplied to the exam controller as simulator evidence.
# Appendix 8 (MVD order 80, 26.05.2025), current geometry synchronized with pad_course.
const Course=preload("res://scripts/pad_course.gd")
const IDS := ["1.4","1.3","1.1","1.2"]
const NAMES := ["Эстакада","Разворот 6,5 м","Парковка 90°","Параллельная парковка"]
const STARTS:=Course.STARTS
const HEADINGS:=Course.HEADINGS
const HILL_BOUNDS:=Course.HILL_BOUNDS
const TURN_BOUNDS:=Course.TURN_BOUNDS
const BAY_BOUNDS:=Course.BAY_BOUNDS
const PARALLEL_BOUNDS:=Course.PARALLEL_BOUNDS
const EXIT_POINT:=Course.EXIT_POINT
const TIRES_HALF_WIDTH:=0.0875 # 175 mm nominal, contact patch approximation
const TIRES_HALF_LENGTH:=0.075
const GEOM_EPS:=0.005
const TURN_EXIT_TRAVEL:=1.5 # simulator evidence; regulation requires continued opposite movement
var stage:=0
var active:=false
var previous_gear:=0
var reverse_count:=0
var reverse_moved:=false
var started:=false
var completed:=false
var crossed:=false
var right_touches:=0
var right_touching:=false
var stable_time:=0.0
var stopped_on_slope:=false
var uphill_started:=false
var brake_after_start:=false
var rollback:=0.0
var uncontrolled_rollback:=false
var best_z:=INF
var actual_stop_command:=false
var turn_forward_started:=false
var opposite_travel:=0.0
var last_position:=Vector3.ZERO
var have_position:=false
var result:Dictionary={}
var instruction:=""
var detail:=""

func begin(index:int,initial_gear:int=0)->void:
	stage=index
	active=true
	previous_gear=initial_gear
	reverse_count=0
	reverse_moved=false
	started=false
	completed=false
	crossed=false
	right_touches=0
	right_touching=false
	stable_time=0.0
	stopped_on_slope=false
	uphill_started=false
	brake_after_start=false
	rollback=0.0
	uncontrolled_rollback=false
	best_z=INF
	actual_stop_command=false
	turn_forward_started=false
	opposite_travel=0.0
	have_position=false
	result.clear()
	match stage:
		0: instruction="Двигайтесь на подъём. Остановитесь по команде экзаменатора."
		1: instruction="Развернитесь в пределах 6,5 м. Перед первым поворотом налево подайте левый сигнал."
		2: instruction="Парковка слева под 90°: обозначьте направление левым сигналом. Зафиксируйте автомобиль."
		3: instruction="Парковка справа задним ходом: обозначьте направление правым сигналом. Зафиксируйте автомобиль."
	detail=""

func corners(c:Node3D)->Array[Vector3]:
	var out:Array[Vector3]=[]
	for x in [-0.85,0.85]:
		for z in [-2.134,2.134]:
			out.append(c.to_global(Vector3(x,0,z)))
	return out

func wheels(c)->Array[Vector3]:
	var out:Array[Vector3]=[]
	for p in c.wheel_mounts:
		out.append(c.to_global(p))
	return out

func wheel_footprints(c)->Array[PackedVector2Array]:
	var out:Array[PackedVector2Array]=[]
	for i in range(c.wheel_mounts.size()):
		var p:Vector3=c.wheel_mounts[i]
		var yaw:float=0.0
		if i<2 and c.wheel_visuals.size()>i:
			yaw=c.wheel_visuals[i].rotation.y
		var b:=Basis(Vector3.UP,yaw)
		var poly:=PackedVector2Array()
		for q in [Vector3(-TIRES_HALF_WIDTH,0,-TIRES_HALF_LENGTH),Vector3(TIRES_HALF_WIDTH,0,-TIRES_HALF_LENGTH),Vector3(TIRES_HALF_WIDTH,0,TIRES_HALF_LENGTH),Vector3(-TIRES_HALF_WIDTH,0,TIRES_HALF_LENGTH)]:
			var world:Vector3=c.to_global(p+b*q)
			poly.append(Vector2(world.x,world.z))
		out.append(poly)
	return out

func all_inside(pts:Array[Vector3],bounds:Rect2)->bool:
	for p in pts:
		if p.x<bounds.position.x-GEOM_EPS or p.x>bounds.end.x+GEOM_EPS or p.z<bounds.position.y-GEOM_EPS or p.z>bounds.end.y+GEOM_EPS:
			return false
	return true

func _body_polygon(cc:Array[Vector3])->PackedVector2Array:
	var polygon:=PackedVector2Array()
	for i in [0,1,3,2]:
		polygon.append(Vector2(cc[i].x,cc[i].z))
	return polygon

func _polygon_crosses_line(poly:PackedVector2Array,a:Vector2,b:Vector2)->bool:
	# Test edges and end points; shrinking the finite segment slightly avoids numerical corner-only hits.
	# Wheel contacts use the full footprint; body boundaries are planar projection, excluding mirrors.
	for i in range(poly.size()):
		if Geometry2D.segment_intersects_segment(poly[i],poly[(i+1)%poly.size()],a,b)!=null:return true
	return Geometry2D.is_point_in_polygon(a,poly) or Geometry2D.is_point_in_polygon(b,poly)

func _body_intersects_line(cc:Array[Vector3],a:Vector2,b:Vector2)->bool:
	return _polygon_crosses_line(_body_polygon(cc),a,b)

func _wheel_touches_line(footprints:Array[PackedVector2Array],a:Vector2,b:Vector2)->bool:
	for polygon in footprints:
		if _polygon_crosses_line(polygon,a,b):return true
	return false

func _touches_forbidden(cc:Array[Vector3],footprints:Array[PackedVector2Array],a:Vector2,b:Vector2)->bool:
	return _body_intersects_line(cc,a,b) or _wheel_touches_line(footprints,a,b)

func _parking_bounds()->Rect2:
	return BAY_BOUNDS if stage==2 else PARALLEL_BOUNDS

func current_evidence(c)->Dictionary:
	# This sample is taken immediately before evaluation, never substitutes a stale final report.
	var inside:bool=stage<2 or (completed and all_inside(corners(c),_parking_bounds()) and (-c.global_transform.basis.z).dot(Vector3.BACK)>0.88)
	var fixed:bool=stage<2 or (c.speed_kmh()<0.35 and (c.handbrake or c.brake>0.15))
	return {"confirmed":true,"reverse_engagements":reverse_count if reverse_moved else 0,"body_inside":inside,"stopped":stopped_on_slope if stage==0 else fixed,"parking_brake_method":("handbrake" if c.handbrake else ("foot_brake" if c.brake>0.15 else "none")) if stage>=2 else "not_applicable","boundary_violation":crossed,"right_boundary_contacts":right_touches,"wheel_left_road":crossed,"opposite_direction":stage==1 and opposite_travel>=TURN_EXIT_TRAVEL,"opposite_travel_m":opposite_travel,"all_wheels_on_slope":stopped_on_slope,"brake_secured":stopped_on_slope,"braked_after_start":brake_after_start,"intervention":false,"continued_forward":stage==0 and completed and uphill_started,"uncontrolled_rollback":uncontrolled_rollback,"rollback_m":rollback}

func observe(c,dt:float)->void:
	if not active:return
	var speed:float=c.speed_kmh()
	# Parking remains monitored until the report: moving again or releasing
	# both brakes invalidates provisional completion; no stale success.
	if completed:
		if stage<2:return
		if speed<0.35 and all_inside(corners(c),_parking_bounds()) and (c.handbrake or c.brake>0.15):return
		completed=false
		stable_time=0.0
		result.clear()
	var p:Vector3=c.global_position
	var cc:=corners(c)
	var ww:=wheels(c)
	var footprints:=wheel_footprints(c)
	var stopped:bool=speed<0.35
	var delta:=p-last_position if have_position else Vector3.ZERO
	last_position=p
	have_position=true
	if c.gear==-1 and previous_gear!=-1: reverse_count+=1
	previous_gear=c.gear
	if c.forward_speed() < -0.12 and c.gear==-1: reverse_moved=true
	if speed>0.6: started=true
	if stage==0:
		var on_slope:=all_inside(ww,HILL_BOUNDS)
		if on_slope and not stopped_on_slope:
			actual_stop_command=true
			instruction="Остановитесь на подъёме. Зафиксируйте автомобиль рабочим или стояночным тормозом."
		if on_slope and stopped and (c.brake>0.2 or c.handbrake):
			stable_time+=dt
			if stable_time>0.65 and not stopped_on_slope:
				stopped_on_slope=true
				best_z=p.z
				instruction="Продолжайте движение прямо."
		elif not stopped_on_slope: stable_time=0.0
		if stopped_on_slope:
			best_z=minf(best_z,p.z)
			rollback=maxf(rollback,p.z-best_z)
			# No legislative centimetre threshold. Flag sustained actual backward motion as an
			# educational estimate; no phantom intervention of dual controls is asserted.
			if rollback>0.50 and c.forward_speed() < -0.50: uncontrolled_rollback=true
			if c.forward_speed()>0.20 and p.z<best_z+0.12: uphill_started=true
			if uphill_started and on_slope and (c.brake>0.23 or c.handbrake): brake_after_start=true
			if p.z < HILL_BOUNDS.position.y-2.0: completed=true
		elif p.z < HILL_BOUNDS.position.y-2.0: completed=true
		detail="Все колёса на уклоне: %s · Остановка: %s · откат %.2f м"%["да" if on_slope else "нет","да" if stopped_on_slope else "нет",rollback]
	elif stage==1:
		# Figure 7 contains lateral edges, not a closed rectangle. Account for the
		# actual (estimated) tire footprint width and steering; body overhang is not a wheel exit.
		if started:
			if not reverse_moved and c.forward_speed()>0.18:turn_forward_started=true
			for footprint in footprints:
				for w in footprint:
					if w.y<TURN_BOUNDS.position.y-GEOM_EPS or w.y>TURN_BOUNDS.end.y+GEOM_EPS: crossed=true
			if turn_forward_started and reverse_moved and c.gear>0 and (-c.global_transform.basis.z).dot(Vector3.LEFT)>0.88 and c.forward_speed()>0.22:
				opposite_travel+=maxf(0.0,-delta.x)
			if opposite_travel>=TURN_EXIT_TRAVEL:completed=true
		detail="Задняя передача: %d/2 · %s · выезд в обратном направлении %.1f/%.1f м"%[reverse_count,"колесо за краем" if crossed else "границы соблюдены",opposite_travel,TURN_EXIT_TRAVEL]
	else:
		var bounds:=_parking_bounds()
		var a:=bounds.position
		var b:=bounds.end
		if started:
			if stage==2:
				# Open edge at maximum z, facing approach road.
				crossed=crossed or _touches_forbidden(cc,footprints,a,Vector2(a.x,b.y)) or _touches_forbidden(cc,footprints,Vector2(b.x,a.y),b) or _touches_forbidden(cc,footprints,a,Vector2(b.x,a.y))
			else:
				crossed=crossed or _touches_forbidden(cc,footprints,a,Vector2(b.x,a.y)) or _touches_forbidden(cc,footprints,Vector2(a.x,b.y),b)
				# Driver faces +Z, so RIGHT curb is xmin (west).
				var touching:=_wheel_touches_line(footprints,a,Vector2(a.x,b.y))
				if touching and not right_touching: right_touches+=1
				right_touching=touching
		var inside:=all_inside(cc,bounds)
		var correct_orientation:bool=(-c.global_transform.basis.z).dot(Vector3.BACK)>0.88
		if inside and correct_orientation and stopped and reverse_moved and (c.handbrake or c.brake>0.15):
			stable_time+=dt
			if stable_time>0.65: completed=true
		else: stable_time=0.0
		detail="R: %d/2 · Габариты внутри: %s · %s"%[reverse_count,"да" if inside else "нет","граница пересечена" if crossed else "границы"]
		if stage==3: detail+=" · касаний справа: %d"%right_touches
		detail+=" · фиксация: "+("ручник" if c.handbrake else ("рабочий тормоз" if c.brake>0.15 else "нет"))
	if completed:
		result={"skill":IDS[stage],"reverse_count":reverse_count,"reverse_moved":reverse_moved,"boundary_crossed":crossed,"right_touches":right_touches,"inside":stage<2 or all_inside(cc,_parking_bounds()),"fixed":stopped or stage<2,"stopped_on_slope":stopped_on_slope,"brake_after_start":brake_after_start,"rollback_m":rollback,"reversed_direction":stage==1 and opposite_travel>=TURN_EXIT_TRAVEL,"completed":true}
		instruction="Автомобиль неподвижен. Для привычки — ручник и нейтраль; F10 — доклад." if stage>=2 else "Действие завершено."

func valid()->bool:
	if not completed: return false
	if stage==0:return stopped_on_slope and uphill_started and not brake_after_start
	return reverse_count<=2 and reverse_moved and not crossed and right_touches<2 and bool(result.get("inside",false)) and (stage!=1 or opposite_travel>=TURN_EXIT_TRAVEL)
