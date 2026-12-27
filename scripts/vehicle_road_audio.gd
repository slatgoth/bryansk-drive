extends Node
## Telemetry-driven original synthetic road SFX. No input, force, or dynamics changes.
const SURFACES:=["dry","wet","snow","ice"]
const ROOT:="res://assets/audio/road/"
var car:RigidBody3D
var loops:Dictionary={}
var bump_player:AudioStreamPlayer
var impact_player:AudioStreamPlayer
var sample_state:Dictionary={}
var previous_velocity:=Vector3.ZERO
var previous_position:=Vector3.ZERO
var previous_load:=0.0
var previous_grounded:=0
var initialized:=false
var bump_cooldown:=0.0
var impact_cooldown:=0.0
var bump_count:=0
var impact_count:=0

func setup(vehicle:RigidBody3D)->void:
	if car==vehicle and not loops.is_empty(): return
	car=vehicle
	for surface in SURFACES:
		_make_loop("rolling_"+surface)
		_make_loop("slip_"+surface)
	_make_loop("wind")
	_make_loop("abs")
	bump_player=_make_player("bump",false)
	impact_player=_make_player("impact",false)
	reset()

func _make_player(id:String,looped:bool)->AudioStreamPlayer:
	var p:=AudioStreamPlayer.new()
	p.name=id
	p.bus="DriveLabRoad" if AudioServer.get_bus_index("DriveLabRoad")>=0 else "Master"
	var path:=ROOT+id+".wav"
	var stream:=load(path) as AudioStreamWAV
	if stream==null:
		push_warning("Road SFX missing: "+path)
	else:
		stream=stream.duplicate() as AudioStreamWAV
		stream.loop_mode=AudioStreamWAV.LOOP_FORWARD if looped else AudioStreamWAV.LOOP_DISABLED
		stream.loop_begin=0
		stream.loop_end=int(stream.get_length()*stream.mix_rate)
		p.stream=stream
	p.volume_db=-80.0
	add_child(p)
	return p

func _make_loop(id:String)->void:
	loops[id]=_make_player(id,true)

func reset()->void:
	initialized=false
	previous_load=0.0
	previous_grounded=0
	bump_cooldown=0.4
	impact_cooldown=0.6
	for p:AudioStreamPlayer in loops.values():
		p.stop()
		p.volume_db=-80.0
	if is_instance_valid(bump_player): bump_player.stop()
	if is_instance_valid(impact_player): impact_player.stop()

func _loop(id:String,gain:float,pitch:float,dt:float)->void:
	var p:AudioStreamPlayer=loops[id]
	if p.stream==null:return
	var target:=maxf(-80.0,linear_to_db(maxf(gain,0.0001)))
	var rate:=18.0 if target>p.volume_db else 8.0
	p.volume_db=lerpf(p.volume_db,target,1.0-exp(-rate*dt))
	p.pitch_scale=lerpf(p.pitch_scale,pitch,1.0-exp(-8.0*dt))
	if gain>0.001 and not p.playing: p.play()
	if gain<=0.001 and p.volume_db < -64.0 and p.playing: p.stop()

func _transient(p:AudioStreamPlayer,gain:float,pitch:float)->void:
	if p.stream==null:return
	p.stop()
	p.volume_db=linear_to_db(clampf(gain,0.001,0.55))
	p.pitch_scale=pitch
	p.play()

func update(dt:float)->void:
	if not is_instance_valid(car) or loops.is_empty(): return
	dt=clampf(dt,0.001,0.08)
	var vel:=car.linear_velocity
	var pos:=car.global_position
	var speed:=float(car.call("speed_kmh"))
	var ground:=int(car.get("grounded"))
	var loads:Array=car.get("wheel_loads")
	var load_sum:=0.0
	for w in loads:load_sum+=maxf(0.0,float(w))
	var surface:=str(car.get("surface_mode"))
	if surface not in SURFACES:surface="dry"
	var is_outside:=bool(car.get("camera_external"))
	var cabin_gain:=1.0 if is_outside else 0.53
	var wheel_speed:=0.0
	var omegas:Array=car.get("wheel_omegas")
	for w in omegas:wheel_speed=maxf(wheel_speed,absf(float(w))*float(car.get("wheel_radius"))*3.6)
	var skid:=clampf(float(car.get("skid_intensity")),0.0,1.0)
	var abs_active:=bool(car.get("abs_active"))
	var rolling:=smoothstep(0.8,50.0,speed)*0.20*minf(1.0,float(ground)/3.0)*cabin_gain
	var wind:=smoothstep(12.0,115.0,speed)*0.19*(1.0 if is_outside else 0.36)
	var sliding:=pow(skid,0.72)*smoothstep(3.0,15.0,maxf(wheel_speed,speed))*0.29*cabin_gain if ground>0 else 0.0
	for s in SURFACES:
		var r_mult:=1.20 if s=="wet" else (0.85 if s=="snow" else (0.58 if s=="ice" else 1.0))
		_loop("rolling_"+s,rolling*r_mult if s==surface else 0.0,clampf(0.75+speed/150.0,0.75,1.55),dt)
		_loop("slip_"+s,sliding if s==surface else 0.0,clampf(0.85+maxf(speed,wheel_speed)/180.0,0.85,1.55),dt)
	_loop("wind",wind,clampf(0.85+speed/170.0,0.85,1.6),dt)
	var abs_gain:=0.13*cabin_gain if abs_active and ground>0 and speed>3.0 else 0.0
	_loop("abs",abs_gain,1.0,dt)
	bump_cooldown=maxf(0.0,bump_cooldown-dt)
	impact_cooldown=maxf(0.0,impact_cooldown-dt)
	var impact:=0.0
	var bump:=0.0
	if initialized:
		# Teleport/reset or long application pause must not create collision SFX.
		var jump:=pos.distance_to(previous_position)>maxf(2.5,vel.length()*dt*3.0+1.0)
		if not jump:
			var delta:=vel-previous_velocity
			var horizontal:=Vector2(delta.x,delta.z).length()
			# Contact impulses from chassis are not enabled for audio; infer only sharp changes.
			impact=horizontal if horizontal>1.3 and maxf(speed,previous_velocity.length()*3.6)>4.0 else 0.0
			var load_delta:=absf(load_sum-previous_load)/maxf(1000.0,car.mass*9.81)
			if speed>2.0 and ground>0:
				bump=maxf(absf(delta.y)*0.85,maxf(0.0,load_delta-0.18)*1.6)
				if previous_grounded==0:bump=maxf(bump,absf(previous_velocity.y)*0.6)
			if impact>0.0 and impact_cooldown<=0.0:
				_transient_impact(impact,cabin_gain)
			elif bump>0.50 and bump_cooldown<=0.0 and impact_cooldown<=0.0:
				_transient(bump_player,clampf(bump*0.17,0.08,0.30)*cabin_gain,clampf(1.13-bump*0.1,0.75,1.13))
				bump_cooldown=0.22
				bump_count+=1
		else:
			bump_cooldown=0.4
			impact_cooldown=0.6
	previous_velocity=vel
	previous_position=pos
	previous_load=load_sum
	previous_grounded=ground
	initialized=true
	sample_state={"surface":surface,"outside":is_outside,"rolling":rolling,"wind":wind,"skid":sliding,"abs":abs_gain,"bump":bump,"impact":impact,"bump_count":bump_count,"impact_count":impact_count}

func _transient_impact(intensity:float,cabin_gain:float)->void:
	_transient(impact_player,clampf(intensity*0.12,0.15,0.45)*cabin_gain,clampf(1.12-intensity*0.05,0.72,1.12))
	impact_cooldown=0.55
	bump_cooldown=0.30
	impact_count+=1

func status()->Dictionary:
	return sample_state.duplicate()
