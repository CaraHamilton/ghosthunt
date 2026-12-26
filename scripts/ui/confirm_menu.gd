class_name ConfirmMenu
extends MenuWindow
## A yes/no question window, e.g. "Abandon job?". Yes runs the callback it
## was opened with; No, Esc or the player dying just closes it. `ask` is for
## questions that need an answer: Esc doesn't close those. (The window
## itself - and freezing the player - is MenuWindow.)

## Sent when the player presses Yes (true) or No (false).
signal answered(yes: bool)

## How far (px) `ask` moves the window up or down from the middle of the
## screen, to keep what it's asking about in view.
const ASK_SHIFT := 180.0

var _on_yes: Callable
var _question: Label
## True while the question has to be answered (see ask).
var _must_answer := false


func _build() -> void:
	content.add_theme_constant_override("separation", 14)
	_question = _make_label("", 27)
	content.add_child(_question)
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 12)
	content.add_child(buttons)
	buttons.add_child(_make_button("Yes", Vector2(120, 40), 18, _answer.bind(true)))
	buttons.add_child(_make_button("No", Vector2(120, 40), 18, _answer.bind(false)))


## Shows `question` (in `color`); `on_yes` is called if the player picks Yes.
func open(question: String, player: Player, on_yes: Callable, color := Color.WHITE) -> void:
	_question.text = question
	_question.add_theme_color_override("font_color", color)
	_on_yes = on_yes
	_show_for(player)


## Shows `question` and waits for Yes or No (Esc does nothing); await it to
## get the answer. The window sits above whatever is at `subject` (a point on
## the screen), or below it if that's in the top part of the screen.
func ask(question: String, player: Player, subject: Vector2) -> bool:
	_must_answer = true
	_shift(ASK_SHIFT if subject.y < size.y * 0.45 else -ASK_SHIFT)
	open(question, player, Callable())
	return await answered


## Moves the window down (or up, if negative) from the middle of the screen.
func _shift(by: float) -> void:
	offset_top = by
	offset_bottom = by


func _on_closed() -> void:
	_on_yes = Callable()
	_must_answer = false
	_shift(0.0)


func _answer(yes: bool) -> void:
	var on_yes := _on_yes
	close()
	if yes and on_yes.is_valid():
		on_yes.call()
	answered.emit(yes)


func _input(event: InputEvent) -> void:
	if visible and _must_answer and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		return
	super(event)
