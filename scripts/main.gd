extends Node3D
## Joins the rules, the drawing and the one button.

enum Screen { START, PLAY, END }

## A moment after losing in which presses are ignored.
const RESTART_PAUSE := 0.25

var screen := Screen.START
var rules := Rules.new()
var world := World.new()
var hud := Hud.new()
var _held := {}
var _ended_for := 0.0


func _ready() -> void:
	# Testers can repeat a run by opening the browser version with ?seed=12.
	if OS.has_feature("web"):
		var asked := str(JavaScriptBridge.eval("new URLSearchParams(location.search).get('seed') || ''", true))
		if asked.is_valid_int():
			rules = Rules.of_seed(asked.to_int())
	add_child(world)
	add_child(hud)
	world.start(rules)
	hud.show_start()


func _physics_process(delta: float) -> void:
	if screen == Screen.PLAY:
		rules.step(delta)
		hud.set_score(rules.score)
		if rules.over:
			screen = Screen.END
			_ended_for = 0.0
			hud.show_end(rules.score)
	elif screen == Screen.END:
		_ended_for += delta
	world.update(delta)


func _unhandled_input(event: InputEvent) -> void:
	var source := ""
	if event is InputEventKey and event.keycode == KEY_SPACE and not event.echo:
		source = "space"
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		source = "mouse"
	if source.is_empty():
		return
	if event.is_pressed():
		_held[source] = true
		_press()
	else:
		_held.erase(source)
		if _held.is_empty():
			rules.release()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_held.clear()
		rules.release()


func _press() -> void:
	match screen:
		Screen.START:
			_play()
		Screen.PLAY:
			rules.press()
		Screen.END:
			if _ended_for >= RESTART_PAUSE:
				rules = Rules.new()
				world.start(rules)
				_play()


func _play() -> void:
	screen = Screen.PLAY
	hud.set_score(rules.score)
	hud.show_play()


func state() -> Dictionary:
	var course := rules.course
	var trunks := []
	var branches := []
	var bananas := []
	for i in range(rules.tree, rules.tree + 3):
		var spot := course.spot(i)
		trunks.append({"tree": i, "x": spot.x, "z": spot.y, "along": course.along(i)})
		for k in course.branch_count(i):
			var branch := course.branch(i, k)
			branches.append({"gap": i, "along": branch.x, "height": branch.y})
		for banana: Dictionary in rules.bananas.get(i, []):
			if not banana.taken:
				bananas.append({"along": banana.at.x, "height": banana.at.y})
	var place := course.to_world(rules.tree, rules.at)
	return {
		"screen": Screen.keys()[screen].to_lower(),
		"score": rules.score,
		"lives": 0 if rules.over else 1,
		"seed": course.seed_number,
		"mode": Rules.Mode.keys()[rules.mode].to_lower(),
		"tree": rules.tree,
		"trees_crossed": rules.trees_crossed,
		"monkey": {"x": place.x + World.LANE, "y": place.y, "z": place.z, "along": rules.at.x},
		"speed": {"forward": rules.velocity.x, "up": rules.velocity.y},
		"swing_angle": rules.angle,
		"lit_branch": rules.lit_branch(),
		"trunks": trunks,
		"branches": branches,
		"bananas": bananas,
	}
