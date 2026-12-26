class_name Monkey
extends Node3D
## The monkey, facing -Z, with his middle at the origin.

var _body := Node3D.new()
var _arms: Array[Node3D] = []
var _tail: Array[MeshInstance3D] = []
var _time := 0.0


func _ready() -> void:
	add_child(_body)
	var fur := Palette.matte(Palette.COCOA)
	var skin := Palette.matte(Palette.TAN)
	var dark := Palette.matte(Palette.DARK_PLUM)
	Palette.shape(_body, Palette.ball(0.34), fur, Vector3(0, -0.1, 0)).scale = Vector3(1, 1.25, 0.95)
	Palette.shape(_body, Palette.ball(0.22), skin, Vector3(0, -0.13, -0.17))
	Palette.shape(_body, Palette.ball(0.31), fur, Vector3(0, 0.45, -0.03))
	Palette.shape(_body, Palette.ball(0.22), skin, Vector3(0, 0.4, -0.18))
	for side: float in [-1.0, 1.0]:
		Palette.shape(_body, Palette.ball(0.16), fur, Vector3(0.32 * side, 0.55, 0))
		Palette.shape(_body, Palette.ball(0.1), skin, Vector3(0.36 * side, 0.55, -0.08))
		Palette.shape(_body, Palette.ball(0.05), dark, Vector3(0.1 * side, 0.5, -0.38))
		var arm := Node3D.new()
		arm.position = Vector3(0.27 * side, 0.1, 0)
		_body.add_child(arm)
		Palette.shape(arm, Palette.rod(0.08, 0.1, 0.55), fur, Vector3(0, 0.27, 0))
		Palette.shape(arm, Palette.ball(0.11), skin, Vector3(0, 0.55, 0))
		_arms.append(arm)
		Palette.shape(_body, Palette.ball(0.14), fur, Vector3(0.2 * side, -0.55, -0.08))
	for i in 12:
		_tail.append(Palette.shape(self, Palette.ball(0.1 - i * 0.004), fur))


func pose(mode: Rules.Mode, velocity: Vector2, angle: float, delta: float) -> void:
	_time += delta
	var lean := 0.0
	var reach := [0.5, -0.5]
	match mode:
		Rules.Mode.CLIMBING:
			var pull := sin(_time * 7.0) * 0.45
			reach = [0.4 + pull, -0.4 + pull]
		Rules.Mode.SWINGING:
			lean = angle
			reach = [0.1, -0.1]
		Rules.Mode.FLYING:
			lean = -clampf(velocity.x * 0.06, -0.6, 0.6)
			reach = [1.1, -1.1]
		Rules.Mode.FALLING:
			lean = _time * 6.0
			reach = [1.4 + sin(_time * 18.0) * 0.5, -1.4 - sin(_time * 18.0) * 0.5]
	_body.rotation.x = lerp_angle(_body.rotation.x, lean, 1.0 - exp(-14.0 * delta))
	for i in 2:
		_arms[i].rotation.z = reach[i]
	var whip := clampf(velocity.length() * 0.08, 0.15, 0.7)
	var point := Vector3(0, -0.4, 0.25)
	for i in _tail.size():
		var curl := -1.4 + i * 0.36 + sin(_time * 5.0 - i * 0.5) * whip
		point += Vector3(sin(_time * 3.0 - i * 0.4) * 0.03, sin(curl), cos(curl)) * 0.11
		_tail[i].position = point
