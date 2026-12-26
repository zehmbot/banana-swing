class_name Scenery
extends Node3D
## The evening jungle: sky, haze, warm light, the floor and the trees.

const SKY_SHADER := """
shader_type sky;
uniform vec3 peach : source_color;
uniform vec3 coral : source_color;
uniform vec3 haze : source_color;
void sky() {
	vec3 above = mix(coral, peach, smoothstep(0.02, 0.3, EYEDIR.y));
	COLOR = mix(haze, above, smoothstep(-0.03, 0.07, EYEDIR.y));
}
"""
const FLOOR_SHADER := """
shader_type spatial;
uniform vec3 moss : source_color;
uniform vec3 soil : source_color;
varying vec2 place;
void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}
float noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = smoothstep(vec2(0.0), vec2(1.0), fract(p));
	vec4 n = fract(sin(vec4(dot(cell, vec2(12.9, 78.2)), dot(cell + vec2(1.0, 0.0), vec2(12.9, 78.2)),
		dot(cell + vec2(0.0, 1.0), vec2(12.9, 78.2)), dot(cell + vec2(1.0), vec2(12.9, 78.2)))) * 437.5);
	return mix(mix(n.x, n.y, f.x), mix(n.z, n.w, f.x), f.y);
}
void fragment() {
	float patches = noise(place * 0.35) * 0.7 + noise(place * 1.3) * 0.3;
	ALBEDO = mix(soil, moss, smoothstep(0.3, 0.6, patches));
	ROUGHNESS = 1.0;
}
"""

# Cooled a little, so that the warm sun brings it to plum brown and not to red.
var _plum := Palette.PLUM_BROWN * Color(0.84, 0.94, 1.0)
var _bark: Array[StandardMaterial3D] = [
	Palette.matte(_plum),
	Palette.matte(_plum.lightened(0.09)),
	Palette.matte(_plum.darkened(0.13)),
]
var _far_bark := Palette.matte(Palette.PLUM_BROWN.lerp(Palette.TEAL, 0.65))
var branch_bark := Palette.matte(Palette.PLUM_BROWN.darkened(0.35))
var _leaves: Array[StandardMaterial3D] = [
	Palette.matte(Palette.LEAF),
	Palette.matte(Palette.LEAF.lightened(0.14)),
	Palette.matte(Palette.LEAF.darkened(0.18)),
]
var _backdrop := Palette.matte(Palette.TEAL)
var _trunk_mesh := Palette.rod(World.TRUNK_FOOT, World.TRUNK_CROWN, World.TRUNK, 14)
var _root_mesh := Palette.ball(0.32)
var _clump_mesh := Palette.clump(1.0)
var _tuft_mesh := Palette.rod(0.08, 0.0, 0.5, 5)
var _limb_mesh: CylinderMesh
var _floor: MeshInstance3D


func _ready() -> void:
	_add_sky()
	_add_sun()
	var plane := PlaneMesh.new()
	plane.size = Vector2(140, 140)
	var material := _shaded(FLOOR_SHADER, {
		"moss": Palette.LEAF.lerp(Palette.TEAL, 0.45),
		"soil": Palette.TEAL.lerp(Palette.PLUM_BROWN, 0.35),
	})
	_floor = Palette.shape(self, plane, material)


func follow(z: float) -> void:
	_floor.position.z = z


## Tree i with the branches of the gap after it, and some jungle around and beyond.
func grow(course: Course, i: int) -> Dictionary:
	var random := RandomNumberGenerator.new()
	random.seed = hash(Vector2i(course.seed_number, i))
	var node := Node3D.new()
	add_child(node)
	var leaves: Array[MeshInstance3D] = []
	var spot := course.spot(i)
	var base := Vector3(spot.x, 0, spot.y)
	var bark := _bark[random.randi() % _bark.size()]
	leaves.append_array(_tree(node, base, course.height(i) + 1.0, bark, random, random.randf_range(0.86, 1.0)))
	_knots(node, base, course.height(i), bark, random)

	var top := course.branch(i, course.branch_count(i) - 1).y
	var hold := course.to_world(i, course.branch(i)) + Vector3(World.LANE, 0, 0)
	var post := Vector3(hold.x - 4.5, 0, hold.z)
	leaves.append_array(_tree(node, post, top + 0.8, _bark[2], random, 0.55))
	var length := hold.x - post.x + 0.3
	if not _limb_mesh:
		_limb_mesh = Palette.rod(0.22, 0.14, length)
	var limbs: Array[MeshInstance3D] = []
	for k in course.branch_count(i):
		var limb := Palette.shape(node, _limb_mesh, branch_bark, Vector3(post.x + length * 0.5, course.branch(i, k).y + 0.14, hold.z))
		limb.rotation.z = -PI / 2.0
		limbs.append(limb)

	_undergrowth(node, spot.y, random)
	_distance(node, spot.y, random)
	return {"node": node, "limbs": limbs, "leaves": leaves}


## A trunk with spreading roots and a crown of leaf clumps, which are returned.
func _tree(parent: Node3D, base: Vector3, height: float, bark: Material, random: RandomNumberGenerator, width: float) -> Array[MeshInstance3D]:
	var trunk := Palette.shape(parent, _trunk_mesh, bark, base + Vector3(0, height * 0.5, 0))
	trunk.scale = Vector3(width, height / World.TRUNK, width)
	var turn := random.randf() * TAU
	for i in 5:
		var out := Vector3.RIGHT.rotated(Vector3.UP, turn + i * TAU / 5.0)
		var root := Palette.shape(parent, _root_mesh, bark, base + out * World.TRUNK_FOOT * width * 0.85)
		root.scale = Vector3(width, random.randf_range(0.6, 1.4), width)
	var leaves: Array[MeshInstance3D] = []
	for i in 4:
		var around := Vector3(random.randf_range(-0.9, 0.5), random.randf_range(-0.2, 0.9), random.randf_range(-0.9, 0.9))
		var leaf := Palette.shape(parent, _clump_mesh, _leaves[i % 3], base + Vector3(0, height, 0) + around)
		leaf.scale = Vector3(1.3, 0.85, 1.3) * random.randf_range(0.7, 1.2)
		leaf.rotation.y = random.randf() * TAU
		leaves.append(leaf)
	return leaves


## Bumps on the sides of a trunk, away from where he climbs.
func _knots(parent: Node3D, base: Vector3, height: float, bark: Material, random: RandomNumberGenerator) -> void:
	for i in random.randi_range(2, 5):
		var y := random.randf_range(1.0, height)
		var radius := lerpf(World.TRUNK_FOOT, World.TRUNK_CROWN, y / (height + 1.0))
		var out := Vector3.RIGHT.rotated(Vector3.UP, random.randf_range(0.4, 0.75) * TAU)
		var knot := Palette.shape(parent, _root_mesh, bark, base + Vector3(0, y, 0) + out * radius * 0.85)
		knot.scale = Vector3.ONE * random.randf_range(0.4, 0.7)


func _undergrowth(parent: Node3D, z: float, random: RandomNumberGenerator) -> void:
	for j in 6:
		var at := Vector3(random.randf_range(-10.0, -2.5), 0.1, z + random.randf_range(-4.0, 4.0))
		var bush := Palette.shape(parent, _clump_mesh, _leaves[j % 3], at)
		bush.scale = Vector3(1.0, 0.7, 1.0) * random.randf_range(0.3, 0.9)
	for j in 7:
		var at := Vector3(random.randf_range(-9.0, 5.0), 0.2, z + random.randf_range(-4.0, 4.0))
		for k in 3:
			var blade := Palette.shape(parent, _tuft_mesh, _leaves[(j + k) % 3], at + Vector3(0, 0, (k - 1) * 0.1))
			blade.rotation.x = (k - 1) * 0.45


## Trees and banks of leaves far off, which the haze turns teal.
func _distance(parent: Node3D, z: float, random: RandomNumberGenerator) -> void:
	var far: Array[MeshInstance3D] = []
	for j in 3:
		var at := Vector3(random.randf_range(-24.0, -13.0), 0, z + random.randf_range(-4.0, 4.0))
		var height := random.randf_range(7.0, 14.0)
		var trunk := Palette.shape(parent, _trunk_mesh, _far_bark, at + Vector3(0, height * 0.5, 0))
		trunk.scale = Vector3(0.8, height / World.TRUNK, 0.8)
		var crown := Palette.shape(parent, _clump_mesh, _leaves[j], at + Vector3(0, height, 0))
		crown.scale = Vector3(1.8, 1.2, 1.8)
		var side := Vector3(0.9, -0.7, random.randf_range(-1.2, 1.2))
		var bough := Palette.shape(parent, _clump_mesh, _leaves[(j + 2) % 3], at + Vector3(0, height, 0) + side)
		bough.scale = Vector3(1.2, 0.8, 1.2)
		far.append_array([trunk, crown, bough])
	for j in 3:
		var at := Vector3(random.randf_range(-36.0, -30.0), 0.5, z + random.randf_range(-4.0, 4.0))
		var bank := Palette.shape(parent, _clump_mesh, _backdrop, at)
		bank.scale = Vector3.ONE * random.randf_range(2.0, 3.5)
		far.append(bank)
	for shape in far:
		shape.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _shaded(code: String, colours: Dictionary) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = Shader.new()
	material.shader.code = code
	for colour: String in colours:
		material.set_shader_parameter(colour, colours[colour])
	return material


func _add_sky() -> void:
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	environment.sky = Sky.new()
	environment.sky.sky_material = _shaded(SKY_SHADER, {"peach": Palette.PEACH, "coral": Palette.CORAL, "haze": Palette.TEAL})
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("cdb8d6")
	environment.ambient_light_energy = 0.5
	environment.fog_enabled = true
	environment.fog_mode = Environment.FOG_MODE_DEPTH
	environment.fog_light_color = Palette.TEAL
	environment.fog_depth_begin = 12.0
	environment.fog_depth_end = 38.0
	environment.fog_sky_affect = 0.0
	var holder := WorldEnvironment.new()
	holder.environment = environment
	add_child(holder)


func _add_sun() -> void:
	var sun := DirectionalLight3D.new()
	sun.light_color = Color("ffd2a0")
	sun.light_energy = 0.8
	sun.rotation_degrees = Vector3(-42, 55, 0)
	sun.shadow_enabled = true
	sun.shadow_blur = 2.0
	sun.shadow_opacity = 0.8
	sun.directional_shadow_max_distance = 40.0
	add_child(sun)
