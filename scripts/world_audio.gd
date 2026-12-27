extends Node3D
## Bounded, original procedural non-musical environmental SFX.
## setup(scene) once; update(dt) from the existing scene loop. No physics writes.
const VOICES:=6
const HEAR_RADIUS:=47.0
const SAMPLE_RATE:=22050
var world_scene:Node3D
var slots:Array[Dictionary]=[]
var ambience:AudioStreamPlayer
var nature:AudioStreamPlayer
var recordings_ready:=false
var bird:AudioStreamPlayer3D
var streams:Dictionary={}
var clock:=0.0
var refresh:=0.0
var bird_clock:=8.0
var city_previous:=false
var wet_previous:=false
var rng:=RandomNumberGenerator.new()
var enabled:=false
var debug_candidates:Array=[]
var audio_bus:StringName=&"Master"
func setup(scene:Node3D)->void:
	world_scene=scene
	# Dedicated muted test/headless renderer never allocates the audio resources.
	if DisplayServer.get_name()=="headless":return
	rng.seed=2641276
	if AudioServer.get_bus_index(&"DriveLabWorld")>=0:audio_bus=&"DriveLabWorld"
	enabled=true
	streams["engine"]=_synthesize("engine",2.0,true)
	streams["dry"]=_synthesize("dry",3.0,true)
	streams["wet"]=_synthesize("wet",3.0,true)
	streams["air"]=_recorded_loop("res://assets/audio/world/traffic_far_loop.wav")
	streams["field"]=_recorded_loop("res://assets/audio/world/field_day_loop.wav")
	recordings_ready=streams.air!=null and streams.field!=null
	if streams.air==null:streams["air"]=_synthesize("air",7.0,true)
	if streams.field==null:streams["field"]=_synthesize("air",7.0,true)
	# Fallback chirp only if the actual field recording isn't available.
	streams["bird"]=_synthesize("bird",1.3,false)
	for i in range(VOICES):
		var ep:=_spatial(streams.engine,HEAR_RADIUS,4.0)
		var tp:=_spatial(streams.dry,HEAR_RADIUS,4.0)
		slots.append({"id":0,"engine":ep,"tire":tp,"gain":-80.0,"tire_gain":-80.0})
	ambience=AudioStreamPlayer.new()
	ambience.stream=streams.air
	ambience.bus=audio_bus
	ambience.volume_db=-38.0
	add_child(ambience)
	ambience.play()
	nature=AudioStreamPlayer.new()
	nature.stream=streams.field
	nature.bus=audio_bus
	nature.volume_db=-80.0
	add_child(nature)
	nature.play(3.2 if recordings_ready else 0.0)
	bird=_spatial(streams.bird,28.0,6.0)
	bird.volume_db=-26.0
func _recorded_loop(path:String)->AudioStreamWAV:
	if not ResourceLoader.exists(path):return null
	var source:=load(path) as AudioStreamWAV
	if source==null:return null
	var stream:=source.duplicate() as AudioStreamWAV
	stream.loop_mode=AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin=0
	# Imported 16-bit stereo sample count; decoder/editor settings retain PCM.
	stream.loop_end=stream.data.size()/(4 if stream.stereo else 2)
	return stream
func _spatial(stream:AudioStreamWAV,radius:float,unit:float)->AudioStreamPlayer3D:
	var p:=AudioStreamPlayer3D.new()
	p.stream=stream
	p.bus=audio_bus
	p.max_distance=radius
	p.unit_size=unit
	p.volume_db=-80.0
	p.max_db=-8.0
	p.attenuation_model=AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	p.doppler_tracking=AudioStreamPlayer3D.DOPPLER_TRACKING_IDLE_STEP
	add_child(p)
	return p
func candidates(scene:Node3D)->Array[Dictionary]:
	var list:Array[Dictionary]=[]
	if scene==null or scene.car==null:return list
	var listener:Vector3=scene.car.global_position
	if scene.city_active and scene.city!=null and scene.city.active:
		for item:Dictionary in scene.city.traffic:
			var node:Node3D=item.node
			if not is_instance_valid(node) or not node.is_visible_in_tree() or float(scene.city.elapsed)<float(item.delay):continue
			_candidate(list,node,float(item.speed),listener)
	else:
		for node in scene.npc_paths:
			if not is_instance_valid(node) or not node.is_visible_in_tree():continue
			_candidate(list,node,float(node.current_speed),listener)
	list.sort_custom(func(a:Dictionary,b:Dictionary)->bool:return float(a.distance)<float(b.distance))
	if list.size()>VOICES:list.resize(VOICES)
	return list
func _candidate(list:Array[Dictionary],node:Node3D,speed:float,listener:Vector3)->void:
	var distance:float=node.global_position.distance_to(listener)
	if distance<HEAR_RADIUS:
		list.append({"id":node.get_instance_id(),"position":node.global_position,"speed":maxf(0.0,speed),"distance":distance})
static func target_levels(speed:float,wet:bool,night:bool)->Dictionary:
	# Quiet idle with clear pass-by lift, independent tire amplitude from road speed.
	var motion:=clampf(speed/14.0,0.0,1.0)
	var tire:float=-80.0 if speed<0.7 else lerpf(-36.0,-17.0,sqrt(motion))
	if wet and speed>0.7:tire+=2.5
	return {"engine_db":lerpf(-29.0,-18.0,motion)-(1.0 if night else 0.0),"tire_db":tire-(1.0 if night else 0.0),"pitch":lerpf(0.85,1.45,motion),"tire_pitch":lerpf(0.75,1.22,motion)}
func update(dt:float)->void:
	if world_scene==null or not enabled:return
	clock+=dt
	refresh-=dt
	bird_clock-=dt
	var city:bool=world_scene.city_active
	var night:bool=world_scene.night_mode
	var wet:bool=world_scene.car.surface_mode=="wet"
	var cabin:bool=not world_scene.car.camera_external
	if city!=city_previous:
		# Route/pad changes can explicitly relocate the car. Never carry old emitter positions.
		for slot in slots:
			slot.engine.stop();slot.tire.stop()
			slot.id=0;slot.gain=-80.0;slot.tire_gain=-80.0
		debug_candidates=[]
		refresh=0.0
		city_previous=city
	if wet!=wet_previous:
		for slot in slots:
			var tire:AudioStreamPlayer3D=slot.tire
			tire.stop()
			tire.stream=streams.wet if wet else streams.dry
			if int(slot.id)!=0:tire.play(fmod(clock+float(slot.id)*.013,3.0))
		wet_previous=wet
	# Candidate selection only 8Hz; active voice position/speed follow actors continuously.
	if refresh<=0.0:
		debug_candidates=candidates(world_scene)
		refresh=0.125
		_assign(debug_candidates)
	for slot in slots:
		var actor:Node3D=instance_from_id(int(slot.id)) as Node3D if int(slot.id)!=0 else null
		var engine:AudioStreamPlayer3D=slot.engine
		var tire:AudioStreamPlayer3D=slot.tire
		var engine_goal:float=-80.0
		var tire_goal:float=-80.0
		if actor!=null and is_instance_valid(actor) and actor.is_visible_in_tree():
			var d:float=actor.global_position.distance_to(world_scene.car.global_position)
			if d<HEAR_RADIUS:
				var speed:=0.0
				if city:
					for item:Dictionary in world_scene.city.traffic:
						if item.node==actor:speed=float(item.speed);break
				else:speed=float(actor.current_speed)
				var target:=target_levels(speed,wet,night)
				var fade:=clampf((HEAR_RADIUS-d)/9.0,0.0,1.0)
				engine_goal=float(target.engine_db)+linear_to_db(maxf(fade,0.0001))-(6.0 if cabin else 0.0)
				tire_goal=float(target.tire_db)+linear_to_db(maxf(fade,0.0001))-(6.0 if cabin else 0.0)
				# Position at underbody, not camera; spatial falloff/pan comes from engine.
				engine.global_position=actor.global_position+Vector3(0,0.65,0)
				tire.global_position=actor.global_position+Vector3(0,0.25,0)
				engine.pitch_scale=lerpf(engine.pitch_scale,float(target.pitch),1.0-exp(-dt*5.0))
				tire.pitch_scale=lerpf(tire.pitch_scale,float(target.tire_pitch),1.0-exp(-dt*5.0))
		slot.gain=move_toward(float(slot.gain),engine_goal,dt*80.0)
		slot.tire_gain=move_toward(float(slot.tire_gain),tire_goal,dt*80.0)
		engine.volume_db=slot.gain
		tire.volume_db=slot.tire_gain
		if engine_goal<=-79 and float(slot.gain)<=-79:
			engine.stop();tire.stop();slot.id=0
	var ambient_target:float=-24.0 if city else -30.0
	if night:ambient_target-=7.0
	if cabin:ambient_target-=4.0
	ambience.volume_db=move_toward(ambience.volume_db,ambient_target,dt*5.0)
	# Long stereo field recording carries real wind and birds, independent of traffic bed.
	var nature_goal:float=-36.0 if city else -30.0
	if cabin:nature_goal-=4.0
	if night or wet:nature_goal=-80.0
	nature.volume_db=move_toward(nature.volume_db,nature_goal,dt*9.0)
	if nature.volume_db<=-79.0:
		if nature.playing:nature.stop()
	elif not nature.playing:
		nature.play(fmod(clock,25.0) if recordings_ready else fmod(clock,7.0))
	# Sparse birds in daylight, no precipitation audio; wet is surface, not rain.
	bird.volume_db=-28.0 if cabin else -22.0
	if night or wet:bird.stop()
	if bird_clock<=0.0:
		bird_clock=rng.randf_range(12.0,26.0)
		if not recordings_ready and not night and not wet:
			var a:float=rng.randf_range(0,TAU)
			bird.global_position=world_scene.car.global_position+Vector3(cos(a)*14.0,3.4,sin(a)*14.0)
			bird.pitch_scale=rng.randf_range(0.88,1.12)
			bird.play()
func status()->Dictionary:
	var active:=0
	var max_dist:=0.0
	for slot in slots:
		if int(slot.id)!=0:
			active+=1
			if world_scene!=null and world_scene.car!=null:
				max_dist=maxf(max_dist,slot.engine.global_position.distance_to(world_scene.car.global_position))
	return {"enabled":enabled,"capacity":VOICES,"active":active,"candidates":debug_candidates.size(),"max_distance":max_dist,"wet":wet_previous,"city":city_previous,"ambient_db":ambience.volume_db if ambience!=null else -80.0,"bus":str(audio_bus),"streams":streams.size(),"recordings_ready":recordings_ready,"nature_db":nature.volume_db if nature!=null else -80.0}
func _assign(list:Array)->void:
	var wanted:Array=[]
	for candidate:Dictionary in list:wanted.append(int(candidate.id))
	for slot in slots:
		if int(slot.id)!=0 and not wanted.has(int(slot.id)):
			# Cut only voices already outside bounded radius or displaced by closer traffic.
			slot.engine.stop();slot.tire.stop();slot.id=0;slot.gain=-80.0;slot.tire_gain=-80.0
	for candidate:Dictionary in list:
		var exists:=false
		for slot in slots:
			if int(slot.id)==int(candidate.id):exists=true;break
		if exists:continue
		for slot in slots:
			if int(slot.id)!=0:continue
			slot.id=int(candidate.id)
			slot.engine.global_position=candidate.position+Vector3(0,0.65,0)
			slot.tire.global_position=candidate.position+Vector3(0,0.25,0)
			slot.engine.volume_db=-80.0;slot.tire.volume_db=-80.0
			slot.engine.play(fmod(clock+float(slot.id)*.003,2.0))
			slot.tire.play(fmod(clock+float(slot.id)*.005,3.0))
			break
func _synthesize(kind:String,duration:float,looped:bool)->AudioStreamWAV:
	# Original engine-order pulse, band-limited noise and brief natural chirp.
	# Every loop is crossfaded at its seam; mono PCM generated once, no imported samples.
	var count:=int(duration*SAMPLE_RATE)
	var data:=PackedFloat32Array();data.resize(count)
	var noise_l:=0.0
	var noise_h:=0.0
	var noise_slow:=0.0
	var phase:=0.0
	for i in range(count):
		var t:=float(i)/SAMPLE_RATE
		var white:=rng.randf_range(-1.0,1.0)
		noise_l=lerpf(noise_l,white,0.035)
		noise_h=lerpf(noise_h,white,0.24)
		noise_slow=lerpf(noise_slow,white,0.002)
		var sample:=0.0
		match kind:
			"engine":
				# Four-cylinder firing pulses with low harmonics, subtle imperfect cycle.
				phase+=TAU*43.0/SAMPLE_RATE
				sample=(sin(phase)+0.4*sin(phase*2.0+0.12)+0.22*sin(phase*3.0)+0.10*sin(phase*5.0))*(0.21+0.015*sin(TAU*2*t))+noise_l*0.16
			"dry":
				sample=noise_h*0.31+noise_l*0.39+(white-noise_h)*0.07
			"wet":
				sample=noise_h*0.38+noise_l*0.25+(white-noise_h)*0.22*(0.62+0.38*sin(TAU*3*t)*sin(TAU*4*t))
			"air":
				sample=noise_slow*2.8+noise_l*0.28+noise_h*0.055
			"bird":
				var chirp:=fmod(t,0.38)
				var envelope:=sin(PI*clampf(chirp/.18,0,1))
				phase+=TAU*(2350.0+850.0*sin(TAU*5.2*t))/SAMPLE_RATE
				sample=(sin(phase)+0.16*sin(phase*2.0))*envelope*0.21
		data[i]=clampf(sample,-0.8,0.8)
	if looped:
		var seam:=mini(int(SAMPLE_RATE*.075),count/2)
		for j in range(seam):
			var k:=count-seam+j
			data[k]=lerpf(data[k],data[0],smoothstep(0.0,1.0,float(j)/float(seam-1)))
	else:
		for j in range(count):
			var fade:=minf(clampf(float(j)/300.0,0,1),clampf(float(count-1-j)/2000.0,0,1))
			data[j]*=fade
	var pcm:=PackedByteArray();pcm.resize(count*2)
	for i in range(count):pcm.encode_s16(i*2,int(data[i]*32767.0))
	var stream:=AudioStreamWAV.new()
	stream.format=AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate=SAMPLE_RATE
	stream.stereo=false
	stream.data=pcm
	stream.loop_mode=AudioStreamWAV.LOOP_FORWARD if looped else AudioStreamWAV.LOOP_DISABLED
	stream.loop_begin=0;stream.loop_end=count
	return stream
