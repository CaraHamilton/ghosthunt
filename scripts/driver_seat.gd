@tool
class_name DriverSeat
extends Prop
## The trailer's driver seat (the CarSeat at the top in
## scenes/outside/trailer.tscn): a seat like any other Prop, that the player
## can click (or press E next to). At home it opens the job list (see
## JobMenu) to drive to a ghost hunt. On a job it asks "Abandon job?": Yes
## drives home early, collecting her things (see Game.ask_abandon_job).


func _ready() -> void:
	super()
	if Engine.is_editor_hint():
		return
	add_to_group("player_clickables")


## Its footprint, in global coordinates - the player must be within reach of
## this to use it.
func get_reach_area() -> Rect2:
	return get_footprint()


## True if a click at `point` (global) is on its picture.
func is_clicked_at(point: Vector2) -> bool:
	return is_art_at(point)


func player_interact(player: Player) -> void:
	if Game.current.is_home:
		Game.current.job_menu.open(player)
	else:
		Game.current.ask_abandon_job()
