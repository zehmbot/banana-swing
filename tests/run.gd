extends SceneTree
## Run with: godot --headless --script res://tests/run.gd

const TICK := 1.0 / 60.0
const SAVE := "user://test_best.txt"

var _failures := 0


func _init() -> void:
	_test_grab_and_release()
	_test_crossing()
	_test_scoring()
	_test_slip()
	_test_high_landing()
	_test_top_branch()
	_test_later_swings()
	_test_miss()
	_test_courses()
	_test_saving()
	await _test_restart()
	_test_pause()
	_test_mute()
	_test_best_shown()
	_test_closing()
	await _test_buttons()
	await _test_jungle()
	DirAccess.remove_absolute(SAVE)
	quit(1 if _failures else 0)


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
		good = good + 1 if rules._lands_across() else 0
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


func _test_high_landing() -> void:
	var stuck := 0
	for seed_number in 20:
		var rules := Rules.of_seed(seed_number)
		rules.tree = 3
		rules.at = Vector2(rules.course.along(3), rules.course.branch(3).y + 0.5)
		rules.velocity = Vector2(0.0, -Rules.SLIDE_SPEED)
		for i in 600:
			rules.step(TICK)
		if rules.mode == Rules.Mode.CLIMBING:
			stuck += 1
	check(stuck == 0, "after a high landing he slides, then climbs on (%d stuck)" % stuck)


## Climbs every trunk with two branches and grabs just before he would slip.
func _test_top_branch() -> void:
	var trunks := 0
	var missed := 0
	for seed_number in 6:
		var course := Course.new(seed_number)
		for i in 15:
			if course.branch_count(i) == 1:
				continue
			var rules := Rules.new(course)
			rules.tree = i
			rules.at = Vector2(course.along(i), course.branch(i).y - Rules.SETTLE_BELOW)
			while rules.at.y < rules.climb_limit() - 0.05:
				rules.step(TICK)
			var lit := rules.lit_branch() == i and rules.target_branch(i) == 1
			rules.press()
			trunks += 1
			if not lit or rules.held != 1:
				missed += 1
	check(trunks > 0 and missed == 0, "past the bunch the top branch lights and is grabbed (%d of %d did not)" % [missed, trunks])


## The longest run of good moments to let go, for each of the first forward swings.
func _windows(rules: Rules, swings: int) -> Array[int]:
	var windows: Array[int] = []
	var run := 0
	var best := 0
	var forward := false
	for tick in 1200:
		rules._swing(TICK)
		if rules.mode != Rules.Mode.SWINGING or windows.size() == swings:
			break
		if rules.spin > 0.0:
			forward = true
			run = run + 1 if rules._lands_across() else 0
			best = maxi(best, run)
		elif forward:
			windows.append(best)
			forward = false
			run = 0
			best = 0
	return windows


func _test_later_swings() -> void:
	var poor := 0
	var grabs := 0
	for seed_number in 4:
		var course := Course.new(seed_number)
		var trial := Rules.new(course)
		for i in 15:
			for height: float in trial.grab_heights(i):
				var rules := Rules.new(course)
				rules.tree = i
				rules.at = Vector2(course.along(i), height)
				rules.press()
				var windows := _windows(rules, 5)
				grabs += 1
				if windows.size() < 5 or windows.min() < Course.WINDOW:
					poor += 1
	check(poor == 0, "every forward swing has a fair moment to let go (%d of %d grabs did not)" % [poor, grabs])
	_test_swings_after_a_catch()


## Lets go at various moments, catches the same branch again in the air and holds on.
func _test_swings_after_a_catch() -> void:
	var poor := 0
	var catches := 0
	for let_go in range(8, 150, 8):
		for flown in range(8, 40, 8):
			var rules := Rules.new(Course.new(1))
			rules.press()
			for i in let_go:
				rules._swing(TICK)
			rules.release()
			for i in flown:
				rules._fly(TICK)
			# A catch on the way forward starts part of the way through a swing.
			if rules.mode != Rules.Mode.FLYING or rules.lit_branch() != 0:
				continue
			rules.press()
			var part := rules.spin > 0.0
			var windows := _windows(rules, 4)
			if part:
				windows.pop_front()
			# Swinging straight onto the next trunk is a crossing too.
			if rules.mode == Rules.Mode.CLIMBING:
				continue
			catches += 1
			if windows.is_empty() or windows.min() < Course.WINDOW:
				poor += 1
	check(catches > 0 and poor == 0, "so has every swing after a catch (%d of %d did not)" % [poor, catches])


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
	var game := _open_game()
	await process_frame
	var press := _key(KEY_SPACE)
	var lift := _key(KEY_SPACE, false)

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
	game.free()


## A new game that keeps its best count away from the player's own.
func _open_game() -> Node:
	var game: Node = load("res://scenes/main.tscn").instantiate()
	game.best_path = SAVE
	root.add_child(game)
	return game


func _key(code: Key, pressed := true) -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = pressed
	return event


func _test_saving() -> void:
	DirAccess.remove_absolute(SAVE)
	check(Best.read(SAVE) == 0, "a missing save file counts as zero")
	Best.write(SAVE, 37)
	check(Best.read(SAVE) == 37, "the best count is saved")
	for damaged: String in ["", "banana", "-5", "12abc", "99999999999999999999"]:
		FileAccess.open(SAVE, FileAccess.WRITE).store_string(damaged)
		check(Best.read(SAVE) == 0, "a damaged save file counts as zero: '%s'" % damaged)
	var binary := FileAccess.open(SAVE, FileAccess.WRITE)
	binary.store_buffer(PackedByteArray([255, 0, 128]))
	binary.close()
	check(Best.read(SAVE) == 0, "a save file of stray bytes counts as zero")


func _test_pause() -> void:
	var game := _open_game()
	game._unhandled_input(_key(KEY_P))
	check(not game.state().paused, "the start screen cannot be paused")
	for i in 2:
		game._unhandled_input(_key(KEY_SPACE))
		game._unhandled_input(_key(KEY_SPACE, false))
	game._unhandled_input(_key(KEY_SPACE))
	game._physics_process(TICK)
	check(game.state().mode == "swinging", "holding swings him")
	game._unhandled_input(_key(KEY_P))
	var before: Dictionary = game.state()
	game._unhandled_input(_key(KEY_SPACE, false))
	game._unhandled_input(_key(KEY_SPACE))
	for i in 60:
		game._physics_process(TICK)
	var after: Dictionary = game.state()
	check(after.paused and after.monkey == before.monkey and after.speed == before.speed, "everything stands still while paused")
	game._unhandled_input(_key(KEY_ESCAPE))
	check(not game.state().paused and game.state().mode == "swinging", "continuing keeps the same swing")
	game._physics_process(TICK)
	check(game.state().swing_angle != before.swing_angle, "the swing carries on")
	game.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(game.state().paused, "losing focus pauses")
	game._set_paused(false)
	game.free()


func _test_mute() -> void:
	var game := _open_game()
	game._unhandled_input(_key(KEY_M))
	check(game.state().muted and AudioServer.is_bus_mute(0), "M silences every effect")
	game._unhandled_input(_key(KEY_M))
	check(not game.state().muted and not AudioServer.is_bus_mute(0), "M brings the sound back")
	game.hud.sound_pressed.emit()
	check(game.state().muted, "the sound button mutes too")
	game.hud.sound_pressed.emit()
	game.free()


func _click(button: Button) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = button.get_global_rect().get_center()
		event.global_position = event.position
		root.push_input(event, true)


func _test_buttons() -> void:
	var game := _open_game()
	game._unhandled_input(_key(KEY_SPACE))
	game._unhandled_input(_key(KEY_SPACE, false))
	await process_frame
	_click(game.hud._pause)
	check(game.state().paused and game.state().mode == "climbing", "the Pause button pauses without grabbing")
	_click(game.hud._pause)
	check(not game.state().paused and game.state().mode == "climbing", "the Continue button continues without grabbing")
	_click(game.hud._sound)
	check(game.state().muted and game.state().mode == "climbing", "the sound button mutes without grabbing")
	_click(game.hud._sound)
	game.free()


func _test_best_shown() -> void:
	Best.write(SAVE, 2)
	var game := _open_game()
	game._unhandled_input(_key(KEY_SPACE))
	game.rules.score = 5
	game.rules.mode = Rules.Mode.FALLING
	game.rules.at.y = Rules.GROUND
	game._physics_process(TICK)
	check(game.hud._lines.text.begins_with("New best: 5"), "a new best shows on the end screen")
	game.free()
	var reopened := _open_game()
	check(reopened.state().best == 5, "the best count is still there after reopening")
	reopened.free()


func _test_closing() -> void:
	Best.write(SAVE, 2)
	var game := _open_game()
	game._unhandled_input(_key(KEY_SPACE))
	game.rules.score = 7
	game.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	check(Best.read(SAVE) == 7, "closing mid-run keeps a new best")
	game.free()


## Whether any trunk or leaves stand between the camera and a place.
func _screened(world: World, place: Vector3) -> bool:
	for tree: Dictionary in world._trees.values():
		for mesh: MeshInstance3D in tree.node.get_children():
			if mesh in tree.limbs:
				continue
			var back := mesh.global_transform.affine_inverse()
			if mesh.get_aabb().intersects_segment(back * world._camera.position, back * place) != null:
				return true
	return false


func _test_jungle() -> void:
	var world := World.new()
	root.add_child(world)
	await process_frame
	var clear := true
	var lit := true
	for s in 8:
		var rules := Rules.of_seed(s)
		world.start(rules)
		var course := rules.course
		for i in 15:
			var places: Array[Vector2] = []
			for height: float in rules.grab_heights(i):
				places.append(Vector2(course.along(i), height))
			var climbs := places.size()
			rules.tree = i
			var releases := rules.release_window(i, course.branch(i).y - Rules.SETTLE_BELOW)
			places.append_array(rules.flight_path(releases[releases.size() / 2]))
			for n in places.size():
				rules.tree = i
				rules.mode = Rules.Mode.CLIMBING if n < climbs else Rules.Mode.FLYING
				rules.at = places[n]
				rules.velocity = Vector2(6, 0)
				# No easing, so that each place is framed as if the camera had settled there.
				world.update(0.0)
				var target := rules.target_branch(i)
				var branch := course.to_world(i, course.branch(i, target)) + Vector3(World.LANE, 0, 0)
				var trunk := course.to_world(i, Vector2(course.along(i + 1), rules.at.y)) + Vector3(0.6, 0, 0)
				clear = clear and not (_screened(world, world._monkey.position) or _screened(world, branch) or _screened(world, trunk))
				if n < climbs:
					lit = lit and world._lit == world._trees[i].limbs[target]
	check(clear, "no trunk or leaves hide the monkey, the branch or the next trunk")
	check(lit, "the branch a press would catch is the lit one")

	var rules := Rules.of_seed(1)
	world.start(rules)
	rules.bananas[0][0].taken = true
	world.update(TICK)
	var labels := world._pops.get_children().filter(func(node: Node) -> bool: return node is Label3D)
	check(labels.size() == 1 and labels[0].text == "+1", "a picked banana floats a +1")
	rules.bananas[0][1].taken = true
	world.update(TICK)
	labels = world._pops.get_children().filter(func(node: Node) -> bool: return node is Label3D)
	check(labels.size() == 1 and labels[0].text == "+2", "bananas picked close together share one count")
	world.start(Rules.of_seed(2))
	await process_frame
	check(world._pops.get_child_count() == 0, "a new run starts without the last one's pops")
	world.free()
