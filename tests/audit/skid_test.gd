extends SceneTree
const Car=preload("res://scripts/vehicle.gd")
const SkidRegression=preload("res://scripts/skid_regression.gd")
func _initialize()->void:call_deferred("test")
func test()->void:
	var car:=Car.new();root.add_child(car)
	var test_node:=SkidRegression.new();root.add_child(test_node)
	await test_node.run(car)
