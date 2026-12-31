class_name Controls
extends RefCounted
## Keeps track of whether the player is on a controller or on mouse and
## keyboard, so the game can match: aiming holy water with the right stick
## instead of the mouse, hiding the mouse pointer, letting the D-pad move
## between menu buttons, and showing the right button in hints.
##
## Game passes every input event to note(). The controller buttons themselves
## are in Project Settings -> Input Map, next to the keys:
##   Left stick / D-pad  walk               A        use / pick up (E)
##   X or right trigger  use held item (F)  Y        hold to aim, let go to place (Q)
##   LB / RB             previous / next toolbar slot
##   Right stick         aim holy water     B        open the inventory (I), close a window (Esc)
##   Start               try again after game over (R)
## In windows, the D-pad or left stick moves between buttons and A presses.

## True since the last controller input, false since the last key, click or
## mouse move.
static var using_gamepad := false


## Called by Game once at the start: gives Godot's built-in menu actions
## their controller buttons - A presses the focused button (ui_accept, with
## Enter and Space) and B closes a window (ui_cancel, with Esc). (Done here
## rather than in the Input Map, so the built-in key lists stay as they are.)
static func add_menu_buttons() -> void:
	for pair: Array in [[&"ui_accept", JOY_BUTTON_A], [&"ui_cancel", JOY_BUTTON_B]]:
		var event := InputEventJoypadButton.new()
		event.button_index = pair[1]
		event.device = -1  # any controller
		if not InputMap.action_has_event(pair[0], event):
			InputMap.action_add_event(pair[0], event)


## Called by Game with every input event.
static func note(event: InputEvent) -> void:
	var pad := false
	if event is InputEventJoypadButton:
		pad = true
	elif event is InputEventJoypadMotion:
		if absf(event.axis_value) < 0.4:
			return  # a stick resting slightly off-centre isn't a choice
		pad = true
	elif event is InputEventMouseMotion:
		if event.relative.length() < 2.0:
			return  # a nudged desk
	elif not (event is InputEventKey or event is InputEventMouseButton):
		return
	if pad == using_gamepad:
		return
	using_gamepad = pad
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN if pad else Input.MOUSE_MODE_VISIBLE


## For windows opened with (or switched to) a controller: lets `buttons` take
## focus and focuses the first one, so the D-pad moves between them and A
## presses. (They normally can't take focus, so Space and E keep working
## for mouse and keyboard players.)
static func focus_first(buttons: Array) -> void:
	if buttons.is_empty():
		return
	for b: Control in buttons:
		b.focus_mode = Control.FOCUS_ALL
	(buttons[0] as Control).grab_focus()


## Undoes focus_first when the window closes.
static func drop_focus(buttons: Array) -> void:
	for b: Control in buttons:
		b.release_focus()
		b.focus_mode = Control.FOCUS_NONE


## For a window's _input: true for a controller press while none of
## `buttons` has focus yet (e.g. opened with the mouse, then picked up the
## controller) - then call focus_first.
static func wants_focus(event: InputEvent, buttons: Array) -> bool:
	if not (event is InputEventJoypadButton or event is InputEventJoypadMotion) or buttons.is_empty():
		return false
	var owner := (buttons[0] as Control).get_viewport().gui_get_focus_owner()
	return not (owner in buttons) and event.is_pressed() and not event.is_action("ui_cancel")
