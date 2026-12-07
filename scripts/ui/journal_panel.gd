class_name JournalPanel
extends PanelContainer
## The journal window. Lists every kind of evidence, each with a box the
## player clicks through empty -> found (tick) -> ruled out (X) -> empty, and
## below it every ghost type, grayed out once the marks rule it out. Marks
## are saved on the JournalItem that opened it, so each journal keeps its
## own notes.
##
## The page is res://art/overlay/journal_page.png drawn at 3x (468x504). Spacing is
## set in journal_panel.tscn: the page style's content margins, the VBoxes'
## separation, and the Gap node between the two lists.
##
## The text is the pixel font res://art/fonts/journal_font.png (9 px tall),
## set by the Theme on this node (res://art/fonts/pixel_text_theme.tres,
## shared with the other pop-ups) at size 27 - 3x, like the page, so its
## pixels match the art's. The lists use list_font_size instead. The font
## only scales in whole steps, so sizes must be multiples of 9. The space
## between list rows is the lists' separation in journal_panel.tscn.
##
## While it's open the player can't move or use items (the game keeps
## running, so the ghost can still hunt). Close with F or Esc. On
## a controller: the D-pad moves between the rows, A ticks one, B or X closes.

const INK := Color("000000")
## Ghost types that don't fit the marked evidence.
const GRAYED_INK := Color("adab8c")
## The box shown for each JournalItem.Mark.
const BOX_ICONS := {
	JournalItem.Mark.NONE: preload("res://art/overlay/journal_checkbox_empty.png"),
	JournalItem.Mark.FOUND: preload("res://art/overlay/journal_checkbox_check.png"),
	JournalItem.Mark.RULED_OUT: preload("res://art/overlay/journal_checkbox_x.png"),
}

## Text size of the evidence and ghost lists (the headers use the Theme's
## 27). A multiple of 9, the pixel font's height: 18 = 2x, 27 = 3x.
@export var list_font_size := 18
## Look of an evidence row, and of one under the mouse.
@export var row_style: StyleBox
@export var row_hover_style: StyleBox

var _journal: JournalItem
var _player: Player
var _evidence_rows := {}   # Evidence.Type -> Button
var _ghost_rows := {}   # GhostBehavior.Type -> Label

@onready var evidence_list: VBoxContainer = %EvidenceList
@onready var ghost_list: VBoxContainer = %GhostList


func _ready() -> void:
	visible = false
	for evidence: Evidence.Type in Evidence.Type.values():
		var row := Button.new()
		row.text = Evidence.name_of(evidence)
		row.alignment = HORIZONTAL_ALIGNMENT_LEFT
		row.focus_mode = Control.FOCUS_NONE
		row.add_theme_font_size_override("font_size", list_font_size)
		row.add_theme_constant_override("h_separation", 9)
		for state in ["normal", "pressed"]:
			row.add_theme_stylebox_override(state, row_style)
		# (Focus only happens on a controller - it shows like the mouse hovering.)
		for state in ["hover", "focus"]:
			row.add_theme_stylebox_override(state, row_hover_style)
		row.pressed.connect(_on_evidence_pressed.bind(evidence))
		evidence_list.add_child(row)
		_evidence_rows[evidence] = row
	# The ghost types go in two columns, so the page fits on screen.
	var columns := GridContainer.new()
	columns.columns = 2
	columns.add_theme_constant_override("h_separation", 15)
	columns.add_theme_constant_override("v_separation", ghost_list.get_theme_constant("separation"))
	ghost_list.add_child(columns)
	for type: GhostBehavior.Type in GhostBehavior.Type.values():
		var row := Label.new()
		row.text = GhostBehavior.type_name(type)
		row.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_theme_font_size_override("font_size", list_font_size)
		row.add_theme_color_override("font_color", INK)
		columns.add_child(row)
		_ghost_rows[type] = row


func open(journal: JournalItem, player: Player) -> void:
	_journal = journal
	_player = player
	_refresh()
	visible = true
	player.set_in_menu(true)
	if Controls.using_gamepad:
		Controls.focus_first(_focus_buttons())


func close() -> void:
	if not visible:
		return
	visible = false
	Controls.drop_focus(_focus_buttons())
	if is_instance_valid(_player):
		_player.set_in_menu(false)
	_journal = null
	_player = null


func _process(_delta: float) -> void:
	# Close if the journal isn't in hand any more (dropped, caught...).
	if visible and (_player.selected_item != _journal or _player.is_dead):
		close()


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if Controls.wants_focus(event, _focus_buttons()):
		Controls.focus_first(_focus_buttons())
		get_viewport().set_input_as_handled()
		return
	# F or X closes it too (not a click or the trigger: clicks tick the boxes,
	# and a held trigger keeps sending presses).
	var key_use := (event is InputEventKey or event is InputEventJoypadButton) \
			and event.is_action_pressed("use_tool")
	if event.is_action_pressed("ui_cancel") or key_use:
		close()
		get_viewport().set_input_as_handled()


## The evidence rows, for controller focus (Controls).
func _focus_buttons() -> Array:
	return _evidence_rows.values()


## Clicking a row moves it on to the next mark: empty -> found -> ruled out.
func _on_evidence_pressed(evidence: Evidence.Type) -> void:
	var next := (_journal.get_mark(evidence) + 1) % JournalItem.Mark.size()
	_journal.set_mark(evidence, next)
	_refresh()


## Shows each row's mark, and grays out the ghosts that don't fit them.
func _refresh() -> void:
	for evidence in _evidence_rows:
		var mark := _journal.get_mark(evidence)
		var row: Button = _evidence_rows[evidence]
		row.icon = BOX_ICONS[mark]
		var ink := GRAYED_INK if mark == JournalItem.Mark.RULED_OUT else INK
		for state in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
			row.add_theme_color_override(state, ink)
	var possible := _journal.possible_ghosts()
	for type in _ghost_rows:
		_ghost_rows[type].add_theme_color_override("font_color", INK if type in possible else GRAYED_INK)
