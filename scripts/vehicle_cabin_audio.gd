extends Node3D
## Original cabin mechanism SFX. No engine sample synthesis here. Root calls
## update once per game frame (or once after accessory state changes in physics).
const PATH:="res://assets/audio/cabin/"
const CLIPS:Array[String]=["relay_tick","relay_tock","switch_click","stalk_click","belt_latch","belt_release","belt_warning","gear_select","gear_neutral","handbrake_pull","handbrake_release","drivetrain_clunk","wiper_out","wiper_back","wiper_out_wet","wiper_back_wet","washer_spray","horn"]
const BUS_NAME:="DriveLabCabin"
var vehicle:Node3D
var samples:Dictionary={}
var players:Dictionary={}
var event_counts:Dictionary={}
var channel_volume:Dictionary={}
var elapsed:=0.0
var last_horn:=-99.0
var last_lash:=-99.0
var lash_armed:=true
var previous:Dictionary={}
var missing_clips:Array[String]=[]
var rng:=RandomNumberGenerator.new()

func setup(car:Node3D)->void:
	if is_instance_valid(vehicle):return
	vehicle=car
	rng.seed=739017
	name="VehicleCabinAudio"
	for clip in CLIPS:
		var path:String=PATH+clip+".wav"
		if ResourceLoader.exists(path):
			var stream:=load(path) as AudioStream
			if stream!=null:samples[clip]=stream
			else:missing_clips.append(clip)
		else:missing_clips.append(clip)
	# Interior emitters are fixed to actual component positions relative to car.
	_channel("relay",Vector3(-.26,.50,-.47),.62,13.0)
	_channel("switch",Vector3(-.43,.46,-.36),.62,13.0)
	_channel("buckle",Vector3(-.18,.27,.39),.72,13.0)
	_channel("warning",Vector3(-.34,.51,-.47),.75,16.0)
	_channel("gear",Vector3(.1,.38,-.12),.72,16.0)
	_channel("parking",Vector3(.10,.30,.42),.72,16.0)
	_channel("wiper",Vector3(0,.63,-.88),.95,20.0)
	_channel("washer",Vector3(0,.61,-.94),.90,20.0)
	_channel("lash",Vector3(0,.03,-.33),1.0,20.0)
	_channel("horn",Vector3(0,.24,-1.92),3.0,75.0)
	reset_state()

func _channel(id:String,position_in_car:Vector3,unit:float,distance:float)->void:
	var p:=AudioStreamPlayer3D.new()
	p.name="SFX_"+id
	p.position=position_in_car
	p.attenuation_model=AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	p.unit_size=unit
	p.max_distance=distance
	p.bus=BUS_NAME if AudioServer.get_bus_index(BUS_NAME)>=0 else "Master"
	p.max_db=0.0
	add_child(p)
	players[id]=p
	channel_volume[id]=-24.0

func _snapshot()->Dictionary:
	return {"indicator":int(vehicle.indicator),"blink":bool(vehicle.blink_on),"belt":bool(vehicle.belt),"warning":bool(vehicle.belt_beep_on),"gear":int(vehicle.gear),"handbrake":bool(vehicle.handbrake),"lights":int(vehicle.light_mode),"wipers":int(vehicle.wiper_mode),"wiper_progress":float(vehicle.wiper_progress),"wiper_direction":float(vehicle.wiper_direction),"washer":float(vehicle.washer_time),"lash":float(vehicle.lash_impact)}

func reset_state()->void:
	# Call after a teleport/reset so no false gear, belt or ratchet event occurs.
	if not is_instance_valid(vehicle):return
	for p in players.values():p.stop()
	previous=_snapshot()
	lash_armed=float(previous.lash)<0.20
	last_lash=elapsed-1.0

func _perspective_db(channel:String,base:float)->float:
	if vehicle.camera_external:return base+3.0 if channel=="horn" else base-8.0
	return base-5.0 if channel=="horn" else base

func _emit(clip:String,channel:String,volume:float,pitch:float=1.0)->void:
	event_counts[clip]=int(event_counts.get(clip,0))+1
	if not samples.has(clip) or not players.has(channel):return
	var p:AudioStreamPlayer3D=players[channel]
	p.stop()
	p.stream=samples[clip]
	p.pitch_scale=clampf(pitch,.65,1.8)
	channel_volume[channel]=volume
	p.volume_db=_perspective_db(channel,volume)
	p.play()

func update(delta:float)->void:
	if not is_instance_valid(vehicle):return
	elapsed+=maxf(delta,0.0)
	var now:=_snapshot()
	if previous.is_empty():previous=now;return
	# Flasher relay follows actual blink transitions, including cancellation.
	if now.indicator!=previous.indicator:_emit("stalk_click","switch",-21.0,rng.randf_range(.96,1.04))
	if now.blink!=previous.blink and now.indicator!=0:
		_emit("relay_tick" if now.blink else "relay_tock","relay",-16.5,rng.randf_range(.97,1.03))
	if now.belt!=previous.belt:
		_emit("belt_latch" if now.belt else "belt_release","buckle",-15.5,rng.randf_range(.95,1.05))
	if now.warning and not previous.warning:_emit("belt_warning","warning",-16.0)
	if now.belt and players.has("warning"):players.warning.stop()
	# Only accepted gear changes (not rejected keyboard input) trigger a linkage sound.
	if now.gear!=previous.gear:
		_emit("gear_neutral" if now.gear==0 else "gear_select","gear",-16.0,rng.randf_range(.94,1.06))
	if now.handbrake!=previous.handbrake:
		_emit("handbrake_pull" if now.handbrake else "handbrake_release","parking",-14.5,rng.randf_range(.97,1.04))
	if now.lights!=previous.lights or now.wipers!=previous.wipers:_emit("switch_click","switch",-23.0,rng.randf_range(.94,1.06))
	if float(now.washer)>0.0 and (float(previous.washer)<=0.0 or float(now.washer)>float(previous.washer)+.25):
		_emit("washer_spray","washer",-23.0)
	# Wiper rub follows physical sweep start and direction change. Scale .88 s
	# source clip to measured model half-cycle. Intermittent park is silent.
	var started:bool=float(previous.wiper_progress)<=.005 and float(now.wiper_progress)>.005 and float(now.wiper_direction)>0
	var reversed:bool=float(previous.wiper_direction)>0 and float(now.wiper_direction)<0 and float(now.wiper_progress)>.75
	if started or reversed:
		var wet:bool=float(now.washer)>0.0 or str(vehicle.surface_mode)=="wet"
		var clip:String=("wiper_out" if started else "wiper_back")+("_wet" if wet else "")
		var rate:float=1.85 if int(now.wipers)==3 else (1.15 if int(now.wipers)==2 or float(now.washer)>0.0 else .95)
		_emit(clip,"wiper",-23.0 if wet else -20.0,.88*rate)
	# Short mechanical clunk on a genuine shaft-torque shock, not a continuous
	# fake tone. Hysteresis/refractory interval avoids chatter at low RPM.
	if float(now.lash)<.20:lash_armed=true
	if lash_armed and float(now.lash)>.48 and elapsed-last_lash>.23:
		_emit("drivetrain_clunk","lash",lerpf(-24.0,-17.0,clampf(float(now.lash),0.0,1.0)),rng.randf_range(.91,1.08))
		lash_armed=false
		last_lash=elapsed
	previous=now
	# Smooth gain adjustment when player switches between cabin and orbit.
	for channel in players:
		var p:AudioStreamPlayer3D=players[channel]
		p.volume_db=move_toward(p.volume_db,_perspective_db(channel,float(channel_volume[channel])),maxf(delta,0.0)*45.0)

func horn()->void:
	# Short vehicle horn, not a musical cue; prevent rapid repeated key echo.
	if not is_instance_valid(vehicle) or elapsed-last_horn<.20:return
	last_horn=elapsed
	_emit("horn","horn",-8.0)

func status()->Dictionary:
	return {"loaded_clips":samples.size(),"missing_clips":missing_clips.duplicate(),"emitters":players.size(),"events":event_counts.duplicate(true),"perspective":"outside" if is_instance_valid(vehicle) and vehicle.camera_external else "inside"}
