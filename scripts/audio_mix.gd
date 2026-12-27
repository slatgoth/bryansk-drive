extends RefCounted
## A game-only mixer; never touches Windows volume or other apps.
const MASTER: StringName = &"DriveLabSound"
const CATEGORY_GAINS := {&"DriveLabEngine": 0.0, &"DriveLabRoad": 1.5, &"DriveLabCabin": -1.0, &"DriveLabWorld": 0.0}
static var volume:float=0.85
static var muted:bool=false
static var initialized:bool=false

static func ensure() -> void:
	if initialized and AudioServer.get_bus_index(MASTER)>=0:return
	var idx:=_bus(MASTER,&"Master")
	if AudioServer.get_bus_effect_count(idx)==0:
		var limiter:=AudioEffectHardLimiter.new()
		limiter.ceiling_db=-1.0
		limiter.release=0.10
		AudioServer.add_bus_effect(idx,limiter)
	for name: StringName in CATEGORY_GAINS:
		var cat:=_bus(name,MASTER)
		AudioServer.set_bus_volume_db(cat,float(CATEGORY_GAINS[name]))
	var cfg:=ConfigFile.new()
	if cfg.load("user://audio.cfg")==OK:
		volume=clampf(float(cfg.get_value("mix","volume",0.85)),0.0,1.0)
		muted=bool(cfg.get_value("mix","muted",false))
	initialized=true
	_apply()

static func _bus(name:StringName,send:StringName)->int:
	var idx:=AudioServer.get_bus_index(name)
	if idx<0:
		AudioServer.add_bus()
		idx=AudioServer.bus_count-1
		AudioServer.set_bus_name(idx,name)
	AudioServer.set_bus_send(idx,send)
	return idx

static func _apply()->void:
	var idx:=AudioServer.get_bus_index(MASTER)
	if idx<0:return
	AudioServer.set_bus_volume_db(idx,linear_to_db(maxf(volume,0.0001)))
	AudioServer.set_bus_mute(idx,muted or volume<=0.0)

static func set_volume(value:float,persist:bool=true)->void:
	ensure()
	volume=clampf(value,0.0,1.0)
	if volume>0.0:muted=false
	_apply()
	if persist:_save()

static func toggle_mute(persist:bool=true)->void:
	ensure()
	muted=not muted
	_apply()
	if persist:_save()

static func label()->String:
	return "выкл." if muted or volume<=0.0 else "%d%%"%roundi(volume*100.0)

static func _save()->void:
	var cfg:=ConfigFile.new()
	cfg.set_value("mix","volume",volume)
	cfg.set_value("mix","muted",muted)
	cfg.save("user://audio.cfg")

static func status()->Dictionary:
	var idx:=AudioServer.get_bus_index(MASTER)
	var routed:=0
	for name: StringName in CATEGORY_GAINS:
		var i:=AudioServer.get_bus_index(name)
		if i>=0 and AudioServer.get_bus_send(i)==MASTER:routed+=1
	return {"volume":volume,"muted":muted,"buses":routed,"limiter":idx>=0 and AudioServer.get_bus_effect_count(idx)>0 and AudioServer.get_bus_effect(idx,0) is AudioEffectHardLimiter}
