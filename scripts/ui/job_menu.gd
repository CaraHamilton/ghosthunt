class_name JobMenu
extends MenuWindow
## The driver seat's window (see DriverSeat): the ghost hunt jobs the player
## can drive to, one button each. Picking one starts it (Game.start_job).
## Jobs only happen at night: before dark the buttons are greyed out and it
## says to come back after dark (see DayClock.is_night and the Clock settings
## on the Game node). Close with Esc (B on a controller). (The window itself -
## and freezing the player - is MenuWindow.)

## Every job on offer: its name on the button, and the scene it loads (a
## haunted house scene like scenes/main.tscn, starting in its trailer).
const JOBS: Array[Dictionary] = [
	{name = "Tutorial House", scene = "res://scenes/main.tscn"},
]
const NIGHT_TEXT := "Where to tonight?"
const DAY_TEXT := "Ghosts only come out at night.\nCome back after dark."

var _note: Label
var _job_buttons: Array[Button] = []


func _build() -> void:
	content.add_theme_constant_override("separation", 10)
	content.add_child(_make_label("Jobs", 27))
	_note = _make_label(NIGHT_TEXT, 18)
	_note.add_theme_color_override("font_color", Color(0.8, 0.78, 0.9))
	content.add_child(_note)
	for job in JOBS:
		var button := _make_button(job.name, Vector2(320, 44), 18, _on_job_pressed.bind(job))
		_job_buttons.append(button)
		content.add_child(button)


func open(player: Player) -> void:
	_show_for(player)
	_update_night()


func _process(delta: float) -> void:
	super(delta)
	if visible:
		_update_night()  # so the buttons wake up if night falls while it's open


func _update_night() -> void:
	var night := DayClock.is_night()
	_note.text = NIGHT_TEXT if night else DAY_TEXT
	for button in _job_buttons:
		button.disabled = not night


func _on_job_pressed(job: Dictionary) -> void:
	if DayClock.is_night():
		Game.current.start_job(job)
