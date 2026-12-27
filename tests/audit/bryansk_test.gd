extends SceneTree
const Map=preload("res://scripts/bryansk_map.gd")
func _initialize()->void:
	call_deferred("test")
func test()->void:
	var m:=Map.new()
	root.add_child(m)
	m.position=Vector3(0,0,5000)
	if not m.build():quit(2);return
	m.set_active(true)
	var s:=m.spawn_transform()
	var r:=m.sample_road(s.origin,-s.basis.z)
	var ok:bool=not r.get("offroad",true) and r.get("direction_legal",false) and r.get("right_side",false)
	var signal_ok:=false
	for e:Dictionary in m.events:
		if e.kind!="traffic_signals":continue
		var d:=Vector3(e.heading.x,0,e.heading.y)
		var n:=Vector3(-d.z,0,d.x)
		var stop:=Vector3(e.stop.x,0,e.stop.y)+n*float(e.width)*0.25
		var before:=m.sample_road(m.to_global(stop-d*3),d)
		var after:=m.sample_road(m.to_global(stop+d*2),d)
		if before.get("stop_line_id","")==e.stop_id and after.get("stop_line_id","")==e.stop_id:
			signal_ok=float(before.stop_line_signed_distance)>2.7 and float(after.stop_line_signed_distance)<-1.7
			if signal_ok:break
	var ped_ok:=false
	for ped:Dictionary in m.pedestrians:
		var d:=Vector3(ped.road_heading.x,0,ped.road_heading.y)
		var n:=Vector3(-d.z,0,d.x)
		var c:=Vector3(ped.center.x,0,ped.center.y)
		ped.crossing=true;ped.progress=0.5;ped.node.position=c
		var sample:=m.sample_road(m.to_global(c-d*10+n*float(ped.width)*0.25),d)
		ped_ok=sample.get("pedestrian_conflict",false) and float(sample.get("crossing_signed_distance",INF))>9.5
		ped.crossing=false
		if ped_ok:break
	var npc_ok:=m.traffic.size()>0
	print("BRYANSK roads=",m.dataset.roads.size()," buildings=",m.dataset.buildings.size()," segments=",m.segments.size()," events=",m.events.size()," npc=",m.traffic.size()," targets=",m.exam_targets().size()," peds=",m.pedestrians.size()," spawn=",s.origin," spawn_ok=",ok," signed_stop=",signal_ok," ped_conflict=",ped_ok," npc=",npc_ok)
	await physics_frame
	quit(0 if ok and signal_ok and ped_ok and npc_ok else 3)

