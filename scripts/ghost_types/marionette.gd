class_name MarionetteBehavior
extends GhostBehavior
## Marionette. Override GhostBehavior hooks here to give it its own behaviour.


## Marionettes leave UV residue on things they touch.
func leaves_uv_residue() -> bool:
	return true


## Marionettes possess the doll when it's near them.
func possesses_doll() -> bool:
	return true


## Marionettes show up as a figure in the fog machine's fog.
func shows_in_fog() -> bool:
	return true
