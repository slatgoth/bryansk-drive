extends SceneTree
const Browser=preload("res://scripts/pdd_browser.gd")
var requested:=""
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	var canvas:=CanvasLayer.new()
	root.add_child(canvas)
	var panel=Browser.new()
	canvas.add_child(panel)
	await process_frame
	var loaded:bool=panel.questions.size()==800 and panel.scenarios.size()==45 and panel.rows.item_count==45
	panel.open()
	var opened:bool=panel.visible
	panel.search.text="12-7"
	panel._search_changed("12-7")
	var pair:bool=panel.mode_select.selected==1 and panel.rows.item_count==1 and panel.current_question_id=="ABM-12-07"
	panel.search.text="билет 1"
	panel._search_changed("билет 1")
	var ticket:bool=panel.rows.item_count==20
	panel.search.text="билет 12 вопрос 7"
	panel._search_changed("билет 12 вопрос 7")
	var named_pair:bool=panel.rows.item_count==1 and panel.current_question_id=="ABM-12-07"
	panel.search.text=""
	panel._search_changed("")
	var all_questions:bool=panel.rows.item_count==800
	panel.mode_select.select(0)
	panel.search.text="трамвай"
	panel._search_changed("трамвай")
	var topic:bool=panel.rows.item_count>0
	panel.practice_requested.connect(func(mode:String): requested=mode)
	panel._show_group("speed_limit")
	var practice_action:bool=panel.actions.get_child_count()>=2
	panel._practice("speed_limit")
	var closed:bool=not panel.visible and requested=="speed_limit"
	panel.open()
	panel._show_group("first_aid")
	var no_invalid_practice:bool=panel.actions.get_child_count()==0
	panel.close()
	var ok:bool=loaded and opened and pair and ticket and named_pair and all_questions and topic and practice_action and closed and no_invalid_practice
	print("PDD_BROWSER loaded=%s opened=%s pair=%s ticket=%s named_pair=%s all_questions=%s topic=%s related_practice=%s closed=%s no_invalid_practice=%s" % [loaded,opened,pair,ticket,named_pair,all_questions,topic,practice_action,closed,no_invalid_practice])
	quit(0 if ok else 1)
