extends SceneTree
## Driven state transitions through the same cabin audio code used by the car.
class MockCar:
	extends Node3D
	var indicator:=0
	var blink_on:=false
	var belt:=false
	var belt_beep_on:=false
	var gear:=0
	var handbrake:=true
	var light_mode:=0
	var wiper_mode:=0
	var wiper_progress:=0.0
	var wiper_direction:=1.0
	var washer_time:=0.0
	var lash_impact:=0.0
	var surface_mode:="dry"
	var camera_external:=false

func _initialize()->void:_run.call_deferred()

func _run()->void:
	var car:=MockCar.new()
	root.add_child(car)
	var audio=preload("res://scripts/vehicle_cabin_audio.gd").new()
	car.add_child(audio)
	audio.setup(car)
	var ok:=true
	ok=ok and audio.status().loaded_clips==18 and audio.status().emitters==10 and audio.status().events.is_empty()
	car.indicator=-1;car.blink_on=true;audio.update(.016)
	car.blink_on=false;audio.update(.42)
	car.blink_on=true;audio.update(.42)
	car.indicator=0;car.blink_on=false;audio.update(.016)
	car.belt=true;audio.update(.016)
	car.belt=false;audio.update(.016)
	car.belt_beep_on=true;audio.update(.016);audio.update(.06)
	car.belt_beep_on=false;audio.update(.8)
	car.belt_beep_on=true;audio.update(.016)
	car.gear=1;audio.update(.016);audio.update(.016)
	car.gear=0;audio.update(.3)
	car.handbrake=false;audio.update(.016)
	car.handbrake=true;audio.update(.016)
	car.light_mode=2;audio.update(.016)
	car.wiper_mode=2;audio.update(.016)
	car.wiper_progress=.04;audio.update(.016)
	car.wiper_progress=1.0;car.wiper_direction=-1.0;audio.update(.86)
	car.wiper_progress=0.0;car.wiper_direction=1.0;audio.update(.86)
	car.surface_mode="wet";car.wiper_mode=3;audio.update(.016)
	car.wiper_progress=.04;audio.update(.016)
	var fast_pitch:float=audio.players.wiper.pitch_scale
	car.wiper_progress=1.0;car.wiper_direction=-1.0;audio.update(.54)
	car.washer_time=2.0;audio.update(.016)
	car.washer_time=1.9;audio.update(.1)
	car.lash_impact=.55;audio.update(.016);car.lash_impact=.9;audio.update(.3)
	car.lash_impact=.1;audio.update(.3)
	car.lash_impact=.8;audio.update(.016)
	audio.horn();audio.horn();audio.update(.25);audio.horn()
	var expected:Dictionary={"relay_tick":2,"relay_tock":1,"stalk_click":2,"belt_latch":1,"belt_release":1,"belt_warning":2,"gear_select":1,"gear_neutral":1,"handbrake_release":1,"handbrake_pull":1,"switch_click":3,"wiper_out":1,"wiper_back":1,"wiper_out_wet":1,"wiper_back_wet":1,"washer_spray":1,"drivetrain_clunk":2,"horn":2}
	var counts:Dictionary=audio.status().events
	for clip in expected:
		if counts.get(clip,0)!=expected[clip]:
			print("CABIN AUDIO COUNT MISMATCH ",clip," expected=",expected[clip]," actual=",counts.get(clip,0))
			ok=false
	ok=ok and absf(fast_pitch-.88*1.85)<.02
	var before:float=audio.players.relay.volume_db
	car.camera_external=true;audio.update(.5)
	var exterior_delta:float=audio.players.relay.volume_db-before
	ok=ok and is_equal_approx(exterior_delta,-8.0) and audio.status().perspective=="outside"
	# Reset many states without replaying the old events.
	car.indicator=2;car.belt=true;car.gear=3;car.handbrake=false;audio.reset_state();audio.update(.016)
	ok=ok and audio.status().events==counts
	print("CABIN AUDIO clips=",audio.status().loaded_clips," emitters=",audio.status().emitters," counts=",audio.status().events," fast_pitch=",fast_pitch," exterior_db=",exterior_delta," RESULT=",ok)
	quit(0 if ok else 1)
