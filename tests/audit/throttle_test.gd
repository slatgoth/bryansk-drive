extends SceneTree
const Car=preload("res://scripts/vehicle.gd")
const Test=preload("res://scripts/throttle_regression.gd")
func _initialize()->void:call_deferred("run")
func run()->void:
	var car:=Car.new();root.add_child(car)
	var test:=Test.new();root.add_child(test)
	await test.run(car)
