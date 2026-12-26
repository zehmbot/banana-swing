class_name Palette
extends RefCounted

const PEACH := Color("ffb877")
const CORAL := Color("f2766b")
const TEAL := Color("1f5c5a")
const PLUM_BROWN := Color("5a3440")
const LEAF := Color("3e8e5a")
const CREAM := Color("fff3c4")
const COCOA := Color("8a4b2a")
const TAN := Color("f3c99a")
const BANANA := Color("ffd93b")
const DARK_PLUM := Color("3a1f2b")


static func matte(colour: Color, glow := 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = colour
	material.roughness = 0.9
	if glow > 0.0:
		material.emission_enabled = true
		material.emission = colour
		material.emission_energy_multiplier = glow
	return material


static func shape(parent: Node3D, mesh: Mesh, material: Material, at := Vector3.ZERO) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.position = at
	parent.add_child(node)
	return node


static func ball(radius: float, segments := 12) -> SphereMesh:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = segments
	mesh.rings = segments / 2
	return mesh


static func rod(bottom: float, top: float, length: float, segments := 10) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.bottom_radius = bottom
	mesh.top_radius = top
	mesh.height = length
	mesh.radial_segments = segments
	mesh.rings = 1
	return mesh


## A lumpy ball with flat faces, for leaves.
static func clump(radius: float) -> ArrayMesh:
	var source := ball(radius, 8).get_mesh_arrays()
	var points: PackedVector3Array = source[Mesh.ARRAY_VERTEX]
	var order: PackedInt32Array = source[Mesh.ARRAY_INDEX]
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(0, order.size(), 3):
		var corners: Array[Vector3] = []
		for k in 3:
			var point := points[order[i + k]]
			# The same point must move the same way in every face that shares it.
			var lump := posmod(hash(Vector3i((point * 100.0).round())), 100) / 100.0
			corners.append(point * (0.85 + 0.3 * lump))
		var normal := (corners[2] - corners[0]).cross(corners[1] - corners[0]).normalized()
		for corner in corners:
			tool.set_normal(normal)
			tool.add_vertex(corner)
	return tool.commit()


## A colour that shows as it is, whatever the light and haze.
static func flat(colour: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = colour
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.disable_fog = true
	if colour.a < 1.0:
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return material
