class_name Course
extends RefCounted
## The endless row of trees of one run, grown from its seed. Gap i lies between tree i
## and tree i + 1 and holds a branch, or two where a bunch of bananas waits up the trunk.

## The first gaps are always short, low and without a bunch.
const EASY_GAPS := 2
## Gaps after the easy ones over which the difficulty rises to its limit.
const RAMP := 20.0
## How far along its gap each branch hangs.
const BRANCH_AT := 0.42
## The second branch of a bunch hangs this far above the first.
const HIGHER := 2.4
const BUNCH_CHANCE := 0.3
## Release moments, in 60ths of a second, that must all carry him across.
const EASY_WINDOW := 16
const WINDOW := 9
const TRIES := 40

var seed_number: int

var _random := RandomNumberGenerator.new()
var _along: Array[float] = [0.0]
var _spots: Array[Vector2] = [Vector2.ZERO]
var _branches: Array[PackedFloat32Array] = []
var _bananas: Array[Array] = []


func _init(fixed_seed := -1) -> void:
	seed_number = fixed_seed if fixed_seed >= 0 else randi() % 1000000
	_random.seed = hash(seed_number)


## Distance of tree i along the path.
func along(i: int) -> float:
	_grow(i)
	return _along[i]


## Tree i on the ground, as (x, z).
func spot(i: int) -> Vector2:
	_grow(i)
	return _spots[i]


## How high up the trunk of tree i he can grip it.
func height(i: int) -> float:
	return 10.0 + (hash(Vector2i(seed_number, i)) % 1000) * 0.003


## How many branches gap i has.
func branch_count(i: int) -> int:
	_grow(i + 1)
	return _branches[i].size()


## Branch k of gap i as (distance along the path, height), lowest first.
func branch(i: int, k := 0) -> Vector2:
	_grow(i + 1)
	return Vector2(lerpf(_along[i], _along[i + 1], BRANCH_AT), _branches[i][k])


## Where the bananas of gap i are, as (distance along the path, height).
func bananas(i: int) -> Array:
	_grow(i + 1)
	return _bananas[i]


func window_needed(i: int) -> int:
	return EASY_WINDOW if i < EASY_GAPS else WINDOW


## The place in the world for a distance and height within gap i.
func to_world(i: int, at: Vector2) -> Vector3:
	var t := (at.x - along(i)) / (along(i + 1) - along(i))
	var ground := spot(i).lerp(spot(i + 1), t)
	return Vector3(ground.x, at.y, ground.y)


func _grow(tree: int) -> void:
	while _along.size() <= tree:
		_add_gap()


## Places the next tree, again and again until it can be crossed comfortably.
func _add_gap() -> void:
	var i := _branches.size()
	for attempt in TRIES:
		_place(i, attempt == TRIES - 1)
		if attempt == TRIES - 1 or _crossable(i):
			break
		_along.pop_back()
		_spots.pop_back()
		_branches.pop_back()
	_bananas.append(_lay_bananas(i))


func _place(i: int, plain: bool) -> void:
	var hard := clampf((i - EASY_GAPS + 1) / RAMP, 0.0, 1.0)
	var gap := 6.0 + _random.randf_range(-0.2, 0.2)
	var low := 7.0 + _random.randf_range(0.0, 0.3)
	var side := _random.randf_range(-1.5, 1.5)
	var bunch := false
	if i >= EASY_GAPS:
		gap = 7.0 + 2.5 * hard + _random.randf_range(-0.3, 0.6)
		low = 7.6 + _random.randf_range(-1.0, 1.0) * lerpf(0.4, 1.2, hard)
		side = _random.randf_range(-2.5, 2.5)
		bunch = _random.randf() < BUNCH_CHANCE
	if plain:
		gap = 6.5
		low = 7.4
		bunch = false
	if bunch:
		low = minf(low, 7.8)
	var sideways := clampf(side - _spots[i].x, -0.6 * gap, 0.6 * gap)
	_along.append(_along[i] + gap)
	_spots.append(_spots[i] + Vector2(sideways, -sqrt(gap * gap - sideways * sideways)))
	_branches.append(PackedFloat32Array([low, low + HIGHER] if bunch else [low]))


## Whether a grab from any height at which a branch lights up leaves enough time to let go.
func _crossable(i: int) -> bool:
	var rules := Rules.new(self)
	var heights := rules.grab_heights(i)
	for h: float in heights:
		if rules.release_window(i, h).size() < window_needed(i):
			return false
	return not heights.is_empty()


## A trail along a well-timed flight, one banana on the trunk and sometimes a bunch above.
func _lay_bananas(i: int) -> Array:
	var places: Array[Vector2] = []
	var trunk := _along[i]
	var low := _branches[i][0]
	places.append(Vector2(trunk, low - _random.randf_range(1.2, 2.3)))
	if _branches[i].size() > 1:
		for k in 3:
			places.append(Vector2(trunk, low + 0.1 + 0.5 * k))
	var swinger := Rules.new(self)
	swinger.tree = i
	var releases := swinger.release_window(i, low - Rules.SETTLE_BELOW)
	if not releases.is_empty():
		var flight := swinger.flight_path(releases[releases.size() / 2])
		var count := _random.randi_range(2, 4)
		for k in count:
			var part := lerpf(0.15, 0.8, (k + _random.randf_range(0.3, 0.7)) / count)
			places.append(flight[int(part * (flight.size() - 1))])
	return places
