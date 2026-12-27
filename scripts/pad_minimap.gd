extends Control
# Original schematic of the practice site: destinations, not steering solutions.
var scene:Node
const ROUTES:=[[
	Vector2(-19,1),Vector2(-19,-38),Vector2(-18,-42.5),Vector2(-13,-42.5),Vector2(-10,-42.5)
],[
	Vector2(-8,-45.5),Vector2(-22,-45.5),Vector2(-27,-41),Vector2(-27,-10),Vector2(-23,-3.9),Vector2(5,-3.9),Vector2(24.5,-3.9)
],[
	Vector2(18.75,-3.2),Vector2(25,-3.2),Vector2(28,1),Vector2(28,21.5)
],[
	Vector2(28,24),Vector2(28,46)
]]
const STATIONS:=[Vector2(-19,-16),Vector2(3,-44),Vector2(18.75,-9.5),Vector2(25.25,14),Vector2(28,46)]
const LABELS:=["Подъём","Разворот","90°","Паралл.","Город"]
var style:=StyleBoxFlat.new()
func _ready()->void:
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	style.bg_color=Color(0.035,0.055,0.075,0.93)
	style.border_color=Color("#58778b")
	style.set_border_width_all(1)
	style.set_corner_radius_all(10)
func _process(_dt:float)->void:
	if scene==null or scene.car==null:return
	visible=not scene.city_active and (scene.exam_active or scene.pad_assessment.active) and not scene.help_panel.visible and not scene.diagnostic_panel.visible
	if visible:queue_redraw()
func map_pt(p:Vector2)->Vector2:
	return Vector2(102,106)+p*1.6
func _road(points:Array,width:float,col:Color)->void:
	for i in range(points.size()-1):
		draw_line(map_pt(points[i]),map_pt(points[i+1]),col,width,true)
func _draw()->void:
	if scene==null:return
	draw_style_box(style,Rect2(Vector2.ZERO,size))
	var font:=ThemeDB.fallback_font
	draw_string(font,Vector2(10,18),"ПЛОЩАДКА  •  СХЕМА",HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color("#dce8f1"))
	draw_rect(Rect2(map_pt(Vector2(-33,-50)),Vector2(66,101)*1.6),Color("#354b48"))
	for route in ROUTES:
		_road(route,10.5,Color("#5b686b"))
	_road([Vector2(-10,-44),Vector2(12,-44)],10.5,Color("#5b686b"))
	_road([Vector2(17,-4),Vector2(21,-4)],9,Color("#5b686b"))
	draw_rect(Rect2(map_pt(Vector2(17.5,-12)),Vector2(2.5,5)*1.6),Color("#d8e6e1"),false,1.4)
	draw_rect(Rect2(map_pt(Vector2(24,10.25)),Vector2(2.5,7.5)*1.6),Color("#d8e6e1"),false,1.4)
	var stage:int=scene.pad_assessment.stage
	var next:int=stage
	var transit:bool=scene.get("exam_transit")==true
	if transit:next=int(scene.get("exam_target_stage"))
	for i in range(ROUTES.size()):
		_road(ROUTES[i],2.5,Color("#7fa8ad") if not transit or i!=next-1 else Color("#81dbff"))
	for i in range(STATIONS.size()):
		var p:=map_pt(STATIONS[i])
		draw_circle(p,7.5,Color("#183844") if i!=next else Color("#73d4f1"))
		draw_arc(p,7.5,0,TAU,24,Color("#c1d9e3"),1.0,true)
		draw_string(font,p+Vector2(-3.5,4.0),str(i+1),HORIZONTAL_ALIGNMENT_LEFT,-1,11,Color("#eaf2f4") if i!=next else Color("#102b43"))
	if transit:
		var pts=scene.get("exam_waypoints")
		var idx:int=int(scene.get("exam_waypoint_index"))
		if pts is Array and idx>=0 and idx<pts.size():
			var v:Vector3=pts[idx]
			var marker:=map_pt(Vector2(v.x,v.z))
			draw_arc(marker,10,0,TAU,24,Color("#79e7ff"),2,true)
	var car:Node3D=scene.car
	var wp:=car.global_position
	var mp:=map_pt(Vector2(wp.x,wp.z))
	if Rect2(Vector2(5,24),Vector2(194,164)).has_point(mp):
		var g:Vector3=-car.global_transform.basis.z
		var h:=Vector2(g.x,g.z).normalized()
		var s:=Vector2(-h.y,h.x)
		draw_colored_polygon(PackedVector2Array([mp+h*9,mp-h*5+s*5,mp-h*5-s*5]),Color("#ffe09a"))
	draw_string(font,Vector2(10,204),"%d. %s"%[next+1,LABELS[clampi(next,0,4)]],HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color("#e1eef2"))
