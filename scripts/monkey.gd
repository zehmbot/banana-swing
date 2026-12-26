class_name Monkey
extends Node3D
## The monkey, facing -Z, with his middle at the origin.

enum Pose { CLIMB, SWING, FLY, FLAIL, SPRAWL }

const ARM := 1.0
const LEG := 0.68
## Height climbed for each pull of one hand.
const STRIDE := 0.7
## The share of a pull in which the hand holds the bark.
const HOLDING := 0.68
## How long he hugs the trunk after landing on it.
const HUG := 0.4
const TAIL_PARTS := 15
const TAIL_STEP := 0.115
## Where a swinging monkey holds on, above his middle.
const SWING_GRIP := 0.95

var _rig := Node3D.new()
var _torso := Node3D.new()
var _head := Node3D.new()
var _mouth: MeshInstance3D
## Left arm, right arm, left leg, right leg.
var _limbs: Array[Dictionary] = []
var _tail: Array[Dictionary] = []
var _tail_points: Array[Vector3] = []
var _pose := Pose.CLIMB
var _time := 0.0
var _landed := 10.0


func _ready() -> void:
	# Darkened so that the warm light brings it out as cocoa rather than orange.
	var fur := Palette.matte(Palette.COCOA.darkened(0.22))
	var skin := Palette.matte(Palette.TAN)
	# Drawn a little larger than life, to read well from the camera.
	scale = Vector3.ONE * 1.15
	add_child(_rig)
	_rig.add_child(_torso)
	Palette.shape(_torso, Palette.ball(0.3, 20), fur, Vector3(0, -0.14, 0)).scale = Vector3(1, 1.3, 0.95)
	Palette.shape(_torso, Palette.ball(0.22, 16), skin, Vector3(0, -0.17, -0.13)).scale = Vector3(0.95, 1.2, 0.8)
	_torso.add_child(_head)
	_build_head(fur, skin)
	for i in 4:
		var arm := i < 2
		var side := -1.0 if i % 2 == 0 else 1.0
		var thick := 0.085 if arm else 0.105
		var end := Palette.shape(_rig, Palette.ball(0.11 if arm else 0.12), skin)
		end.scale = Vector3(1, 0.85, 1.1)
		_limbs.append({
			"side": side,
			"arm": arm,
			"root": Vector3(0.23 * side, 0.1, 0) if arm else Vector3(0.16 * side, -0.4, 0),
			"target": Vector3.ZERO,
			"upper": Palette.shape(_rig, Palette.rod(thick, thick * 0.85, 1.0), fur),
			"joint": Palette.shape(_rig, Palette.ball(thick * 0.9), fur),
			"lower": Palette.shape(_rig, Palette.rod(thick * 0.85, thick * 0.7, 1.0), fur),
			"cap": Palette.shape(_rig, Palette.ball(thick * 1.15), fur),
			"end": end,
		})
	for i in TAIL_PARTS:
		var thick := lerpf(0.085, 0.05, float(i) / TAIL_PARTS)
		_tail.append({
			"rod": Palette.shape(self, Palette.rod(thick, thick - 0.0023, 1.0, 8), fur),
			"joint": Palette.shape(self, Palette.ball(thick - 0.002, 8), fur),
		})
		_tail_points.append(Vector3.ZERO)


func _build_head(fur: Material, skin: Material) -> void:
	var dark := Palette.matte(Palette.DARK_PLUM)
	var white := Palette.matte(Color.WHITE)
	Palette.shape(_head, Palette.ball(0.31, 24), fur, Vector3(0, 0.22, 0))
	Palette.shape(_head, Palette.ball(0.18, 16), skin, Vector3(0, 0.1, -0.19)).scale = Vector3(1.15, 0.8, 1)
	for side: float in [-1.0, 1.0]:
		Palette.shape(_head, Palette.ball(0.13, 16), skin, Vector3(0.09 * side, 0.27, -0.2))
		Palette.shape(_head, Palette.ball(0.062), white, Vector3(0.095 * side, 0.29, -0.31))
		Palette.shape(_head, Palette.ball(0.036), dark, Vector3(0.095 * side, 0.29, -0.362))
		Palette.shape(_head, Palette.ball(0.018), dark, Vector3(0.035 * side, 0.15, -0.37))
		var ear := Vector3(0.35 * side, 0.3, 0.01)
		Palette.shape(_head, Palette.ball(0.19, 20), fur, ear).scale = Vector3(1, 1, 0.5)
		Palette.shape(_head, Palette.ball(0.125, 16), skin, ear + Vector3(0.015 * side, 0, -0.065)).scale = Vector3(1, 1, 0.45)
	_mouth = Palette.shape(_head, Palette.ball(0.04), dark, Vector3(0, 0.055, -0.35))
	for i in 3:
		var tuft := Palette.shape(_head, Palette.rod(0.05, 0.0, 0.17, 8), fur, Vector3(0.06 * (i - 1), 0.54 - 0.015 * absi(i - 1), -0.04))
		tuft.rotation = Vector3(-0.35, 0, -0.45 * (i - 1))


## Where his hands are, in his parent's space.
func hands() -> Vector3:
	return transform * (_rig.transform * ((_limbs[0].target + _limbs[1].target) * 0.5))


## Moves towards a pose; with no time passed he takes it at once.
## The trunk is its middle line in his parent's space, at his own height.
func pose(next: Pose, rules: Rules, yaw: float, trunk: Vector3, radius: float, greeting: bool, delta: float) -> void:
	var snap := delta <= 0.0
	_time += delta
	_landed += delta
	if snap:
		_landed = 10.0
	elif next == Pose.CLIMB and (_pose == Pose.SWING or _pose == Pose.FLY):
		_landed = 0.0
	_pose = next

	var lean := Vector3.ZERO
	var drop := 0.0
	var head := Vector2.ZERO
	match next:
		Pose.CLIMB:
			# x is the head's turn, y its tilt.
			head = Vector2(1.9, 0.0) if greeting else Vector2(0.75, 0.2)
		Pose.SWING:
			lean.x = rules.angle
			head = Vector2(-0.6, 0.1)
		Pose.FLY:
			lean.x = -1.05 + clampf(rules.velocity.y * 0.05, -0.45, 0.35)
			head = Vector2(-0.45, 0.85)
		Pose.FLAIL:
			lean = Vector3(sin(_time * 5.0) * 0.45, 0, sin(_time * 4.0) * 0.45)
			head = Vector2(sin(_time * 7.0) * 0.4, 0.25)
		Pose.SPRAWL:
			lean.x = 1.4
			drop = -0.16
			head = Vector2(sin(_time * 2.5) * 0.35, -0.35)

	rotation.y = yaw if snap else lerp_angle(rotation.y, yaw, _ease(11.0, delta))
	var turn := _ease(12.0, delta)
	_rig.rotation.x = lerp_angle(_rig.rotation.x, lean.x, turn)
	_rig.rotation.z = lerp_angle(_rig.rotation.z, lean.z, turn)
	_rig.position.y = lerpf(_rig.position.y, drop, turn)
	_head.position = Vector3(0, 0.22, -0.02)
	_head.rotation.y = lerpf(_head.rotation.y, head.x, _ease(9.0, delta))
	_head.rotation.x = lerpf(_head.rotation.x, head.y, _ease(9.0, delta))
	_mouth.scale = Vector3(1.9, 1.9, 1) if next == Pose.FLAIL else Vector3(1.6, 0.55, 1)

	var squash := 0.3 * exp(-7.0 * _landed) * cos(17.0 * _landed)
	var breath := sin(_time * 3.0) * 0.015
	_torso.scale = Vector3(1.0 + squash * 0.7, 1.0 - squash + breath, 1.0 + squash * 0.7)

	var to_rig := (transform * _rig.transform).affine_inverse()
	for i in _limbs.size():
		var limb := _limbs[i]
		var target := _reach_for(limb, i, rules, to_rig, trunk, radius)
		limb.target = limb.target.lerp(target, _ease(22.0, delta))
		_draw_limb(limb)
	_move_tail(rules, delta)


func _ease(rate: float, delta: float) -> float:
	return 1.0 if delta <= 0.0 else 1.0 - exp(-rate * delta)


## Where this hand or foot wants to be, in the rig's space.
func _reach_for(limb: Dictionary, i: int, rules: Rules, to_rig: Transform3D, trunk: Vector3, radius: float) -> Vector3:
	var side: float = limb.side
	var arm: bool = limb.arm
	match _pose:
		Pose.CLIMB:
			var height := 0.5 if arm else -0.56
			var around := 0.75 if arm else 0.95
			var lift := 0.0
			if _landed < HUG:
				height = 0.22 if arm else -0.34
				around = 1.35
			elif rules.velocity.y > 0.0:
				# Each hand moves with the opposite foot, and holds still on the bark while he rises.
				var step := fposmod(rules.at.y / STRIDE + (0.0 if i == 0 or i == 3 else 0.5), 1.0)
				var travel := STRIDE * HOLDING
				if step < HOLDING:
					height += travel * (0.5 - step / HOLDING)
				else:
					var back := (step - HOLDING) / (1.0 - HOLDING)
					height += travel * (smoothstep(0.0, 1.0, back) - 0.5)
					lift = sin(back * PI) * 0.16
			var out := (position - trunk) * Vector3(1, 0, 1)
			out = out.normalized().rotated(Vector3.UP, side * around)
			return to_rig * (trunk + out * (radius + 0.06 + lift) + Vector3(0, height, 0))
		Pose.SWING:
			if arm:
				return Vector3(0.05 * side, SWING_GRIP + 0.04 * side, 0)
			var trail := clampf(rules.velocity.x * 0.05, -0.35, 0.35)
			return Vector3(0.2 * side, -0.9, trail + 0.08 * side)
		Pose.FLY:
			if arm:
				return Vector3(0.24 * side, 0.98, -0.18)
			return Vector3(0.2 * side, -1.02, 0.12 + sin(_time * 9.0 + side) * 0.08)
		Pose.FLAIL:
			var spin := _time * 13.0 + (0.0 if side < 0.0 else PI) + (0.0 if arm else PI * 0.5)
			var middle := Vector3(0.62 * side, 0.4, 0) if arm else Vector3(0.38 * side, -0.72, 0)
			return middle + Vector3(0, sin(spin), cos(spin)) * (0.3 if arm else 0.2)
		_:
			var twitch := maxf(sin(_time * 3.0 + side * 1.5), 0.0) * 0.12
			if arm:
				return Vector3(0.8 * side, 0.3 + twitch, -0.05)
			return Vector3(0.42 * side, -0.72, -0.28 - twitch)


func _draw_limb(limb: Dictionary) -> void:
	var from: Vector3 = _torso.transform * limb.root
	var to: Vector3 = limb.target
	var length := ARM if limb.arm else LEG
	var side: float = limb.side
	var pole := Vector3(side, -0.2, 0.25) if limb.arm else Vector3(side, 0.1, -0.5)
	var line := to - from
	var bend := sqrt(maxf(length * length - line.length_squared(), 0.0)) * 0.5
	var joint := from + line * 0.5 + (pole - pole.project(line)).normalized() * bend
	limb.cap.position = from
	limb.joint.position = joint
	limb.end.position = to
	_stretch(limb.upper, from, joint)
	_stretch(limb.lower, joint, to)


## The tail follows its curl a little late, more so towards the tip.
func _move_tail(rules: Rules, delta: float) -> void:
	var body := transform * _rig.transform * _torso.transform
	var base := body * Vector3(0, -0.38, 0.2)
	var turned := transform.basis
	var shape := base
	var before := base
	for i in TAIL_PARTS:
		var t := float(i) / (TAIL_PARTS - 1)
		var wave := sin(_time * 4.0 - t * 4.0) * 0.25 * t
		var curl := pow(t, 1.7) * 5.2
		var along := Vector3.DOWN
		var across := Vector3.BACK
		match _pose:
			Pose.CLIMB:
				across = Vector3(0.8, 0, 0.6)
				curl = 0.7 + curl
			Pose.SWING:
				curl = 0.5 + curl * 0.8
			Pose.FLY:
				along = Vector3.BACK
				across = Vector3.UP
				curl = curl * 0.8 + wave
			Pose.FLAIL:
				# Out to one side and forward, clear of the trunk behind him.
				along = Vector3(1.0, 0.0, -0.6)
				across = Vector3.UP
				curl = curl * 0.55
				wave *= 3.0
			Pose.SPRAWL:
				along = Vector3.RIGHT
				curl = curl * 0.7 + 0.3
		var direction := along * cos(curl + wave) + across * sin(curl + wave)
		shape += (turned * direction).normalized() * TAIL_STEP
		# Falling fast, a slow tail would stream straight up and hide behind him.
		var quick := 10.0 if _pose == Pose.FLAIL else 1.0
		var point := _tail_points[i].lerp(shape, _ease(lerpf(34.0, 9.0, t) * quick, delta))
		point = before + (point - before).normalized() * TAIL_STEP
		point.y = maxf(point.y, 0.07)
		_tail_points[i] = point
		var into := transform.affine_inverse()
		_tail[i].joint.position = into * point
		_stretch(_tail[i].rod, into * before, into * point)
		before = point


## Lays a rod of length one from one point to another.
static func _stretch(rod: Node3D, from: Vector3, to: Vector3) -> void:
	var line := to - from
	var length := maxf(line.length(), 0.001)
	var direction := line / length if line.length() > 0.001 else Vector3.UP
	rod.transform = Transform3D(Basis(Quaternion(Vector3.UP, direction)).scaled_local(Vector3(1, length, 1)), from + line * 0.5)
