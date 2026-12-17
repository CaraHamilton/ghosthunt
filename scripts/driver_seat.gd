@tool
class_name DriverSeat
extends Prop
## The trailer's driver seat (the CarSeat at the top in
## scenes/outside/trailer.tscn): a seat like any other Prop, that at home the
## player can click (or press E next to) to open the job list (see JobMenu)
## and drive to a ghost hunt. On a job it's just a seat.


func _ready() -> void:
	super()
	if Engine.is_editor_hint():
		return
	# Game sets itself up after the map, so check once it has.
	_join_if_home.call_deferred()


## Only at home: joins the things the player can click or press E on (on a
## job it stays out of the way, so E goes to whatever else is near).
func _join_if_home() -> void:
	if Game.current != null and Game.current.is_home:
		add_to_group("player_clickables")


## Its footprint, in global coordinates - the player must be within reach of
## this to use it.
func get_reach_area() -> Rect2:
	return get_footprint()


## True if a click at `point` (global) is on its picture.
func is_clicked_at(point: Vector2) -> bool:
	return is_art_at(point)


func player_interact(player: Player) -> void:
	Game.current.job_menu.open(player)
