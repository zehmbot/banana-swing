class_name Rules
extends RefCounted
## The movement and scoring of one run. Positions are (distance along the path, height).

enum Mode { CLIMBING, SWINGING, FLYING, FALLING }

# The numbers that change the feel.
const GRAVITY := 20.0
const CLIMB_SPEED := 1.1
const START_HEIGHT := 2.2
## Arriving high up, he slides down to this far below the lowest branch.
const SETTLE_BELOW := 2.6
const SLIDE_SPEED := 7.0
## How far from a branch he can still catch it.
const REACH := 5.8
const SHORTEST_VINE := 2.0
## Speed gained each second while holding on, until the swing is big enough.
const PUMP := 5.0
const WIDEST_SWING := 1.15
const RELEASE_BOOST := 1.1
## How near a trunk he must pass to grip it.
const GRIP := 0.8
const LOWEST_GRIP := 0.8
## He can climb to this far below the highest branch.
const BELOW_BRANCH := 1.2
## Climbing this far past the lower branch of two, he reaches for the top one.
const PAST_BRANCH := 0.2
const GROUND := 0.5
const BANANA_REACH := 0.95
## The first swings run in slow motion.
const PACE: Array[float] = [0.7, 0.82, 0.92]
const TICK := 1.0 / 60.0

var course: Course
var mode := Mode.CLIMBING
var at := Vector2(0.0, START_HEIGHT)
var velocity := Vector2.ZERO
## The tree he is on, or the gap he is crossing.
var tree := 0
## The branch of that gap that he holds.
var held := 0
var angle := 0.0
var spin := 0.0
var vine := 0.0
var score := 0
var trees_crossed := 0
var over := false
## Gap number to a list of {"at": Vector2, "taken": bool}.
var bananas := {}


func _init(on: Course = null) -> void:
	course = on if on else Course.new()
	# A course makes its own Rules to try out a gap, which must not grow it further.
	if not on:
		_lay_bananas()


static func of_seed(fixed_seed: int) -> Rules:
	var rules := Rules.new(Course.new(fixed_seed))
	rules._lay_bananas()
	return rules


func press() -> void:
	var gap := lit_branch()
	if gap < 0:
		return
	held = target_branch(gap)
	var out := at - course.branch(gap, held)
	tree = gap
	vine = clampf(out.length(), SHORTEST_VINE, REACH)
	angle = atan2(out.x, -out.y)
	spin = velocity.dot(Vector2(cos(angle), sin(angle))) / vine if mode == Mode.FLYING else 0.0
	mode = Mode.SWINGING


func release() -> void:
	if mode != Mode.SWINGING or over:
		return
	velocity *= RELEASE_BOOST
	mode = Mode.FLYING


## The gap whose branch a press would catch now, or -1.
func lit_branch() -> int:
	if over:
		return -1
	var gap := -1
	if mode == Mode.CLIMBING and at.y <= climb_limit():
		gap = tree
	elif mode == Mode.FLYING:
		gap = tree if at.x < course.along(tree + 1) else tree + 1
	if gap >= 0 and at.distance_to(course.branch(gap, target_branch(gap))) <= REACH:
		return gap
	return -1


## The branch of a gap that a press would go for.
func target_branch(gap: int) -> int:
	if mode == Mode.CLIMBING and at.y > course.branch(gap).y + PAST_BRANCH:
		return course.branch_count(gap) - 1
	var best := 0
	for k in range(1, course.branch_count(gap)):
		if at.distance_to(course.branch(gap, k)) < at.distance_to(course.branch(gap, best)):
			best = k
	return best


func climb_limit() -> float:
	return course.branch(tree, course.branch_count(tree) - 1).y - BELOW_BRANCH


func step(delta: float) -> void:
	if over:
		return
	var time := delta * (PACE[trees_crossed] if trees_crossed < PACE.size() else 1.0)
	var from := tree
	match mode:
		Mode.CLIMBING:
			_climb(time)
		Mode.SWINGING:
			_swing(time)
		Mode.FLYING:
			_fly(time)
		Mode.FALLING:
			velocity.y -= GRAVITY * time
			at += velocity * time
	if tree != from:
		_lay_bananas()
	if at.y <= GROUND:
		at.y = GROUND
		over = true
	elif mode != Mode.FALLING:
		_pick_bananas()


func _climb(time: float) -> void:
	var settle := course.branch(tree).y - SETTLE_BELOW
	if velocity.y < 0.0 and at.y > settle:
		at.y = maxf(settle, at.y - SLIDE_SPEED * time)
		# A position is stored less precisely than settle, so it may never equal it.
		if is_equal_approx(at.y, settle):
			velocity = Vector2.ZERO
		return
	velocity = Vector2(0.0, CLIMB_SPEED)
	at.y += CLIMB_SPEED * time
	if at.y > climb_limit():
		mode = Mode.FALLING
		velocity = Vector2(0.0, -2.0)


func _swing(time: float) -> void:
	var branch := course.branch(tree, held)
	var room := course.along(tree + 1) - GRIP - 0.2 - branch.x
	var widest := minf(WIDEST_SWING, asin(clampf(room / vine, 0.0, 1.0)))
	spin -= GRAVITY / vine * sin(angle) * time
	var height_now := spin * spin * vine / (2.0 * GRAVITY) + 1.0 - cos(angle)
	if height_now < 1.0 - cos(widest):
		spin += (1.0 if spin >= 0.0 else -1.0) * PUMP / vine * time
	angle += spin * time
	at = branch + Vector2(sin(angle), -cos(angle)) * vine
	velocity = Vector2(cos(angle), sin(angle)) * spin * vine
	_try_grip()


func _fly(time: float) -> void:
	velocity.y -= GRAVITY * time
	at += velocity * time
	_try_grip()


func _try_grip() -> void:
	var target := tree + 1 if velocity.x > 0.0 else tree
	if at.y < LOWEST_GRIP or at.y > course.height(target) or absf(at.x - course.along(target)) > GRIP:
		return
	# Swinging back past his own trunk is part of the swing.
	if mode == Mode.SWINGING and target == tree:
		return
	if target > tree:
		trees_crossed += 1
	tree = target
	at.x = course.along(tree)
	mode = Mode.CLIMBING
	# A downward speed marks the slide; the branches of a new tree are read on the next step.
	velocity = Vector2(0.0, -SLIDE_SPEED)


func _pick_bananas() -> void:
	for gap: int in [tree, tree + 1]:
		for banana: Dictionary in bananas.get(gap, []):
			if not banana.taken and at.distance_to(banana.at) <= BANANA_REACH:
				banana.taken = true
				score += 1


func _lay_bananas() -> void:
	for gap: int in bananas.keys():
		if gap < tree - 2:
			bananas.erase(gap)
	for gap in range(tree, tree + 5):
		if not bananas.has(gap):
			bananas[gap] = course.bananas(gap).map(
				func(p: Vector2) -> Dictionary: return {"at": p, "taken": false}
			)


## The heights on trunk i from which a branch can be grabbed, lowest and highest included.
func grab_heights(i: int) -> Array[float]:
	var low := course.branch(i)
	var across := low.x - course.along(i)
	var lowest := low.y - sqrt(maxf(REACH * REACH - across * across, 0.0)) + 0.01
	var highest := course.branch(i, course.branch_count(i) - 1).y - BELOW_BRANCH - 0.01
	var steps := maxi(ceili((highest - lowest) / 0.4), 1)
	var heights: Array[float] = []
	for n in steps + 1:
		heights.append(lerpf(lowest, highest, float(n) / steps))
	if course.branch_count(i) > 1:
		# Either side of where the grab moves to the top branch.
		heights.append_array([low.y + PAST_BRANCH, low.y + PAST_BRANCH + 0.01])
	return heights


## Grabs from this height on trunk i and tries letting go at every moment. Returns the releases,
## as (at, velocity), of the first run of moments long enough to reach the next tree,
## or else of the longest one.
func release_window(i: int, height: float) -> Array[Vector4]:
	var swinger := Rules.new(course)
	swinger.tree = i
	swinger.at = Vector2(course.along(i), height)
	swinger.press()
	var best: Array[Vector4] = []
	var run: Array[Vector4] = []
	for tick in 240:
		if swinger.mode != Mode.SWINGING:
			break
		swinger._swing(TICK)
		if swinger._lands_across():
			run.append(Vector4(swinger.at.x, swinger.at.y, swinger.velocity.x, swinger.velocity.y))
			continue
		if run.size() > best.size():
			best = run
		if best.size() >= course.window_needed(i):
			return best
		run = []
	return run if run.size() > best.size() else best


## Whether letting go now ends on the next tree. It works out where each step of _fly would be
## without taking them all, which is quick enough to try out trees while the game runs.
func _lands_across() -> bool:
	if velocity.x <= 0.0:
		return false
	var speed := velocity * RELEASE_BOOST
	var trunk := course.along(tree + 1)
	var top := course.height(tree + 1)
	var n := maxi(ceili((trunk - GRIP - at.x) / (speed.x * TICK)), 1)
	while at.x + speed.x * TICK * n <= trunk + GRIP:
		var height := at.y + speed.y * TICK * n - GRAVITY * TICK * TICK * n * (n + 1) * 0.5
		if height <= GROUND:
			return false
		if height >= LOWEST_GRIP and height <= top:
			return true
		n += 1
	return false


## Where he flies after a release that ends on the next tree.
func flight_path(released: Vector4) -> Array[Vector2]:
	var flyer := Rules.new(course)
	flyer.tree = tree
	flyer.at = Vector2(released.x, released.y)
	flyer.velocity = Vector2(released.z, released.w) * RELEASE_BOOST
	flyer.mode = Mode.FLYING
	var path: Array[Vector2] = []
	var end := course.along(tree + 1) + GRIP
	while flyer.mode == Mode.FLYING and flyer.at.y > GROUND and flyer.at.x < end:
		path.append(flyer.at)
		flyer._fly(TICK)
	return path
