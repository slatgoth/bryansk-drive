extends Node
## Persistent, local visual plastic deformation driven by rigid-body contact impulse.
## It is not a soft-body solver; collision shape and control physics remain unchanged.
signal damaged(zone:String, severity:float, impulse_ns:float)
const ZONE_KEYS:=["front","rear","left","right","roof"]
const MIN_DELTA_V:=0.65
const MAX_DENT_M:=0.42
const COOLDOWN:=0.24
const MAX_PENDING_ZONES:=3
var car:RigidBody3D
var shell:Node3D
var candidates:Array[MeshInstance3D]=[]
var original_meshes:Dictionary={}
var original_materials:Dictionary={}
var original_attachment_positions:Dictionary={}
var zones:Dictionary={}
var cooldowns:Dictionary={}
var impacts:=0
var peak_displacement:=0.0
var last_impulse:=0.0
var generation:=0
var physics_time:=0.0
var pending:Dictionary={}
var scheduled:=false
var last_contact_count:=0
var last_point:=Vector3.ZERO
var last_zone:=""
var last_severity:=0.0
var collision_impacts:=0

func setup(vehicle:RigidBody3D,outer_shell:Node3D)->void:
	car=vehicle
	shell=outer_shell
	for z in ZONE_KEYS:
		zones[z]=0.0
	candidates.clear()
	var bound:int=int(shell.get_meta("damage_exterior_count",shell.get_child_count()))
	original_attachment_positions.clear()
	for i in range(mini(bound,shell.get_child_count())):
		var child:=shell.get_child(i)
		if child is MeshInstance3D and _is_damageable(child):
			candidates.append(child)
		elif child is Label3D:
			original_attachment_positions[child]=child.position
	# All parts of a hinged closure share the same crush field: outer sheet,
	# inner backing, perimeter seal, handle, card, glass, and hinge attachments.
	# Exclude the stationary engine/cabin and cameras. Mirror viewport surfaces
	# stay optical surfaces, not warped reflection images.
	for child in shell.find_children("*","MeshInstance3D",true,false):
		if (bool(child.get_meta("damageable_panel",false)) or _under_panel_anchor(child)) and child not in candidates and child.mesh!=null:
			var mat:=child.material_override as StandardMaterial3D
			if mat!=null and mat.albedo_texture is ViewportTexture:continue
			candidates.append(child)
	for child in shell.find_children("*","Label3D",true,false):
		if _under_panel_anchor(child):original_attachment_positions[child]=child.position
	# Source meshes are immutable; cache references, not duplicate vertex buffers.
	for m in candidates:
		if m.mesh!=null:original_meshes[m]=m.mesh
	reset()

func _under_panel_anchor(n:Node)->bool:
	var p:=n.get_parent()
	while p!=null and p!=shell:
		if String(p.name).begins_with("V11_PanelAnchor_"):return true
		p=p.get_parent()
	return false

func _is_damageable(m:MeshInstance3D)->bool:
	if m.has_meta("damageable_panel") and not bool(m.get_meta("damageable_panel")):return false
	if m.mesh==null:return false
	# Exact pre-cockpit boundary also includes generic plate/emblem meshes,
	# sill and bumper trims whose colors are not registered PBR materials.
	if shell.has_meta("damage_exterior_count"):return true
	var mat:=m.material_override
	return mat!=null and mat.resource_name.to_lower().begins_with("pbr /")
func _zone(point:Vector3,n:Vector3)->String:
	if point.y>0.63 and absf(n.y)>0.55:return "roof"
	# Use distance to rectangular envelope for corners; the dominant contact
	# normal resolves ambiguity instead of mapping a door strike to the bumper.
	var side_score:=absf(point.x)/0.82
	var end_score:=absf(point.z)/2.05
	if absf(n.x)>absf(n.z)*1.25 and side_score>0.68:return "left" if point.x<0 else "right"
	if absf(n.z)>absf(n.x)*1.25 and end_score>0.68:return "front" if point.z<0 else "rear"
	if end_score>=side_score:return "front" if point.z<0 else "rear"
	return "left" if point.x<0 else "right"

func _inward(point:Vector3,n:Vector3)->Vector3:
	var d:=n.normalized()
	var radial:=Vector3(point.x,0,point.z/2.5).normalized()
	if point.y>0.63 and absf(d.y)>0.55:radial=Vector3.UP
	if d.length_squared()<0.1:d=-radial
	if d.dot(radial)>0.0:d=-d
	return d.normalized()

func capture_contacts(state:PhysicsDirectBodyState3D)->void:
	if car==null or shell==null:return
	physics_time+=state.step
	last_contact_count=state.get_contact_count()
	var frame:Dictionary={}
	var inverse:=state.transform.affine_inverse()
	for i in range(last_contact_count):
		# Godot's get_contact_local_position returns GLOBAL coordinates despite
		# its name; transform back with the direct-state transform, never origin guess.
		var point:=inverse*state.get_contact_local_position(i)
		if absf(point.x)>1.30 or absf(point.z)>2.70 or absf(point.y)>1.65:continue
		var n:=state.get_contact_local_normal(i)
		var other:=state.get_contact_impulse(i)
		var impulse:=other.length()
		if impulse<=0.01:continue
		# Choose the more axis-aligned interpretation for backend normal frames.
		var local_n:=inverse.basis*n
		var radial:=Vector3(point.x,0,point.z/2.5).normalized()
		if absf(local_n.dot(radial))>absf(n.dot(radial)):n=local_n
		n=_inward(point,n)
		# Ignore resting chassis/floor support; actual road suspension uses raycasts.
		if point.y<0.08 and absf(n.y)>0.80:continue
		var z:=_zone(point,n)
		if not frame.has(z):frame[z]={"impulse":0.0,"weighted_point":Vector3.ZERO,"weighted_normal":Vector3.ZERO}
		var e:Dictionary=frame[z]
		e.impulse+=impulse
		e.weighted_point+=point*impulse
		e.weighted_normal+=n*impulse
	for z in frame:
		var e:Dictionary=frame[z]
		var impulse:float=e.impulse
		if impulse<car.mass*MIN_DELTA_V:continue
		if physics_time<float(cooldowns.get(z,-1000.0)):continue
		cooldowns[z]=physics_time+COOLDOWN
		var pt:Vector3=e.weighted_point/impulse
		var n:Vector3=e.weighted_normal.normalized()
		if pending.size()<MAX_PENDING_ZONES or pending.has(z):
			if not pending.has(z) or impulse>float(pending[z].impulse):
				pending[z]={"point":pt,"normal":n,"impulse":impulse}
	if not pending.is_empty() and not scheduled:
		scheduled=true
		call_deferred("_flush_contacts",generation)

func _flush_contacts(epoch:int)->void:
	if epoch!=generation:return
	scheduled=false
	var events:=pending.duplicate()
	pending.clear()
	for z in events:
		var e:Dictionary=events[z]
		if hit(e.point,e.normal,e.impulse):collision_impacts+=1

func hit(local_point:Vector3,local_normal:Vector3,impulse:float)->bool:
	if car==null or impulse<car.mass*MIN_DELTA_V:return false
	var n:=_inward(local_point,local_normal)
	if n.length_squared()<0.5:return false
	var zone:=_zone(local_point,n)
	var dv:=impulse/maxf(car.mass,1.0)
	# Yield threshold then nonlinear energy-inspired crush curve; bounded so
	# even repeated collisions cannot invert the body or break collision geometry.
	var severity:=clampf(pow((dv-MIN_DELTA_V)/11.0,0.82),0.0,1.0)
	var limit:=0.22 if zone in ["left","right"] else (0.15 if zone=="roof" else MAX_DENT_M)
	var depth:=lerpf(0.012,minf(0.35,limit*0.86),severity)
	var radius:=lerpf(0.30,1.22,severity)
	var accumulated:float=zones.get(zone,0.0)
	zones[zone]=clampf(accumulated+severity*(1.0-accumulated)*0.63+0.015,0.0,1.0)
	impacts+=1
	last_impulse=impulse
	last_point=local_point
	last_zone=zone
	last_severity=severity
	var car_inv:=car.global_transform.affine_inverse()
	for item in candidates:
		if not is_instance_valid(item) or item.mesh==null:continue
		var xform:=car_inv*item.global_transform
		var bounds:AABB=xform*item.mesh.get_aabb()
		if not bounds.grow(radius*1.35).has_point(local_point):continue
		_deform(item,xform,local_point,n,depth,radius,severity,limit)
	for attachment in original_attachment_positions:
		if not is_instance_valid(attachment):continue
		var parent_xform:Transform3D=car_inv*attachment.get_parent().global_transform
		var p:Vector3=parent_xform*attachment.position
		var orig:Vector3=parent_xform*original_attachment_positions[attachment]
		var field:=_crush_field(p-local_point,n,radius)
		var displaced:=p+n*depth*field.w
		attachment.position=parent_xform.affine_inverse()*(orig+(displaced-orig).limit_length(limit))
	damaged.emit(zone,severity,impulse)
	return true

# Tangentially oval contact footprint, near-constant through sheet/liner thickness.
# Shallow folding corrugation follows the impact plane rather than making a
# circular punch-through. The gradient supplies matching deformed normals.
func _crush_field(delta:Vector3,direction:Vector3,radius:float)->Vector4:
	var u:=direction.cross(Vector3.UP).normalized()
	if u.length_squared()<0.1:u=Vector3.RIGHT
	var v:=u.cross(direction).normalized()
	var along:=delta.dot(direction)
	var xx:=delta.dot(u)
	var yy:=delta.dot(v)
	var ru:=radius*1.22
	var rv:=radius*0.78
	var t:=sqrt(pow(xx/ru,2.0)+pow(yy/rv,2.0))
	if t>=1.0 or absf(along)>=0.80:return Vector4.ZERO
	var base:=1.0-t*t*(3.0-2.0*t)
	var gbase:=Vector3.ZERO
	if t>0.00001:gbase=(u*xx/(ru*ru)+v*yy/(rv*rv))*(-6.0*(1.0-t))
	# Whole door thickness moves as one stamped assembly. Falloff begins
	# well behind the card, and prevents transferring deformation across cabin.
	var q:=clampf((absf(along)-0.37)/0.43,0.0,1.0)
	var axial:=1.0-q*q*(3.0-2.0*q)
	var gaxial:=direction*(-6.0*q*(1.0-q)/0.43*signf(along))
	var phase:float=11.0*(yy+xx*0.23)
	var crease:=0.89+0.11*cos(phase)
	var gcrease:Vector3=(v+u*0.23)*(-1.21*sin(phase))
	var gradient:=gbase*axial*crease+gaxial*base*crease+gcrease*base*axial
	return Vector4(gradient.x,gradient.y,gradient.z,base*axial*crease)
func _deform(item:MeshInstance3D,xform:Transform3D,point:Vector3,direction:Vector3,depth:float,radius:float,severity:float,limit:float)->void:
	var source:Mesh=original_meshes.get(item,item.mesh)
	var current:Mesh=item.mesh
	if source.get_surface_count()!=current.get_surface_count():return
	var xinv:=xform.affine_inverse()
	var normal_to_car:=xform.basis.inverse().transposed()
	var normal_to_mesh:=xform.basis.transposed()
	var rebuilt:=ArrayMesh.new()
	var any_changed:=false
	var hit_weight:=0.0
	for k in range(current.get_surface_count()):
		var arrays:=current.surface_get_arrays(k)
		var base_arrays:=source.surface_get_arrays(k)
		var verts:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
		var orig:PackedVector3Array=base_arrays[Mesh.ARRAY_VERTEX]
		if orig.size()!=verts.size() or verts.is_empty():return
		var normals:PackedVector3Array=arrays[Mesh.ARRAY_NORMAL] if arrays[Mesh.ARRAY_NORMAL]!=null else PackedVector3Array()
		for j in range(verts.size()):
			var p:=xform*verts[j]
			var delta:=p-point
			var field:=_crush_field(delta,direction,radius)
			var weight:=field.w
			if weight<=0.00001:continue
			hit_weight=maxf(hit_weight,weight)
			var original:=xform*orig[j]
			var pushed:=p+direction*depth*weight
			var offset:Vector3=(pushed-original).limit_length(limit)
			pushed=original+offset
			if pushed.distance_squared_to(p)<0.00000001:continue
			peak_displacement=maxf(peak_displacement,offset.length())
			verts[j]=xinv*pushed
			any_changed=true
			# Analytic normal correction via inverse-transpose of the deformation
			# Jacobian; preserves preexisting smooth/flat normals and UV topology.
			if j<normals.size():
				var gradient:=Vector3(field.x,field.y,field.z)*depth
				var old_n:Vector3=(normal_to_car*normals[j]).normalized()
				var denom:=maxf(0.18,1.0+gradient.dot(direction))
				var corrected:Vector3=(old_n-gradient*(old_n.dot(direction)/denom)).normalized()
				normals[j]=(normal_to_mesh*corrected).normalized()
		arrays[Mesh.ARRAY_VERTEX]=verts
		if not normals.is_empty():arrays[Mesh.ARRAY_NORMAL]=normals
		rebuilt.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		rebuilt.surface_set_material(k,current.surface_get_material(k))
	if any_changed:
		item.mesh=rebuilt
	if hit_weight>0.45 and severity>0.38:_damage_optics(item,severity*hit_weight)

func _damage_optics(item:MeshInstance3D,intensity:float)->void:
	var mat:=item.material_override as StandardMaterial3D
	if mat==null:return
	var name:=mat.resource_name.to_lower()
	if not ("lamp lens" in name or "emissive zone" in name or "safety glazing" in name):return
	if not original_materials.has(item):original_materials[item]=mat
	var damaged:=mat.duplicate() as StandardMaterial3D
	# Dull damaged optical surfaces; actual glass fragments are deliberately
	# not simulated. Visibility control still owns light on/off states.
	if "glazing" in name:
		damaged.roughness=maxf(mat.roughness,0.22+intensity*0.4)
		var col:=damaged.albedo_color
		col.a=minf(0.42,col.a+intensity*0.09)
		damaged.albedo_color=col
	else:
		damaged.albedo_color=mat.albedo_color.darkened(intensity*0.43)
		damaged.emission_energy_multiplier=mat.emission_energy_multiplier*(1.0-intensity*0.65)
	item.material_override=damaged
	if "emissive zone" in name and intensity>0.72:item.set_meta("collision_broken",true)

func reset()->void:
	generation+=1
	pending.clear()
	scheduled=false
	cooldowns.clear()
	physics_time=0.0
	impacts=0
	collision_impacts=0
	peak_displacement=0.0
	last_impulse=0.0
	last_point=Vector3.ZERO
	last_zone=""
	last_severity=0.0
	last_contact_count=0
	for z in ZONE_KEYS:zones[z]=0.0
	for item in original_meshes:
		if is_instance_valid(item):item.mesh=original_meshes[item]
	for item in original_materials:
		if is_instance_valid(item):
			item.material_override=original_materials[item]
			if item.has_meta("collision_broken"):item.remove_meta("collision_broken")
	original_materials.clear()
	for attachment in original_attachment_positions:
		if is_instance_valid(attachment):attachment.position=original_attachment_positions[attachment]

func status()->Dictionary:
	var count:=0
	for item in original_meshes:
		if is_instance_valid(item) and item.mesh!=original_meshes[item]:count+=1
	return {"impact_count":impacts,"collision_impacts":collision_impacts,"zones":zones.duplicate(),"damaged_meshes":count,"candidate_meshes":candidates.size(),"peak_displacement_m":peak_displacement,"last_impulse_ns":last_impulse,"last_zone":last_zone,"last_severity":last_severity,"last_point":last_point,"contacts":last_contact_count}
