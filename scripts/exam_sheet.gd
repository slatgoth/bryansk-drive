extends PanelContainer
signal closed
var prior_mouse:=Input.MOUSE_MODE_VISIBLE
func setup(rules:Dictionary,report:Dictionary)->void:
	process_mode=Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	anchor_left=0.11;anchor_top=0.08;anchor_right=0.89;anchor_bottom=0.92
	var style:=StyleBoxFlat.new()
	style.bg_color=Color("#142335")
	style.border_color=Color("#53788e")
	style.set_border_width_all(2)
	style.set_corner_radius_all(16)
	add_theme_stylebox_override("panel",style)
	var margin:=MarginContainer.new()
	for side in ["top","bottom","left","right"]:margin.add_theme_constant_override("margin_"+side,22)
	add_child(margin)
	var v:=VBoxContainer.new()
	v.add_theme_constant_override("separation",10)
	margin.add_child(v)
	var row:=HBoxContainer.new()
	v.add_child(row)
	var title:=Label.new();title.text="ЭКЗАМЕНАЦИОННЫЙ ЛИСТ • B";title.add_theme_font_size_override("font_size",26);title.size_flags_horizontal=Control.SIZE_EXPAND_FILL;row.add_child(title)
	var button:=Button.new();button.text="Закрыть  [Esc]";row.add_child(button);button.pressed.connect(close)
	var info:=Label.new()
	info.text="Учебная реконструкция • правила на 25.12.2026 • порог 7 баллов\nПорядок площадка → город выбран для тренировки. Настоящий экзамен един, порядок определяет экзаменатор."
	if not report.is_empty():
		info.text+="\nРезультат: "+str(report.get("result","НЕ ЗАВЕРШЁН"))+"  ·  "+str(report.get("points",0))+" баллов  ·  навыки "+str(report.get("checked",{}).size())+"/15"
	info.add_theme_font_size_override("font_size",16);info.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;v.add_child(info)
	var rich:=RichTextLabel.new()
	rich.bbcode_enabled=true;rich.size_flags_vertical=Control.SIZE_EXPAND_FILL;rich.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	rich.add_theme_font_size_override("normal_font_size",18);v.add_child(rich)
	var checked:Dictionary=report.get("checked",{})
	var route:Array=report.get("route",[])
	var body="[color=#8bd4e4][b]15 НАВЫКОВ КАТЕГОРИИ B[/b][/color]\n"
	for id in rules.get("sequence",[]):
		var sk:Dictionary=rules.skills[id]
		var status: String="зачтено" if checked.has(id) else ("не проверено" if route.has(id) else "нет автоматической проверки" if not report.is_empty() else "по регламенту")
		var hue:String="#85d7ad" if checked.has(id) else "#b8c2ce"
		body+="[b]"+str(id)+"  "+str(sk.get("title",""))+"[/b]  [color="+hue+"]"+status+"[/color]"
		if bool(sk.get("conditional",false)):body+=" • при наличии / возможности"
		body+="\n"+str(sk.get("command",""))+"\n"
	body+="\n[color=#8bd4e4][b]ОШИБКИ И БАЛЛЫ[/b][/color]\n"
	for code in rules.get("violations",{}):
		var r:Dictionary=rules.violations[code]
		body+=str(code)+"  "+str(r.title)+" — "+("прекращение" if bool(r.fatal) else str(r.points)+" б.")+"\n"
	if not report.get("journal",[]).is_empty():
		body+="\n[color=#ffcf87][b]ВАШ ЖУРНАЛ[/b][/color]\n"
		for entry:Dictionary in report.journal:body+="%.1f с · %s · %s\n"%[float(entry.time_s),entry.code,entry.title]
	body+="\nНе оцениваются без надёжного контекста: точная приоритетность всех перекрёстков, запрещённые повороты, некоторые городские действия. Не является официальным листом ГИБДД."
	rich.text=body
	prior_mouse=Input.mouse_mode
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
func close()->void:
	Input.mouse_mode=prior_mouse
	closed.emit()
	queue_free()
func _unhandled_key_input(event:InputEvent)->void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_ESCAPE,KEY_F10]:
		get_viewport().set_input_as_handled()
		close()

