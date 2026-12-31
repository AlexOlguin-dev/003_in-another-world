extends RefCounted

## Short non-musical foley. One mono sample buffer per event, shared by all
## instances. Spatial players and wood chips only live for the event.
const Hit = preload("res://interaction/tool_hit.gd")
const RATE := 16000
# duration, impulse density, resonance, noise mix, decay
const SOUNDS := {
	&"tap": [0.085, 1, 315.0, 0.52, 55.0],
	&"glance": [0.19, 1, 1310.0, 0.24, 22.0],
	&"bite": [0.17, 2, 173.0, 0.58, 33.0],
	&"chop": [0.24, 3, 104.0, 0.66, 24.0],
	&"creak": [0.63, 15, 287.0, 0.53, 47.0],
	&"split": [0.62, 19, 119.0, 0.83, 49.0],
	&"fall": [1.28, 15, 67.0, 0.96, 13.0],
	&"land": [0.58, 6, 58.0, 0.68, 13.0],
}
static var sounds := {}


static func contact(world: Node, hit: Hit, response: Dictionary) -> void:
	var cue: StringName = [&"tap", &"glance", &"bite", &"chop"][hit.result]
	play(world, hit.position, cue, lerpf(-22.0, -4.0, hit.feedback_level()))
	if response.get("loss", 0.0) > 0:
		_splinters(world, hit, response)
	if response.get("broken", false):
		play(world, hit.position, &"split", -2.0)
	elif response.get("creak", false):
		play(world, hit.position, &"creak", -6.0)


static func _splinters(world: Node, hit: Hit, response: Dictionary) -> void:
	var chips := CPUParticles3D.new()
	var flake := BoxMesh.new()
	flake.size = Vector3(0.013, 0.029, 0.009)
	var surface := StandardMaterial3D.new()
	surface.albedo_color = response.get("shavings", Color("f5b16c"))
	flake.material = surface
	chips.mesh = flake
	chips.amount = clampi(2 + roundi(hit.feedback_level() * 9), 2, 12)
	chips.direction = (hit.normal + Vector3.UP * 0.51).normalized()
	chips.spread = 49.0
	chips.gravity = Vector3.DOWN * 9.8
	chips.initial_velocity_min = 0.55
	chips.initial_velocity_max = 1.0 + 1.35 * hit.feedback_level()
	chips.scale_amount_min = 0.4
	chips.scale_amount_max = 1.4
	chips.angular_velocity_max = 680.0
	chips.angular_velocity_min = -650.0
	chips.lifetime = 0.45
	chips.explosiveness = 0.93
	chips.one_shot = true
	chips.finished.connect(chips.queue_free)
	world.add_child(chips)
	chips.global_position = hit.position + hit.normal * 0.015
	chips.restart()


static func play(world: Node, point: Vector3, cue: StringName, db: float) -> void:
	if not sounds.has(cue):
		sounds[cue] = _make_sample(cue)
	var sound := AudioStreamPlayer3D.new()
	sound.stream = sounds[cue]
	sound.volume_db = db
	sound.unit_size = 2.0
	sound.max_distance = 32.0
	sound.pitch_scale = randf_range(0.93, 1.07)
	sound.finished.connect(sound.queue_free)
	world.add_child(sound)
	sound.global_position = point
	sound.play()


static func _make_sample(cue: StringName) -> AudioStreamWAV:
	var spec: Array = SOUNDS[cue]
	var rng := RandomNumberGenerator.new()
	rng.seed = cue.hash()
	var data := PackedByteArray()
	var count := roundi(spec[0] * RATE)
	data.resize(count * 2)
	var env := 1.0
	var phase := 0.0
	var low := 0.0
	var frequency: float = spec[2]
	var falloff := exp(-float(spec[4]) / RATE)
	for i in count:
		var t := float(i) / count
		if spec[1] > 1 and rng.randf() < spec[1] / float(count):
			env = rng.randf_range(0.35, 1.0)
			frequency = spec[2] * rng.randf_range(0.6, 1.65)
		phase += TAU * frequency / RATE
		var noise := rng.randf_range(-1.0, 1.0)
		low = lerpf(low, noise, 0.18)
		var texture := lerpf(low, noise, 0.83 * env)
		var pulse := lerpf(sin(phase) * 0.81, texture, spec[3])
		var level := smoothstep(1.0, 0.72, t) * env
		data.encode_s16(i * 2, roundi(pulse * level * 27800.0))
		env *= falloff
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.data = data
	return stream
