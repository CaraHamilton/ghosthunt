class_name InventoryMenu
extends SlotWindow
## The window I (B on a controller) opens, with two tabs along the top:
##   Inventory  her inventory slots and, under them, her toolbar. It always
##              opens on this one.
##   Journal    the journal page (JournalPanel).
## I or Esc (B on a controller) closes it.
##
## How items move is in SlotWindow. On a controller LB / RB change tab. The game
## keeps running while it's open (the ghost too).

enum Page { INVENTORY, JOURNAL }

const PAGE_NAMES := {Page.INVENTORY: "Inventory", Page.JOURNAL: "Journal"}
## Size of a tab (px).
const TAB_SIZE := Vector2(150, 36)
## The space both pages sit in (px): the journal page's height, with room for
## the tabs above. The same amount is left free below, so the page itself is
## in the middle of the screen.
const PAGE_HEIGHT := 504.0
const FRAME_WIDTH := 640.0
const TAB_ROOM := 42.0

var _page := Page.INVENTORY
var _journal: JournalPanel
var _frame: Control
var _panel: PanelContainer
var _tabs := {}   # Page -> Button


func _build() -> void:
	_frame = Control.new()
	_frame.custom_minimum_size = Vector2(FRAME_WIDTH, PAGE_HEIGHT + 2.0 * TAB_ROOM)
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_frame)
	_panel = content.get_parent() as PanelContainer
	_panel.add_theme_stylebox_override("panel", _window_style())
	_panel.reparent(_frame, false)

	var tabs := HBoxContainer.new()
	tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	tabs.size = Vector2(FRAME_WIDTH, TAB_SIZE.y)
	_frame.add_child(tabs)
	for page: Page in PAGE_NAMES:
		# (Not _make_button: the D-pad only moves between the slots.)
		var tab := Button.new()
		tab.text = PAGE_NAMES[page]
		tab.custom_minimum_size = TAB_SIZE
		tab.focus_mode = Control.FOCUS_NONE
		tab.add_theme_font_size_override("font_size", 18)
		tab.pressed.connect(show_page.bind(page))
		tabs.add_child(tab)
		_tabs[page] = tab

	content.add_theme_constant_override("separation", 9)
	_add_header("")  # (just the item's name: the tab says Inventory)
	_add_own_slots()


## Called by Game once: takes in the journal page as the second tab.
func add_journal(journal: JournalPanel) -> void:
	_journal = journal
	var page_size := Vector2(journal.offset_right - journal.offset_left, PAGE_HEIGHT)
	# (Filling a space of its own keeps the page's size when its text wraps.)
	var space := Control.new()
	space.mouse_filter = Control.MOUSE_FILTER_IGNORE
	space.position = Vector2((FRAME_WIDTH - page_size.x) / 2.0, TAB_ROOM)
	space.size = page_size
	_frame.add_child(space)
	journal.reparent(space, false)
	journal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func open(player: Player) -> void:
	_open_slots(player)
	show_page(Page.INVENTORY)


func show_page(page: Page) -> void:
	_put_back_held()
	Controls.drop_focus(_focus_buttons())
	_page = page
	_panel.visible = page == Page.INVENTORY
	_journal.visible = page == Page.JOURNAL
	_journal.refresh()
	# (Its slots are in the window.)
	Game.current.toolbar.visible = page != Page.INVENTORY
	for tab: Page in _tabs:
		_style_tab(_tabs[tab], tab == page)
	# In the middle, under the tabs, as big as its slots need.
	_panel.reset_size()
	_panel.position = Vector2((FRAME_WIDTH - _panel.size.x) / 2.0, TAB_ROOM)
	if Controls.using_gamepad:
		Controls.focus_first(_focus_buttons())
	_refresh()


func _focus_buttons() -> Array:
	return _journal.focus_buttons() if _page == Page.JOURNAL else _buttons


## The open page's tab is the window's colour; the other is darker.
func _style_tab(tab: Button, is_open: bool) -> void:
	for state in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		var style := _window_style()
		style.set_content_margin_all(0)
		style.set_border_width_all(3)
		if not is_open:
			style.bg_color = LIGHT if state == "hover" else SHADE
		tab.add_theme_stylebox_override(state, style)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		tab.add_theme_color_override(state, INK if is_open else FRAME)


func _input(event: InputEvent) -> void:
	if visible and event is InputEventJoypadButton \
			and (event.is_action_pressed("next_tool") or event.is_action_pressed("prev_tool")):
		show_page(Page.JOURNAL if _page == Page.INVENTORY else Page.INVENTORY)
		get_viewport().set_input_as_handled()
		return
	super(event)


## (The journal page has no slots.)
func _slot_shortcut(event: InputEvent) -> bool:
	return _page == Page.INVENTORY and super(event)
