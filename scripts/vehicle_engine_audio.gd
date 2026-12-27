extends Node3D
## CC0 recordings of four-cylinder petrol car engines, matched by firing RPM.
## Five RPM layers crossfade smoothly; no music. See data/ENGINE_AUDIO.md.
const SAMPLE_RATE := 24000.0
const BUFFER_SECONDS := 0.12

var car: Node3D
var player: AudioStreamPlayer3D
var playback: AudioStreamGeneratorPlayback
var rng := RandomNumberGenerator.new()
var pulse_phase := 0.0
var cylinder := 0
var cylinder_gain := 1.0
var rpm_audio := 0.0
var load_audio := 0.0
var throttle_audio := 0.0
var vibration_audio := 0.0
var combustion_audio := 0.0
var exterior_audio := 0.0
var noise_slow := 0.0
var noise_mid := 0.0
var exhaust_lp := 0.0
var exhaust_dc := 0.0
var intake_lp := 0.0
var mechanical_lp := 0.0
var cabin_lp := 0.0
var muted_lp := 0.0
var starter_remaining := 0.0
var stall_remaining := 0.0
var prior_running := false
var initialized := false
var total_frames := 0
var starter_click := 0.0
const LOOP_RPM := [880.0,1530.0,2440.0,3720.0,4320.0]
const LOOP_NAMES := ["idle_880","low_1530","mid_2440","upper_3720","high_4320"]
var loops: Array[PackedFloat32Array]=[]
var cursors: Array[float]=[0.0,0.0,0.0,0.0,0.0]
var samples_ready:=false
var sample_load_attempted:=false
var gain_audio:=0.0
var lowpass_audio:=0.0
var lower_audio:=0.0
var active_layers:=[0,0]
var layer_blend:=0.0


func setup(vehicle: Node3D) -> void:
	car=vehicle
	name="VehicleEngineAudio"
	rng.seed=11182
	_load_loops() # decode once before opening audio ring
	var generator:=AudioStreamGenerator.new()
	generator.mix_rate=SAMPLE_RATE
	generator.buffer_length=BUFFER_SECONDS
	player=AudioStreamPlayer3D.new()
	player.name="EngineSFX"
	player.stream=generator
	player.position=Vector3(0,0.22,-1.25)
	player.unit_size=4.5
	player.max_distance=38.0
	player.volume_db=-12.0
	player.bus="DriveLabEngine" if AudioServer.get_bus_index("DriveLabEngine")>=0 else "Master"
	player.doppler_tracking=AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED
	add_child(player)
	player.play()
	playback=player.get_stream_playback() as AudioStreamGeneratorPlayback
	update(0.0) # prime the ring immediately with current state

func status() -> Dictionary:
	return {"playing":is_instance_valid(player) and player.playing,"rpm":rpm_audio,
		"load":load_audio,"throttle":throttle_audio,"vibration":vibration_audio,
		"combustion":combustion_audio,"exterior":exterior_audio,"frames":total_frames,
		"starter":starter_remaining,"stall":stall_remaining,
		"audio_skips":playback.get_skips() if playback!=null else 0,
		"bus":player.bus if is_instance_valid(player) else "",
		"recorded":samples_ready,"sample_count":loops.size(),"layer_blend":layer_blend,
		"active_layers":active_layers.duplicate(),"gain":gain_audio}

func update(_dt: float) -> void:
	if not is_instance_valid(car) or not is_instance_valid(player): return
	if playback==null:
		if not player.playing: player.play()
		playback=player.get_stream_playback() as AudioStreamGeneratorPlayback
	if playback==null: return
	var count:=mini(playback.get_frames_available(),4096)
	if count<=0: return
	var state := {
		"rpm":car.get("rpm"),"running":car.get("running"),"stalled":car.get("stalled"),
		"load":car.get("engine_load"),"throttle":car.get("effective_throttle"),
		"vibration":car.get("engine_vibration"),"fuel_cut":car.get("fuel_cut"),
		"exterior":car.get("camera_external")
	}
	playback.push_buffer(render_frames(count,state))

## Public deterministic acoustic renderer, usable without an audio device.
func _render_procedural(count: int,state: Dictionary) -> PackedVector2Array:
	var out:=PackedVector2Array()
	out.resize(count)
	if not initialized:
		rng.seed=11182
		initialized=true
	var running:=bool(state.get("running",false))
	var revs:=clampf(float(state.get("rpm",0.0)),0.0,7500.0)
	var load_target:=clampf(float(state.get("load",0.0)),0.0,1.0)
	var throttle_target:=clampf(float(state.get("throttle",0.0)),0.0,1.0)
	var vibration_target:=clampf(float(state.get("vibration",0.0)),0.0,1.0)
	var exterior_target:=1.0 if bool(state.get("exterior",false)) else 0.0
	var fuel_cut:=bool(state.get("fuel_cut",false))
	if running and not prior_running:
		starter_remaining=0.18
		starter_click=1.0
	elif not running and prior_running:
		stall_remaining=0.23 if bool(state.get("stalled",false)) else 0.12
		starter_remaining=0.0
	prior_running=running
	var dt:=1.0/SAMPLE_RATE
	for i in range(count):
		var target_rpm:=revs if running else 0.0
		if starter_remaining>0.0:
			target_rpm=lerpf(210.0,maxf(780.0,revs),1.0-starter_remaining/0.18)
		elif not running and stall_remaining>0.0:
			target_rpm=minf(rpm_audio,700.0*stall_remaining/0.23)
		rpm_audio=lerpf(rpm_audio,target_rpm,0.00125)
		load_audio=lerpf(load_audio,load_target,0.0011)
		throttle_audio=lerpf(throttle_audio,throttle_target,0.0016)
		vibration_audio=lerpf(vibration_audio,vibration_target,0.001)
		exterior_audio=lerpf(exterior_audio,exterior_target,0.0015)
		var burn_target:=1.0 if running and not fuel_cut else (0.055 if running else 0.0)
		if starter_remaining>0.0: burn_target*=clampf(1.0-starter_remaining/0.12,0.0,1.0)
		combustion_audio=lerpf(combustion_audio,burn_target,0.0025)
		var rev_norm:=clampf(rpm_audio/6500.0,0.0,1.16)
		# Four-stroke inline-four: 2 firing events/crank revolution. Continuous phase
		# avoids discontinuity when pitch or load changes. Cylinders vary slightly.
		var old_phase:=pulse_phase
		pulse_phase=fposmod(pulse_phase+maxf(0.0,rpm_audio)/30.0*dt,1.0)
		if pulse_phase<old_phase:
			cylinder=(cylinder+1)%4
			cylinder_gain=(0.97+0.035*float(cylinder))*rng.randf_range(0.94,1.06)
		var white:=rng.randf_range(-1.0,1.0)
		noise_slow=lerpf(noise_slow,white,0.026)
		noise_mid=lerpf(noise_mid,white,0.17)
		# Fast-rising pressure wave, longer decay and secondary reflected muffler lobe.
		var t:=pulse_phase
		var attack:=minf(t*37.0,1.0)
		var decay:=exp(-t*(6.3-2.0*rev_norm))
		var echo:=maxf(0.0,1.0-absf(t-0.31)*8.5)*0.20
		var pulse:float=(attack*decay-echo)*cylinder_gain
		var pressure:=0.22+0.60*throttle_audio+0.34*load_audio
		var lug:=vibration_audio*clampf((1250.0-rpm_audio)/650.0,0.0,1.0)
		var irregular:=1.0+lug*(0.5*noise_slow+0.14*(1.0 if cylinder%2==0 else -1.0))
		var exhaust_in:float=(pulse*0.88+noise_mid*(0.12+0.15*rev_norm)*attack*decay)*combustion_audio*pressure*irregular
		exhaust_lp=lerpf(exhaust_lp,exhaust_in,0.115+0.10*rev_norm)
		exhaust_dc=lerpf(exhaust_dc,exhaust_lp,0.004)
		var exhaust:=exhaust_lp-exhaust_dc
		# Intake rushing air, stronger on open throttle; independent of exhaust.
		var aspirate:float=(white-noise_slow)*(0.18+0.62*attack*decay)*(0.15+0.85*throttle_audio)*rev_norm
		intake_lp=lerpf(intake_lp,aspirate,0.16+0.2*rev_norm)
		var spin:=clampf(rpm_audio/400.0,0.0,1.0)
		# Valvetrain/tappet chatter: short broadband ticks. Mechanical layer
		# persists while the wheels drive the engine during fuel cut.
		var tick:=maxf(0.0,1.0-absf(t-0.08)*24.0)-0.58*maxf(0.0,1.0-absf(t-0.43)*27.0)
		var mechanical_in:float=(tick*(0.08+0.08*rev_norm)+white*(0.024+0.065*rev_norm)+noise_mid*lug*0.18)*spin
		mechanical_lp=lerpf(mechanical_lp,mechanical_in,0.30)
		var starter:=0.0
		if starter_remaining>0.0:
			starter=spin*(0.08*(white-noise_mid)+tick*0.14)*(starter_remaining/0.18)
		starter+=starter_click*(white*0.055+noise_mid*0.15)
		starter_click*=0.997
		var stall:=noise_slow*0.20*clampf(stall_remaining/0.23,0.0,1.0)
		starter_remaining=maxf(0.0,starter_remaining-dt)
		stall_remaining=maxf(0.0,stall_remaining-dt)
		var raw:=exhaust*(1.3+0.25*exterior_audio)+intake_lp*(0.25+0.38*exterior_audio)*combustion_audio+mechanical_lp*(0.85+0.45*exterior_audio)+starter+stall
		# Cabin insulation attenuates upper frequency bands but engine-mount rumble
		# and clutch bite/lug vibration remain audible from the driver's seat.
		cabin_lp=lerpf(cabin_lp,raw,0.105)
		muted_lp=lerpf(muted_lp,raw,0.026)
		var interior:float=0.60*cabin_lp+0.45*muted_lp+0.23*raw+noise_slow*lug*0.12
		var engine_sample:=lerpf(interior,raw*1.12,exterior_audio)
		var result:=tanh(engine_sample*1.45)
		out[i]=Vector2(result,result)
	total_frames+=count
	return out

func _load_loops() -> void:
	if sample_load_attempted: return
	sample_load_attempted=true
	for n in LOOP_NAMES:
		var path:="res://assets/audio/engine/"+str(n)+".wav"
		if not ResourceLoader.exists(path):
			push_warning("Engine loop missing; using procedural fallback: "+path)
			loops.clear()
			return
		var wave:=load(path) as AudioStreamWAV
		if wave==null or wave.stereo or wave.mix_rate!=int(SAMPLE_RATE) or wave.format!=AudioStreamWAV.FORMAT_16_BITS:
			push_warning("Engine loop must be 24kHz mono PCM16: "+path)
			loops.clear()
			return
		var data:=wave.data
		var pcm:=PackedFloat32Array()
		pcm.resize(data.size()/2)
		for j in pcm.size(): pcm[j]=data.decode_s16(j*2)/32768.0
		loops.append(pcm)
	samples_ready=loops.size()==LOOP_NAMES.size()

func _loop_sample(index:int) -> float:
	var pcm:=loops[index]
	var read_index:=int(cursors[index])
	return lerpf(pcm[read_index],pcm[(read_index+1)%pcm.size()],cursors[index]-float(read_index))

func render_frames(count:int,state:Dictionary)->PackedVector2Array:
	_load_loops()
	if not samples_ready: return _render_procedural(count,state)
	var out:=PackedVector2Array()
	out.resize(count)
	if not initialized:
		rng.seed=11182
		initialized=true
	var running:=bool(state.get("running",false))
	var revs:=clampf(float(state.get("rpm",0.0)),0.0,7500.0)
	var load_target:=clampf(float(state.get("load",0.0)),0.0,1.0)
	var throttle_target:=clampf(float(state.get("throttle",0.0)),0.0,1.0)
	var vibration_target:=clampf(float(state.get("vibration",0.0)),0.0,1.0)
	var exterior_target:=1.0 if bool(state.get("exterior",false)) else 0.0
	var fuel_cut:=bool(state.get("fuel_cut",false))
	if running and not prior_running:
		starter_remaining=0.22
		starter_click=1.0
	elif not running and prior_running:
		stall_remaining=0.23 if bool(state.get("stalled",false)) else 0.12
		starter_remaining=0.0
	prior_running=running
	var dt:=1.0/SAMPLE_RATE
	for i in range(count):
		var target_rpm:=revs if running else 0.0
		if starter_remaining>0.0:
			target_rpm=lerpf(210.0,maxf(780.0,revs),1.0-starter_remaining/0.22)
		elif not running and stall_remaining>0.0:
			target_rpm=minf(rpm_audio,700.0*stall_remaining/0.23)
		rpm_audio=lerpf(rpm_audio,target_rpm,0.0015)
		load_audio=lerpf(load_audio,load_target,0.001)
		throttle_audio=lerpf(throttle_audio,throttle_target,0.0014)
		vibration_audio=lerpf(vibration_audio,vibration_target,0.001)
		exterior_audio=lerpf(exterior_audio,exterior_target,0.0015)
		var burn_target:=1.0 if running and not fuel_cut else (0.18 if running else 0.0)
		if starter_remaining>0.0: burn_target*=clampf(1.0-starter_remaining/0.14,0.0,1.0)
		combustion_audio=lerpf(combustion_audio,burn_target,0.0025)
		# Adjacent recordings all pitch-shift to measured firing RPM; no high-rpm
		# squeal from stretching a low idle loop (maximum high ratio near 1.5).
		var lower:=0
		for j in range(LOOP_RPM.size()-1):
			if rpm_audio>=float(LOOP_RPM[j+1]): lower=j+1
		var upper:=mini(lower+1,LOOP_RPM.size()-1)
		var blend:=0.0
		if upper!=lower:
			blend=smoothstep(float(LOOP_RPM[lower]),float(LOOP_RPM[upper]),rpm_audio)
		active_layers[0]=lower
		active_layers[1]=upper
		layer_blend=blend
		var recorded:=_loop_sample(lower)*sqrt(1.0-blend)
		if upper!=lower: recorded+=_loop_sample(upper)*sqrt(blend)
		for j in loops.size():
			# Advance every layer continuously, including inaudible ones.
			cursors[j]=fposmod(cursors[j]+maxf(0.10,rpm_audio/float(LOOP_RPM[j])),float(loops[j].size()))
		var white:=rng.randf_range(-1.0,1.0)
		noise_slow=lerpf(noise_slow,white,0.018)
		noise_mid=lerpf(noise_mid,white,0.12)
		var lug:=vibration_audio*clampf((1250.0-rpm_audio)/650.0,0.0,1.0)
		var load_gain:=0.33+0.37*throttle_audio+0.24*load_audio
		var target_gain:float=(load_gain*(0.20+0.80*combustion_audio)) if running else 0.0
		if starter_remaining>0.0: target_gain*=clampf(1.0-starter_remaining/0.18,0.0,1.0)
		gain_audio=lerpf(gain_audio,target_gain,0.002)
		var starter:=0.0
		if starter_remaining>0.0:
			starter=(noise_mid*0.15+(white-noise_mid)*0.035)*(starter_remaining/0.22)
		starter+=starter_click*noise_mid*0.13
		starter_click*=0.997
		var stall:=noise_slow*0.14*clampf(stall_remaining/0.23,0.0,1.0)
		starter_remaining=maxf(0.0,starter_remaining-dt)
		stall_remaining=maxf(0.0,stall_remaining-dt)
		# Original recording is the audible engine. A quiet irregular mount rumble
		# reinforces clutch bite; no added pitched oscillator.
		var raw:=recorded*gain_audio*(1.0+noise_slow*lug*0.40)+noise_slow*lug*0.075+starter+stall
		lowpass_audio=lerpf(lowpass_audio,raw,0.14)
		lower_audio=lerpf(lower_audio,raw,0.035)
		var interior:float=0.76*lowpass_audio+0.27*lower_audio+0.18*raw
		var mix:=lerpf(interior,raw*1.17,exterior_audio)
		var result:=tanh(mix*1.15)
		out[i]=Vector2(result,result)
	total_frames+=count
	return out
