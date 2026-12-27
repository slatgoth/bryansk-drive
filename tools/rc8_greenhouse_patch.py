"""RC8 supplemental greenhouse curvature. Apply once after main exterior patch."""
from pathlib import Path
import sys
p=Path(sys.argv[1]) if len(sys.argv)>1 else Path('scripts/vehicle.gd')
s=p.read_text(encoding="utf-8-sig")
def rep(a,b):
 global s
 assert s.count(a)==1,a[:150]
 s=s.replace(a,b,1)
rep('func _make_car() -> void:', '''# Continuous curved glazing retains the existing four corner anchors.
# Windshield remains its original plane so deployed wipers never clip.
func _fl_glass_quad(shell:Node3D,a:Vector3,b:Vector3,c:Vector3,d:Vector3,bow:Vector3,mat:Material)->void:
	var rows:Array[PackedVector3Array]=[]
	for j in range(13):
		var v:=float(j)/12.0
		var row:=PackedVector3Array()
		for i in range(17):
			var u:=float(i)/16.0
			row.append(a.lerp(b,u).lerp(d.lerp(c,u),v)+bow*sin(PI*u)*sin(PI*v))
		rows.append(row)
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in range(12):
		for i in range(16):
			for p:Vector3 in [rows[j][i],rows[j+1][i],rows[j+1][i+1],rows[j][i],rows[j+1][i+1],rows[j][i+1]]:
				st.add_vertex(p)
	st.generate_normals()
	mesh(shell,st.commit(),Vector3.ZERO,mat)

func _fl_frame(shell:Node3D,a:Vector3,b:Vector3,width:float,depth:float,mat:Material)->MeshInstance3D:
	# Round full cross-section, with overlapping enclosed ends at connected pillars.
	var part:=rounded_box(shell,(a+b)*0.5,Vector3(width,a.distance_to(b)+0.014,depth),minf(width,depth)*0.43,mat)
	part.quaternion=Quaternion(Vector3.UP,(b-a).normalized())
	return part

func _make_car() -> void:''')
rep('poly(shell,[dl,cl,cr,dr],side_glass)','_fl_glass_quad(shell,dl,cl,cr,dr,Vector3(0,0.008,0.016),side_glass)')
rep('p.y+=sin(PI*u)*sin(PI*t)*0.030','p.y+=sin(PI*u)*(0.012+sin(PI*t)*0.030)')
# Raise front/rear roof edge only 12 mm locally; wrap edges to the existing glass/roof anchor plane.
rep('roof_st.generate_normals()\n\tinner_st.generate_normals()', '''# Rounded brow is an actual closed fascia, not a floating extra bar.
	for j in [0,32]:
		for k in range(24):
			var a:Vector3=roof_points[j][k]
			var b:Vector3=roof_points[j][k+1]
			var c:=b-Vector3(0,maxf(0.008,0.018*sin(PI*float(k+1)/24.0)),0)
			var d:=a-Vector3(0,maxf(0.008,0.018*sin(PI*float(k)/24.0)),0)
			for p:Vector3 in [a,b,c,a,c,d]:roof_st.add_vertex(p)
	roof_st.generate_normals()
	inner_st.generate_normals()''')
rep('poly(shell,[bottom_a,bottom_b,top_b,top_a],side_glass)','_fl_glass_quad(shell,bottom_a,bottom_b,top_b,top_a,Vector3(side_sign*0.013,0,0),side_glass)')
rep('poly(shell,[bottom_b,bottom_c,top_c,top_b],side_glass)','_fl_glass_quad(shell,bottom_b,bottom_c,top_c,top_b,Vector3(side_sign*0.014,0,0),side_glass)')
rep('beam(shell,pair[0],pair[1],0.033,0.028,paint)','_fl_frame(shell,pair[0],pair[1],0.040,0.036,paint)')
rep('beam(shell,bottom_b,top_b,0.061,0.035,exterior_black)','_fl_frame(shell,bottom_b,top_b,0.064,0.039,exterior_black)')
rep('beam(shell,pair[0],pair[1],0.045,0.038,paint)','_fl_frame(shell,pair[0],pair[1],0.055,0.048,paint)')
p.write_text(s,encoding="utf-8")
