from pathlib import Path
p=Path("scripts/vehicle.gd")
s=p.read_text(encoding="utf-8-sig")
def rep(a,b):
 global s
 assert s.count(a)==1,a[:140]
 s=s.replace(a,b)
# Round the front glass, black ceramic perimeter, thicker proper window rails.
rep("poly(shell,[al,ar,br,bl],glass)","_fl_glass_quad(shell,al,ar,br,bl,Vector3(0,0.004,-0.009),glass)\n\t_fl_glass_frit(shell,al,ar,br,bl,Vector3(0,0.004,-0.010),ExteriorMaterials.trim())")
rep("_fl_glass_quad(shell,dl,cl,cr,dr,Vector3(0,0.008,0.016),side_glass)","_fl_glass_quad(shell,dl,cl,cr,dr,Vector3(0,0.008,0.016),side_glass)\n\t_fl_glass_frit(shell,dl,cl,cr,dr,Vector3(0,0.008,0.018),ExteriorMaterials.trim())")
rep("_fl_frame(shell,pair[0],pair[1],0.040,0.036,paint)","_fl_frame(shell,pair[0],pair[1],0.056,0.040,paint)")
rep("_fl_frame(shell,pair[0],pair[1],0.055,0.048,paint)","_fl_frame(shell,pair[0],pair[1],0.067,0.052,paint)")
# Front grille: solid backing as originally, actual curved tapered bars with
# shallow relief, silver upper edge and black air slots.
rep("for y in [0.151,0.195,0.24]: _fl_rect(shell,Vector2(0,y),0.73,0.016,-1,0.009,chrome if y==0.195 else black)",
"""for y in [0.151,0.195,0.24]:
		_fl_fascia_rib(shell,Vector2(-0.365,y),Vector2(0.365,y),0.022,0.008,0.017,-1,black,"V10_UpperGrilleSlat")
		if y==0.195:
			_fl_fascia_rib(shell,Vector2(-0.36,y+0.006),Vector2(0.36,y+0.006),0.007,0.017,0.021,-1,chrome,"V10_GrilleBrightEdge")
	_fl_badge(shell,chrome,graphite)""")
rep("for y in [-0.275,-0.235,-0.190,-0.145]: _fl_rect(shell,Vector2(0,y),1.04,0.012,-1,0.010,black)\n\tfor x in [-0.36,-0.18,0.18,0.36]: _fl_rect(shell,Vector2(x,-0.212),0.011,0.124,-1,0.010,black)",
"""for y in [-0.275,-0.235,-0.190,-0.145]:
		_fl_fascia_rib(shell,Vector2(-0.52,y),Vector2(0.52,y),0.016,0.008,0.017,-1,black,"V10_LowerGrilleSlat")
	for x in [-0.36,-0.18,0.18,0.36]:
		_fl_fascia_rib(shell,Vector2(x,-0.266),Vector2(x,-0.135),0.011,0.008,0.014,-1,black,"V10_GrilleSupport")""")
# Headlamp geometry behind transparent cover. Keep actual visible arrays.
rep("var turn:Array[Vector2]=[Vector2(0.412,0.153),Vector2(0.519,0.157),Vector2(0.495,0.130),Vector2(0.422,0.132)]",
"""# Shallow sculpted reflector bowls and real faceted optical housings.
		var optical:=material(Color("#c4cbd0"),0.31,0.36)
		var optical_shadow:=material(Color("#737f88"),0.37,0.32)
		_fl_optical_bowl(shell,Vector2(side*0.497,0.215),Vector2(0.055,0.039),optical,optical_shadow)
		_fl_optical_bowl(shell,Vector2(side*0.654,0.225),Vector2(0.044,0.037),optical,optical_shadow)
		var turn:Array[Vector2]=[Vector2(0.412,0.153),Vector2(0.519,0.157),Vector2(0.495,0.130),Vector2(0.422,0.132)]""")
rep("blink_parts.append(_fl_shape(shell,turn,side,-1,0.016,amber))",
"""blink_parts.append(_fl_shape(shell,turn,side,-1,0.016,amber))
		# Thin clear outer cover has continuous curvature and transparent dielectric,
		# all existing emissive zones remain behind it and are toggled as before.
		var cover:=material(Color(0.83,0.91,0.98,0.18),0.15,0.0)
		cover.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		cover.cull_mode=BaseMaterial3D.CULL_DISABLED
		_fl_clear_lens(shell,[Vector2(side*0.372,0.258),Vector2(side*0.56,0.296),Vector2(side*0.720,0.282),Vector2(side*0.757,0.202),Vector2(side*0.668,0.157),Vector2(side*0.413,0.137)],cover)""")
# Replace ornamental text with 3d factory-inspired oval badge above.
rep("""	# Factory-inspired hood ornament, restrained boot lettering (original geometry).
	var front_mark:=label3(shell,Vector3(0,0.197,-2.151),"LADA",0.00086)
	front_mark.rotation.y=PI
	front_mark.modulate=Color("#c3cbd2")""",
"""	# Factory-inspired badge is now a relief mesh on the upper grille.
	# Boot lettering remains restrained.""")
# Side body seams and fuel flap. Small wing repeater not added: preserve exact
# functional blink array contracts, no unlit fake repeater.
rep("_fl_seam(shell,[Vector2(-0.80,-0.281),Vector2(-0.20,-0.264),Vector2(0.35,-0.255),Vector2(0.84,-0.235)],side,0.012,chrome)",
"""_fl_seam(shell,[Vector2(-0.80,-0.281),Vector2(-0.20,-0.264),Vector2(0.35,-0.255),Vector2(0.84,-0.235)],side,0.006,seal,0.004)
		# Pressed sill ridge and bumper/fender shutlines lie on skin.
		_fl_side_crease(shell,[Vector2(-0.79,-0.302),Vector2(-0.20,-0.291),Vector2(0.35,-0.285),Vector2(0.84,-0.268)],side,0.034,0.004,paint)
		_fl_seam(shell,[Vector2(-1.91,0.116),Vector2(-1.79,0.079),Vector2(-1.68,0.010)],side,0.0045,seal,0.007)
		_fl_seam(shell,[Vector2(1.94,0.08),Vector2(1.79,0.067),Vector2(1.65,0.015)],side,0.0045,seal,0.007)
		if side>0.0:
			# Right-rear fuel door, with rounded corners and a small notch.
			var flap:Array[Vector2]=[]
			for j in range(4):
				var corner:=Vector2(1.52+(0.067 if j in [0,3] else -0.067),0.285+(0.064 if j in [0,1] else -0.064))
				for k in range(7):
					var a:=float(j)*PI/2.0+float(k)*PI/12.0
					flap.append(corner+Vector2(cos(a),sin(a))*0.016)
			flap.append(flap[0])
			_fl_seam(shell,flap,side,0.004,seal,0.008)""")
rep("""			rounded_box(shell,hand_pt,Vector3(0.027,0.045,0.166),0.013,graphite)
			rounded_box(shell,hand_pt+Vector3(side*0.012,0.007,0),Vector3(0.026,0.025,0.131),0.010,paint)""",
"""			# Black pocket, shaped pull handle and subtle key insert on driver's door.
			rounded_box(shell,hand_pt,Vector3(0.018,0.042,0.176),0.009,graphite)
			_fl_side_handle(shell,z,side,paint)
			if side<0.0 and z<0.0:
				rounded_box(shell,hand_pt+Vector3(side*0.018,0.005,0.066),Vector3(0.008,0.015,0.018),0.004,chrome)""")
# Boot shutline contour, added near hood seam block.
rep("rounded_box(shell,Vector3(0,1.198,0.31),Vector3(0.085,0.030,0.10),0.012,graphite)",
"""# Transverse bonnet closing line closes the two existing lateral seams.
	var hood_front:Array[Vector3]=[]
	for k in range(41):
		var x:=lerpf(-0.45,0.45,float(k)/40.0)
		var z:=-1.99+0.015*(x*x/0.2025)
		var y:=_fl_top_y(z,x)+0.0026
		hood_front.append(Vector3(x,y,_fl_depth(z,x,y)))
	_fl_trim_line(shell,hood_front,0.0030,seal)
	# Deck lid shutline around rear opening and small molded bumper rub strip.
	_fl_fascia_rib(shell,Vector2(-0.49,0.178),Vector2(0.49,0.178),0.004,0.004,0.008,1,seal,"V10_BootShutline")
	rounded_box(shell,Vector3(0,1.198,0.31),Vector3(0.085,0.030,0.10),0.012,graphite)""")
# Helpers inserted before existing fascia defs; geometry local to shell.
anchor="func _build_exterior_details("
i=s.index(anchor)
helpers=r'''
func _fl_glass_frit(shell:Node3D,a:Vector3,b:Vector3,c:Vector3,d:Vector3,bow:Vector3,mat:Material)->void:
	# Continuous ceramic edge bands, on the outside of the same glass patch.
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for edge in range(4):
		var n:=36
		for k in range(n):
			var t0:=float(k)/n
			var t1:=float(k+1)/n
			var uv0:Vector2
			var uv1:Vector2
			var uv2:Vector2
			var uv3:Vector2
			match edge:
				0:uv0=Vector2(t0,0);uv1=Vector2(t1,0);uv2=Vector2(t1,0.028);uv3=Vector2(t0,0.028)
				1:uv0=Vector2(t0,0.966);uv1=Vector2(t1,0.966);uv2=Vector2(t1,1);uv3=Vector2(t0,1)
				2:uv0=Vector2(0,t0);uv1=Vector2(0.020,t0);uv2=Vector2(0.020,t1);uv3=Vector2(0,t1)
				_:uv0=Vector2(0.98,t0);uv1=Vector2(1,t0);uv2=Vector2(1,t1);uv3=Vector2(0.98,t1)
			for uv:Vector2 in [uv0,uv1,uv2,uv0,uv2,uv3]:
				var pos:=a.lerp(b,uv.x).lerp(d.lerp(c,uv.x),uv.y)+bow*sin(PI*uv.x)*sin(PI*uv.y)
				pos.z+=signf(bow.z)*0.0015
				st.add_vertex(pos)
	st.generate_normals()
	var dm:=mat.duplicate() as StandardMaterial3D
	dm.cull_mode=BaseMaterial3D.CULL_DISABLED
	var out:=mesh(shell,st.commit(),Vector3.ZERO,dm)
	out.name="V10_WindshieldCeramicEdge"
	out.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _fl_fascia_rib(shell:Node3D,a:Vector2,b:Vector2,width:float,base:float,top:float,end:int,mat:Material,part_name:String)->void:
	# Swept rounded extruded rib; three different axial depths make reflections
	# follow true slat geometry instead of a printed stripe.
	var points:=PackedVector3Array()
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var axis:Vector2=(b-a).normalized()
	var cross_axis:=Vector2(-axis.y,axis.x)
	const N:=40
	const M:=10
	for j in range(N+1):
		var u:=float(j)/N
		var p:=a.lerp(b,u)
		var taper:=0.45+0.55*minf(1.0,minf(u*12.0,(1.0-u)*12.0))
		for k in range(M):
			var q:=TAU*float(k)/M
			var pt:=p+cross_axis*cos(q)*width*0.5*taper
			var depth:=lerpf(base,top,(sin(q)+1.0)*0.5)
			points.append(_fl_face_pos(pt,end,depth))
	for j in range(N):
		for k in range(M):
			var n:=(k+1)%M
			for i in [j*M+k,(j+1)*M+k,(j+1)*M+n,j*M+k,(j+1)*M+n,j*M+n]:
				st.add_vertex(points[i])
	st.generate_normals()
	var dm:=mat.duplicate() as StandardMaterial3D
	dm.cull_mode=BaseMaterial3D.CULL_DISABLED
	var part:=mesh(shell,st.commit(),Vector3.ZERO,dm)
	part.name=part_name
	part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _fl_badge(shell:Node3D,chrome:Material,dark:Material)->void:
	# Original oval chrome outline and stylized sail silhouette in relief.
	var outline:Array[Vector2]=[]
	for k in range(64):
		var a:=TAU*float(k)/64.0
		outline.append(Vector2(0.044*cos(a),0.195+0.031*sin(a)))
	_fl_face(shell,outline,-1,0.024,dark,1).name="V10_BadgeBase"
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in range(64):
		var a:=TAU*float(k)/64.0
		var b:=TAU*float(k+1)/64.0
		for v:Vector2 in [Vector2(0.040*cos(a),0.195+0.027*sin(a)),Vector2(0.044*cos(a),0.195+0.031*sin(a)),Vector2(0.044*cos(b),0.195+0.031*sin(b)),Vector2(0.040*cos(a),0.195+0.027*sin(a)),Vector2(0.044*cos(b),0.195+0.031*sin(b)),Vector2(0.040*cos(b),0.195+0.027*sin(b))]:
			st.set_normal(Vector3.FORWARD)
			st.add_vertex(_fl_face_pos(v,-1,0.029))
	var dm:=chrome.duplicate() as StandardMaterial3D
	dm.cull_mode=BaseMaterial3D.CULL_DISABLED
	var part:=mesh(shell,st.commit(),Vector3.ZERO,dm)
	part.name="V10_BadgeOval"
	part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_fl_face(shell,[Vector2(-0.031,0.189),Vector2(-0.014,0.181),Vector2(0.026,0.183),Vector2(0.034,0.197),Vector2(0.020,0.192),Vector2(-0.015,0.192)],-1,0.030,chrome,1)
	_fl_face(shell,[Vector2(-0.009,0.196),Vector2(0.010,0.217),Vector2(0.023,0.215),Vector2(0.008,0.199)],-1,0.030,chrome,1)

func _fl_optical_bowl(shell:Node3D,centre:Vector2,rad:Vector2,mat:Material,secondary:Material)->void:
	# Reflector housing: concentric annular stepped parabolic relief, subtly
	# different facet colors and inner lamp socket. No extra light sources.
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const N:=48
	const R:=8
	for j in range(R):
		for k in range(N):
			var indices:Array[Vector2i]=[Vector2i(j,k),Vector2i(j+1,k),Vector2i(j+1,k+1)]
			if j>0:indices.append_array([Vector2i(j,k),Vector2i(j+1,k+1),Vector2i(j,k+1)])
			for idx in indices:
				var u:=float(idx.x)/R
				var a:=TAU*float(idx.y)/N
				var pt:=centre+rad*Vector2(cos(a),sin(a))*u
				var ruffle:=0.0014*absf(sin(a*12.0))*u
				var depth:=0.013+0.014*u*u+ruffle
				st.add_vertex(_fl_face_pos(pt,-1,depth))
	st.generate_normals()
	var dm:=mat.duplicate() as StandardMaterial3D
	dm.cull_mode=BaseMaterial3D.CULL_DISABLED
	var part:=mesh(shell,st.commit(),Vector3.ZERO,dm)
	part.name="V10_OpticalReflectorBowl"
	part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ring:Array[Vector2]=[]
	for k in range(24):
		var a:=TAU*float(k)/24.0
		ring.append(centre+Vector2(0.010*cos(a),0.008*sin(a)))
	_fl_face(shell,ring,-1,0.0165,secondary,1).name="V10_LampSocket"

func _fl_clear_lens(shell:Node3D,outline:Array[Vector2],mat:Material)->void:
	# Continuous gently domed plastic lens, with real surface normal curvature.
	var perimeter:Array[Vector2]=[]
	var center:=Vector2.ZERO
	for pt in outline:center+=pt
	center/=outline.size()
	for j in range(outline.size()):
		var a:=outline[j]
		var b:=outline[(j+1)%outline.size()]
		for k in range(10):perimeter.append(a.lerp(b,float(k)/10.0))
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const N:=10
	for j in range(N):
		for k in range(perimeter.size()):
			var n:=(k+1)%perimeter.size()
			var ids:Array[Vector2i]=[Vector2i(j,k),Vector2i(j+1,k),Vector2i(j+1,n)]
			if j>0:ids.append_array([Vector2i(j,k),Vector2i(j+1,n),Vector2i(j,n)])
			for idx in ids:
				var u:=float(idx.x)/N
				var pt:=center.lerp(perimeter[idx.y],u)
				st.add_vertex(_fl_face_pos(pt,-1,0.029+0.008*(1-u*u)))
	st.generate_normals()
	var lens:=mesh(shell,st.commit(),Vector3.ZERO,mat)
	lens.name="V10_TransparentLensDome"
	lens.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _fl_side_crease(shell:Node3D,pts:Array[Vector2],side:float,width:float,height:float,mat:Material)->void:
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in range(pts.size()-1):
		var a:=pts[j]
		var b:=pts[j+1]
		var cross:=Vector2(-(b-a).y,(b-a).x).normalized()
		for q in range(32):
			for k in range(8):
				for idx:Vector2i in [Vector2i(q,k),Vector2i(q+1,k),Vector2i(q+1,k+1),Vector2i(q,k),Vector2i(q+1,k+1),Vector2i(q,k+1)]:
					var v:=float(idx.y)/8.0
					var p:=a.lerp(b,float(idx.x)/32.0)+cross*(v-0.5)*width
					st.add_vertex(_fl_side_pt(p,side,0.003+height*sin(PI*v)))
	st.generate_normals()
	var dm:=mat.duplicate() as StandardMaterial3D
	dm.cull_mode=BaseMaterial3D.CULL_DISABLED
	var m:=mesh(shell,st.commit(),Vector3.ZERO,dm)
	m.name="V10_PressedSideCrease"
	m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _fl_side_handle(shell:Node3D,z:float,side:float,mat:Material)->void:
	# Pull handle thickens at the ends and arcs away from the pocket at centre.
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const N:=24
	const M:=12
	for j in range(N):
		for k in range(M):
			for idx:Vector2i in [Vector2i(j,k),Vector2i(j+1,k),Vector2i(j+1,k+1),Vector2i(j,k),Vector2i(j+1,k+1),Vector2i(j,k+1)]:
				var u:=float(idx.x)/N
				var a:=TAU*float(idx.y)/M
				var w:=0.004+0.006*sin(PI*u)
				var pt:=Vector2(z+(u-0.5)*0.143,0.289+0.004*sin(PI*u)+sin(a)*w)
				var depth:=0.011+0.011*sin(PI*u)+cos(a)*0.006
				st.add_vertex(_fl_side_pt(pt,side,depth))
	st.generate_normals()
	var dm:=mat.duplicate() as StandardMaterial3D
	dm.cull_mode=BaseMaterial3D.CULL_DISABLED
	var handle:=mesh(shell,st.commit(),Vector3.ZERO,dm)
	handle.name="V10_PullHandle"

func _fl_trim_line(shell:Node3D,pts:Array[Vector3],radius:float,mat:Material)->void:
	# Continuous small round trim tube, not separate disconnected boxes.
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const N:=8
	for j in range(pts.size()-1):
		for k in range(N):
			for idx:Vector2i in [Vector2i(j,k),Vector2i(j+1,k),Vector2i(j+1,k+1),Vector2i(j,k),Vector2i(j+1,k+1),Vector2i(j,k+1)]:
				var axis:Vector3=(pts[mini(idx.x+1,pts.size()-1)]-pts[maxi(idx.x-1,0)]).normalized()
				var across:=axis.cross(Vector3.UP).normalized()
				var normal:=across.cross(axis).normalized()
				var a:=TAU*float(idx.y)/N
				var radial:=across*cos(a)+normal*sin(a)
				st.set_normal(radial)
				st.add_vertex(pts[idx.x]+radial*radius)
	var dm:=mat.duplicate() as StandardMaterial3D
	dm.cull_mode=BaseMaterial3D.CULL_DISABLED
	var line:=mesh(shell,st.commit(),Vector3.ZERO,dm)
	line.name="V10_HoodShutline"
	line.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

'''
s=s[:i]+helpers+s[i:]
p.write_text(s,encoding="utf-8")
