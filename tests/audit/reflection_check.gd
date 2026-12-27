extends SceneTree
const SceneReflections=preload("res://scripts/scene_reflections.gd")
func _initialize()->void:call_deferred("test")
func test()->void:
	var env:=Environment.new();var manager:=SceneReflections.new();root.add_child(manager)
	var supports:=RenderingServer.get_current_rendering_method()=="forward_plus"
	manager.configure(env,"balanced");await process_frame;await process_frame
	var a:Dictionary=manager.status();var ok:bool=bool(a.ssr)==supports and int(a.steps)==48 and int(a.probe_count)==(2 if supports else 0)
	var count:int=int(a.probe_builds)
	manager.configure(env,"balanced");manager.set_zone(false);await process_frame
	ok=ok and int(manager.status().probe_builds)==count
	for p:ReflectionProbe in manager.probes:ok=ok and p.update_mode==ReflectionProbe.UPDATE_ONCE and p.cull_mask==1 and p.reflection_mask==13 and p.size.x<=64.0
	manager.set_zone(true,Vector3(0,0,5000));await process_frame;await process_frame
	var b:Dictionary=manager.status();ok=ok and b.zone=="city" and int(b.probe_count)==(2 if supports else 0)
	for p:ReflectionProbe in manager.probes:ok=ok and p.global_position.z>5000.0
	manager.set_night(true);await process_frame;await process_frame
	var c:Dictionary=manager.status();ok=ok and bool(c.night) and int(c.probe_count)==0 and bool(c.sky_fallback)
	manager.set_night(false);manager.set_quality("fast");await process_frame;await process_frame
	var d:Dictionary=manager.status();ok=ok and int(d.steps)==24 and int(d.probe_count)==0
	manager.set_quality("high");await process_frame;await process_frame
	var e:Dictionary=manager.status();ok=ok and int(e.steps)==64 and int(e.probe_count)==(2 if supports else 0)
	manager.set_quality("off");await process_frame;await process_frame
	var f:Dictionary=manager.status();ok=ok and not bool(f.ssr) and int(f.probe_count)==0
	print("REFLECTIONS balanced=",a," city=",b," night=",c," fast=",d," high=",e," off=",f)
	print("REFLECTIONS_CHECK pass=",ok)
	quit(0 if ok else 1)
