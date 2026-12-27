extends RefCounted
var path:Array=[]
var stages:Array=[]
var next_index:=2
var current_stage:=0
var length_m:=0.0
var progress_m:=0.0
var completed:=false
var command:="Двигайтесь по Московскому проезду."
var direction:="↑"
var distance:=0.0
var target:Vector2
var passed_events:Array=[]
func load_route()->bool:
	var obj:Variant=JSON.parse_string(FileAccess.get_file_as_string("res://data/bryansk_training_route.json"))
	if not obj is Dictionary: return false
	path=obj.get("points",[])
	stages=obj.get("stages",[])
	length_m=0.0
	for p in path: length_m+=float(p.get("length",0.0))
	reset()
	return path.size()>2
func reset()->void:
	next_index=2
	current_stage=0
	progress_m=0.0
	passed_events.clear()
	completed=false
func point(i:int)->Vector2:
	var p:Array=path[clampi(i,0,path.size()-1)].p
	return Vector2(float(p[0]),float(p[1]))
func update(pos:Vector2,heading:Vector2)->void:
	if path.size()<3 or completed:return
	# Progress only on the next few connected segments; never jump across the city.
	while next_index<path.size():
		var a:=point(next_index-1)
		var b:=point(next_index)
		var delta:=b-a
		var len2:=delta.length_squared()
		var t:=0.0 if len2<0.01 else (pos-a).dot(delta)/len2
		var closest:=a+delta*clampf(t,0.0,1.0)
		if ((t>=0.92 and pos.distance_to(closest)<12.0) or (t>=0.78 and pos.distance_to(b)<4.0 and heading.dot(delta.normalized())>0.1)) and next_index<path.size()-1:
			progress_m+=float(path[next_index].get("length",0.0))
			next_index+=1
		else: break
	target=point(next_index)
	distance=pos.distance_to(target)
	while current_stage<stages.size() and next_index>int(stages[current_stage].index):
		passed_events.append(stages[current_stage])
		current_stage+=1
	if next_index==path.size()-1 and distance<12.0:
		if current_stage<stages.size():
			passed_events.append(stages[current_stage])
			current_stage+=1
		progress_m=length_m
		completed=true
		command="Найдите разрешённое место для остановки. Маршрут завершён."
		direction="■"
		return
	var travel:Vector2=(target-pos).normalized()
	var angle:=heading.angle_to(travel)
	direction="↑" if absf(angle)<0.45 else ("→" if angle>0 else "←")
	if absf(angle)>2.0:direction="↶"
	var future:=next_index
	var dist:=distance
	var turn_angle:=0.0
	var prev_dir:Vector2=(point(next_index)-point(next_index-1)).normalized()
	for i in range(next_index+1,mini(path.size(),next_index+15)):
		var dd:Vector2=(point(i)-point(i-1)).normalized()
		var aa:=prev_dir.angle_to(dd)
		if absf(aa)>0.42:
			future=i
			turn_angle=aa
			break
		dist+=point(i).distance_to(point(i-1))
		prev_dir=dd
	var name:=str(path[next_index].get("name",""))
	if name.is_empty():name="по выбранной дороге"
	if turn_angle!=0.0 and dist<180.0:
		var next_name:=str(path[future].get("name",""))
		command="Через %d м — %s%s."%[roundi(maxf(0.0,dist)),"направо" if turn_angle>0 else "налево",(" на "+next_name) if not next_name.is_empty() else ""]
	else:
		command="Продолжайте прямо: "+name+"."
	if distance>120.0 and absf(angle)>1.25:
		command="Вы отклонились от учебного маршрута. Вернитесь разрешённым способом."

