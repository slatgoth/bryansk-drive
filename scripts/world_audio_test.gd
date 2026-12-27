extends SceneTree
# Isolated world audio test. Does not launch gameplay or modify production state.
const W=preload("res://scripts/world_audio.gd")
class FakeCar extends Node3D:
	var surface_mode:="dry"
	var camera_external:=true
class FakeTraffic extends Node3D:
	var current_speed:=5.0
class FakeCity extends Node3D:
	var active:=true
	var elapsed:=1.0
	var traffic:Array[Dictionary]=[]
class FakeScene extends Node3D:
	var car:FakeCar
	var npc_paths:Array=[]
	var city_active:=false
	var night_mode:=false
	var city:FakeCity
var fails:=0
func _initialize()->void:_run.call_deferred()
func check(ok:bool,label:String)->void:
	print(("PASS " if ok else "FAIL ")+label)
	if not ok:fails+=1
func _run()->void:
	var s:=FakeScene.new()
	root.add_child(s)
	s.car=FakeCar.new()
	s.add_child(s.car)
	for i in range(10):
		var npc:=FakeTraffic.new()
		s.add_child(npc)
		npc.position=Vector3(3+i*5,0,0)
		s.npc_paths.append(npc)
	s.npc_paths[0].visible=false
	var a:=W.new()
	s.add_child(a)
	a.setup(s)
	var c:=a.candidates(s)
	check(c.size()==6 and c[0].distance==8.0 and c[-1].distance==33.0,"Closest six visible traffic bounded by radius")
	s.city=FakeCity.new();s.add_child(s.city)
	var t:=FakeTraffic.new();s.city.add_child(t);t.position=Vector3(5,0,0)
	s.city.traffic.append({"node":t,"speed":7.0,"delay":0.0})
	var d:=FakeTraffic.new();s.city.add_child(d);d.position=Vector3(2,0,0)
	s.city.traffic.append({"node":d,"speed":0.0,"delay":9.0})
	s.city_active=true
	c=a.candidates(s)
	check(c.size()==1 and c[0].speed==7.0,"City zone only and scheduled delayed traffic excluded")
	s.city.elapsed=10.0
	check(a.candidates(s).size()==2,"Delayed scheduled vehicle becomes audible")
	var idle:=W.target_levels(0,false,false)
	var fast:=W.target_levels(12,false,false)
	var wet:=W.target_levels(12,true,false)
	var night:=W.target_levels(12,false,true)
	check(idle.tire_db==-80 and fast.engine_db>idle.engine_db and fast.pitch>idle.pitch,"Speed raises engine/tire and stops tire sound at rest")
	check(wet.tire_db>fast.tire_db and night.engine_db<fast.engine_db,"Wet adds spray texture level, night softer")
	if DisplayServer.get_name()=="headless":
		check(not a.status().enabled and a.status().streams==0,"Headless allocates no voice/audio buffers")
	else:
		await create_timer(.2).timeout
		for i in range(12):a.update(0.1);await process_frame
		check(a.status().enabled and a.status().active==2 and a.status().streams==6,"Actual audio bus pool plays two city actors")
		check(a.status().recordings_ready,"Verified actual stereo ambience assets loaded")
		s.car.surface_mode="wet"
		a.update(.2)
		check(a.status().wet and a.slots[0].tire.stream==a.streams.wet,"Wet state switches tire stream")
		s.city_active=false
		a.update(.2)
		check(a.status().active==6 and not a.status().city,"Zone switch detaches all city voices")
		s.night_mode=true
		var b:float=a.status().ambient_db
		a.update(.5)
		check(float(a.status().ambient_db)<b,"Night ambience fades down")
		check(a.status().max_distance<48,"Active voices remain spatially bounded")
		s.night_mode=false
		a.update(1.0)
		var gain:float=a.slots[0].gain
		s.car.camera_external=false
		a.update(1.0)
		check(absf(float(a.slots[0].gain)-gain+6.0)<0.1,"Cabin attenuates nearby traffic by 6dB")
		for name in a.streams:
			var wav:AudioStreamWAV=a.streams[name]
			check(wav.data.size()>1000 and wav.mix_rate==22050 and (wav.stereo if name in ["air","field"] and a.status().recordings_ready else not wav.stereo),"Signed PCM stream "+name)
	print("WORLD AUDIO QA failures=",fails)
	quit(1 if fails else 0)
