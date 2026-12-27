extends PanelContainer
## DriveLab: index of training coverage, not an official PDD exam or a reproduced question bank.

signal practice_requested(mode:String)
signal closed

const DATA_PATH := "res://data/pdd_coverage.json"
const BG := Color("#121b29")
const SURFACE := Color("#1b293d")
const BORDER := Color("#354c68")
const TEXT := Color("#e9f1fb")
const MUTED := Color("#a6bacf")
const ACCENT := Color("#78d8c8")
const WARNING := Color("#ebc78e")

const MODE_TITLE := {
	"city":"Городская практика  [F8]",
	"exam":"Экзамен  [F9]",
	"hill":"Подъём  [2 / 5]",
	"parking_90":"Парковка 90°  [3]",
	"speed_limit":"Ограничение скорости  [4]",
	"parallel":"Параллельная парковка  [F5]",
	"turnaround":"Разворот  [F12]"
}
# These are related existing exercises only, not claims that a given source question is covered.
const PRACTICE_BY_GROUP := {
	"speed_limit":["speed_limit","city"],
	"residential":["speed_limit","city"],
	"prohibition_sign":["speed_limit","city"],
	"traffic_signal":["city"], "junction_regulated":["city","exam"],
	"junction_equal":["city","exam"], "junction_main":["city","exam"],
	"junction_misc":["city","exam"], "priority_sign":["city"], "pedestrian":["city"],
	"lane_change":["city"], "lane_position":["city"], "turn_position":["city"],
	"enter_road":["city"], "turn_reverse":["turnaround","parking_90","parallel"],
	"signal_maneuver":["city","exam"], "maneuver_misc":["parking_90","turnaround","hill"],
	"stopping":["parallel","parking_90"], "safe_control":["hill"]
}
const FLAG_LABELS := {
	"image_context_required":"Требуется сверка исходного изображения",
	"other_vehicle_scope_review":"Упомянут иной тип ТС: уточнить применимость к B",
	"broad_reference_review":"Номер конкретной нормы не установлен",
	"specialist_review":"Нужна специальная проверка нормы/ответа",
	"2026_09_08_document_qr_review":"Уточнить поправку об электронных документах от 08.09.2026"
}
const MODALITY_TITLE := {"driving":"Дорожное действие", "interactive":"Интерактивное обучение", "knowledge":"Отдельная теория"}
var coverage:Dictionary = {}
var scenarios:Dictionary = {}
var questions:Array = []
var search:LineEdit
var mode_select:OptionButton
var rows:ItemList
var count_label:Label
var status_label:Label
var detail:RichTextLabel
var actions:HBoxContainer
var previous_mouse_mode:int = Input.MOUSE_MODE_VISIBLE
var ready_complete:bool = false
var focus_rows:Array = []
var selected_group:String = ""
var current_question_id:String = ""
var is_filtering:bool = false


func _ready() -> void:
	# Large enough for a readable 1080p overlay, anchored proportionally for other displays.
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	anchor_left=0.075
	anchor_right=0.925
	anchor_top=0.085
	anchor_bottom=0.915
	offset_left=0
	offset_top=0
	offset_right=0
	offset_bottom=0
	mouse_filter=Control.MOUSE_FILTER_STOP
	process_mode=Node.PROCESS_MODE_ALWAYS
	theme=_make_theme()
	_build_ui()
	_load_coverage()
	ready_complete=true
	_rebuild_list()
	hide()


func _make_theme() -> Theme:
	var t:=Theme.new()
	t.default_font_size=19
	t.set_color("font_color","Label",TEXT)
	t.set_color("font_color","Button",TEXT)
	t.set_color("font_hover_color","Button",ACCENT)
	t.set_color("font_pressed_color","Button",ACCENT)
	t.set_color("font_color","LineEdit",TEXT)
	t.set_color("font_placeholder_color","LineEdit",MUTED)
	t.set_color("font_color","ItemList",TEXT)
	t.set_color("font_selected_color","ItemList",TEXT)
	t.set_color("default_color","RichTextLabel",TEXT)
	t.set_stylebox("panel","PanelContainer",_style(BG,BORDER,16,24))
	t.set_stylebox("panel","ItemList",_style(SURFACE,BORDER,9,10))
	t.set_stylebox("selected","ItemList",_style(Color("#294e65"),ACCENT,6,6))
	t.set_stylebox("selected_focus","ItemList",_style(Color("#31596a"),ACCENT,6,6))
	t.set_stylebox("hovered","ItemList",_style(Color("#233c50"),BORDER,6,6))
	t.set_stylebox("normal","LineEdit",_style(SURFACE,BORDER,8,13))
	t.set_stylebox("focus","LineEdit",_style(SURFACE,ACCENT,8,13))
	for node_type in ["Button","OptionButton"]:
		t.set_stylebox("normal",node_type,_style(SURFACE,BORDER,8,12))
		t.set_stylebox("hover",node_type,_style(Color("#243d50"),ACCENT,8,12))
		t.set_stylebox("pressed",node_type,_style(Color("#27555b"),ACCENT,8,12))
		t.set_stylebox("focus",node_type,_style(SURFACE,ACCENT,8,12))
	t.set_constant("v_separation","ItemList",5)
	t.set_constant("line_separation","RichTextLabel",6)
	return t


func _style(bg:Color,outline:Color,radius:int,margin:int) -> StyleBoxFlat:
	var b:=StyleBoxFlat.new()
	b.bg_color=bg
	b.border_color=outline
	b.set_border_width_all(1)
	b.set_corner_radius_all(radius)
	b.set_content_margin_all(margin)
	return b


func _label(text:String,size:int,color:Color=TEXT) -> Label:
	var l:=Label.new()
	l.text=text
	l.add_theme_font_size_override("font_size",size)
	l.add_theme_color_override("font_color",color)
	l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	return l


func _build_ui() -> void:
	var layout:=VBoxContainer.new()
	layout.add_theme_constant_override("separation",14)
	add_child(layout)
	var header:=HBoxContainer.new()
	layout.add_child(header)
	var heading:=VBoxContainer.new()
	heading.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	header.add_child(heading)
	heading.add_child(_label("СПРАВОЧНИК ПДД • ABM",29,ACCENT))
	status_label=_label("Загрузка индекса…",17,MUTED)
	heading.add_child(status_label)
	var quit:=Button.new()
	quit.text="Закрыть  [Esc / P]"
	quit.custom_minimum_size=Vector2(185,48)
	quit.pressed.connect(close)
	header.add_child(quit)
	layout.add_child(_label("Это карта тем и проектных упражнений, не официальный набор ответов. Точная редакция билетов на 25.12.2026 не подтверждена.",17,WARNING))
	var filter_bar:=HBoxContainer.new()
	filter_bar.add_theme_constant_override("separation",12)
	layout.add_child(filter_bar)
	search=LineEdit.new()
	search.placeholder_text="Поиск: билет 12 вопрос 7, 12-7, 8.4, трамвай, парковка…"
	search.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	search.custom_minimum_size.y=48
	search.clear_button_enabled=true
	search.text_changed.connect(_search_changed)
	search.text_submitted.connect(_focus_first_result)
	filter_bar.add_child(search)
	mode_select=OptionButton.new()
	mode_select.add_item("45 учебных тем",0)
	mode_select.add_item("800 позиций",1)
	mode_select.item_selected.connect(_mode_changed)
	mode_select.custom_minimum_size=Vector2(235,48)
	filter_bar.add_child(mode_select)
	var body:=HSplitContainer.new()
	body.size_flags_vertical=Control.SIZE_EXPAND_FILL
	body.split_offset=0
	layout.add_child(body)
	var left:=VBoxContainer.new()
	left.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio=0.75
	left.custom_minimum_size.x=420
	left.add_theme_constant_override("separation",8)
	body.add_child(left)
	count_label=_label("",17,MUTED)
	left.add_child(count_label)
	rows=ItemList.new()
	rows.size_flags_vertical=Control.SIZE_EXPAND_FILL
	rows.allow_reselect=true
	rows.item_selected.connect(_row_selected)
	rows.item_activated.connect(_row_activated)
	left.add_child(rows)
	var right:=VBoxContainer.new()
	right.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	right.size_flags_stretch_ratio=1.25
	right.custom_minimum_size.x=540
	right.add_theme_constant_override("separation",12)
	body.add_child(right)
	detail=RichTextLabel.new()
	detail.bbcode_enabled=true
	detail.selection_enabled=true
	detail.scroll_active=true
	detail.size_flags_vertical=Control.SIZE_EXPAND_FILL
	detail.add_theme_font_size_override("normal_font_size",20)
	detail.add_theme_font_size_override("bold_font_size",22)
	right.add_child(detail)
	actions=HBoxContainer.new()
	actions.add_theme_constant_override("separation",8)
	right.add_child(actions)
	layout.add_child(_label("Enter — перейти к результатам  •  ↑/↓ — выбрать строку  •  Esc / P — закрыть  •  Исходные вопросы и иллюстрации не копировались",15,MUTED))


func _load_coverage() -> void:
	if not FileAccess.file_exists(DATA_PATH):
		status_label.text="Индекс отсутствует; проверьте наличие data/pdd_coverage.json в сборке."
		return
	var parsed:Variant=JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
	if not parsed is Dictionary:
		status_label.text="Не удалось прочитать карту покрытия ПДД."
		return
	coverage=parsed
	scenarios=coverage.get("scenarios",{})
	questions=coverage.get("questions",[])
	status_label.text="%d позиций • %d тем • источник 02.09.2026 • карта анализов, не 800 готовых сценариев" % [questions.size(),scenarios.size()]


func open() -> void:
	if visible:
		return
	previous_mouse_mode=Input.mouse_mode
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	show()
	if ready_complete:
		search.grab_focus()


func close() -> void:
	if not visible:
		return
	hide()
	Input.mouse_mode=previous_mouse_mode
	closed.emit()


func _unhandled_key_input(event:InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		close()


func _search_changed(value:String) -> void:
	# Number pairs auto-enter question mode; searching a clause (8.4) remains a topic/text lookup.
	if not is_filtering:
		var pair:=_ticket_pair(value)
		if pair.size()==2 or _ticket_only(value)>0:
			mode_select.select(1)
	_rebuild_list()


func _mode_changed(_index:int) -> void:
	_rebuild_list()


func _ticket_pair(value:String) -> Array:
	var pattern:=RegEx.new()
	pattern.compile("(?i)^\\s*(?:билет\\s*)?(\\d{1,2})\\s*[-/ :№]+\\s*(?:вопрос\\s*)?(\\d{1,2})\\s*$")
	var match_pair:=pattern.search(value)
	if match_pair==null:
		return []
	var ticket:=int(match_pair.get_string(1))
	var question:=int(match_pair.get_string(2))
	if ticket<1 or ticket>40 or question<1 or question>20:
		return []
	return [ticket,question]


func _ticket_only(value:String) -> int:
	var pattern:=RegEx.new()
	pattern.compile("(?i)^\\s*билет\\s*(\\d{1,2})\\s*$")
	var match_ticket:=pattern.search(value)
	if match_ticket==null:
		return 0
	var n:=int(match_ticket.get_string(1))
	return n if n>=1 and n<=40 else 0


func _match(text:String,query:String) -> bool:
	var normal:=text.to_lower()
	for word in query.to_lower().split(" ",false):
		if not normal.contains(word):
			return false
	return true


func _rebuild_list() -> void:
	if rows==null:
		return
	is_filtering=true
	rows.clear()
	focus_rows.clear()
	selected_group=""
	current_question_id=""
	var query:=search.text.strip_edges()
	var pair:=_ticket_pair(query)
	var requested_ticket:=_ticket_only(query)
	if mode_select.selected==0:
		var keys:Array=scenarios.keys()
		keys.sort_custom(func(a,b): return str(scenarios[a].get("rule_summary",""))<str(scenarios[b].get("rule_summary","")))
		var group_counts:Dictionary=coverage.get("stats",{}).get("scenario_counts",{})
		for key in keys:
			var group:Dictionary=scenarios[key]
			var label:=str(group.get("rule_summary",key))
			var haystack:=label+" "+str(group.get("normative_basis",""))+" "+str(group.get("expected_action",""))+" "+str(key)
			if not _match(haystack,query): continue
			rows.add_item("%s  •  %d" % [label,int(group_counts.get(key,0))])
			focus_rows.append({"group":key})
		count_label.text="%d из %d тем • число позиций по шаблону" % [focus_rows.size(),scenarios.size()]
	else:
		for value in questions:
			var q:Dictionary=value
			var ticket:int=int(q.get("ticket",0))
			var question:int=int(q.get("question",0))
			var title:=str((q.get("rule_summary",[]) as Array).front()) if not (q.get("rule_summary",[]) as Array).is_empty() else ""
			var haystack:="билет %d вопрос %d %d-%d %s %s %s %s" % [ticket,question,ticket,question,str(q.get("id","")),title,_join(q.get("normative_references",[])," "),_join(q.get("source_topics",[])," ")]
			if pair.size()==2:
				if ticket!=pair[0] or question!=pair[1]: continue
			elif requested_ticket>0:
				if ticket!=requested_ticket: continue
			elif not _match(haystack,query): continue
			rows.add_item("%02d / %02d   %s" % [ticket,question,title])
			focus_rows.append({"question":q})
		count_label.text="%d из %d позиций • автоматически классифицировано" % [focus_rows.size(),questions.size()]
	is_filtering=false
	if not focus_rows.is_empty():
		rows.select(0)
		_row_selected(0)
	else:
		_clear_actions()
		detail.text="[color=#a6bacf]Нет совпадений. Попробуйте выбрать другой режим поиска или убрать часть запроса.[/color]"


func _join(values:Variant,sep:String) -> String:
	var strings:=PackedStringArray()
	if values is Array:
		for value in values:
			strings.append(str(value))
	return sep.join(strings)


func _focus_first_result(_text:String) -> void:
	if not focus_rows.is_empty():
		rows.grab_focus()
		rows.select(0)
		_row_selected(0)


func _row_activated(index:int) -> void:
	_row_selected(index)
	detail.grab_focus()


func _row_selected(index:int) -> void:
	if index<0 or index>=focus_rows.size():
		return
	var record:Dictionary=focus_rows[index]
	if record.has("group"):
		_show_group(str(record.group))
	else:
		_show_question(record.question)


func _safe(value:Variant) -> String:
	# All text is from locally built dataset; still escape BBCode delimiters.
	return str(value).replace("[","［").replace("]","］")


func _section(title:String,body:Variant) -> String:
	return "\n\n[color=#78d8c8][b]"+title+"[/b][/color]\n"+_safe(body)


func _show_group(key:String) -> void:
	selected_group=key
	current_question_id=""
	var group:Dictionary=scenarios[key]
	var hits:=PackedStringArray()
	for value in questions:
		var q:Dictionary=value
		if key in q.get("scenario_ids",[]):
			hits.append("%02d/%02d" % [int(q.ticket),int(q.question)])
	var text_value:="[font_size=27][b]"+_safe(group.get("rule_summary",key))+"[/b][/font_size]\n[color=#a6bacf]"+str(hits.size())+" позиций • "+_safe(MODALITY_TITLE.get(group.get("modality",""),"Учебная тема"))+"[/color]"
	text_value+=_section("Нормативная основа",group.get("normative_basis",""))
	text_value+=_section("Что отрабатывать",group.get("expected_action",""))
	text_value+=_section("Проверяемость",group.get("verification",""))
	text_value+=_section("Карта билетов / вопросов","; ".join(hits))
	text_value+=_section("Статус","Шаблон разработан как группировка. Индивидуальные условия, рисунки и тесты не проверены; это не подтверждение реализации каждого вопроса.")
	detail.text=text_value
	_set_practice_actions([key])


func _show_question(q:Dictionary) -> void:
	selected_group=str(q.get("scenario_id",""))
	current_question_id=str(q.get("id",""))
	var text_value:="[font_size=27][b]Билет %02d  ·  Вопрос %02d[/b][/font_size]" % [int(q.ticket),int(q.question)]
	text_value+="\n[color=#a6bacf]"+_safe(_join(q.get("source_topics",[])," / "))+"[/color]"
	text_value+=_section("Тема и правило",_join(q.get("rule_summary",[]),"\n"))
	text_value+=_section("Нормативный указатель",_join(q.get("normative_references",[]),"\n"))
	text_value+=_section("Учебное действие",_join(q.get("expected_action",[]),"\n"))
	text_value+=_section("Какие события проверять",_join(q.get("verification",[]),"\n"))
	var flags:=PackedStringArray()
	for flag in q.get("review_flags",[]):
		flags.append("• "+str(FLAG_LABELS.get(flag,flag)))
	text_value+=_section("Что ещё нужно сверить","\n".join(flags) if not flags.is_empty() else "Сверка официального вопроса и актуальной нормы перед привязкой к сцене.")
	text_value+=_section("Статус","Классификация автоматически получена из набора 02.09.2026. Это не текст официального вопроса, не правильный ответ и не подтверждённый индивидуальный сценарий.")
	detail.text=text_value
	_set_practice_actions(q.get("scenario_ids",[]))


func _clear_actions() -> void:
	for child in actions.get_children():
		actions.remove_child(child)
		child.queue_free()


func _set_practice_actions(groups:Array) -> void:
	_clear_actions()
	var modes:Array[String]=[]
	for group in groups:
		for mode in PRACTICE_BY_GROUP.get(group,[]):
			if mode not in modes and modes.size()<3:
				modes.append(mode)
	if modes.is_empty():
		return
	var caption:=_label("Смежная практика:",16,MUTED)
	actions.add_child(caption)
	for mode in modes:
		var b:=Button.new()
		b.text=str(MODE_TITLE.get(mode,mode))
		b.custom_minimum_size.y=46
		b.add_theme_font_size_override("font_size",16)
		b.pressed.connect(_practice.bind(mode))
		actions.add_child(b)


func _practice(mode:String) -> void:
	close()
	practice_requested.emit(mode)
