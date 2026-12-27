extends Node
## Stationary close-up camera presets, independent from the original orbit.
var index:int=-1
var cutaway:=false
var clearance:=SphereShape3D.new()
const LABELS:=["Под капотом","Багажник","Левое переднее колесо","Правое переднее колесо","Левое заднее колесо","Правое заднее колесо"]
const FOCAL_POINTS:=[Vector3(0,0.28,-1.48),Vector3(0,0.30,1.56),Vector3(-0.715,-0.17,-1.238),Vector3(0.715,-0.17,-1.238),Vector3(-0.707,-0.17,1.238),Vector3(0.707,-0.17,1.238)]
const CAM_POSITIONS:=[Vector3(1.25,1.32,-2.62),Vector3(-1.25,1.22,2.52),Vector3(-1.54,0.05,-1.71),Vector3(1.54,0.05,-1.71),Vector3(-1.54,0.05,1.72),Vector3(1.54,0.05,1.72)]
func reset(car:RigidBody3D=null)->void:
	index=-1
	if cutaway and is_instance_valid(car):
		car.shell_model.visible=true
		if is_instance_valid(car.steering_wheel):car.steering_wheel.visible=true
	cutaway=false

func toggle_cutaway(car:RigidBody3D)->bool:
	if car.speed_kmh()>1.0 or not car.handbrake:
		car.tell("Для показа подвески включите ручник и остановитесь.")
		return false
	cutaway=not cutaway
	car.shell_model.visible=not cutaway
	if is_instance_valid(car.steering_wheel):car.steering_wheel.visible=not cutaway
	if cutaway:car.set_external_camera(true)
	car.tell("Сервисный режим: кузов скрыт" if cutaway else "Кузов снова виден")
	return true

func cycle(car:RigidBody3D)->bool:
	if car.speed_kmh()>1.0 or not car.handbrake:
		car.tell("Для осмотра остановитесь и включите ручной тормоз.")
		return false
	index+=1
	if index>=LABELS.size():
		index=-1
		car.tell("Свободный обзор: мышь")
		return true
	car.set_external_camera(true)
	car.tell("Осмотр: "+LABELS[index]+"  •  Shift+7 — следующий ракурс")
	return true

func update_view(car:RigidBody3D)->bool:
	if cutaway and (not car.camera_external or car.speed_kmh()>2.0 or not car.handbrake):reset(car)
	if index<0 or index>=LABELS.size():return false
	if not car.camera_external or car.speed_kmh()>2.0:
		reset(car)
		return false
	var target:Vector3=car.to_global(FOCAL_POINTS[index])
	var position:Vector3=car.to_global(CAM_POSITIONS[index])
	# Do not show a camera embedded in a wall or below the ground. The car
	# itself is intentionally ignored so the view can look into an open lid.
	var space:=car.get_world_3d().direct_space_state
	var ray:=PhysicsRayQueryParameters3D.create(target,position,1,[car.get_rid()])
	var hit:=space.intersect_ray(ray)
	if not hit.is_empty():
		return false
	clearance.radius=0.11
	var q:=PhysicsShapeQueryParameters3D.new()
	q.shape=clearance
	q.transform=Transform3D(Basis.IDENTITY,position)
	q.collision_mask=1
	q.exclude=[car.get_rid()]
	if not space.intersect_shape(q,1).is_empty():return false
	car.camera_outside.global_position=position
	car.camera_outside.look_at(target,Vector3.UP)
	return true