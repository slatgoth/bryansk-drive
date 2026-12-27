extends Node
## Export-callable integration check: drives real input/physics and captures the game bus.
const Mix=preload("res://scripts/audio_mix.gd")
var rows:Array=[]
var scene:Node
var started:int=0
var capture:AudioEffectRecord
var master_index:int=-1

func wait_seconds(secs:float)->void:
	await get_tree().create_timer(secs).timeout

func sample(label:String)->void:
	var car=scene.car
	var row:Dictionary={"label":label,"time":(Time.get_ticks_msec()-started)*0.001,"rpm":car.rpm,"speed":car.speed_kmh(),"running":car.running,"surface":car.surface_mode,"outside":car.camera_external,"night":scene.night_mode,"city":scene.city_active}
	for pair in [["engine",car.engine_audio],["cabin",car.cabin_audio],["road",car.road_audio],["world",scene.world_audio]]:
		if pair[1]!=null and pair[1].has_method("status"):row[pair[0]]=pair[1].status()
	rows.append(row)
	print("AUDIO STAGE ",label," rpm=",car.rpm," kmh=",car.speed_kmh())

func run(s:Node)->void:
	scene=s
	var status:=Mix.status()
	var ok:bool=status.buses==4 and status.limiter
	var saved:float=Mix.volume
	var muted:bool=Mix.muted
	Mix.set_volume(0.45,false)
	ok=ok and is_equal_approx(Mix.volume,0.45)
	Mix.toggle_mute(false)
	ok=ok and Mix.muted
	Mix.set_volume(saved,false)
	if muted:Mix.toggle_mute(false)
	if DisplayServer.get_name()=="headless":
		print("AUDIO REGRESSION buses=",status.buses," limiter=",status.limiter," control=",ok," headless=true")
		get_tree().quit(0 if ok else 1)
		return
	var car=scene.car
	ok=ok and car.engine_audio!=null and car.cabin_audio!=null and car.road_audio!=null and scene.world_audio!=null
	if not ok:
		push_error("Audio modules not initialized")
		get_tree().quit(1)
		return
	Mix.set_volume(0.85,false)
	master_index=AudioServer.get_bus_index(Mix.MASTER)
	capture=AudioEffectRecord.new()
	capture.format=AudioStreamWAV.FORMAT_16_BITS
	AudioServer.add_bus_effect(master_index,capture)
	# Avoid affecting user settings: all volume mutations here are temporary.
	scene._start_pad(0,false)
	car.control_override=true
	car.brake_cmd=1.0
	car.handbrake=true
	car.clutch_cmd=1.0
	car.throttle_cmd=0.0
	car.set_external_camera(false,false)
	await wait_seconds(1.0)
	capture.set_recording_active(true)
	started=Time.get_ticks_msec()
	await wait_seconds(0.7)
	sample("engine-off")
	car.start_engine()
	await wait_seconds(1.5)
	sample("idle")
	car.throttle_cmd=0.60
	await wait_seconds(1.5)
	sample("rev")
	car.throttle_cmd=0.0
	await wait_seconds(0.9)
	car.belt=true
	car.select_signal(-1)
	car.light_mode=2
	car.wiper_mode=2
	car.cabin_audio.horn()
	await wait_seconds(1.8)
	sample("cabin-cues")
	car.indicator=0
	car.wiper_mode=0
	car.gear=1
	car.omega=1500.0*TAU/60.0
	car.throttle_cmd=0.80
	car.clutch_cmd=0.47
	car.handbrake=false
	car.brake_cmd=0.0
	await wait_seconds(0.65)
	car.clutch_cmd=0.0
	car.throttle_cmd=0.65
	await wait_seconds(2.0)
	sample("dry-loaded")
	car.set_external_camera(true,false)
	await wait_seconds(1.4)
	sample("dry-exterior")
	car.set_surface_mode("wet")
	preload("res://scripts/world_materials.gd").set_surface_appearance("wet")
	await wait_seconds(1.4)
	sample("wet-exterior")
	car.throttle_cmd=0.0
	car.brake_cmd=1.0
	car.clutch_cmd=1.0
	await wait_seconds(1.2)
	sample("brake")
	scene._enter_city(false)
	car.control_override=true
	car.brake_cmd=1.0
	car.handbrake=true
	car.clutch_cmd=1.0
	car.set_external_camera(false,false)
	await wait_seconds(2.0)
	sample("city-day")
	scene.set_night(true)
	await wait_seconds(1.4)
	sample("city-night")
	capture.set_recording_active(false)
	var recording:=capture.get_recording()
	var output:String=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--audio-output="):output=arg.trim_prefix("--audio-output=")
	var bytes:int=recording.data.size() if recording!=null else 0
	var frames_ok:bool=bytes>200000
	var started_ok:bool=bool(rows[1].running) and float(rows[1].rpm)>500.0
	var moving_ok:bool=float(rows[4].speed)>5.0 and str(rows[6].surface)=="wet"
	var buses_ok:bool=Mix.status().buses==4
	var engine_ok:bool=bool(rows[1].engine.get("recorded",false)) and int(rows[1].engine.get("sample_count",0))==5 and float(rows[2].engine.get("rpm",0))>float(rows[1].engine.get("rpm",0))+500.0
	var cabin_ok:bool=int(rows[3].cabin.get("loaded_clips",0))==18 and int(rows[3].cabin.events.get("horn",0))>0 and int(rows[3].cabin.events.get("belt_latch",0))>0 and int(rows[3].cabin.events.get("relay_tick",0))>0
	var road_ok:bool=float(rows[4].road.get("rolling",0.0))>0.0 and str(rows[6].road.get("surface",""))=="wet"
	var world_ok:bool=bool(rows[0].world.get("recordings_ready",false)) and int(rows[8].world.get("streams",0))>=6 and int(rows[8].world.get("active",0))>0 and float(rows[9].world.get("ambient_db",0.0))<float(rows[8].world.get("ambient_db",0.0))
	ok=ok and frames_ok and started_ok and moving_ok and buses_ok and engine_ok and cabin_ok and road_ok and world_ok
	if not output.is_empty() and recording!=null:
		DirAccess.make_dir_recursive_absolute(output)
		var save_ok:bool=recording.save_to_wav(output.path_join("game-mix.wav"))==OK
		ok=ok and save_ok
		var f:=FileAccess.open(output.path_join("audio-metrics.json"),FileAccess.WRITE)
		if f!=null:f.store_string(JSON.stringify({"passed":ok,"recorded_bytes":bytes,"sample_rate":recording.mix_rate,"stereo":recording.stereo,"stages":rows,"mix":Mix.status()},"  "))
	AudioServer.remove_bus_effect(master_index,AudioServer.get_bus_effect_count(master_index)-1)
	print("AUDIO REGRESSION modules=true mix_bytes=",bytes," start=",started_ok," moving=",moving_ok," buses=",buses_ok," recorded_engine=",engine_ok," cabin=",cabin_ok," road=",road_ok," world=",world_ok," passed=",ok)
	get_tree().quit(0 if ok else 1)
