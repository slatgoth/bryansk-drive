extends SceneTree
# Independent map clearance QA; waits for a real physics world, no source modification.
const Course=preload("res://scripts/pad_course.gd")
var failures:int=0
var tested:int=0
var hits:Array=[]
var dynamic_actors:Array[RID]=[]

func _initialize()->void:_run.call_deferred()

func check(ok:bool,label:String)->void:
	print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1

func terrain(x:float,z:float)->float:
	if absf(x+19.0)>2.0:return 0.0
	if z<=-10 and z>=-22:return (-10-z)*0.12
	if z< -22 and z>=-28:return 1.44
	if z< -28 and z>=-40:return (z+40)*0.12
	return 0.0

func _run()->void:
	var scene=load("res://main.tscn").instantiate()
	root.add_child(scene)
	await create_timer(0.7).timeout
	var car:Node3D=scene.car
	var state:PhysicsDirectSpaceState3D=scene.get_world_3d().direct_space_state
	for actor in scene.find_children("*","CharacterBody3D",true,false):
		dynamic_actors.append(actor.get_rid())
	var excludes:Array[RID]=[car.get_rid()]
	excludes.append_array(dynamic_actors)
	var body:=BoxShape3D.new()
	body.size=Vector3(1.7,0.65,4.268)
	var query:=PhysicsShapeQueryParameters3D.new()
	query.shape=body
	query.exclude=excludes
	query.collide_with_bodies=true
	query.collide_with_areas=false
	var paths:Array=Course.ROUTES.duplicate(true)
	# Include the stationary parking poses and initial forward exit corridors.
	paths[2].push_front([18.75,-9.5])
	paths[3].push_front([25.25,14.0])
	for k in range(paths.size()):
		var path:Array=paths[k]
		for i in range(path.size()-1):
			var a:=Vector2(path[i][0],path[i][1])
			var b:=Vector2(path[i+1][0],path[i+1][1])
			var direction:Vector2=(b-a).normalized()
			if direction.length_squared()<0.01:continue
			var heading:float=atan2(-direction.x,-direction.y)
			var n:=maxi(1,ceili(a.distance_to(b)/0.4))
			for j in range(n+1):
				var p:Vector2=a.lerp(b,float(j)/float(n))
				var y:=terrain(p.x,p.y)
				var surface_query:=PhysicsRayQueryParameters3D.create(Vector3(p.x,4,p.y),Vector3(p.x,-2,p.y),4294967295,excludes)
				var surface:Dictionary=state.intersect_ray(surface_query)
				tested+=1
				if surface.is_empty() or absf(float(surface.position.y)-y)>0.25:
					hits.append({"kind":"wrong surface","leg":k,"p":p,"y":y,"hit":surface.get("position",Vector3.INF)})
					continue
				query.transform=Transform3D(Basis(Vector3.UP,heading),Vector3(p.x,y+0.82,p.y))
				for hit in state.intersect_shape(query,4):
					hits.append({"kind":"body collision","leg":k,"p":p,"collider":str(hit.collider),"position":hit.collider.global_position})
	# Junction chords are generous; a real car must round junctions rather than pivot in place.
	# This test proves proposed centerlines are free of raised collision volumes, not a dynamic drive.
	check(tested>300,"Dense clearance samples across every course approach (%d)"%tested)
	check(hits.is_empty(),"No physically raised obstacles on nominal course path; hits="+str(hits.size()))
	for hit in hits.slice(0,20):print("OBSTACLE ",hit)
	check(absf(Course.TURN_BOUNDS.size.y-6.5)<0.001,"6.5 m maneuver road")
	check(Course.BAY_BOUNDS.size.is_equal_approx(Vector2(2.5,5)),"90-degree parking dimensions")
	check(Course.PARALLEL_BOUNDS.size.is_equal_approx(Vector2(2.5,7.5)),"Parallel parking dimensions")
	check(absf(terrain(-19,-22)-terrain(-19,-10)-1.44)<0.001,"12 percent ramp geometry")
	print("COURSE GEOMETRY QA tested=",tested," failures=",failures," excluded dynamic actors=",dynamic_actors.size())
	quit(1 if failures>0 else 0)


