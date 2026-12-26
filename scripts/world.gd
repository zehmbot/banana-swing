class_name World
extends Node3D
## Draws a run: jungle, vine, bananas, monkey and the camera that follows him.

## How far the monkey's path lies to the camera side of the trunks.
const LANE := 0.8
const CAMERA_OFFSET := Vector3(5.5, 1.2, 3.7)
## How quickly the camera reframes.
const CAMERA_EASE := 3.0
## The height of the trunk mesh before it is stretched to each tree.
const TRUNK := 12.0
const TRUNK_FOOT := 0.6
const TRUNK_CROWN := 0.4

## Whether he looks round at the player, as on the start screen.
var greeting := true

var _rules: Rules
var _scenery := Scenery.new()
var _monkey := Monkey.new()
var _camera := Camera3D.new()
var _vine: MeshInstance3D
var _halo: MeshInstance3D
var _glow: MeshInstance3D
var _lamp := OmniLight3D.new()
var _pops := Node3D.new()
## The one floating count, shared by bananas picked while it is still showing.
var _plus: Label3D
var _plus_count := 0
var _rise: Tween
var _trees := {}
var _bananas := {}
var _clear := Vector3.ZERO
var _lit: MeshInstance3D
var _time := 0.0
var _ahead := Vector3.ZERO
var _back := 0.0

var _lit_bark := Palette.flat(Palette.CREAM)
var _yellow := _banana_skin()
var _stalk := Palette.matte(Palette.PLUM_BROWN)
var _banana_mesh := _curved_banana()
var _stalk_mesh := Palette.ball(0.045, 8)


func _ready() -> void:
	add_child(_scenery)
	add_child(_pops)
	_vine = Palette.shape(self, Palette.rod(0.06, 0.06, 1.0, 6), Palette.matte(Palette.LEAF.darkened(0.3)))
	var ring := TorusMesh.new()
	ring.inner_radius = 0.34
	ring.outer_radius = 0.48
	_halo = Palette.shape(self, ring, _lit_bark)
	_halo.rotation.z = PI / 2.0
	_glow = Palette.shape(self, Palette.rod(0.42, 0.34, 5.3), Palette.flat(Color(Palette.CREAM, 0.35)))
	_glow.rotation.z = -PI / 2.0
	_lamp.light_color = Palette.CREAM
	_lamp.omni_range = 3.5
	add_child(_lamp)
	add_child(_monkey)
	_camera.fov = 50.0
	add_child(_camera)


func start(rules: Rules) -> void:
	_rules = rules
	for tree: Dictionary in _trees.values():
		tree.node.queue_free()
	for banana: Node in _bananas.values():
		banana.queue_free()
	for pop: Node in _pops.get_children():
		pop.queue_free()
	_plus = null
	_trees.clear()
	_bananas.clear()
	_lit = null
	_refresh_trees()
	update(0.0)
	reset_physics_interpolation()


func update(delta: float) -> void:
	_time += delta
	_refresh_trees()
	_pose_monkey(delta)
	_show_vine()
	_show_lit()
	_show_bananas()
	_sway()
	_aim(delta)
	var narrow := get_viewport().get_visible_rect().size.aspect() < 1.4
	_camera.keep_aspect = Camera3D.KEEP_WIDTH if narrow else Camera3D.KEEP_HEIGHT


## Follows the monkey, drawing back far enough to show where he is heading: the branch
## above him, or the next trunk while he swings and flies.
func _aim(delta: float) -> void:
	var course := _rules.course
	var tree := _rules.tree
	var goal := course.branch(tree)
	if not _rules.over and _rules.mode != Rules.Mode.CLIMBING:
		goal.x = course.along(tree + 1)
	var ahead := course.to_world(tree, goal) + Vector3(LANE, 0, 0) - _monkey.position
	var back := clampf((ahead.length() - 2.5) / 3.0, 0.0, 1.0)
	var ease_now := 1.0 - exp(-CAMERA_EASE * delta) if delta > 0.0 else 1.0
	_ahead = _ahead.lerp(ahead.limit_length(8.0) * 0.45, ease_now)
	_back = lerpf(_back, back, ease_now)
	var focus := _monkey.position + _ahead
	_camera.position = focus + CAMERA_OFFSET * (1.0 + 0.8 * _back)
	_camera.look_at(focus)
	_scenery.follow(focus.z)


func _sway() -> void:
	for i: int in _trees:
		var leaves: Array[MeshInstance3D] = _trees[i].leaves
		for k in leaves.size():
			leaves[k].rotation.z = 0.07 * sin(_time * 1.3 + i * 2.0 + k)


func _monkey_place() -> Vector3:
	return _rules.course.to_world(_rules.tree, _rules.at) + Vector3(LANE, 0, 0)


func _pose_monkey(delta: float) -> void:
	var course := _rules.course
	var tree := _rules.tree
	var heading := course.spot(tree + 1) - course.spot(tree)
	var yaw := atan2(-heading.x, -heading.y)
	var next := _monkey_pose()
	match next:
		Monkey.Pose.CLIMB:
			# Facing the trunk, which is straight across the lane from him.
			yaw = PI / 2.0 + (0.35 if greeting else 0.0)
		Monkey.Pose.FLAIL:
			yaw = PI * 1.15
	# A slipping monkey is drawn a little out from the trunk, so his flailing arms stay out of it.
	var away := Vector3(0.7, 0, 0.4) if _rules.mode == Rules.Mode.FALLING else Vector3.ZERO
	_clear = Vector3.ZERO if delta <= 0.0 else _clear.lerp(away, 1.0 - exp(-10.0 * delta))
	_monkey.position = _monkey_place() + _clear
	var spot := course.spot(tree)
	var trunk := Vector3(spot.x, _monkey.position.y, spot.y)
	var radius := lerpf(TRUNK_FOOT, TRUNK_CROWN, clampf(_rules.at.y / (course.height(tree) + 1.0), 0.0, 1.0))
	_monkey.pose(next, _rules, yaw, trunk, radius, greeting, delta)


func _monkey_pose() -> Monkey.Pose:
	if _rules.over:
		return Monkey.Pose.SPRAWL
	match _rules.mode:
		Rules.Mode.CLIMBING:
			return Monkey.Pose.CLIMB
		Rules.Mode.SWINGING:
			return Monkey.Pose.SWING
		Rules.Mode.FLYING:
			return Monkey.Pose.FLAIL if _missing() else Monkey.Pose.FLY
	return Monkey.Pose.FLAIL


## Whether this flight is dropping with no branch to catch and no trunk within its path.
func _missing() -> bool:
	if _rules.velocity.y >= 0.0 or _rules.lit_branch() >= 0:
		return false
	if _rules.velocity.x <= 0.0:
		return _rules.at.y < 2.0
	var away := _rules.course.along(_rules.tree + 1) - Rules.GRIP - _rules.at.x
	var time := maxf(away, 0.0) / _rules.velocity.x
	return _rules.at.y + _rules.velocity.y * time - Rules.GRAVITY * time * time * 0.5 < Rules.LOWEST_GRIP


## The vine he swings on, from the branch to his hands.
func _show_vine() -> void:
	_vine.visible = _rules.mode == Rules.Mode.SWINGING
	if not _vine.visible:
		return
	var hold := _rules.course.to_world(_rules.tree, _rules.course.branch(_rules.tree, _rules.held)) + Vector3(LANE, 0, 0)
	var hands := _monkey.hands()
	var along := hold - hands
	_vine.position = hands + along * 0.5
	_vine.basis = Basis(Quaternion(Vector3.UP, along.normalized())).scaled_local(Vector3(1, along.length(), 1))


## Lights the branch a press would catch. After a run it lights the one he was heading for.
func _show_lit() -> void:
	var gap := _rules.tree if _rules.over else _rules.lit_branch()
	var k := 0 if gap < 0 or _rules.over else _rules.nearest_branch(gap)
	var limb: MeshInstance3D = _trees[gap].limbs[k] if _trees.has(gap) else null
	var moved := limb != _lit
	if moved:
		if is_instance_valid(_lit):
			_lit.material_override = _scenery.branch_bark
		if limb:
			limb.material_override = _lit_bark
		_lit = limb
	_halo.visible = limb != null
	_glow.visible = limb != null
	_lamp.visible = limb != null
	if not limb:
		return
	var pulse := sin(_time * 8.0)
	var hold := _rules.course.to_world(gap, _rules.course.branch(gap, k)) + Vector3(LANE, 0, 0)
	_halo.position = hold
	_halo.scale = Vector3.ONE * (1.0 + 0.15 * pulse)
	_glow.position = limb.position
	_glow.scale = Vector3(1.0 + 0.12 * pulse, 1.0, 1.0 + 0.12 * pulse)
	_lamp.position = hold + Vector3(0.6, -0.3, 0)
	# On a new branch they appear there, instead of sliding across from the last one.
	if moved:
		_halo.reset_physics_interpolation()
		_glow.reset_physics_interpolation()


func _show_bananas() -> void:
	var wanted := {}
	for gap: int in _rules.bananas:
		for i: int in _rules.bananas[gap].size():
			var banana: Dictionary = _rules.bananas[gap][i]
			if banana.taken:
				continue
			var key := Vector2i(gap, i)
			wanted[key] = true
			if not _bananas.has(key):
				_bananas[key] = _hang_banana(_rules.course.to_world(gap, banana.at) + Vector3(LANE, 0, 0))
			_bananas[key].rotation.y = _time * 1.5 + i
	for key: Vector2i in _bananas.keys():
		if wanted.has(key):
			continue
		# Bananas left far behind are dropped quietly; only a picked one pops.
		if _rules.bananas.has(key.x):
			_pop(_bananas[key])
		else:
			_bananas[key].queue_free()
		_bananas.erase(key)


func _hang_banana(at: Vector3) -> MeshInstance3D:
	var node := Palette.shape(self, _banana_mesh, _yellow, at)
	node.rotation.z = 0.6
	node.scale = Vector3.ONE * 1.15
	# The two ends of the crescent.
	for side: float in [-1.0, 1.0]:
		Palette.shape(node, _stalk_mesh, _stalk, Vector3(0.4 * side, 0.11, 0))
	node.reset_physics_interpolation()
	return node


## The picked banana hops, swells and shrinks away while the count floats up.
func _pop(banana: MeshInstance3D) -> void:
	var at := banana.position
	banana.reparent(_pops)
	var bounce := banana.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	bounce.tween_property(banana, "scale", Vector3.ONE * 2.0, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	bounce.parallel().tween_property(banana, "position", at + Vector3(0, 0.45, 0), 0.12)
	bounce.tween_property(banana, "scale", Vector3.ZERO, 0.18)
	bounce.tween_callback(banana.queue_free)
	_float_count(at)


## Floats "+1" up from a picked banana. A pick while it still shows moves it there and
## adds to it, so that two counts never overlap.
func _float_count(at: Vector3) -> void:
	if is_instance_valid(_plus) and not _plus.is_queued_for_deletion():
		_plus_count += 1
		_rise.kill()
	else:
		_plus_count = 1
		_plus = _count_label()
		_pops.add_child(_plus)
	_plus.text = "+%d" % _plus_count
	_plus.position = at + Vector3(0, 0.6, 0)
	_plus.reset_physics_interpolation()
	_rise = _plus.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_rise.tween_property(_plus, "position", at + Vector3(0, 1.6, 0), 0.8).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	_rise.tween_callback(_plus.queue_free)


static func _count_label() -> Label3D:
	var plus := Label3D.new()
	plus.font = Hud.FONT
	plus.font_size = 96
	plus.outline_size = 36
	plus.pixel_size = 0.0065
	plus.modulate = Palette.DARK_PLUM
	plus.outline_modulate = Palette.CREAM
	plus.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	plus.no_depth_test = true
	plus.render_priority = 2
	plus.outline_render_priority = 1
	return plus


func _refresh_trees() -> void:
	var first := maxi(_rules.tree - 3, 0)
	for i: int in _trees.keys():
		if i < first:
			_trees[i].node.queue_free()
			_trees.erase(i)
	for i in range(first, _rules.tree + 7):
		if not _trees.has(i):
			_trees[i] = _scenery.grow(_rules.course, i)
			_trees[i].node.reset_physics_interpolation()


static func _banana_skin() -> StandardMaterial3D:
	# Mostly its own glow, so that it stays bright yellow on the shaded side.
	var material := Palette.matte(Palette.BANANA.darkened(0.55))
	material.emission_enabled = true
	material.emission = Palette.BANANA.darkened(0.2)
	material.disable_fog = true
	return material


## A tapered tube bent into a crescent.
static func _curved_banana() -> ArrayMesh:
	const STEPS := 8
	const SIDES := 7
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in STEPS + 1:
		var t := float(i) / STEPS
		var bend := lerpf(-1.1, 1.1, t)
		var centre := Vector3(sin(bend), 1.0 - cos(bend) - 0.3, 0) * 0.45
		var thickness := 0.04 + 0.12 * sin(PI * t)
		var outward := Vector3(-sin(bend), cos(bend), 0)
		for j in SIDES:
			var a := TAU * j / SIDES
			var normal := outward * cos(a) + Vector3.BACK * sin(a)
			tool.set_normal(normal)
			tool.add_vertex(centre + normal * thickness)
	for i in STEPS:
		for j in SIDES:
			var a := i * SIDES + j
			var b := i * SIDES + (j + 1) % SIDES
			# Clockwise from outside, which Godot takes as the front.
			for index: int in [a, a + SIDES, b, b, a + SIDES, b + SIDES]:
				tool.add_index(index)
	return tool.commit()
