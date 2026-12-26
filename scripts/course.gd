class_name Course
extends RefCounted
## Where the trees stand. Gap i lies between tree i and tree i + 1 and holds branch i.
## A short opening is followed by a row of five gaps that repeats.

const OPENING: Array[Dictionary] = [
	{"gap": 6.0, "branch_y": 7.0, "side": 0.0},
	{"gap": 6.0, "branch_y": 7.2, "side": 1.5},
]
const ROW: Array[Dictionary] = [
	{"gap": 7.0, "branch_y": 7.8, "side": -1.5},
	{"gap": 7.5, "branch_y": 7.2, "side": 2.0},
	{"gap": 7.0, "branch_y": 8.2, "side": -2.0},
	{"gap": 8.0, "branch_y": 7.5, "side": 1.0},
	{"gap": 7.5, "branch_y": 8.0, "side": -0.5},
]
## How far along its gap each branch hangs.
const BRANCH_AT := 0.42

var _along: Array[float] = [0.0]
var _spots: Array[Vector2] = [Vector2.ZERO]


func _plan(i: int) -> Dictionary:
	return OPENING[i] if i < OPENING.size() else ROW[(i - OPENING.size()) % ROW.size()]


func _grow(i: int) -> void:
	while _along.size() <= i:
		var last := _along.size() - 1
		var gap: float = _plan(last).gap
		var side: float = _plan(last).side
		var sideways := side - _spots[last].x
		_along.append(_along[last] + gap)
		_spots.append(Vector2(side, _spots[last].y - sqrt(gap * gap - sideways * sideways)))


## Distance of tree i along the path.
func along(i: int) -> float:
	_grow(i)
	return _along[i]


## Tree i on the ground, as (x, z).
func spot(i: int) -> Vector2:
	_grow(i)
	return _spots[i]


## Branch i as (distance along the path, height).
func branch(i: int) -> Vector2:
	return Vector2(lerpf(along(i), along(i + 1), BRANCH_AT), _plan(i).branch_y)


## The place in the world for a distance and height within gap i.
func to_world(i: int, at: Vector2) -> Vector3:
	var t := (at.x - along(i)) / (along(i + 1) - along(i))
	var ground := spot(i).lerp(spot(i + 1), t)
	return Vector3(ground.x, at.y, ground.y)
