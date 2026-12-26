extends Node3D
## Joins the rules, the drawing, the sounds and the one button.

enum Screen { START, PLAY, END }

## A moment after losing in which presses are ignored.
const RESTART_PAUSE := 0.25

var screen := Screen.START
var rules := Rules.new()
var world := World.new()
var hud := Hud.new()
var sfx := Sfx.new()
var best_path := Best.PATH
var best := 0
var paused := false
var muted := false
var _held := {}
var _ended_for := 0.0


func _ready() -> void:
	# Testers can repeat a run by opening the browser version with ?seed=12.
	if OS.has_feature("web"):
		var asked := str(JavaScriptBridge.eval("new URLSearchParams(location.search).get('seed') || ''", true))
		if asked.is_valid_int():
			rules = Rules.of_seed(asked.to_int())
	# This node keeps listening while the tree is paused; the jungle and its sounds stand still.
	process_mode = Node.PROCESS_MODE_ALWAYS
	world.process_mode = Node.PROCESS_MODE_PAUSABLE
	sfx.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(world)
	add_child(sfx)
	add_child(hud)
	hud.pause_pressed.connect(func() -> void: _set_paused(not paused))
	hud.sound_pressed.connect(_toggle_sound)
	best = Best.read(best_path)
	world.start(rules)
	hud.show_start(best)


func _physics_process(delta: float) -> void:
	if paused:
		return
	if screen == Screen.PLAY:
		var mode := rules.mode
		var score := rules.score
		rules.step(delta)
		_sound_since(mode, score)
		hud.set_score(rules.score)
		if rules.over:
			_end()
	elif screen == Screen.END:
		_ended_for += delta
	world.update(delta)


func _unhandled_input(event: InputEvent) -> void:
	var source := ""
	if event is InputEventKey:
		if event.pressed and not event.echo:
			match event.keycode:
				KEY_P, KEY_ESCAPE:
					_set_paused(not paused)
				KEY_M:
					_toggle_sound()
		if event.keycode == KEY_SPACE and not event.echo:
			source = "space"
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		source = "mouse"
	if source.is_empty():
		return
	# Nothing pressed or lifted during a pause reaches the monkey.
	if event.is_pressed():
		_held[source] = true
		if not paused:
			_press()
	else:
		_held.erase(source)
		if _held.is_empty() and not paused:
			_release()


func _notification(what: int) -> void:
	# A run cut short by closing the window still counts.
	if what == NOTIFICATION_WM_CLOSE_REQUEST and rules.score > best:
		Best.write(best_path, rules.score)
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_held.clear()
		_set_paused(true)


## Only a run can be paused.
func _set_paused(value: bool) -> void:
	if screen != Screen.PLAY or value == paused:
		return
	paused = value
	get_tree().paused = value
	if paused:
		hud.show_pause()
	else:
		hud.show_play()


func _toggle_sound() -> void:
	muted = not muted
	AudioServer.set_bus_mute(0, muted)
	hud.show_muted(muted)


func _press() -> void:
	match screen:
		Screen.START:
			_play()
		Screen.PLAY:
			var mode := rules.mode
			rules.press()
			_sound_since(mode, rules.score)
		Screen.END:
			if _ended_for >= RESTART_PAUSE:
				rules = Rules.new()
				world.start(rules)
				_play()


func _release() -> void:
	if screen != Screen.PLAY:
		return
	var mode := rules.mode
	rules.release()
	_sound_since(mode, rules.score)


## Plays what has just happened, given how things were a moment ago.
func _sound_since(mode: Rules.Mode, score: int) -> void:
	if rules.score > score:
		sfx.play("banana")
	if rules.mode != mode:
		match rules.mode:
			Rules.Mode.SWINGING:
				sfx.play("grab")
			Rules.Mode.FLYING:
				sfx.play("release")
			Rules.Mode.CLIMBING:
				sfx.play("grip")
			Rules.Mode.FALLING:
				sfx.play("fall")
	# A missed flight reaches the ground without ever turning into a fall.
	if rules.over and rules.mode != Rules.Mode.FALLING:
		sfx.play("fall")


func _play() -> void:
	screen = Screen.PLAY
	world.greeting = false
	hud.set_score(rules.score)
	hud.show_play()


func _end() -> void:
	screen = Screen.END
	_ended_for = 0.0
	var new_best := rules.score > best
	if new_best:
		best = rules.score
		Best.write(best_path, best)
	hud.show_end(rules.score, best, new_best)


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
		"paused": paused,
		"muted": muted,
		"score": rules.score,
		"best": best,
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
