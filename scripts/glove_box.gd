@tool
class_name GloveBox
extends Prop
## The trailer's dashboard (scenes/furniture/rv/dashboard.tscn): a piece of
## furniture like any other Prop, with a glove box the player can click (or
## press E next to). It holds whatever didn't fit in her inventory at the end
## of a job (Game.glove_box), and opens a window to take it out again (see
## GloveBoxMenu). Nothing can be put in by hand. The rest of the dashboard
## does nothing.

## Where the glove box's door is in the art (px from the picture's top-left
## corner). Change it if the door moves in Aseprite.
@export var door_area := Rect2(5, 38, 4, 20)
## How far (px) outside the door a click still counts, as it's so narrow.
@export var click_margin := 2.0


func _ready() -> void:
	super()
	if Engine.is_editor_hint():
		return
	add_to_group("player_clickables")


## The door, in global coordinates.
func get_door_rect() -> Rect2:
	return Rect2(get_art_rect().position + door_area.position, door_area.size)


## The part of the footprint next to the door, in global coordinates - the
## player must be within reach of this to use it.
func get_reach_area() -> Rect2:
	var foot := get_footprint()
	var door := get_door_rect()
	return Rect2(foot.position.x, door.position.y, foot.size.x, door.size.y)


## True if a click at `point` (global) is on the glove box's door.
func is_clicked_at(point: Vector2) -> bool:
	return get_door_rect().grow(click_margin).has_point(point)


func player_interact(player: Player) -> void:
	Game.current.glove_box_menu.open(player)
