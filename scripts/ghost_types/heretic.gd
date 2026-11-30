class_name HereticBehavior
extends GhostBehavior
## Heretic. Override GhostBehavior hooks here to give it its own behaviour.


## Freezing ghost: its favourite room drops below 0 °C. Rooms it only passes
## through cool as normal.
func get_cold_temperature(base_temperature: float, is_favorite_room: bool) -> float:
	return FREEZING_TEMPERATURE if is_favorite_room else base_temperature


## Heretics possess the doll when it's near them.
func possesses_doll() -> bool:
	return true


## Heretics show up as a figure in the fog machine's fog.
func shows_in_fog() -> bool:
	return true
