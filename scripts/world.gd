class_name World
extends Node3D
## Draws a run: sky, trees, vine, bananas, monkey and the camera that follows him.

## How far the monkey's path lies to the camera side of the trunks.
const LANE := 0.8
const CAMERA_OFFSET := Vector3(5.5, 1.2, 3.7)
const LOOK_AHEAD := 3.2
const CAMERA_EASE := 5.0
## The height of the trunk mesh before it is stretched to each tree.
const TRUNK := 12.0
const TRUNK_FOOT := 0.6
const TRUNK_CROWN := 0.4

## Whether he looks round at the player, as on the start screen.
var greeting := true

var _rules: Rules
var _monkey := Monkey.new()
var _camera := Camera3D.new()
var _sun := DirectionalLight3D.new()
var _ground: MeshInstance3D
var _vine: MeshInstance3D
var _halo: MeshInstance3D
var _trees := {}
var _bananas := {}
var _focus := Vector3.ZERO
var _clear := Vector3.ZERO
var _lit := Vector2i(-1, 0)
var _time := 0.0

var _bark := Palette.matte(Palette.PLUM_BROWN)
var _leaves: Array[StandardMaterial3D] = [
	Palette.matte(Palette.LEAF),
	Palette.matte(Palette.LEAF.lightened(0.14)),
	Palette.matte(Palette.LEAF.darkened(0.18)),
]
var _lit_bark := Palette.matte(Palette.CREAM, 0.9)
var _yellow := Palette.matte(Palette.BANANA, 0.35)
var _trunk_mesh := Palette.rod(TRUNK_FOOT, TRUNK_CROWN, TRUNK)
var _clump_mesh := Palette.clump(1.0)
var _banana_mesh := _curved_banana()


func _ready() -> void:
	_add_sky()
	var ground := PlaneMesh.new()
	ground.size = Vector2(140, 140)
	_ground = Palette.shape(self, ground, Palette.matte(Palette.TEAL.lerp(Palette.LEAF, 0.45)))
	_vine = Palette.shape(self, Palette.rod(0.06, 0.06, 1.0, 6), Palette.matte(Palette.LEAF.darkened(0.3)))
	var ring := TorusMesh.new()
	ring.inner_radius = 0.34
	ring.outer_radius = 0.48
	_halo = Palette.shape(self, ring, _lit_bark)
	_halo.rotation.z = PI / 2.0
	add_child(_monkey)
	_camera.fov = 50.0
	add_child(_camera)


func start(rules: Rules) -> void:
	_rules = rules
	for tree: Dictionary in _trees.values():
		tree.node.queue_free()
	for banana: Node in _bananas.values():
		banana.queue_free()
	_trees.clear()
	_bananas.clear()
	_lit = Vector2i(-1, 0)
	_refresh_trees()
	_focus = _wanted_focus()
	update(0.0)
	reset_physics_interpolation()


func update(delta: float) -> void:
	_time += delta
	_refresh_trees()
	_pose_monkey(delta)
	_show_vine()
	_show_lit()
	_show_bananas()
	_focus = _monkey.position
	_camera.position = _focus + CAMERA_OFFSET
	_camera.look_at(_focus)
	var narrow := get_viewport().get_visible_rect().size.aspect() < 1.4
	_camera.keep_aspect = Camera3D.KEEP_WIDTH if narrow else Camera3D.KEEP_HEIGHT
	_ground.position.z = _focus.z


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


func _wanted_focus() -> Vector3:
	var ahead := Vector2(_rules.at.x + LOOK_AHEAD, lerpf(clampf(_rules.at.y, 2.0, 9.0), 6.0, 0.5))
	return _rules.course.to_world(_rules.tree, ahead)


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


func _show_lit() -> void:
	var gap := _rules.lit_branch()
	var lit := Vector2i(gap, _rules.nearest_branch(gap) if gap >= 0 else 0)
	if lit != _lit:
		if _trees.has(_lit.x):
			_trees[_lit.x].limbs[_lit.y].material_override = _bark
		if _trees.has(lit.x):
			_trees[lit.x].limbs[lit.y].material_override = _lit_bark
		_lit = lit
	_halo.visible = gap >= 0
	if gap >= 0:
		_halo.position = _rules.course.to_world(gap, _rules.course.branch(gap, lit.y)) + Vector3(LANE, 0, 0)
		_halo.scale = Vector3.ONE * (1.0 + 0.15 * sin(_time * 8.0))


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
				var node := Palette.shape(self, _banana_mesh, _yellow)
				node.position = _rules.course.to_world(gap, banana.at) + Vector3(LANE, 0, 0)
				node.reset_physics_interpolation()
				_bananas[key] = node
			_bananas[key].rotation.y = _time * 2.0 + i
	for key: Vector2i in _bananas.keys():
		if not wanted.has(key):
			_bananas[key].queue_free()
			_bananas.erase(key)


func _refresh_trees() -> void:
	var first := maxi(_rules.tree - 3, 0)
	for i: int in _trees.keys():
		if i < first:
			_trees[i].node.queue_free()
			_trees.erase(i)
	for i in range(first, _rules.tree + 7):
		if not _trees.has(i):
			_trees[i] = _grow_tree(i)
			_trees[i].node.reset_physics_interpolation()


## Tree i with the branches of the gap after it, and some jungle beyond.
func _grow_tree(i: int) -> Dictionary:
	var course := _rules.course
	var random := RandomNumberGenerator.new()
	random.seed = hash(Vector2i(course.seed_number, i))
	var node := Node3D.new()
	add_child(node)
	var spot := course.spot(i)
	var base := Vector3(spot.x, 0, spot.y)
	_trunk(node, base, course.height(i) + 1.0, random)

	var top := course.branch(i, course.branch_count(i) - 1).y
	var hold := course.to_world(i, course.branch(i)) + Vector3(LANE, 0, 0)
	var post := Vector3(hold.x - 4.5, 0, hold.z)
	_trunk(node, post, top + 0.8, random, 0.55)
	var length := hold.x - post.x + 0.3
	var mesh := Palette.rod(0.22, 0.14, length)
	var limbs: Array[MeshInstance3D] = []
	for k in course.branch_count(i):
		var limb := Palette.shape(node, mesh, _bark, Vector3(post.x + length * 0.5, course.branch(i, k).y + 0.14, hold.z))
		limb.rotation.z = -PI / 2.0
		limbs.append(limb)

	for j in 4:
		var far := Vector3(random.randf_range(-30.0, -14.0), 0, spot.y + random.randf_range(-4.0, 4.0))
		_trunk(node, far, random.randf_range(7.0, 14.0), random)
	for j in 5:
		var bush := Vector3(random.randf_range(-8.0, 5.0), 0.1, spot.y + random.randf_range(-4.0, 4.0))
		Palette.shape(node, _clump_mesh, _leaves[j % 3], bush).scale = Vector3.ONE * random.randf_range(0.3, 0.9)
	return {"node": node, "limbs": limbs}


func _trunk(parent: Node3D, base: Vector3, height: float, random: RandomNumberGenerator, width := 1.0) -> void:
	var trunk := Palette.shape(parent, _trunk_mesh, _bark, base + Vector3(0, height * 0.5, 0))
	trunk.scale = Vector3(width, height / TRUNK, width)
	for i in 3:
		var around := Vector3(random.randf_range(-0.9, 0.5), random.randf_range(-0.2, 0.8), random.randf_range(-0.9, 0.9))
		var leaf := Palette.shape(parent, _clump_mesh, _leaves[i], base + Vector3(0, height, 0) + around)
		leaf.scale = Vector3(1.3, 0.85, 1.3) * random.randf_range(0.8, 1.2)
		leaf.rotation.y = random.randf() * TAU


func _add_sky() -> void:
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Palette.PEACH
	sky_material.sky_horizon_color = Palette.CORAL
	sky_material.sky_curve = 0.2
	sky_material.ground_horizon_color = Palette.CORAL
	sky_material.ground_bottom_color = Palette.TEAL
	sky_material.sun_angle_max = 0.0
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	environment.sky = Sky.new()
	environment.sky.sky_material = sky_material
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("d9d0ea")
	environment.ambient_light_energy = 0.55
	environment.fog_enabled = true
	environment.fog_mode = Environment.FOG_MODE_DEPTH
	environment.fog_light_color = Palette.TEAL
	environment.fog_depth_begin = 15.0
	environment.fog_depth_end = 40.0
	environment.fog_sky_affect = 0.0
	var holder := WorldEnvironment.new()
	holder.environment = environment
	add_child(holder)
	_sun.light_color = Color("ffe3c4")
	_sun.light_energy = 0.95
	_sun.rotation_degrees = Vector3(-42, 55, 0)
	_sun.shadow_enabled = true
	_sun.directional_shadow_max_distance = 40.0
	add_child(_sun)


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
			for index: int in [a, b, a + SIDES, b, b + SIDES, a + SIDES]:
				tool.add_index(index)
	return tool.commit()
