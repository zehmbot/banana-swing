class_name Rules
extends RefCounted
## The movement and scoring of one run. Positions are (distance along the path, height).

enum Mode { CLIMBING, SWINGING, FLYING, FALLING }

# The numbers that change the feel.
const GRAVITY := 20.0
const CLIMB_SPEED := 0.9
const START_HEIGHT := 2.0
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
const TREE_HEIGHT := 11.0
## He can climb to this far below the branch, and always for a moment after gripping.
const BELOW_BRANCH := 1.2
const LEAST_CLIMB := 1.4
const GROUND := 0.5
const BANANA_REACH := 0.95
## The first swings run in slow motion.
const PACE: Array[float] = [0.7, 0.82, 0.92]
## The swing angle that the bananas in the air are laid out for.
const BANANA_RELEASE := 0.3

var course := Course.new()
var mode := Mode.CLIMBING
var at := Vector2(0.0, START_HEIGHT)
var velocity := Vector2.ZERO
## The tree he is on, or the gap he is crossing.
var tree := 0
var angle := 0.0
var spin := 0.0
var vine := 0.0
var climb_limit := 0.0
var score := 0
var trees_crossed := 0
var over := false
## Gap number to a list of {"at": Vector2, "taken": bool}.
var bananas := {}


func _init() -> void:
	climb_limit = _limit_for(0, at.y)
	_lay_bananas()


func press() -> void:
	var branch := lit_branch()
	if branch < 0:
		return
	var hang := course.branch(branch)
	var out := at - hang
	tree = branch
	vine = clampf(out.length(), SHORTEST_VINE, REACH)
	angle = atan2(out.x, -out.y)
	spin = velocity.dot(Vector2(cos(angle), sin(angle))) / vine if mode == Mode.FLYING else 0.0
	mode = Mode.SWINGING


func release() -> void:
	if mode != Mode.SWINGING or over:
		return
	velocity *= RELEASE_BOOST
	mode = Mode.FLYING


## The branch a press would catch now, or -1.
func lit_branch() -> int:
	if over:
		return -1
	match mode:
		Mode.CLIMBING:
			if at.y <= climb_limit and at.distance_to(course.branch(tree)) <= REACH:
				return tree
		Mode.FLYING:
			var ahead := tree if at.x < course.along(tree + 1) else tree + 1
			if at.distance_to(course.branch(ahead)) <= REACH:
				return ahead
	return -1


func step(delta: float) -> void:
	if over:
		return
	var time := delta * (PACE[trees_crossed] if trees_crossed < PACE.size() else 1.0)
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
	if at.y <= GROUND:
		at.y = GROUND
		over = true
	elif mode != Mode.FALLING:
		_pick_bananas()


func _climb(time: float) -> void:
	velocity = Vector2(0.0, CLIMB_SPEED)
	at.y += CLIMB_SPEED * time
	if at.y > climb_limit:
		mode = Mode.FALLING
		velocity = Vector2(0.0, -2.0)


func _swing(time: float) -> void:
	var branch := course.branch(tree)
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
	if at.y < LOWEST_GRIP or at.y > TREE_HEIGHT or absf(at.x - course.along(target)) > GRIP:
		return
	# Swinging back past his own trunk is part of the swing.
	if mode == Mode.SWINGING and target == tree:
		return
	if target > tree:
		trees_crossed += 1
	tree = target
	at.x = course.along(tree)
	mode = Mode.CLIMBING
	velocity = Vector2.ZERO
	climb_limit = _limit_for(tree, at.y)
	_lay_bananas()


func _limit_for(i: int, gripped_at: float) -> float:
	return minf(TREE_HEIGHT, maxf(course.branch(i).y - BELOW_BRANCH, gripped_at + LEAST_CLIMB))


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
		if bananas.has(gap):
			continue
		var trunk := course.along(gap)
		var top := course.branch(gap).y
		var places: Array[Vector2] = [Vector2(trunk, top - 3.2), Vector2(trunk, top - 2.0)]
		var flight := flight_path(gap, top - 4.5, BANANA_RELEASE)
		for part: float in [0.25, 0.5, 0.75]:
			if not flight.is_empty():
				places.append(flight[int(part * (flight.size() - 1))])
		bananas[gap] = places.map(func(p: Vector2) -> Dictionary: return {"at": p, "taken": false})


## Where he flies when he swings from this height and lets go at this angle.
func flight_path(gap: int, height: float, let_go: float) -> Array[Vector2]:
	var branch := course.branch(gap)
	var out := Vector2(course.along(gap), height) - branch
	var length := clampf(out.length(), SHORTEST_VINE, REACH)
	var a := atan2(out.x, -out.y)
	var w := 0.0
	var room := course.along(gap + 1) - GRIP - 0.2 - branch.x
	var widest := minf(WIDEST_SWING, asin(clampf(room / length, 0.0, 1.0)))
	const TICK := 1.0 / 60.0
	for i in 600:
		w -= GRAVITY / length * sin(a) * TICK
		if w * w * length / (2.0 * GRAVITY) + 1.0 - cos(a) < 1.0 - cos(widest):
			w += (1.0 if w >= 0.0 else -1.0) * PUMP / length * TICK
		a += w * TICK
		if w > 0.0 and a >= let_go:
			break
	var p := branch + Vector2(sin(a), -cos(a)) * length
	var v := Vector2(cos(a), sin(a)) * w * length * RELEASE_BOOST
	var path: Array[Vector2] = [p]
	while p.x < course.along(gap + 1) - GRIP and p.y > GROUND:
		v.y -= GRAVITY * TICK
		p += v * TICK
		path.append(p)
	return path
