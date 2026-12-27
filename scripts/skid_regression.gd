extends Node
const Car=preload("res://scripts/vehicle.gd")
var car:Car
func ticks(n:int)->void:
	for i:int in range(n):await get_tree().physics_frame
func reset_drive(mode:String,kmh:float)->void:
	car.reset_at(Vector3(2000,0.66,0))
	car.control_override=true;car.throttle_cmd=0.0;car.brake_cmd=0.0;car.clutch_cmd=1.0;car.steer_cmd=0.0
	car.set_surface_mode(mode)
	await ticks(100)
	car.running=true;car.omega=850.0*TAU/60.0;car.handbrake=false;car.parking_pressure=0.0
	car.linear_velocity=Vector3(0,0,-kmh/3.6)
	PhysicsServer3D.body_set_state(car.get_rid(),PhysicsServer3D.BODY_STATE_LINEAR_VELOCITY,car.linear_velocity)
	for i:int in range(4):car.wheel_omegas[i]=kmh/3.6/car.wheel_radius
	car.output_omega=car.wheel_omegas[0]
	await ticks(6)
func sample_body_slip()->float:
	var local:=car.global_transform.basis.inverse()*car.linear_velocity
	return absf(rad_to_deg(atan2(local.x,maxf(0.1,absf(local.z)))))
func turn(mode:String,steer:float,kmh:float,parking:bool)->Dictionary:
	await reset_drive(mode,kmh)
	var front:=0.0;var rear:=0.0;var slide:=0.0;var use:=0.0;var body:=0.0;var yaw:=0.0;var rear_lock:=0.0
	car.steer_cmd=steer;car.handbrake=parking
	for i:int in range(144):
		await get_tree().physics_frame
		front=maxf(front,maxf(absf(rad_to_deg(car.wheel_slip_angles[0])),absf(rad_to_deg(car.wheel_slip_angles[1]))))
		rear=maxf(rear,maxf(absf(rad_to_deg(car.wheel_slip_angles[2])),absf(rad_to_deg(car.wheel_slip_angles[3]))))
		slide=maxf(slide,car.skid_intensity);body=maxf(body,sample_body_slip());yaw=maxf(yaw,absf(car.angular_velocity.y));rear_lock=maxf(rear_lock,maxf(absf(car.wheel_slips[2]),absf(car.wheel_slips[3])))
		for u:float in car.wheel_grip_usage:use=maxf(use,u)
	var end_before:=sample_body_slip();var speed:=car.speed_kmh();var yaw_before:=absf(car.angular_velocity.y)
	car.steer_cmd=0.0;car.handbrake=false
	await ticks(360)
	return {"front_deg":front,"rear_deg":rear,"skid":slide,"max_use":use,"body_deg":body,"yaw":yaw,"rear_lock":rear_lock,"end_before":end_before,"speed":speed,"yaw_before":yaw_before,"recovered_deg":sample_body_slip(),"recovered_yaw":absf(car.angular_velocity.y),"recovered_skid":car.skid_intensity}
func brake_test(mode:String)->Dictionary:
	await reset_drive(mode,60.0)
	var start:=car.global_position
	car.brake_cmd=1.0;car.steer_cmd=0.0
	var max_use:=0.0;var elapsed:=0.0
	for i:int in range(1200):
		await get_tree().physics_frame
		elapsed+=1.0/120.0
		for u:float in car.wheel_grip_usage:max_use=maxf(max_use,u)
		if car.speed_kmh()<0.5:break
	return {"distance":start.distance_to(car.global_position),"time":elapsed,"max_usage":max_use,"final_speed":car.speed_kmh()}

func run(existing_car:Car)->void:
	car=existing_car
	var floor:=StaticBody3D.new();get_tree().root.add_child(floor);floor.position=Vector3(2000,-0.1,0)
	var shape:=CollisionShape3D.new();var b:=BoxShape3D.new();b.size=Vector3(500,0.2,500);shape.shape=b;floor.add_child(shape)
	var dry:Dictionary=await turn("dry",0.66,55.0,false)
	var wet:Dictionary=await turn("wet",0.66,55.0,false)
	var hand:Dictionary=await turn("wet",0.42,50.0,true)
	var mild:Dictionary=await turn("dry",0.15,35.0,false)
	var stop_dry:Dictionary=await brake_test("dry")
	var stop_wet:Dictionary=await brake_test("wet")
	print("SKID_BRAKE_DRY ",stop_dry," WET ",stop_wet)
	print("SKID_DRY ",dry)
	print("SKID_WET ",wet)
	print("SKID_REAR_LOCK ",hand)
	print("SKID_MILD ",mild)
	var curve_ok:=car.lateral_tire_curve(tan(deg_to_rad(9.0)))>0.95 and car.lateral_tire_curve(tan(deg_to_rad(45.0)))<0.85
	var ok:=curve_ok and float(stop_wet.distance)>float(stop_dry.distance)*1.15 and float(stop_dry.final_speed)<0.6 and float(stop_wet.final_speed)<0.6 and float(dry.max_use)<1.02 and float(wet.max_use)<1.02 and float(hand.max_use)<1.02 and float(hand.rear_lock)>0.6 and float(hand.recovered_skid)<float(hand.skid) and float(wet.front_deg)>float(mild.front_deg)
	print("SKID_RESULT pass=",ok," curve=",curve_ok)
	get_tree().quit(0 if ok else 1)
