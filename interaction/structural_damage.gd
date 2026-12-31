extends RefCounted

## Sparse structural planes: each entry owns its cross section, impacts and
## remaining support. No state is allocated for undamaged heights.
const Section = preload("res://interaction/section_grid.gd")
const Impact = preload("res://interaction/tool_hit.gd")
const Profile = preload("res://items/tool_profile.gd")

var sections: Array[Section] = []


func section_at(height: float, tolerance: float) -> Section:
	var nearest: Section
	var gap := tolerance
	for region in sections:
		var d := absf(region.height_m - height)
		if d < gap:
			nearest = region
			gap = d
	return nearest


func register(hit: Impact, profile: Profile, local_point: Vector3, radial: Vector2,
		travel: Vector3, radius: float, resistance: float, strength: float,
		settings: Resource) -> Dictionary:
	var section := section_at(local_point.y, settings.band_m)
	var width := minf(profile.edge_span_m, 2.0 * radius)
	var bite := profile.bite_m / maxf(0.1, resistance) if hit.cuts() else 0.0
	var initial := section.remaining if section != null else 1.0
	var depth := 0.0
	if bite > 0.0 and width > 0.0:
		if section == null:
			section = Section.new(local_point.y, radius, settings.resolution)
			sections.append(section)
		depth = section.carve(radial, Vector2(travel.x, travel.z).normalized(), bite * width)

	# The angle is in the local tangent-height plane. The azimuth stays relative
	# to the object, so a later transform of the section never moves a scar.
	var along := Vector2(travel.x, travel.z).dot(Vector2(-radial.y, radial.x))
	var angle := atan2(travel.y, maxf(absf(along), 0.25)) * (-1.0 if along < 0 else 1.0)
	var remaining := section.remaining if section != null else initial
	var support: float = remaining * strength
	var loss := initial - remaining
	var record := {
		"point": local_point, "height_m": local_point.y, "azimuth": radial.angle(),
		"angle": angle, "depth_m": depth, "travel_m": hit.travel_m,
		"direction": travel, "support": support, "loss": loss, "cut_m": section.height_m if section != null else local_point.y,
		"bite_m": bite, "span_m": width, "radius_m": radius,
		"incidence": hit.incidence, "alignment": hit.alignment, "speed_m_s": hit.speed_m_s,
		"broken": loss > 0.0 and support <= settings.failure_limit,
		"creak": loss > 0 and initial * strength > settings.creak_limit and support <= settings.creak_limit
	}
	if loss > 0.0:
		section.record(record)
	return record
