extends SceneTree
const G=preload("res://scripts/world_geometry.gd")
const City=preload("res://scripts/bryansk_map.gd")
var failed:=false
func _initialize()->void:_run.call_deferred()
func check(ok:bool,label:String)->void:
	print(("PASS " if ok else "FAIL ")+label)
	if not ok:failed=true
func _run()->void:
	var crown:=G.canopy()
	var body:=G.sedan_body()
	var glass:=G.sedan_glass()
	var cyl:=G.cylinder(24)
	print("WORLD MESH crown faces=",crown.get_faces().size()/3," bounds=",crown.get_aabb()," sedan faces=",body.get_faces().size()/3," bounds=",body.get_aabb()," glass faces=",glass.get_faces().size()/3," cylinder faces=",cyl.get_faces().size()/3)
	var alt:=G.canopy(1)
	check(crown.get_faces().size()/3==3120 and crown.get_aabb().size.x<1.01 and alt.get_aabb().size.x<1.01 and crown!=alt,"Two leaf-cluster crown variants fit original nominal diameter")
	check(crown.surface_get_arrays(0)[Mesh.ARRAY_COLOR].size()>1000,"Vertex foliage shade data present")
	check(body.get_faces().size()/3>=300 and absf(body.get_aabb().size.x-1.72)<.002,"Detailed sedan keeps nominal body width")
	check(glass.get_faces().size()/3==10 and cyl.get_faces().size()/3>=144,"Valid glass and rounded poles")
	var city:=City.new()
	root.add_child(city)
	check(city.build(),"Actual Bryansk scene builds")
	var count:Dictionary={}
	for n in city.find_children("*","MultiMeshInstance3D",true,false):
		var key:String=str(n.get_meta("world_fixture_kind",""))
		if key.begins_with("SyntheticTreeCrown"):key="crowns"
		elif key.begins_with("SyntheticTreeBranches"):key="branches"
		elif key.begins_with("SyntheticTreeTrunks"):key="trunks"
		elif key.begins_with("SyntheticPole"):key="poles"
		elif key.begins_with("FacadeProjectedSills"):key="sills"
		elif key.begins_with("FacadeRoofCornices"):key="cornices"
		else:continue
		count[key]=int(count.get(key,0))+n.multimesh.instance_count
	print("WORLD GEOMETRY instances=",count," npc=",city.traffic.size())
	check(city.roadside_tree_count==600 and city.street_fixture_count==160,"Original tree and street lamp positions/counts retained")
	check(city.traffic.size()>0 and city.traffic[0].node.find_children("*","MeshInstance3D",true,false).size()>=15,"Actual NPC detailed visual built")
	check(city.traffic[0].body.get_child(0).shape.size.is_equal_approx(Vector3(1.72,1.45,4.0)),"NPC collision volume unchanged")
	quit(1 if failed else 0)
