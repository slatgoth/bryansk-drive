extends Node3D
const WorldMaterials=preload("res://scripts/world_materials.gd")
const ExteriorMaterials=preload("res://scripts/exterior_materials.gd")
const WorldGeometry=preload("res://scripts/world_geometry.gd")
## OSM Fokinsky street training map. Data origin: former MREO/Moskovsky area.
## Offline, approximate cross-sections/heights/marking/phase. Not official route.
const DATA_PATH="res://data/bryansk_map.json"
const CELL:=64.0
var dataset:Dictionary={}
var segments:Array[Dictionary]=[]
var grid:Dictionary={}
var junction_grid:Dictionary={}
var junction_ids:Dictionary={}
var events:Array[Dictionary]=[]
var traffic:Array[Dictionary]=[]
var pedestrians:Array[Dictionary]=[]
var built:=false
var active:=false
var elapsed:=0.0
var signal_update_clock:=0.0
var player:Node3D
var sign_meshes:Array[Dictionary]=[]
var rng:=RandomNumberGenerator.new()
var roadmat:StandardMaterial3D
var line_mat:StandardMaterial3D
var curb_mat:StandardMaterial3D
var field_mat:StandardMaterial3D
var street_pole_mat:StandardMaterial3D
var light_red:StandardMaterial3D
var light_green:StandardMaterial3D
var light_yellow:StandardMaterial3D
var light_off:StandardMaterial3D
var sign_dark:StandardMaterial3D
var road_st:SurfaceTool
var line_st:SurfaceTool
var sidewalk_st:SurfaceTool
var wall_sts:Array[SurfaceTool]=[]
var window_texture:ImageTexture
var speed_sign_cache:Dictionary={}
var signal_groups:Array[Dictionary]=[]
var building_bounds:Array[Rect2]=[]
var building_grid:Dictionary={}
var street_fixture_count:=0
var roadside_tree_count:=0
var ground_mesh:MeshInstance3D

func material(c:Color,rough:=0.9)->StandardMaterial3D:
	var m:=StandardMaterial3D.new()
	m.albedo_color=c
	m.roughness=rough
	m.cull_mode=BaseMaterial3D.CULL_DISABLED
	return m

func _pt(v:Array,y:=0.0)->Vector3:
	return Vector3(float(v[0]),y,float(v[1]))

func _xz(v:Vector3)->Vector2:
	return Vector2(v.x,v.z)

func _cell(v:Vector2)->Vector2i:
	return Vector2i(floori(v.x/CELL),floori(v.y/CELL))

func _index(bounds:Rect2,i:int,db:Dictionary)->void:
	var a:=_cell(bounds.position)
	var b:=_cell(bounds.end)
	for x:int in range(a.x,b.x+1):
		for z:int in range(a.y,b.y+1):
			var k:=Vector2i(x,z)
			if not db.has(k): db[k]=[]
			db[k].append(i)

func _st()->SurfaceTool:
	var s:=SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	return s

func _tri(st:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,n:Vector3)->void:
	for p:Vector3 in [a,b,c]:
		st.set_normal(n)
		st.set_uv(Vector2(p.x*0.25,p.z*0.25))
		st.add_vertex(p)

func _quad(st:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,d:Vector3,n:Vector3=Vector3.UP)->void:
	_tri(st,a,b,c,n)
	_tri(st,a,c,d,n)

func _wall_quad(st:SurfaceTool,a:Vector2,b:Vector2,h:float,n:Vector3)->void:
	var w:=a.distance_to(b)
	var points:Array[Vector3]=[Vector3(a.x,0,a.y),Vector3(b.x,0,b.y),Vector3(b.x,h,b.y),Vector3(a.x,0,a.y),Vector3(b.x,h,b.y),Vector3(a.x,h,a.y)]
	var uv:Array[Vector2]=[Vector2(0,1),Vector2(w/3.2,1),Vector2(w/3.2,1-h/3.1),Vector2(0,1),Vector2(w/3.2,1-h/3.1),Vector2(0,1-h/3.1)]
	for i:int in range(6):
		st.set_normal(n);st.set_uv(uv[i]);st.add_vertex(points[i])

func _facade_texture()->ImageTexture:
	var im:=Image.create(96,96,false,Image.FORMAT_RGBA8)
	im.fill(Color("#e9e9e6"))
	for x:int in range(96):
		for y:int in range(96):
			if y==5 or y==6:im.set_pixel(x,y,Color("#aeb2b1"))
	for x:int in range(27,69):
		for y:int in range(25,75):
			var c:=Color("#536876")
			if x<30 or x>=66 or y<28 or y>=72 or x==46 or x==47 or y==49 or y==50:c=Color("#b7beba")
			elif y<39:c=Color("#7d929a")
			im.set_pixel(x,y,c)
	im.generate_mipmaps()
	return ImageTexture.create_from_image(im)

func _ribbon(st:SurfaceTool,a:Vector2,b:Vector2,width:float,y:float)->void:
	var delta:=b-a
	if delta.length()<0.03:return
	var n:=Vector2(-delta.y,delta.x).normalized()*width*0.5
	_quad(st,Vector3(a.x+n.x,y,a.y+n.y),Vector3(b.x+n.x,y,b.y+n.y),Vector3(b.x-n.x,y,b.y-n.y),Vector3(a.x-n.x,y,a.y-n.y))

func _disc(st:SurfaceTool,p:Vector2,r:float,y:float)->void:
	for i:int in range(12):
		var a:=TAU*float(i)/12
		var b:=TAU*float(i+1)/12
		_tri(st,Vector3(p.x,y,p.y),Vector3(p.x+cos(a)*r,y,p.y+sin(a)*r),Vector3(p.x+cos(b)*r,y,p.y+sin(b)*r),Vector3.UP)

func _commit(st:SurfaceTool,mat:Material,label:String,collide:=false)->MeshInstance3D:
	var mi:=MeshInstance3D.new()
	mi.name=label
	mi.mesh=st.commit()
	mi.material_override=mat
	add_child(mi)
	if collide and mi.mesh!=null:mi.create_trimesh_collision()
	return mi

func _box(p:Vector3,size:Vector3,m:Material,root:Node3D=null)->MeshInstance3D:
	var mesh:=BoxMesh.new()
	mesh.size=size
	var mi:=MeshInstance3D.new()
	mi.mesh=mesh
	mi.material_override=m
	if root==null:root=self
	if root!=self:mi.visibility_range_end=850.0
	root.add_child(mi)
	mi.position=p
	return mi

func _polygon(st:SurfaceTool,poly:PackedVector2Array,y:float)->void:
	var idx:=Geometry2D.triangulate_polygon(poly)
	for i:int in range(0,idx.size(),3):
		var a:Vector2=poly[idx[i]]
		var b:Vector2=poly[idx[i+1]]
		var c:Vector2=poly[idx[i+2]]
		_tri(st,Vector3(a.x,y,a.y),Vector3(b.x,y,b.y),Vector3(c.x,y,c.y),Vector3.UP)

func build()->bool:
	if built:return true
	var file:=FileAccess.open(DATA_PATH,FileAccess.READ)
	if file==null:push_error("Bryansk OSM data missing");return false
	var obj:Variant=JSON.parse_string(file.get_as_text())
	if not obj is Dictionary:push_error("Bryansk OSM data invalid");return false
	dataset=obj
	rng.seed=20261225
	roadmat=WorldMaterials.road(Color(0.96,0.98,1.0))
	line_mat=WorldMaterials.marking(Color("#dfdfd6"))
	curb_mat=WorldMaterials.paving()
	field_mat=WorldMaterials.ground()
	street_pole_mat=WorldMaterials.metal_pole(Color("#a2a9ab"))
	for world_mat in [roadmat,line_mat,curb_mat,field_mat]:world_mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	sign_dark=material(Color("#282d30"))
	light_red=material(Color("#ff3121"));light_red.emission_enabled=true;light_red.emission=Color("#ff2310")
	light_green=material(Color("#32fa6a"));light_green.emission_enabled=true;light_green.emission=Color("#20ff54")
	light_yellow=material(Color("#ffde40"));light_yellow.emission_enabled=true;light_yellow.emission=Color("#ffca10")
	light_off=material(Color("#202822"))
	# Flat terrain (elevation not from source); top surface at y=0 for existing chassis.
	ground_mesh=_box(Vector3(-1050,-0.10,250),Vector3(4300,0.2,4300),field_mat)
	ground_mesh.create_trimesh_collision()
	road_st=_st();line_st=_st();sidewalk_st=_st()
	for j:Dictionary in dataset.intersections:
		var p:=_xz(_pt(j.p))
		junction_ids[int(j.id)]=true
		_index(Rect2(p-Vector2(12,12),Vector2(24,24)),junction_grid.size(),junction_grid)
	# Index segments once and retain metadata; mesh and line marks are batched.
	for road:Dictionary in dataset.roads:
		var points:Array=road.points
		var w:float=float(road.width)
		for i:int in range(points.size()-1):
			var a:=_xz(_pt(points[i]))
			var b:=_xz(_pt(points[i+1]))
			var le:=a.distance_to(b)
			if le<0.15:continue
			var d:Vector2=(b-a)/le
			var n:=Vector2(-d.y,d.x)
			var allowance_start:=maxf(4.0,w*0.7) if junction_ids.has(int(road.nodes[i])) else 0.6
			var allowance_end:=maxf(4.0,w*0.7) if junction_ids.has(int(road.nodes[i+1])) else 0.6
			var rect:=Rect2(a,Vector2.ZERO).expand(b).grow(w*0.5+8.0)
			_index(rect,segments.size(),grid)
			segments.append({"a":a,"b":b,"length":le,"heading":d,"width":w,"lanes":int(road.lanes),"speed_limit":int(road.speed),"speed_source":road.speed_source,"road_id":road.id,"road_name":road.name,"kind":road.kind,"oneway":bool(road.oneway)})
			_ribbon(road_st,a,b,w,0.012)
			_disc(road_st,a,w*0.5,0.006)
			if i==points.size()-2:_disc(road_st,b,w*0.5,0.006)
			if road.kind=="service":continue
			# Sidewalk approximations are purely visual and intersect roads at junctions.
			for sign:float in [-1.0,1.0]:
				var off:=n*sign*(w*0.5+0.65)
				_ribbon(sidewalk_st,a+off,b+off,1.25,0.003)
				if le>allowance_start+allowance_end+0.2:_ribbon(line_st,a+d*allowance_start+n*sign*(w*0.5-0.18),b-d*allowance_end+n*sign*(w*0.5-0.18),0.075,0.023)
			var lane_count:int=int(road.lanes)
			if lane_count>1 and le>allowance_start+allowance_end+2.0:
				for lane:int in range(1,lane_count):
					var offset:=n*(float(lane)*w/float(lane_count)-w/2.0)
					var s:=allowance_start
					while s<le-allowance_end:
						_ribbon(line_st,a+d*s+offset,a+d*minf(s+2.7,le-allowance_end)+offset,0.10,0.024)
						s+=7.0
	for lot:Dictionary in dataset.parking:
		var pol:=PackedVector2Array()
		for x:Array in lot.points:pol.append(_xz(_pt(x)))
		_polygon(road_st,pol,0.013)
	_commit(sidewalk_st,curb_mat,"ApproxSidewalks").cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_commit(road_st,roadmat,"OSMRoadSurfaces").cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_commit(line_st,line_mat,"ApproxRoadMarkings").cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Existing OSM footprints: geometry batched by color; heights use OSM tags or estimates.
	var palette:Array[Color]=[Color("#d1c5ae"),Color("#b9b1a3"),Color("#b48e75"),Color("#b9c2c3"),Color("#9fa7a3"),Color("#858b87")]
	for ignored:Color in palette:wall_sts.append(_st())
	var roofs:=_st()
	var window_sills:Array[Transform3D]=[]
	var roof_cornices:Array[Transform3D]=[]
	var near_spawn:=_xz(_pt(dataset.spawn.p))
	for building:Dictionary in dataset.buildings:
		var poly:=PackedVector2Array()
		for x:Array in building.points:poly.append(_xz(_pt(x)))
		if poly.size()<3:continue
		var bounds:=Rect2(poly[0],Vector2.ZERO)
		for vertex:Vector2 in poly:bounds=bounds.expand(vertex)
		_index(bounds.grow(2.0),building_bounds.size(),building_grid);building_bounds.append(bounds)
		var h:float=float(building.height)
		var st:SurfaceTool=wall_sts[int(building.id)%palette.size()]
		_polygon(roofs,poly,h)
		for i:int in range(poly.size()):
			var a:=poly[i]
			var b:=poly[(i+1)%poly.size()]
			if a.distance_to(b)<0.04:continue
			var n:Vector2=(b-a).orthogonal().normalized()
			_wall_quad(st,a,b,h,Vector3(n.x,0,n.y))
			# Geometric sill and roof edge detail matches the existing 3.2 x 3.1 m
			# wall module; only nearby buildings, capped and batched, never colliders.
			if bounds.get_center().distance_to(near_spawn)<230.0 and roof_cornices.size()<1200:
				var d:Vector2=(b-a).normalized()
				var w:float=a.distance_to(b)
				var outward:Vector2=d.orthogonal()
				if Geometry2D.is_point_in_polygon((a+b)*.5+outward*.2,poly):outward=-outward
				var yaw:float=atan2(-d.y,d.x)
				var bc:Vector2=(a+b)*.5+outward*.08
				roof_cornices.append(Transform3D(Basis(Vector3.UP,yaw).scaled_local(Vector3(w,.17,.22)),Vector3(bc.x,h-.10,bc.y)))
				var floor_y:=.68
				while floor_y<h-.7 and window_sills.size()<6000:
					var window_x:=1.6
					while window_x<w-.85 and window_sills.size()<6000:
						var wc:Vector2=a+d*window_x+outward*.075
						window_sills.append(Transform3D(Basis(Vector3.UP,yaw).scaled_local(Vector3(1.58,.075,.22)),Vector3(wc.x,floor_y,wc.y)))
						window_x+=3.2
					floor_y+=3.1
	var facade_ids:Array[String]=["facade_plaster","facade_panel","facade_brick","facade_panel","facade_plaster","facade_brick"]
	for i:int in range(palette.size()):
		var fm:=WorldMaterials.facade(facade_ids[i],palette[i].lightened(0.32))
		if facade_ids[i]=="facade_brick":fm.albedo_color=Color(1.0,0.95,0.91) if i==2 else Color(0.87,0.89,0.90)
		wall_sts[i].generate_tangents()
		var building_mesh:=_commit(wall_sts[i],fm,"OSMBuildingWalls%d"%i,true)
		for body:Node in building_mesh.get_children():
			for shape:Node in body.get_children():
				if shape is CollisionShape3D and shape.shape is ConcavePolygonShape3D:shape.shape.backface_collision=true
	_commit(roofs,WorldMaterials.asphalt(false),"OSMBuildingRoofs")
	var facade_trim:=BoxMesh.new();facade_trim.size=Vector3.ONE
	_batch(facade_trim,WorldMaterials.concrete(),window_sills,"FacadeProjectedSills",false)
	_batch(facade_trim,WorldMaterials.concrete(),roof_cornices,"FacadeRoofCornices",false)
	_build_events()
	_build_speed_signs()
	_build_street_furniture()
	_spawn_npc()
	built=true
	set_active(false)
	return true

func _nearest(local_pos:Vector2,heading:Vector2)->Dictionary:
	var cell:=_cell(local_pos)
	var options:Array=[]
	for x:int in range(cell.x-1,cell.x+2):
		for y:int in range(cell.y-1,cell.y+2):
			options.append_array(grid.get(Vector2i(x,y),[]))
	var best:Dictionary={}
	var best_cost:=100000.0
	for i:int in options:
		var s:Dictionary=segments[i]
		var a:Vector2=s.a
		var b:Vector2=s.b
		var p:=Geometry2D.get_closest_point_to_segment(local_pos,a,b)
		var dist:=local_pos.distance_to(p)
		var d:Vector2=s.heading
		var cost:=dist+maxf(0.0,1.0-absf(d.dot(heading)))*minf(4.0,dist)
		if cost<best_cost:
			best_cost=cost
			best=s.duplicate()
			best["distance"]=dist;best["point"]=p
	return best

func spawn_transform()->Transform3D:
	if not built:build()
	var s:Dictionary=dataset.spawn
	var d:=_pt(s.heading)
	var yaw:=atan2(-d.x,-d.z)
	return global_transform*Transform3D(Basis(Vector3.UP,yaw),_pt(s.p,0.67))

func sample_road(global_pos:Vector3,heading:Vector3)->Dictionary:
	if not built:return {}
	var local:=to_local(global_pos)
	var h:=_xz(global_transform.basis.inverse()*heading).normalized()
	var p:=_xz(local)
	var r:=_nearest(p,h)
	if r.is_empty():return {"offroad":true,"speed_limit":60,"road_name":"","distance":INF}
	var d:Vector2=r.heading
	var side_sign:=d.cross(p-r.point)
	var forward:=d.dot(h)>=0.0
	var legal:=true
	if r.oneway and not forward:legal=false
	r["offroad"]=r.distance>r.width*0.5+0.35
	r["lane"]=clampi(floori((side_sign+r.width*0.5)/r.width*float(r.lanes)),0,int(r.lanes)-1)
	r["direction_legal"]=legal
	r["right_side"]=side_sign>=0.0 if forward else side_sign<=0.0
	r["event_kind"]="";r["event_distance"]=INF;r["red_light"]=false;r["crossing"]=false
	r["stop_line_id"]="";r["stop_line_signed_distance"]=INF;r["pedestrian_using_crossing"]=false;r["bus_stop"]=false;r["signal_phase"]=-1;r["pedestrian_conflict"]=false;r["crossing_signed_distance"]=INF
	var signal_best:=INF
	for event:Dictionary in events:
		var v:Vector2=event.p-p
		var distance:=v.length()
		var ed:Vector2=event.heading
		var aligned:=ed.dot(h)>0.58
		if distance<minf(65.0,float(r.event_distance)) and v.dot(h)>-8.0 and event.road_id==r.road_id:
			r.event_kind=event.kind;r.event_distance=distance
			r.crossing=event.kind=="crossing"
		if event.kind=="bus_stop" and distance<32.0:r.bus_stop=true
		if event.kind=="traffic_signals" and aligned:
			var stop_v:Vector2=event.stop-p
			var along:=stop_v.dot(ed)
			var across:=absf(stop_v.cross(ed))
			if along>-7.0 and along<75.0 and across<float(event.width)*0.55+1.5 and absf(along)<signal_best:
				signal_best=absf(along)
				r.stop_line_id=event.stop_id;r.stop_line_signed_distance=along
				r.signal_phase=_phase(event.phase)
				r.red_light=int(r.signal_phase)==0
	for ped:Dictionary in pedestrians:
		var pc:Vector2=ped.center
		var hd:Vector2=ped.road_heading
		if hd.dot(h)<0.0:hd=-hd
		var v:=pc-p
		var dist:=v.dot(hd)
		var lateral:=absf(v.cross(hd))
		if hd.dot(h)>0.58 and dist>=-6.0 and dist<=35.0 and lateral<float(ped.width)*0.55+0.6:
			if absf(dist)<absf(float(r.crossing_signed_distance)):r.crossing_signed_distance=dist
			if bool(ped.crossing):
				r.pedestrian_using_crossing=true;r.crossing=true
				var pedestrian_lateral:=absf((_xz(ped.node.position)-pc).cross(hd))
				if pedestrian_lateral<float(ped.width)*0.5 and dist>=-2.0 and dist<25.0:r.pedestrian_conflict=true
	return r

func exam_targets()->Array:
	var out:Array=[]
	for target:Dictionary in dataset.get("exam_targets",[]):
		var t:=target.duplicate()
		t["position"]=to_global(_pt(target.p))
		out.append(t)
	return out

func _label_at(p:Vector3,txt:String,parent:Node3D)->void:
	var label:=Label3D.new()
	label.position=p;label.text=txt;label.font_size=35;label.pixel_size=0.0058
	label.modulate=Color.WHITE;label.outline_size=4
	label.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	parent.add_child(label)

func _ground_texture(grass:bool)->ImageTexture:
	var im:=Image.create(128,128,false,Image.FORMAT_RGBA8)
	var noise:=FastNoiseLite.new();noise.seed=5184 if grass else 4271;noise.frequency=0.11 if grass else 0.30
	var random:=RandomNumberGenerator.new();random.seed=20261225 if grass else 8242
	for y:int in range(128):
		for x:int in range(128):
			var f:=noise.get_noise_2d(x,y)*0.065+random.randf_range(-0.027,0.027)
			var c:=Color(0.35+f,0.40+f,0.29+f) if grass else Color(0.31+f,0.325+f,0.335+f)
			im.set_pixel(x,y,c)
	im.generate_mipmaps()
	return ImageTexture.create_from_image(im)

func _clear_fixture(p:Vector2,margin:float)->bool:
	var road:=_nearest(p,Vector2.ZERO)
	if not road.is_empty() and float(road.distance)<float(road.width)*0.5+margin:return false
	for i:int in building_grid.get(_cell(p),[]):
		if building_bounds[i].grow(margin).has_point(p):return false
	if p.distance_to(_xz(_pt(dataset.spawn.p)))<8.0:return false
	return true

func _batch(mesh:Mesh,mat:Material,transforms:Array[Transform3D],label:String,shadow:=true)->void:
	if transforms.is_empty():return
	var by_chunk:Dictionary={}
	for t:Transform3D in transforms:
		var k:=Vector2i(floori(t.origin.x/256),floori(t.origin.z/256))
		if not by_chunk.has(k):by_chunk[k]=[]
		by_chunk[k].append(t)
	for k:Vector2i in by_chunk:
		var origin:=Vector3(k.x*256,0,k.y*256)
		var mm:=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D;mm.mesh=mesh
		var entries:Array=by_chunk[k];mm.instance_count=entries.size()
		for i:int in range(entries.size()):
			var t:Transform3D=entries[i];t.origin-=origin;mm.set_instance_transform(i,t)
		var mi:=MultiMeshInstance3D.new();mi.name=label;mi.set_meta("world_fixture_kind",label);mi.multimesh=mm;mi.material_override=mat;add_child(mi);mi.position=origin
		mi.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end=550.0 if label.begins_with("SyntheticTree") else 800.0

func _fixture_transform(p:Vector3,size:Vector3,yaw:=0.0)->Transform3D:
	return Transform3D(Basis(Vector3.UP,yaw).scaled(size),p)

func _build_street_furniture()->void:
	# Decorative training scenery only: no surveyed tree/pole positions. Every object
	# generated outside all indexed road widths and building footprint rectangles.
	var random:=RandomNumberGenerator.new();random.seed=672812
	var trunks:Array[Transform3D]=[];var crowns:Array[Transform3D]=[];var crowns_dark:Array[Transform3D]=[]
	var lamps:Array[Transform3D]=[];var arms:Array[Transform3D]=[];var heads:Array[Transform3D]=[]
	var occupied:Dictionary={}
	var sorted_segments:=segments.duplicate()
	var spawn_p:=_xz(_pt(dataset.spawn.p))
	sorted_segments.sort_custom(func(a:Dictionary,b:Dictionary)->bool:return (a.a as Vector2).distance_squared_to(spawn_p)<(b.a as Vector2).distance_squared_to(spawn_p))
	for seg:Dictionary in sorted_segments:
		if seg.kind=="service" or float(seg.length)<7.0:continue
		var a:Vector2=seg.a;var d:Vector2=seg.heading;var n:=Vector2(-d.y,d.x)
		var width:float=float(seg.width)
		var t:=7.0
		while t<float(seg.length)-3.0:
			for side:float in [-1.0,1.0]:
				var p:=a+d*t+n*side*(width*0.5+random.randf_range(3.0,6.1))
				var key:=Vector2i(roundi(p.x/9.0),roundi(p.y/9.0))
				if not occupied.has(key) and _clear_fixture(p,2.4) and trunks.size()<600:
					occupied[key]=true
					var h:=random.randf_range(3.0,5.1);var radius:=random.randf_range(1.25,1.9)
					trunks.append(_fixture_transform(Vector3(p.x,h*0.41,p.y),Vector3(0.18,h*0.82,0.18)))
					var tr:=_fixture_transform(Vector3(p.x,h*0.86,p.y),Vector3(radius*2.0,h*0.73,radius*2.0),random.randf()*TAU)
					if random.randf()>0.50:crowns.append(tr)
					else:crowns_dark.append(tr)
			if seg.kind in ["primary","secondary","tertiary"]:
				var p:=a+d*t+n*(width*0.5+2.0)
				var key:=Vector2i(roundi(p.x/28.0),roundi(p.y/28.0))+Vector2i(10000,10000)
				if not occupied.has(key) and _clear_fixture(p,1.5) and lamps.size()<160:
					occupied[key]=true;var yaw:=atan2(-d.x,-d.y)
					lamps.append(_fixture_transform(Vector3(p.x,3.8,p.y),Vector3(0.14,7.6,0.14)))
					arms.append(_fixture_transform(Vector3(p.x-n.x*0.6,7.55,p.y-n.y*0.6),Vector3(1.45,0.10,0.10),yaw))
					heads.append(_fixture_transform(Vector3(p.x-n.x*1.3,7.50,p.y-n.y*1.3),Vector3(0.60,0.15,0.33),yaw))
			t+=23.0
	var cyl:=WorldGeometry.cylinder(24,.38,.5)
	var crown:=WorldGeometry.canopy()
	var crown_alt:=WorldGeometry.canopy(1)
	var branches:Array[Transform3D]=[]
	for tr:Transform3D in crowns+crowns_dark:
		# Branches connect visible lobes without adding collision or changing tree placement.
		for dir:Vector3 in [Vector3(-.26,-.04,.05),Vector3(.26,.04,-.08),Vector3(.02,.08,.23)]:
			var start:Vector3=tr.origin+tr.basis*Vector3(0,-.58,0)
			var end:Vector3=tr.origin+tr.basis*dir
			branches.append(WorldGeometry.branch_transform(start,end,.105))
	var unit_box:=BoxMesh.new();unit_box.size=Vector3.ONE
	_batch(cyl,WorldMaterials.bark(),trunks,"SyntheticTreeTrunks",false)
	_batch(cyl,WorldMaterials.bark(),branches,"SyntheticTreeBranches",false)
	_batch(crown,WorldMaterials.foliage(Color("#43583a")),crowns,"SyntheticTreeCrownA",false)
	_batch(crown_alt,WorldMaterials.foliage(Color("#4d6841")),crowns_dark,"SyntheticTreeCrownB",false)
	var steel:=street_pole_mat
	_batch(cyl,steel,lamps,"SyntheticPole",false);_batch(unit_box,steel,arms,"SyntheticLampArm",false)
	_batch(unit_box,WorldMaterials.metal_pole(Color("#646c6d"),true),heads,"SyntheticLampHead",false)
	street_fixture_count=lamps.size();roadside_tree_count=trunks.size()
	print("BRYANSK_FURNITURE trees=",roadside_tree_count," lamps=",street_fixture_count)

func _bus_shelter(p:Vector2,d:Vector2,n:Vector2,width:float)->void:
	var q:=p+n*(width/2+3.1)
	if not _clear_fixture(q,1.7):return
	var shelter:=Node3D.new();add_child(shelter);shelter.position=Vector3(q.x,0,q.y);shelter.rotation.y=atan2(-d.x,-d.y)
	var frame:=WorldMaterials.metal_pole(Color("#495755"),true)
	var glass:=WorldMaterials.glass(Color(0.39,0.61,0.65,0.34))
	_box(Vector3(0,0.07,0),Vector3(1.8,0.14,4.6),curb_mat,shelter)
	_box(Vector3(0,2.45,0),Vector3(1.8,0.15,4.3),frame,shelter)
	for z:float in [-1.95,1.95]:
		_box(Vector3(-0.75,1.2,z),Vector3(0.12,2.4,0.12),frame,shelter)
		_box(Vector3(0.75,1.2,z),Vector3(0.12,2.4,0.12),frame,shelter)
		_box(Vector3(0,1.3,z),Vector3(1.5,1.75,0.06),glass,shelter)
	_box(Vector3(-0.78,1.3,0),Vector3(0.07,1.75,3.8),glass,shelter)
	_box(Vector3(-0.42,0.55,0),Vector3(0.55,0.11,3.2),material(Color("#8b7965")),shelter)

func _build_signal_groups()->void:
	# Cluster mapped stop signal nodes around each intersection. Same-direction
	# and opposing approaches use one phase; crossing approaches use +22 sec.
	var candidates:Array[Dictionary]=[]
	for e:Dictionary in dataset.events:
		if e.kind=="traffic_signals" and e.has("road_id"):
			candidates.append({"p":_xz(_pt(e.road_p)),"d":_xz(_pt(e.heading)).normalized()})
	while not candidates.is_empty():
		var group:Array[Dictionary]=[candidates.pop_back()]
		var i:=0
		while i<group.size():
			var p:Vector2=group[i].p
			for j:int in range(candidates.size()-1,-1,-1):
				if p.distance_to(candidates[j].p)<=46.0:group.append(candidates.pop_at(j))
			i+=1
		var center:=Vector2.ZERO
		for g:Dictionary in group:center+=g.p
		center/=float(group.size())
		var base:=float(signal_groups.size()%5)*3.0
		signal_groups.append({"center":center,"axis":group[0].d,"phase":base,"members":group})

func _phase_at(p:Vector2,d:Vector2)->float:
	var nearest:Dictionary={}
	var distance:=INF
	for g:Dictionary in signal_groups:
		for member:Dictionary in g.members:
			var dist:=p.distance_to(member.p)
			if dist<distance:distance=dist;nearest=g
	if nearest.is_empty() or distance>58.0:return 0.0 if absf(d.y)>absf(d.x) else 22.0
	var axis:Vector2=nearest.axis
	return float(nearest.phase)+(0.0 if absf(axis.dot(d))>=0.70710678 else 22.0)

func _build_events()->void:
	_build_signal_groups()
	var zebra:=_st()
	for e:Dictionary in dataset.events:
		if not e.has("road_id"):continue
		var p:=_xz(_pt(e.road_p))
		var d:=_xz(_pt(e.heading)).normalized()
		var n:=Vector2(-d.y,d.x)
		var width:float=float(e.width)
		var kind:String=e.kind
		if kind not in ["traffic_signals","crossing","give_way","stop","bus_stop"]:continue
		var phase:=_phase_at(p,d)
		if kind!="traffic_signals":events.append({"p":p,"kind":kind,"road_id":e.road_id,"phase":phase,"heading":d,"width":width,"source":"OSM location; approximate geometry"})
		if kind=="traffic_signals":
			var road:=_nearest(p,d)
			_signal_head(zebra,p,d,width,e,phase,bool(road.get("oneway",false)),0)
			if not bool(road.get("oneway",false)):_signal_head(zebra,p,-d,width,e,phase,false,1)
		elif kind=="crossing":
			for stripe:int in range(maxi(2,int(width/0.55))):
				var q:=p+n*(float(stripe)*0.55-width*0.5+0.28)
				_ribbon(zebra,q-d*1.6,q+d*1.6,0.33,0.026)
			var post:=Node3D.new();add_child(post);post.position=Vector3(p.x+n.x*(width/2+0.6),0,p.y+n.y*(width/2+0.6))
			_box(Vector3(0,1.2,0),Vector3(0.09,2.4,0.09),street_pole_mat,post)
			post.rotation.y=atan2(-d.x,-d.y)
			_road_icon(post,"crossing")
			if pedestrians.size()<40:_make_pedestrian(p,n,d,width,e,phase)
		elif kind=="bus_stop":
			var q:=p+n*(width/2+0.75)
			var post:=Node3D.new();add_child(post);post.position=Vector3(q.x,0,q.y)
			_box(Vector3(0,1.2,0),Vector3(0.09,2.4,0.09),street_pole_mat,post)
			post.rotation.y=atan2(-d.x,-d.y)
			_road_icon(post,"bus_stop")
			_bus_shelter(p,d,n,width)
		else:
			var q:=p+n*(width/2+0.8)
			var post:=Node3D.new();add_child(post);post.position=Vector3(q.x,0,q.y)
			_box(Vector3(0,1.2,0),Vector3(0.09,2.4,0.09),street_pole_mat,post)
			post.rotation.y=atan2(-d.x,-d.y)
			_road_icon(post,kind)
	_commit(zebra,line_mat,"OSMCrossingMarksApprox").cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Visible street and map provenance sign at entrance; text in local game, not a fictional road sign.
	var spawn:Dictionary=dataset.spawn
	var at:=_pt(spawn.p,0.0)+Vector3(-5,0,0)
	var notice:=Node3D.new();add_child(notice);notice.position=at
	_label_at(Vector3(0,2.7,0),"Брянск · Фокинский район\n© OpenStreetMap contributors · ODbL\nУчебная реконструкция",notice)

func _build_speed_signs()->void:
	# OSM maxspeed tag gives segment limit, not surveyed sign position.
	# Display an approximate instructional sign when entering tagged segment.
	var seen:Array[Vector2]=[]
	for road:Dictionary in dataset.roads:
		if road.speed_source!="OSM" or road.points.size()<2:continue
		for dir:int in ([0] if road.oneway else [0,1]):
			var points:Array=road.points
			var a:=_xz(_pt(points[0] if dir==0 else points[-1]))
			var b:=_xz(_pt(points[1] if dir==0 else points[-2]))
			var d:Vector2=(b-a).normalized()
			if d.length()<0.5:continue
			var duplicate:=false
			for p:Vector2 in seen:
				if p.distance_to(a)<12.0:duplicate=true;break
			if duplicate:continue
			seen.append(a)
			var n:=Vector2(-d.y,d.x)
			var q:=a+d*1.0+n*(float(road.width)*0.5+0.65)
			var post:=Node3D.new();add_child(post);post.position=Vector3(q.x,0,q.y);post.rotation.y=atan2(-d.x,-d.y)
			_box(Vector3(0,1.15,0),Vector3(0.085,2.3,0.085),street_pole_mat,post)
			var limit:int=int(road.speed)
			if not speed_sign_cache.has(limit):
				var image:=Image.new()
				var svg:='<svg xmlns="http://www.w3.org/2000/svg" width="96" height="96"><circle cx="48" cy="48" r="44" fill="white" stroke="#b62522" stroke-width="10"/><text x="48" y="64" fill="#111" font-family="sans-serif" font-size="42" font-weight="bold" text-anchor="middle">%d</text></svg>'%limit
				if image.load_svg_from_string(svg)!=OK:continue
				var mat:=material(Color.WHITE);mat.albedo_texture=ImageTexture.create_from_image(image);mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR;mat.alpha_scissor_threshold=0.25
				speed_sign_cache[limit]=mat
			var quad:=QuadMesh.new();quad.size=Vector2(0.63,0.63)
			var mi:=MeshInstance3D.new();mi.mesh=quad;mi.material_override=speed_sign_cache[limit];post.add_child(mi);mi.position=Vector3(0,2.29,0.01)

func _signal_head(zebra:SurfaceTool,p:Vector2,d:Vector2,width:float,e:Dictionary,phase:float,oneway:bool,index:int)->void:
	var n:=Vector2(-d.y,d.x)
	var stop:=p-d*3.0
	var offset:=stop+n*(width/2+0.55)
	var post:=Node3D.new();add_child(post);post.position=Vector3(offset.x,0,offset.y)
	post.rotation.y=atan2(-d.x,-d.y)
	_box(Vector3(0,1.65,0),Vector3(0.105,3.3,0.105),street_pole_mat,post)
	_box(Vector3(0,3.0,0),Vector3(0.33,0.96,0.20),sign_dark,post)
	var bulbs:Array[MeshInstance3D]=[]
	for i:int in range(3):
		var bulb:=_box(Vector3(0,3.3-float(i)*0.29,0.113),Vector3(0.21,0.21,0.035),light_off,post)
		bulb.set_meta("gi_exclude",true)
		bulb.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
		bulbs.append(bulb)
	sign_meshes.append({"bulbs":bulbs,"phase":phase})
	_ribbon(zebra,stop-n*width*0.5 if oneway else stop,stop+n*width*0.5,0.35,0.025)
	events.append({"p":p,"kind":"traffic_signals","road_id":e.road_id,"phase":phase,"heading":d,"width":width,"stop":stop,"stop_id":"%s-%d"%[str(int(e.id)),index],"source":"OSM location; synthetic stop line and cycle"})

func _road_icon(post:Node3D,kind:String)->void:
	var file:=Image.new()
	var svg:=""
	if kind=="crossing":svg='<svg xmlns="http://www.w3.org/2000/svg" width="96" height="96"><rect width="96" height="96" rx="4" fill="#1658aa"/><path d="M48 8L89 80H7Z" fill="#fff"/><g fill="#111"><circle cx="49" cy="28" r="6"/><path d="M46 35l12 12 10 5-2 5-13-6-4-5-3 15 13 14h-8L40 63l-9 12h-8l15-22 3-13-10 9-4-5Z"/><path d="M12 82h7l5-8h-7zM29 82h7l3-8h-7zM47 82h7v-8h-7zM65 82h7l-4-8h-7zM82 82h7l-6-8h-7z" fill="#fff"/></g></svg>'
	elif kind=="bus_stop":svg='<svg xmlns="http://www.w3.org/2000/svg" width="96" height="96"><rect width="96" height="96" rx="4" fill="#1658aa"/><rect x="12" y="12" width="72" height="72" fill="white"/><rect x="23" y="27" width="50" height="40" rx="7" fill="#111"/><rect x="30" y="33" width="36" height="16" rx="2" fill="white"/><circle cx="34" cy="59" r="4" fill="white"/><circle cx="62" cy="59" r="4" fill="white"/><rect x="27" y="62" width="9" height="12" rx="2"/><rect x="60" y="62" width="9" height="12" rx="2"/></svg>'
	elif kind=="give_way":svg='<svg xmlns="http://www.w3.org/2000/svg" width="96" height="96"><path d="M4 8H92L48 86Z" fill="white" stroke="#bb251f" stroke-width="9" stroke-linejoin="round"/></svg>'
	else:svg='<svg xmlns="http://www.w3.org/2000/svg" width="96" height="96"><path d="M31 4H65L92 31V65L65 92H31L4 65V31Z" fill="#b62423" stroke="white" stroke-width="5"/><text x="48" y="57" fill="white" font-family="sans-serif" font-size="25" font-weight="bold" text-anchor="middle">STOP</text></svg>'
	if file.load_svg_from_string(svg)!=OK:return
	var m:=material(Color.WHITE,0.8)
	m.albedo_texture=ImageTexture.create_from_image(file)
	m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR;m.alpha_scissor_threshold=0.25
	var plane:=QuadMesh.new();plane.size=Vector2(0.63,0.63)
	var mi:=MeshInstance3D.new();mi.mesh=plane;mi.material_override=m;post.add_child(mi);mi.position=Vector3(0,2.36,0.01)

func _make_pedestrian(p:Vector2,n:Vector2,d:Vector2,width:float,e:Dictionary,phase:float)->void:
	var node:=Node3D.new();node.set_meta("gi_dynamic_actor",true);add_child(node)
	var coat:=material([Color("#515974"),Color("#85644b"),Color("#344f57"),Color("#8b4140")][pedestrians.size()%4],0.88)
	var pants:=material(Color("#32363c"))
	var skin:=material(Color("#d7aa83"))
	_box(Vector3(0,1.16,0),Vector3(0.39,0.59,0.24),coat,node)
	var head:=MeshInstance3D.new();var sm:=SphereMesh.new();sm.radius=0.115;sm.height=0.23;sm.radial_segments=12;sm.rings=6;head.mesh=sm;head.material_override=skin;node.add_child(head);head.position=Vector3(0,1.61,0)
	var limbs:Array[Node3D]=[]
	for side:float in [-1.0,1.0]:
		var leg:=Node3D.new();node.add_child(leg);leg.position=Vector3(side*0.11,0.88,0)
		_box(Vector3(0,-0.36,0),Vector3(0.16,0.72,0.17),pants,leg);limbs.append(leg)
		var arm:=Node3D.new();node.add_child(arm);arm.position=Vector3(side*0.25,1.37,0)
		_box(Vector3(0,-0.24,0),Vector3(0.13,0.43,0.13),coat,arm);limbs.append(arm)
	var body:=AnimatableBody3D.new();body.sync_to_physics=false;node.add_child(body)
	var shape:=CollisionShape3D.new();var cap:=CapsuleShape3D.new();cap.radius=0.22;cap.height=1.73;shape.shape=cap;shape.position.y=0.88;body.add_child(shape)
	var a:=p+n*(width*0.5+0.65)
	var b:=p-n*(width*0.5+0.65)
	node.position=Vector3(a.x,0,a.y)
	pedestrians.append({"node":node,"body":body,"limbs":limbs,"from":a,"to":b,"center":p,"road_heading":d,"width":width,"crossing":false,"progress":0.0,"wait":float(int(e.id)%18)+3.0,"signal_controlled":e.tags.get("crossing","")=="traffic_signals","phase":phase})

func _phase(offset:float)->int:
	var t:=fposmod(elapsed+offset,44.0)
	return 0 if t<19.0 else (1 if t<21.0 or t>41.0 else 2)

func _spawn_npc()->void:
	var colors:Array[Color]=[Color("#485d72"),Color("#adaeaf"),Color("#8c393b"),Color("#31383a"),Color("#dacdb6")]
	var npc_paints:Array[StandardMaterial3D]=[]
	for c in colors:npc_paints.append(ExteriorMaterials.paint(c))
	var npc_rubber:=ExteriorMaterials.rubber()
	var npc_glass:=ExteriorMaterials.window(Color("#334551"))
	var npc_metal:=ExteriorMaterials.metal()
	var npc_headlamp:=ExteriorMaterials.lens(Color("#b4b8b9"))
	var npc_taillamp:=ExteriorMaterials.lens(Color("#984047"))
	npc_glass.transparency=BaseMaterial3D.TRANSPARENCY_DISABLED
	var index:=0
	var starts:Array[Vector3]=[]
	var routes:Array=dataset.npc_paths.duplicate()
	if routes.size()>22:
		var choice:=routes.slice(0,12)
		for i:int in range(13,routes.size(),2):choice.append(routes[i])
		routes=choice
	for route:Dictionary in routes:
		if index>=18:break
		var points:=PackedVector3Array()
		for p:Array in route.points:points.append(_pt(p))
		if points.size()<3:continue
		var same_start:=false
		for origin:Vector3 in starts:
			if origin.distance_to(points[0])<15.0:same_start=true;break
		if same_start:continue
		starts.append(points[0])
		var node:=Node3D.new();node.set_meta("gi_dynamic_actor",true);add_child(node)
		var paint:=npc_paints[index%colors.size()]
		WorldGeometry.sedan_visual(node,paint,npc_glass,npc_rubber,npc_metal,npc_headlamp,npc_taillamp)
		var body:=AnimatableBody3D.new();body.sync_to_physics=false;node.add_child(body)
		var shape:=CollisionShape3D.new();var bs:=BoxShape3D.new();bs.size=Vector3(1.72,1.45,4.0);shape.shape=bs;shape.position.y=0.75;body.add_child(shape)
		node.position=points[0]
		var hd:=points[0].direction_to(points[1]);node.rotation.y=atan2(-hd.x,-hd.z)
		traffic.append({"node":node,"body":body,"points":points,"index":1,"speed":0.0,"delay":float(index)*1.3})
		index+=1

func set_active(on:bool)->void:
	active=on
	visible=on
	set_physics_process(on)
	for t:Dictionary in traffic:
		var b:CollisionObject3D=t.body
		b.collision_layer=1 if on else 0
	for t:Dictionary in pedestrians:
		var b:AnimatableBody3D=t.body
		b.collision_layer=1 if on else 0

func _physics_process(dt:float)->void:
	if not active:return
	elapsed+=dt
	signal_update_clock+=dt
	if signal_update_clock>=0.15:
		signal_update_clock=0.0
		for signal_visual:Dictionary in sign_meshes:
			var p:=_phase(signal_visual.phase)
			if signal_visual.get("last",-1)==p:continue
			signal_visual["last"]=p
			for i:int in range(3):signal_visual.bulbs[i].material_override=([light_red,light_yellow,light_green][i] if i==p else light_off)
	for ped:Dictionary in pedestrians:
		var node:Node3D=ped.node
		if player!=null and player.global_position.distance_squared_to(node.global_position)>160000.0:
			node.visible=false;ped.body.collision_layer=0;continue
		node.visible=true;ped.body.collision_layer=1
		var a:Vector2=ped.from
		var b:Vector2=ped.to
		if not bool(ped.crossing):
			ped.wait=float(ped.wait)-dt
			if float(ped.wait)<=0.0:
				var remaining_red:=19.0-fposmod(elapsed+float(ped.phase),44.0)
				var permitted:=not bool(ped.signal_controlled) or remaining_red>=a.distance_to(b)/1.35+0.8
				if permitted:ped.crossing=true;ped.progress=0.0
			continue
		var speed:=1.35
		ped.progress=minf(1.0,float(ped.progress)+dt*speed/maxf(0.1,a.distance_to(b)))
		var p:=a.lerp(b,ped.progress)
		node.position=Vector3(p.x,0,p.y)
		var d:=b-a
		node.rotation.y=atan2(-d.x,-d.y)
		var stride:=sin(elapsed*8.5)*0.48
		for i:int in range(4):ped.limbs[i].rotation.x=stride if i==0 or i==3 else -stride
		if float(ped.progress)>=1.0:
			ped.crossing=false;ped.from=b;ped.to=a;ped.wait=20.0+rng.randf()*15.0
			for limb:Node3D in ped.limbs:limb.rotation.x=0.0
	for t:Dictionary in traffic:
		if elapsed<float(t.delay):continue
		var node:Node3D=t.node
		if player!=null and player.global_position.distance_squared_to(node.global_position)>640000.0:
			node.visible=false;t.body.collision_layer=0;continue
		node.visible=true;t.body.collision_layer=1
		var points:PackedVector3Array=t.points
		var i:int=t.index
		var target:Vector3=points[i]
		var d:=node.position.direction_to(target)
		var wanted:=8.0
		var info:=_nearest(_xz(node.position),_xz(d))
		if not info.is_empty():
			wanted=minf(wanted,float(info.speed_limit)/3.6)
			if info.kind=="service":wanted=minf(wanted,5.0)
		var ahead:=node.global_position+Vector3(0,0.75,0)+d*2.2
		var query:=PhysicsRayQueryParameters3D.create(ahead,ahead+d*12.0,1,[t.body.get_rid()])
		if not get_world_3d().direct_space_state.intersect_ray(query).is_empty():wanted=0.0
		for e:Dictionary in events:
			if e.kind=="traffic_signals" and _phase(e.phase)!=2:
				var ed:Vector2=e.heading
				var diff:Vector2=e.stop-_xz(node.position)
				var dist:=diff.dot(ed)
				if ed.dot(_xz(d))>0.58 and dist>=0.0 and dist<18.0 and absf(diff.cross(ed))<float(e.width)*0.6:wanted=minf(wanted,sqrt(maxf(0.0,(dist-2.5)*4.0)))
		for ped:Dictionary in pedestrians:
			if bool(ped.crossing):
				var diff:Vector2=ped.center-_xz(node.position)
				var dist:=diff.dot(_xz(d))
				if dist>0.0 and dist<16.0 and absf(diff.cross(_xz(d)))<5.0:wanted=minf(wanted,sqrt(maxf(0.0,(dist-5.0)*4.0)))
		t.speed=move_toward(float(t.speed),wanted,dt*3.0)
		node.rotation.y=lerp_angle(node.rotation.y,atan2(-d.x,-d.z),clampf(dt*6.0,0.0,1.0))
		node.position=node.position.move_toward(target,float(t.speed)*dt)
		if node.position.distance_to(target)<0.55:
			i+=1
			if i>=points.size():
				# Respawn only far from player; otherwise wait out of the junction.
				if player==null or (player.global_position.distance_to(to_global(points[0]))>100.0 and player.global_position.distance_to(node.global_position)>70.0):node.position=points[0];i=1
				else:i=points.size()-1;t.speed=0.0
			t.index=i
