extends RefCounted

## A single world-space contact. The struck surface decides what becomes of it.
enum Result { WEAK, DEFLECTED, EFFECTIVE, POWERFUL }

const FEEDBACK_LEVELS := [0.0, 0.35, 0.80, 1.0]

var position: Vector3
var normal: Vector3
var direction: Vector3
var edge: Vector3
var speed_m_s: float
var travel_m: float
var incidence: float
var alignment: float
var result: Result


func cuts() -> bool:
	return result == Result.EFFECTIVE or result == Result.POWERFUL


## Sound, chips and recoil can distinguish a tap from a chop. The material
## always receives the same bite for a valid stroke, regardless of this cue.
func feedback_level() -> float:
	return FEEDBACK_LEVELS[result]


func evaluate(spec: Resource, approach: Vector3, ready: bool) -> void:
	incidence = clampf(-direction.dot(normal), 0.0, 1.0)
	alignment = clampf(edge.dot(direction), 0.0, 1.0) * maxf(-edge.dot(normal), 0.0)
	var approach_cos := maxf(direction.dot(approach), 0.0)
	if not ready or speed_m_s < spec.minimum_speed or travel_m < spec.minimum_draw_m:
		result = Result.WEAK
	elif incidence < 0.15 or alignment < 0.10 or approach_cos < 0.30:
		result = Result.DEFLECTED
	elif speed_m_s >= 4.0:
		result = Result.POWERFUL
	else:
		result = Result.EFFECTIVE
