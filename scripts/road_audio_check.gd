extends SceneTree
const RoadAudio=preload("res://scripts/vehicle_road_audio.gd")
class FakeCar extends RigidBody3D:
	var grounded:=4
	var wheel_loads:Array=[2500.0,2500.0,2500.0,2500.0]
	var surface_mode:="dry"
	var camera_external:=false
	var wheel_radius:=0.289
	var wheel_omegas:Array=[0.0,0.0,0.0,0.0]
	var skid_intensity:=0.0
	var abs_active:=false
	func speed_kmh()->float:return Vector2(linear_velocity.x,linear_velocity.z).length()*3.6
func _initialize()->void:
	call_deferred("run")
func run()->void:
	var car:=FakeCar.new()
	car.mass=1100.0
	car.freeze=true
	root.add_child(car)
	var sfx:=RoadAudio.new()
	car.add_child(sfx)
	sfx.setup(car)
	for player in sfx.loops.values(): assert(player.stream!=null and player.stream.loop_mode==AudioStreamWAV.LOOP_FORWARD)
	sfx.update(1.0/60)
	assert(sfx.sample_state.rolling==0.0 and sfx.sample_state.wind==0.0 and sfx.sample_state.skid==0.0)
	car.linear_velocity=Vector3(0,0,20)
	car.wheel_omegas=[70.0,70.0,70.0,70.0]
	sfx.reset()
	sfx.update(1.0/60)
	var interior_gain:float=sfx.sample_state.rolling
	assert(interior_gain>0.0 and sfx.sample_state.wind>0)
	car.camera_external=true
	car.surface_mode="wet"
	car.skid_intensity=.8
	car.abs_active=true
	sfx.update(1.0/60)
	assert(sfx.sample_state.surface=="wet" and sfx.sample_state.rolling>interior_gain and sfx.sample_state.skid>0.0 and sfx.sample_state.abs>0.0)
	assert(sfx.loops["rolling_wet"].playing and sfx.loops["slip_wet"].playing)
	for i in range(60):sfx.update(1.0/60)
	car.linear_velocity=Vector3(0,0,15)
	sfx.update(1.0/60)
	assert(sfx.impact_count==1)
	sfx.update(1.0/60)
	assert(sfx.impact_count==1)
	for i in range(60):sfx.update(1.0/60)
	car.wheel_loads=[7000.0,7000.0,7000.0,7000.0]
	sfx.update(1.0/60)
	assert(sfx.bump_count==1)
	car.global_position=Vector3(0,0,5000)
	car.linear_velocity=Vector3.ZERO
	sfx.update(1.0/60)
	assert(sfx.impact_count==1 and sfx.bump_count==1)
	sfx.reset()
	sfx.update(1.0/60)
	assert(sfx.sample_state.rolling==0.0)
	print("ROAD AUDIO PASS loops=",sfx.loops.size()," bump=",sfx.bump_count," impact=",sfx.impact_count)
	sfx.reset()
	await create_timer(0.35).timeout
	car.queue_free()
	await process_frame
	await process_frame
	quit()
