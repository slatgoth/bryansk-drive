extends SceneTree

const Synth=preload("res://scripts/vehicle_engine_audio.gd")
var failures:=0
func check(ok:bool,label:String)->void:
	print(("PASS " if ok else "FAIL ")+label)
	if not ok: failures+=1

func rms(samples:PackedVector2Array,from:=0)->float:
	var sum:=0.0
	for i in range(from,samples.size()): sum+=samples[i].x*samples[i].x
	return sqrt(sum/maxi(samples.size()-from,1))

func peak(samples:PackedVector2Array)->float:
	var p:=0.0
	for x in samples: p=maxf(p,absf(x.x))
	return p

func period_corr(samples:PackedVector2Array,period:int)->float:
	var product:=0.0
	var energy:=0.0
	for i in range(12000,samples.size()-period):
		product+=samples[i].x*samples[i+period].x
		energy+=samples[i].x*samples[i].x
	return product/maxf(energy,0.000001)

func append_wave(target:PackedByteArray,samples:PackedVector2Array)->PackedByteArray:
	var start:=target.size()
	target.resize(start+samples.size()*2)
	for i in samples.size(): target.encode_s16(start+2*i,roundi(clampf(samples[i].x,-1.0,1.0)*32767.0))
	return target

func _initialize()->void:
	var s:=Synth.new()
	var off:=s.render_frames(24000,{})
	check(rms(off)<0.0001,"off silence")
	check(s.samples_ready and s.loops.size()==5,"five recording resources loaded; no procedural fallback")
	var idle:=s.render_frames(24000,{"running":true,"rpm":850.0})
	check(rms(idle,12000)>0.005,"idle audible")
	check(absf(s.rpm_audio-850.0)<1.0,"idle RPM readback")
	# Firing interval 24000/(850/30)=847.06 samples.
	check(period_corr(idle,847)>0.55,"idle two pulses per revolution")
	var load:=s.render_frames(24000,{"running":true,"rpm":2600.0,"load":0.8,"throttle":0.75})
	check(rms(load,12000)>rms(idle,12000)*1.5,"load and RPM change level")
	check(period_corr(load,277)>0.55,"2600 RPM firing period")
	var overrun:=s.render_frames(24000,{"running":true,"rpm":2600.0,"fuel_cut":true,"load":0.5})
	check(rms(overrun,12000)<rms(load,12000)*0.45 and rms(overrun,12000)>0.003,"fuel cut mechanical layer remains")
	var outdoor:=s.render_frames(24000,{"running":true,"rpm":2600.0,"load":0.8,"throttle":0.75,"exterior":true})
	check(rms(outdoor,12000)>rms(load,12000),"outside less insulated")
	var bite:=s.render_frames(24000,{"running":true,"rpm":650.0,"load":0.7,"throttle":0.1,"vibration":0.9})
	check(s.vibration_audio>0.85 and rms(bite,12000)>0.006,"clutch lugging audible")
	var stall:=s.render_frames(24000,{"stalled":true,"running":false})
	check(rms(stall,12000)<0.0001,"stalled engine decays to silence")
	var restart:=s.render_frames(24000,{"running":true,"rpm":850.0})
	check(rms(restart,12000)>0.005,"restart audio recovers")
	var higher:=s.render_frames(24000,{"running":true,"rpm":4300.0,"throttle":0.85,"load":0.85})
	check(s.active_layers[0]==3 and s.active_layers[1]==4 and s.layer_blend>0.95,"high RPM uses real high layer")
	check(rms(higher,12000)>0.20,"upper RPM layer audible")
	var all_peak:=maxf(maxf(peak(outdoor),peak(load)),maxf(peak(bite),peak(higher)))
	check(all_peak<0.98,"no clipping")
	print("RMS idle %.4f loaded %.4f cutoff %.4f outside %.4f peak %.4f"%[rms(idle,12000),rms(load,12000),rms(overrun,12000),rms(outdoor,12000),all_peak])
	var data:=PackedByteArray()
	for sample in [idle,load,overrun,outdoor,bite,stall,restart,higher]: data=append_wave(data,sample)
	var wav:=AudioStreamWAV.new()
	wav.format=AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate=24000
	wav.data=data
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://tests/audio"))
	wav.save_to_wav("res://tests/audio/engine_preview.wav")
	s.free()
	quit(failures)
