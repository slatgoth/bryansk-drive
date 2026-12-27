extends Control
var guide:RefCounted
var map:Node3D
var player_pos:=Vector2.ZERO
var player_heading:=Vector2(0,-1)
var shown_scale:=0.55
func _ready()->void:
	mouse_filter=Control.MOUSE_FILTER_IGNORE
func _clip_line(p:Vector2,q:Vector2,r:Rect2)->PackedVector2Array:
	var pts:=PackedVector2Array()
	if r.has_point(p):pts.append(p)
	if r.has_point(q):pts.append(q)
	var a:=r.position
	var b:=r.end
	for edge in [[a,Vector2(b.x,a.y)],[Vector2(b.x,a.y),b],[b,Vector2(a.x,b.y)],[Vector2(a.x,b.y),a]]:
		var v:Variant=Geometry2D.segment_intersects_segment(p,q,edge[0],edge[1])
		if v!=null:pts.append(v)
	return pts
func _draw()->void:
	var rect:=Rect2(Vector2.ZERO,size)
	draw_style_box(_style(),rect)
	if guide==null or guide.path.size()<2:return
	var center:=size*0.5
	var scale_m:=shown_scale
	var inner:=Rect2(Vector2(8,8),size-Vector2(16,16))
	# Nearby mapped streets put the highlighted route into geographic context.
	if map!=null and map.built:
		var cell:=Vector2i(floori(player_pos.x/64.0),floori(player_pos.y/64.0))
		var seen:Dictionary={}
		for dx in range(-4,5):
			for dz in range(-4,5):
				for index in map.grid.get(cell+Vector2i(dx,dz),[]):
					if seen.has(index):continue
					seen[index]=true
					var e:Dictionary=map.segments[index]
					var a:Vector2=center+(e.a-player_pos)*scale_m
					var b:Vector2=center+(e.b-player_pos)*scale_m
					var clipped:=_clip_line(a,b,inner)
					if clipped.size()>=2:draw_line(clipped[0],clipped[1],Color("#60716c"),maxf(1.0,float(e.width)*scale_m*0.45),true)
	# Drawing only within bounds avoids obscuring the windshield.
	for i in range(maxi(0,guide.next_index-8),mini(guide.path.size()-1,guide.next_index+20)):
		var p:Vector2=center+(guide.point(i)-player_pos)*scale_m
		var q:Vector2=center+(guide.point(i+1)-player_pos)*scale_m
		var clipped:=_clip_line(p,q,inner)
		if clipped.size()>=2:draw_line(clipped[0],clipped[1],Color("#5c778d") if i<guide.next_index-1 else Color("#81dbff"),4.5,true)
	var h:=player_heading.normalized()
	var n:=Vector2(-h.y,h.x)
	draw_colored_polygon(PackedVector2Array([center+h*11,center-h*7+n*6,center-h*7-n*6]),Color("#ffe09a"))
	draw_circle(center,2,Color.WHITE)
	draw_string(ThemeDB.fallback_font,Vector2(10,18),"С ↑",HORIZONTAL_ALIGNMENT_LEFT,-1,13,Color("#dce8f1"))
	draw_string(ThemeDB.fallback_font,Vector2(10,size.y-10),"~%d м"%roundi(100.0/scale_m),HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color("#dce8f1"))
func _style()->StyleBoxFlat:
	var st:=StyleBoxFlat.new()
	st.bg_color=Color(0.035,0.06,0.08,0.92)
	st.border_color=Color("#58778b")
	st.set_border_width_all(1)
	st.set_corner_radius_all(10)
	return st

