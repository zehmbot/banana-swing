extends SceneTree
## Run with: godot --headless --script res://tests/run.gd

const TICK := 1.0 / 60.0

var _failures := 0


func _init() -> void:
	_test_grab_and_release()
	_test_crossing()
	_test_scoring()
	_test_slip()
	_test_miss()
	_test_courses()
	_test_restart()


func check(passed: bool, what: String) -> void:
	print("%s %s" % ["PASS" if passed else "FAIL", what])
	if not passed:
		_failures += 1


func _climb_until_lit(rules: Rules) -> void:
	while rules.mode == Rules.Mode.CLIMBING and rules.lit_branch() < 0:
		rules.step(TICK)


## Holds until letting go has reached the next trunk for a few moments, then flies.
func _cross(rules: Rules) -> void:
	_climb_until_lit(rules)
	rules.press()
	var good := 0
	for i in 600:
		rules.step(TICK)
		good = good + 1 if not rules._flight_across().is_empty() else 0
		if good == 16:
			break
	rules.release()
	for i in 600:
		if rules.over or rules.mode == Rules.Mode.CLIMBING:
			break
		rules.step(TICK)


func _test_courses() -> void:
	var first := Course.new(5)
	var again := Course.new(5)
	var other := Course.new(6)
	var same := true
	var different := false
	for i in 30:
		same = same and first.spot(i) == again.spot(i) and first.bananas(i) == again.bananas(i)
		different = different or first.spot(i) != other.spot(i)
	check(same, "a seed repeats its run")
	check(different, "another seed gives another run")
	var short := 0.0
	var wide := 0.0
	for i in 2:
		short = maxf(short, first.along(i + 1) - first.along(i))
	for i in range(25, 35):
		wide += (first.along(i + 1) - first.along(i)) / 10.0
	check(short < 6.3 and wide > 8.5, "later gaps are wider (%.1f, then %.1f)" % [short, wide])


func _test_grab_and_release() -> void:
	var rules := Rules.new()
	check(rules.lit_branch() == 0, "the first branch is lit from the start")
	rules.press()
	check(rules.mode == Rules.Mode.SWINGING, "a press grabs the lit branch")
	rules.press()
	check(rules.lit_branch() == -1, "no branch is lit while he swings")
	for i in 30:
		rules.step(TICK)
	rules.release()
	check(rules.mode == Rules.Mode.FLYING, "letting go makes him fly")
	check(rules.lit_branch() == 0, "the branch just left can be caught again in flight")
	rules.press()
	check(rules.mode == Rules.Mode.SWINGING, "he catches it in flight")

	var far := Rules.new()
	far.at.y = 0.6
	far.press()
	check(far.mode == Rules.Mode.CLIMBING, "a press with no lit branch does nothing")


func _test_crossing() -> void:
	var rules := Rules.new()
	for i in 50:
		_cross(rules)
		if rules.over:
			break
	check(rules.trees_crossed == 50, "he grips fifty trunks in a row (got %d)" % rules.trees_crossed)


func _test_scoring() -> void:
	var rules := Rules.new()
	var banana: Dictionary = rules.bananas[0][0]
	rules.at = banana.at
	rules.step(TICK)
	check(rules.score == 1 and banana.taken, "touching a banana adds one point")
	rules.step(TICK)
	check(rules.score == 1, "a banana counts once")
	var flyer := Rules.new()
	flyer.at.y = flyer.course.branch(0).y - Rules.SETTLE_BELOW
	_cross(flyer)
	check(flyer.score >= 1, "bananas lie along the flight")


func _test_slip() -> void:
	var rules := Rules.new()
	while rules.mode == Rules.Mode.CLIMBING:
		rules.step(TICK)
	check(rules.mode == Rules.Mode.FALLING and rules.lit_branch() == -1, "climbing too high makes him slip")
	for i in 300:
		rules.step(TICK)
	check(rules.over, "the slip ends the run")


func _test_miss() -> void:
	var rules := Rules.new()
	rules.press()
	rules.step(TICK)
	rules.release()
	rules.at = Vector2(3.0, 1.0)
	rules.velocity = Vector2.ZERO
	for i in 120:
		rules.step(TICK)
	check(rules.over and rules.trees_crossed == 0, "missing the trunk ends the run")


func _test_restart() -> void:
	var game: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	var press := InputEventKey.new()
	press.keycode = KEY_SPACE
	press.pressed = true
	var lift: InputEventKey = press.duplicate()
	lift.pressed = false

	game._unhandled_input(press)
	check(game.state().screen == "play", "one press starts the game")
	game._unhandled_input(lift)
	game.rules.mode = Rules.Mode.FALLING
	game.rules.at.y = Rules.GROUND
	game._physics_process(TICK)
	check(game.state().screen == "end", "a fall shows the end screen")
	game._unhandled_input(press)
	check(game.state().screen == "end", "a press at the moment of losing does not restart")
	for i in 30:
		game._physics_process(TICK)
	check(game.state().screen == "end", "a button that is still held does not restart")
	game._unhandled_input(lift)
	game._unhandled_input(press)
	var state: Dictionary = game.state()
	check(state.screen == "play" and state.score == 0 and state.trees_crossed == 0, "a fresh press restarts at once")
	quit(1 if _failures else 0)
