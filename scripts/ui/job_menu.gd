class_name JobMenu
extends MenuWindow
## The driver seat's window (see DriverSeat): the ghost hunt jobs the player
## can drive to, one button each. Picking one starts it (Game.start_job).
## Close with Esc (B on a controller). (The window itself - and freezing the
## player - is MenuWindow.)

## Every job on offer: its name on the button, and the scene it loads (a
## haunted house scene like scenes/main.tscn, starting in its trailer).
const JOBS: Array[Dictionary] = [
	{name = "Tutorial House", scene = "res://scenes/main.tscn"},
]


func _build() -> void:
	content.add_theme_constant_override("separation", 10)
	content.add_child(_make_label("Jobs", 27))
	var note := _make_label("Where to tonight?", 18)
	note.add_theme_color_override("font_color", Color(0.8, 0.78, 0.9))
	content.add_child(note)
	for job in JOBS:
		content.add_child(_make_button(job.name, Vector2(320, 44), 18,
			_on_job_pressed.bind(job)))


func open(player: Player) -> void:
	_show_for(player)


func _on_job_pressed(job: Dictionary) -> void:
	Game.current.start_job(job)
