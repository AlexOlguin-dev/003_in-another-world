extends StaticBody3D

const Slice = preload("res://interaction/mesh_slice.gd")
const LogBody = preload("res://forest/trees/falling_stem.gd")
const Marks = preload("res://forest/trees/cut_marks.gd")
const Structure = preload("res://interaction/structural_damage.gd")
const Impact = preload("res://interaction/tool_hit.gd")
const WoodResponse = preload("res://forest/trees/wood_response.gd")
const Species = preload("res://forest/trees/species.gd")
const Stem = preload("res://forest/trees/stem_profile.gd")
const LEAVES := preload("res://forest/materials/leaves.tres")
const WOOD := preload("res://forest/materials/wood.tres")

@export var material_response: WoodResponse = preload("res://forest/materials/wood_response.tres")
@export var tree_id: StringName
@export var species: Species
@export_range(0.0, 1.0, 0.01) var maturity := 0.5
@export_range(0.0, 1.0, 0.01) var integrity := 1.0
## Zero selects a dimension from the species range.
@export var height_m := 0.0
@export var diameter_m := 0.0

var cuts := Structure.new()
var scars: Marks
var available := true
var stem: Stem
var leaf_tint: Vector3


func accepts_tool(profile: Resource) -> bool:
	return available and stem != null and profile.operation == &"cut"


func apply_impact(hit: Impact, profile: Resource) -> Dictionary:
	if not accepts_tool(profile):
		return {}
	var p := to_local(hit.position)
	var normal := stem.radial_normal(p)
	var radial := Vector2(normal.x, normal.z).normalized()
	var direction := global_basis.inverse() * hit.direction
	var resistance := material_response.cutting_resistance(species, integrity)
	# Above the same notch a taller, more slender crown has a larger moment.
	var existing := cuts.section_at(p.y, material_response.band_m)
	var plane := existing.height_m if existing != null else p.y
	var slenderness := (height_m - plane) / (2.0 * stem.radius_at(plane))
	var load_factor := clampf(1.08 - 0.003 * slenderness, 0.83, 1.05)
	var record := cuts.register(hit, profile, p, radial, direction, stem.radius_at(plane),
			resistance, minf(1.0, integrity * load_factor), material_response)
	record.shavings = material_response.interior
	record.spring = species.elasticity
	if record.loss > 0.0:
		if scars == null:
			scars = Marks.new()
			scars.name = "CutMarks"
			scars.setup(stem, species.sides, material_response.interior)
			add_child(scars)
		scars.add_cut(record)
	if record.broken:
		available = false
		var hinge := cuts.section_at(record.cut_m, material_response.band_m)
		var eccentric := Vector3(hinge.centroid.x, 0, hinge.centroid.y) / hinge.radius_m
		var lean := stem.center_at(stem.length_m) - stem.center_at(record.cut_m)
		# The final blow pushes inward; existing lean and the unsupported side
		# of the section can bias or reverse the initial direction.
		var drift := -normal * 0.64 + lean.slide(Vector3.UP) * 1.8 - eccentric * 0.78
		if drift.is_zero_approx():
			drift = -normal
		_separate.call_deferred(record.cut_m, (global_basis * drift).normalized())
	return record


func application_mesh() -> MeshInstance3D:
	return $Trunk


func tool_contact(point: Vector3, rise_m := 0.0) -> Dictionary:
	var p := stem.surface_point(to_local(point), rise_m)
	return {"position": to_global(p), "normal": global_basis * stem.radial_normal(p)}


func grip_contact(point: Vector3, toward_hand: Vector3) -> Dictionary:
	var offset := minf(0.045, stem.radius_at(to_local(point).y) * 0.24)
	return tool_contact(point + toward_hand * offset)


func sweep_edge(start: Vector3, end: Vector3) -> Dictionary:
	var contact := stem.intersect_edge(to_local(start), to_local(end))
	if not contact.is_empty():
		contact.position = to_global(contact.position)
		contact.normal = global_basis * contact.normal
	return contact


func _ready() -> void:
	if species == null:
		push_error("Assign a species to %s before planting it." % name)
		return
	if tree_id.is_empty():
		tree_id = StringName(get_path())
	# Properties belong to this individual. The GLB scenes and materials stay shared.
	species = species.duplicate(false)
	var rng := RandomNumberGenerator.new()
	rng.seed = tree_id.hash()
	if height_m <= 0.0:
		height_m = lerpf(species.height_range_m.x, species.height_range_m.y, maturity)
	if diameter_m <= 0.0:
		var girth := clampf(maturity + rng.randf_range(-0.2, 0.2), 0.0, 1.0)
		diameter_m = lerpf(species.diameter_range_m.x, species.diameter_range_m.y, girth)
	stem = Stem.new(species, height_m, diameter_m, rng)
	$Trunk.mesh = stem.create_mesh(species, rng)
	_build_colliders(self, 0.0, stem.length_m)
	_build_crown(rng)


## Called once on structural failure, outside the physics contact callback.
func _separate(y: float, direction: Vector3) -> void:
	var ring := stem.cross_section(y)
	var pivot := Vector3(ring.x, y, ring.z)
	var edge := PackedVector3Array()
	for i in species.sides:
		var theta := i * TAU / species.sides
		edge.append(pivot + Vector3(cos(theta), 0, sin(theta)) * ring.w)
	var pieces := Slice.divide($Trunk.mesh, y, edge, pivot, material_response.interior)
	$Trunk.mesh = pieces[0]
	remove_from_group("forest_trees")
	add_to_group("stumps")
	set_meta("cut_m", y)
	for child in get_children():
		if child is CollisionShape3D:
			remove_child(child)
			child.queue_free()
	_build_colliders(self, 0.0, y)

	var log_body := LogBody.new()
	log_body.name = "%s_Log" % name
	log_body.source_id = tree_id
	log_body.cut_m = y
	log_body.transform = transform.translated_local(pivot)
	log_body.collision_layer = collision_layer
	log_body.collision_mask = collision_mask
	log_body.add_to_group("fallen_logs")
	var upper := MeshInstance3D.new()
	upper.name = "Trunk"
	upper.material_override = WOOD
	upper.mesh = pieces[1]
	upper.position = -pivot
	log_body.add_child(upper)
	var crown := Node3D.new()
	crown.name = "Branches"
	log_body.add_child(crown)
	var volume := _build_colliders(log_body, y, stem.length_m, pivot)
	get_parent().add_child(log_body)
	for socket in $Branches.get_children():
		if socket.get_meta("stem_height_m") >= y:
			socket.reparent(crown, true)
	if scars != null:
		scars.split(stem, species.sides, y, pivot, log_body)
	log_body.release(self, direction, stem.length_m - y, species.density_kg_m3, volume, species.elasticity)


func _build_colliders(body: PhysicsBody3D, low: float, high: float, pivot := Vector3.ZERO) -> float:
	# Reuse the original broad-phase approximation, trimmed to the actual cut.
	var levels := [low]
	for boundary in [minf(1.3, stem.length_m * 0.45), stem.length_m * 0.7]:
		if boundary > low + 0.025 and boundary < high - 0.025:
			levels.append(boundary)
	levels.append(high)
	var volume := 0.0
	for i in range(levels.size() - 1):
		var start := stem.center_at(levels[i]) - pivot
		var end := stem.center_at(levels[i + 1]) - pivot
		var span := end - start
		var cylinder := CylinderShape3D.new()
		cylinder.radius = stem.radius_at(lerpf(levels[i], levels[i + 1], 0.35))
		# Overlap neighbouring spans, leaving clearance only at the fracture.
		cylinder.height = span.length() + (0.02 if low == 0.0 and high == stem.length_m else -0.003)
		var collider := CollisionShape3D.new()
		collider.name = "StemSpan%d" % i
		collider.shape = cylinder
		var basis_y := Basis(Quaternion(Vector3.UP, span.normalized()))
		collider.transform = Transform3D(basis_y, (start + end) * 0.5)
		body.add_child(collider)
		var r := stem.radius_at(levels[i])
		var s := stem.radius_at(levels[i + 1])
		volume += PI * span.length() * (r * r + r * s + s * s) / 3.0
	return volume


func _build_crown(rng: RandomNumberGenerator) -> void:
	var hue := rng.randf_range(-0.16, 0.16)
	var value := rng.randf_range(0.87, 1.12)
	leaf_tint = Vector3(1.0 + hue, 1.0, 1.0 - hue) * value
	var bearing := rng.randf_range(0, TAU)
	var levels := species.socket_levels
	# Compress the lower tiers on young trees to keep the bole accessible at eye level.
	var first := levels[0] * height_m
	var last := levels[-1] * height_m
	var lift := clampf(species.first_branch_m - first, 0.0, last - first)
	for i in levels.size():
		var progress := float(i) / maxi(levels.size() - 1, 1)
		var reach := lerpf(species.reach.x, species.reach.y, progress) * height_m
		var arms := species.arms_per_level
		var socket_m := levels[i] * height_m + lift * (1.0 - progress)
		for j in arms:
			var angle := bearing + TAU * j / arms + rng.randf_range(-0.25, 0.25)
			var level := socket_m + rng.randf_range(-0.021, 0.021) * height_m
			var scale_m := reach * rng.randf_range(0.88, 1.10)
			var model := species.branches[rng.randi_range(0, species.branches.size() - 1)]
			_attach(model, level, angle, Vector3.ONE * scale_m)
		bearing += 2.39996  # Offset neighbouring tiers by the golden angle.
	var tip := height_m - stem.length_m
	var width := tip * species.crown_width
	_attach(species.leader, stem.length_m, bearing, Vector3(width, tip, width))


func _attach(model: PackedScene, height: float, angle: float, size: Vector3) -> void:
	# The GLB pivot is local to this socket. Branch wood and leaf clusters have
	# separate meshes and travel together with this exact stem coordinate.
	var socket := model.instantiate() as Node3D
	socket.name = "Socket%02d" % $Branches.get_child_count()
	socket.position = stem.center_at(height)
	socket.rotation.y = angle
	socket.scale = size
	socket.set_meta("stem_height_m", height)
	$Branches.add_child(socket)
	for part in socket.get_children():
		if part is MeshInstance3D:
			if part.name.ends_with("Foliage"):
				part.material_override = LEAVES
				part.set_instance_shader_parameter("leaf_tint", leaf_tint)
			else:
				part.material_override = WOOD
