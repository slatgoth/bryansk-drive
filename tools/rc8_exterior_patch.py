"""RC8 external geometry patch; apply once to latest vehicle.gd after source backup."""
from pathlib import Path
import sys
p=Path(sys.argv[1]) if len(sys.argv)>1 else Path('scripts/vehicle.gd')
s=p.read_text(encoding='utf-8-sig')
def replace(old,new):
 global s
 assert s.count(old)==1,old[:150]
 s=s.replace(old,new,1)
a=s.index('func _fl_section('); b=s.index('func _fl_face_pos(',a)
s=s[:a]+'''# RC8: body profiling in metres; four samples per contour span, continuous longitudinal stations.
const FL_RING_SUBDIV:=4
const FL_ARCH_RADIUS_Z:=0.405
func _fl_section(z:float) -> Vector4:
	var sections:Array[Vector4]=[
		Vector4(-2.134,0.790,-0.340,0.335),Vector4(-2.02,0.817,-0.400,0.368),
		Vector4(-1.76,0.840,-0.430,0.407),Vector4(-1.24,0.850,-0.430,0.448),
		Vector4(-0.88,0.844,-0.430,0.481),Vector4(-0.48,0.845,-0.430,0.494),
		Vector4(0.10,0.842,-0.430,0.501),Vector4(0.76,0.848,-0.430,0.502),
		Vector4(1.23,0.850,-0.430,0.472),Vector4(1.77,0.824,-0.416,0.422),
		Vector4(2.04,0.792,-0.390,0.374),Vector4(2.134,0.752,-0.337,0.348)]
	for j in range(1,sections.size()):
		if z<=sections[j].x:
			var a:=sections[j-1]
			var b:=sections[j]
			var prev:=sections[maxi(j-2,0)]
			var nxt:=sections[mini(j+1,sections.size()-1)]
			var span:=b.x-a.x
			var t:=clampf((z-a.x)/span,0.0,1.0)
			var m0:Vector4=(b-prev)*span/maxf(b.x-prev.x,0.001)
			var m1:Vector4=(nxt-a)*span/maxf(nxt.x-a.x,0.001)
			var q:Vector4=a*(2*t*t*t-3*t*t+1)+m0*(t*t*t-2*t*t+t)+b*(-2*t*t*t+3*t*t)+m1*(t*t*t-t*t)
			return Vector4(z,minf(q.y,0.850),clampf(q.z,-0.431,-0.335),q.w)
	return sections[-1]

func _fl_arch_bottom(z:float,base:float) -> float:
	var dz:=minf(absf(z+wheelbase/2.0),absf(z-wheelbase/2.0))
	if dz>=FL_ARCH_RADIUS_Z:return base
	var ratio:=dz/FL_ARCH_RADIUS_Z
	return maxf(base,-0.425+0.535*sqrt(maxf(0.0,1.0-ratio*ratio)))

func _fl_depth(z:float,x:float,y:float=0.0) -> float:
	var nose:=clampf((-z-1.72)/0.414,0.0,1.0)
	var rear:=clampf((z-1.77)/0.364,0.0,1.0)
	var xcurve:=pow(absf(x)/0.85,2.0)
	# Curved bumper vertically as well as across the face; entire shell, fascia
	# and all optical zones share this parametric surface.
	var ycurve:=pow(clampf(absf(y)/0.46,0.0,1.2),2.0)
	return z+(0.138*nose*nose-0.100*rear*rear)*xcurve+(0.037*nose*nose-0.026*rear*rear)*ycurve

func _fl_profile(z:float)->Array[Vector2]:
	var q:=_fl_section(z)
	var w:=q.y
	var lo:=_fl_arch_bottom(z,q.z)
	var hi:=q.w
	var hood:=1.0-smoothstep(-1.20,-0.91,z)
	var deck:=smoothstep(1.12,1.48,z)
	var crown:=0.023+0.009*hood+0.004*deck
	# Rocker tucked under, rounded lower shoulder, pressed-in door flank,
	# pronounced belt shoulder and gently crowned hood/deck.
	return [
		Vector2(-w*0.73,lo),Vector2(-w*0.91,lo+0.012),Vector2(-w*0.976,lo+0.040),
		Vector2(-w,hi-0.145),Vector2(-w*0.985,hi-0.078),Vector2(-w*0.943,hi-0.031),
		Vector2(-w*0.79,hi+0.005),Vector2(-w*0.40,hi+crown*0.74),Vector2(0,hi+crown),
		Vector2(w*0.40,hi+crown*0.74),Vector2(w*0.79,hi+0.005),Vector2(w*0.943,hi-0.031),
		Vector2(w*0.985,hi-0.078),Vector2(w,hi-0.145),Vector2(w*0.976,lo+0.040),
		Vector2(w*0.91,lo+0.012),Vector2(w*0.73,lo)]

func _fl_ring(z:float) -> PackedVector3Array:
	var pts:=_fl_profile(z)
	var out:=PackedVector3Array()
	for i in range(pts.size()-1):
		var a:=pts[i]
		var b:=pts[i+1]
		var pre:=pts[maxi(0,i-1)]
		var post:=pts[mini(i+2,pts.size()-1)]
		for k in range(FL_RING_SUBDIV):
			var t:=float(k)/FL_RING_SUBDIV
			var pt:=a.cubic_interpolate(b,pre,post,t)
			# Preserve monotonic rail spans and nominal width; no folded sections.
			pt=pt.clamp(Vector2(minf(a.x,b.x),minf(a.y,b.y)),Vector2(maxf(a.x,b.x),maxf(a.y,b.y)))
			out.append(Vector3(pt.x,pt.y,_fl_depth(z,pt.x,pt.y)))
	var last:Vector2=pts[-1]
	out.append(Vector3(last.x,last.y,_fl_depth(z,last.x,last.y)))
	return out

func _fl_top_y(z:float,x:float)->float:
	var ring:=_fl_ring(z)
	for j in range(6*FL_RING_SUBDIV+1,10*FL_RING_SUBDIV+1):
		if x<=ring[j].x:
			return lerpf(ring[j-1].y,ring[j].y,clampf(inverse_lerp(ring[j-1].x,ring[j].x,x),0.0,1.0))
	return ring[10*FL_RING_SUBDIV].y

''' +s[b:]
replace('return Vector3(pt.x,pt.y,_fl_depth(float(end)*2.134,pt.x)+float(end)*offset)','return Vector3(pt.x,pt.y,_fl_depth(float(end)*2.134,pt.x,pt.y)+float(end)*offset)')
replace('st.set_normal(Vector3(-float(end)*derivative,0,float(end)).normalized())','var dy:float=(0.074 if end<0 else -0.052)*v.y/(0.46*0.46)\n\t\t\t\tst.set_normal(Vector3(-float(end)*derivative,-float(end)*dy,float(end)).normalized())')
a=s.index('func _fl_side_x(');b=s.index('func _fl_side_pt(',a)
s=s[:a]+'''func _fl_side_x(z:float,y:float) -> float:
	var ring:=_fl_ring(z)
	for i in range(1,6*FL_RING_SUBDIV+1):
		if y<=ring[i].y:
			return absf(lerpf(ring[i-1].x,ring[i].x,clampf(inverse_lerp(ring[i-1].y,ring[i].y,y),0.0,1.0)))
	return absf(ring[6*FL_RING_SUBDIV].x)

''' +s[b:]
# Convex shallow bevel along the edge of thicker molded lamp/grille patches.
# Real edge normals; do not subdivide a plain planar slab for triangle count.
replace("var indices:=Geometry2D.triangulate_polygon(PackedVector2Array(points))\n\t# Concave fascia trim must be ear-clipped, not triangulated as an overlapping fan.\n\tfor i in range(0,indices.size(),3):\n\t\t_fl_face_tri(st,points[indices[i]],points[indices[i+1]],points[indices[i+2]],end,offset,steps)", """var face_pts:=points.duplicate()
	if offset>=0.006 and points.size()>=4:
		var centre:=Vector2.ZERO
		for p:Vector2 in points: centre+=p
		centre/=float(points.size())
		for j in range(points.size()):
			var inward:Vector2=(centre-points[j]).limit_length(0.0014)
			face_pts[j]=points[j]+inward
		for j in range(points.size()):
			var k:=(j+1)%points.size()
			var count:=maxi(2,ceili(points[j].distance_to(points[k])/0.025))
			for n in range(count):
				var t0:=float(n)/count
				var t1:=float(n+1)/count
				var a:=_fl_face_pos(points[j].lerp(points[k],t0),end,offset-0.0015)
				var b:=_fl_face_pos(points[j].lerp(points[k],t1),end,offset-0.0015)
				var c:=_fl_face_pos(face_pts[j].lerp(face_pts[k],t1),end,offset)
				var d:=_fl_face_pos(face_pts[j].lerp(face_pts[k],t0),end,offset)
				var normal:Vector3=(b-a).cross(d-a).normalized()
				if normal.z*end<0.0: normal=-normal
				for v:Vector3 in [a,b,c,a,c,d]:
					st.set_normal(normal)
					st.add_vertex(v)
	var indices:=Geometry2D.triangulate_polygon(PackedVector2Array(face_pts))
	# Concave fascia trim must be ear-clipped, not triangulated as an overlapping fan.
	for i in range(0,indices.size(),3):
		_fl_face_tri(st,face_pts[indices[i]],face_pts[indices[i+1]],face_pts[indices[i+2]],end,offset,steps)""")
replace('return Vector3(x,pt.y,_fl_depth(pt.x,x))','return Vector3(x,pt.y,_fl_depth(pt.x,x,pt.y))')
replace('for n in range(129): zs.append(lerpf(-2.134,2.134,float(n)/128.0))','for n in range(193): zs.append(lerpf(-2.134,2.134,float(n)/192.0))\n\t# Angle-sampled arch openings: high curvature near sill without staircase edges.\n\tfor axle:float in [-wheelbase/2.0,wheelbase/2.0]:\n\t\tfor i in range(49): zs.append(axle+FL_ARCH_RADIUS_Z*cos(PI*float(i)/48.0))')
replace('if j>=6 and j<=9 and zs[n]>=-0.9001 and zs[n+1]<=1.1101: continue','if j>=6*FL_RING_SUBDIV and j<10*FL_RING_SUBDIV and zs[n]>=-0.9001 and zs[n+1]<=1.1101: continue')
replace('var cap_mesh:=_fl_face(shell,cap,end,0.0,carmat,12)','var cap_mesh:=_fl_face(shell,cap,end,0.0,carmat,6)')
replace('for j in range(33):\n\t\t\t\tvar zlip:float=z-0.401+0.802*float(j)/32.0','for j in range(49):\n\t\t\t\tvar zlip:float=z-FL_ARCH_RADIUS_Z*cos(PI*float(j)/48.0)')
# Refined curved roof crown, no change to perimeter or camera geometry.
replace('for j in range(17):\n\t\tvar t:=float(j)/16.0','for j in range(33):\n\t\tvar t:=float(j)/32.0')
replace('for k in range(13):\n\t\t\tvar u:=float(k)/12.0','for k in range(25):\n\t\t\tvar u:=float(k)/24.0')
replace('for j in range(16):\n\t\tfor k in range(12):','for j in range(32):\n\t\tfor k in range(24):')
# Hood seam lies on the exact new hood curvature, not an estimated height.
replace('var y:=q.w+lerpf(0.018,0.005,absf(x)/q.y)+0.006\n\t\t\thood_pts.append(Vector3(x,y,_fl_depth(z,x)))','var y:=_fl_top_y(z,x)+0.003\n\t\t\thood_pts.append(Vector3(x,y,_fl_depth(z,x,y)))')
# Same fascia layout but convex lens curvature is expressed across entire cap.
# Enclosure and lamp-state array contracts unchanged.
p.write_text(s,encoding='utf-8')
