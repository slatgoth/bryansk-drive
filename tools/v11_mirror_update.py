from pathlib import Path
p=Path("scripts/main.gd")
s=p.read_text(encoding="utf-8")
old='''	for i in range(2):
		var pos:Vector3=car.mirror_mounts[i].position
		mount_ok=mount_ok and absf(pos.x)<1.0 and absf(pos.z+0.66)<0.04 and car.mirror_mounts[i].get_parent()==car.shell_model
	await tap_key(KEY_B)'''
new='''	# Front mirrors now follow the door hinge, not the fixed shell. Verify
	# their closed world positions are unchanged and both move with the doors.
	var closed_mirrors:Array[Vector3]=[]
	for i in range(2):
		var mount:Node3D=car.mirror_mounts[i]
		var pos:Vector3=car.shell_model.to_local(mount.global_position)
		var parent:Node3D=car.panels.door_parent(-1.0 if i==0 else 1.0,true)
		mount_ok=mount_ok and absf(pos.x)<1.0 and absf(pos.z+0.66)<0.04 and mount.get_parent()==parent
		closed_mirrors.append(mount.global_position)
	car.panels.set_open("front_left",true)
	car.panels.set_open("front_right",true)
	for i in range(30):car.panels.update(0.05)
	for i in range(2):
		mount_ok=mount_ok and car.mirror_mounts[i].global_position.distance_to(closed_mirrors[i])>0.08
	car.panels.close_all(true)
	for i in range(2):
		mount_ok=mount_ok and car.mirror_mounts[i].global_position.distance_to(closed_mirrors[i])<0.004
	await tap_key(KEY_B)'''
assert s.count(old)==1
p.write_text(s.replace(old,new),encoding="utf-8")
p=Path("scripts/vehicle.gd")
s=p.read_text(encoding="utf-8")
old='''		mirror_cams[i].global_transform=global_transform*Transform3D(Basis(Vector3.UP,yaw),mirror_offsets[i])'''
new='''		var view_transform:=global_transform*Transform3D(Basis(Vector3.UP,yaw),mirror_offsets[i])
		if i<2 and panels!=null:
			var door:Node3D=panels.door_parent(-1.0 if i==0 else 1.0,true)
			# The closed anchor has shell's transform. Apply hinge motion to the
			# reflection camera as well as the mirror housing itself.
			view_transform=(door.global_transform*shell_model.global_transform.affine_inverse())*view_transform
		mirror_cams[i].global_transform=view_transform'''
assert s.count(old)==1
p.write_text(s.replace(old,new),encoding="utf-8")
print("Mirror verification updated to hinged mount and live view transform")
