class_name AcolyteBehavior
extends GhostBehavior
## Acolyte. Override GhostBehavior hooks here to give it its own behaviour.


## Acolytes possess the doll when it's near them.
func possesses_doll() -> bool:
	return true


## Acolytes show up as a figure in the fog machine's fog.
func shows_in_fog() -> bool:
	return true


## Acolytes freeze for a moment when holy water splashes them.
func reacts_to_holy_water() -> bool:
	return true
