extends SceneTree
## Plays through many courses with the game's own buttons and movement.
## Run with: godot --headless --script res://tests/courses.gd -- FIRST_SEED STEP

const RUNS := 200
const TREES := 50


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var failures := 0
	var checked := 0
	for run in range(args[0].to_int(), RUNS, args[1].to_int()):
		var course := Course.new(run)
		for i in TREES:
			var problem := _problem(course, i)
			checked += 1
			if not problem.is_empty():
				print("FAIL seed %d tree %d: %s" % [run, i, problem])
				failures += 1
	print("CHECKED %d" % checked)
	quit(1 if failures else 0)


## What is wrong with gap i, or nothing.
func _problem(course: Course, i: int) -> String:
	var low := course.branch(i).y
	var limit := low if course.branch_count(i) == 1 else course.branch(i, 1).y
	limit -= Rules.BELOW_BRANCH
	var missed := {}
	for banana: Vector2 in course.bananas(i):
		missed[banana] = true
	_climb(course, i, low - Rules.SETTLE_BELOW, missed)
	for height: float in [low - Rules.SETTLE_BELOW, limit - 0.05]:
		if not _can_cross(course, i, height, missed):
			return "cannot be crossed from height %.1f" % height
	return "" if missed.is_empty() else "bananas out of reach: %s" % str(missed.keys())


func _player(course: Course, i: int, height: float) -> Rules:
	var rules := Rules.new(course)
	rules.tree = i
	rules.trees_crossed = 10
	rules.at = Vector2(course.along(i), height)
	rules.bananas = {i: course.bananas(i).map(
		func(p: Vector2) -> Dictionary: return {"at": p, "taken": false}
	)}
	return rules


func _forget_taken(rules: Rules, i: int, missed: Dictionary) -> void:
	for banana: Dictionary in rules.bananas.get(i, []):
		if banana.taken:
			missed.erase(banana.at)


func _climb(course: Course, i: int, height: float, missed: Dictionary) -> void:
	var rules := _player(course, i, height)
	while rules.mode == Rules.Mode.CLIMBING:
		rules.step(Rules.TICK)
	_forget_taken(rules, i, missed)


## Whether enough release moments in a row reach the next tree. Crosses off bananas on the way.
func _can_cross(course: Course, i: int, height: float, missed: Dictionary) -> bool:
	var swinger := _player(course, i, height)
	swinger.press()
	var run := 0
	var best := 0
	for tick in 240:
		if swinger.mode != Rules.Mode.SWINGING:
			break
		swinger.step(Rules.TICK)
		var flyer := _player(course, i, swinger.at.y)
		flyer.at = swinger.at
		flyer.velocity = swinger.velocity
		flyer.angle = swinger.angle
		flyer.mode = swinger.mode
		flyer.release()
		while flyer.velocity.x > 0.0 and flyer.mode == Rules.Mode.FLYING and not flyer.over and flyer.at.x < course.along(i + 1) + Rules.GRIP:
			flyer.step(Rules.TICK)
		if flyer.mode == Rules.Mode.CLIMBING and flyer.tree == i + 1:
			run += 1
			best = maxi(best, run)
			_forget_taken(swinger, i, missed)
			_forget_taken(flyer, i, missed)
		else:
			run = 0
		if best >= course.window_needed(i) and (missed.is_empty() or run == 0):
			break
	return best >= course.window_needed(i)
