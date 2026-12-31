extends Resource

const Species = preload("res://forest/trees/species.gd")

## Material response is independent of the trunk geometry and the input source.
@export_range(8, 32, 2) var resolution := 16
@export_range(0.015, 0.20, 0.005) var band_m := 0.085
@export_range(0.05, 0.7, 0.01) var failure_limit := 0.30
@export_range(0.31, 0.95, 0.01) var creak_limit := 0.52
@export var interior := Color("edb574")


func cutting_resistance(species: Species, integrity: float) -> float:
	var grain := 0.43 + 1.02 * species.hardness
	var density := sqrt(maxf(0.1, species.density_kg_m3 / 550.0))
	var wet := 1.0 + species.moisture * 0.34
	var flex := 1.0 + species.elasticity * 0.19
	return grain * density * wet * flex * lerpf(0.52, 1.0, integrity)
