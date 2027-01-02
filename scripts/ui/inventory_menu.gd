class_name InventoryMenu
extends SlotWindow
## The window I (B on a controller) opens, with a row of icon tabs along the
## top:
##   Inventory      her inventory slots and, under them, her toolbar. It
##                  always opens on this one.
##   Journal        the journal page (JournalPanel).
##   Ghosts, Relationships, Jobs
##                  empty windows for now. To fill one in, add its contents to
##                  _blank_pages[Page.GHOSTS] (and so on) in _build.
## I or Esc (B on a controller) closes it.
##
## To add a tab: add it to Page and give it an icon in PAGE_ICONS. The tabs
## run left to right in PAGE_ICONS' order.
##
## How items move is in SlotWindow. On a controller LB / RB change tab. The game
## keeps running while it's open (the ghost too).

enum Page { INVENTORY, JOURNAL, GHOSTS, RELATIONSHIPS, JOBS }

## Each tab's icon (16x16), exported from the Aseprite file beside it.
const PAGE_ICONS := {
	Page.INVENTORY: preload("res://art/menu/inventory.png"),
	Page.JOURNAL: preload("res://art/menu/journal.png"),
	Page.GHOSTS: preload("res://art/menu/ghosts.png"),
	Page.RELATIONSHIPS: preload("res://art/menu/relationships.png"),
	Page.JOBS: preload("res://art/menu/jobs.png"),
}
## The tab behind the icons: frames tagged "open" and "closed" (see the JSON
## next to it).
const TAB_ART := preload("res://art/menu/tabs.png")
## Size of a tab, the gap between two, and where the icon's top-left corner
## goes on it, in the art's own px (drawn ART_SCALE times bigger).
const TAB_SIZE := Vector2(22, 20)
const TAB_GAP := 2.0
const TAB_ICON_AT := Vector2(3, 2)
## How much brighter a closed tab gets under the mouse (1 = no change).
const TAB_HOVER_BRIGHTNESS := 1.15
## The space the pages sit in (px): the journal page's height, with room for
## the tabs above. The same amount is left free below, so the page itself is
## in the middle of the screen.
const PAGE_HEIGHT := 504.0
const FRAME_WIDTH := 640.0
## How far down the page starts: 3 art px (the page's border) less than a tab
## is tall, so the tabs overlap the border and the open one joins onto the page.
const TAB_ROOM := 51.0

var _page := Page.INVENTORY
var _journal: JournalPanel
var _frame: Control
var _panel: PanelContainer
var _tabs := {}   # Page -> Button
var _blank_pages := {}   # Page -> PanelContainer


func _build() -> void:
	_frame = Control.new()
	_frame.custom_minimum_size = Vector2(FRAME_WIDTH, PAGE_HEIGHT + 2.0 * TAB_ROOM)
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_frame)
	_panel = content.get_parent() as PanelContainer
	_panel.add_theme_stylebox_override("panel", _window_style())
	_panel.reparent(_frame, false)

	for page: Page in [Page.GHOSTS, Page.RELATIONSHIPS, Page.JOBS]:
		var blank := PanelContainer.new()
		blank.add_theme_stylebox_override("panel", _window_style())
		blank.visible = false
		_frame.add_child(blank)
		_blank_pages[page] = blank

	# The row of tabs, in the middle. (Placed by hand rather than in a box, so
	# the open one can go in front of the page and the rest behind it.)
	var tab_step := (TAB_SIZE.x + TAB_GAP) * ART_SCALE
	var left := (FRAME_WIDTH - (tab_step * PAGE_ICONS.size() - TAB_GAP * ART_SCALE)) / 2.0
	for page: Page in PAGE_ICONS:
		# (Not _make_button: the D-pad only moves between the slots.)
		var tab := Button.new()
		tab.position = Vector2(roundf(left + tab_step * _tabs.size()), 0)
		tab.size = TAB_SIZE * ART_SCALE
		tab.focus_mode = Control.FOCUS_NONE
		for state in ["normal", "hover", "pressed", "focus", "hover_pressed"]:
			tab.add_theme_stylebox_override(state, StyleBoxEmpty.new())
		tab.pressed.connect(show_page.bind(page))
		tab.draw.connect(_draw_tab.bind(tab, page))
		_frame.add_child(tab)
		_tabs[page] = tab

	content.add_theme_constant_override("separation", 9)
	_add_header("Inventory")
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
	# The open tab goes in front of the page, the others behind it.
	for tab: Page in _tabs:
		_frame.move_child(_tabs[tab], -1 if tab == page else 0)
		_tabs[tab].queue_redraw()
	# In the middle, under the tabs, as big as its slots need.
	_panel.reset_size()
	_panel.position = Vector2(roundf((FRAME_WIDTH - _panel.size.x) / 2.0), TAB_ROOM)
	# The empty pages are the same size as the inventory.
	for blank: Page in _blank_pages:
		_blank_pages[blank].visible = blank == page
		_blank_pages[blank].position = _panel.position
		_blank_pages[blank].size = _panel.size
	if Controls.using_gamepad:
		Controls.focus_first(_focus_buttons())
	_refresh()


func _focus_buttons() -> Array:
	match _page:
		Page.INVENTORY:
			return _buttons
		Page.JOURNAL:
			return _journal.focus_buttons()
	return []  # (nothing on the empty pages yet)


## Draws `page`'s tab: the open or closed frame, with its icon on top.
func _draw_tab(tab: Button, page: Page) -> void:
	var is_open := page == _page
	var tint := Color.WHITE
	if tab.is_hovered() and not is_open:
		tint = Color(TAB_HOVER_BRIGHTNESS, TAB_HOVER_BRIGHTNESS, TAB_HOVER_BRIGHTNESS)
	var sheet := ItemPickup.sheet_for(TAB_ART)
	var frame: int = sheet.tags["open" if is_open else "closed"].x
	tab.draw_texture_rect_region(TAB_ART, Rect2(Vector2.ZERO, tab.size), sheet.frames[frame].region, tint)
	var icon: Texture2D = PAGE_ICONS[page]
	tab.draw_texture_rect(icon, Rect2(TAB_ICON_AT * ART_SCALE, icon.get_size() * ART_SCALE), false, tint)


func _input(event: InputEvent) -> void:
	if visible and event is InputEventJoypadButton \
			and (event.is_action_pressed("next_tool") or event.is_action_pressed("prev_tool")):
		# The next tab along, or the one before, going round at the ends.
		var pages := PAGE_ICONS.keys()
		var step := 1 if event.is_action_pressed("next_tool") else -1
		show_page(pages[posmod(pages.find(_page) + step, pages.size())])
		get_viewport().set_input_as_handled()
		return
	super(event)


## (Only the inventory page has slots.)
func _slot_shortcut(event: InputEvent) -> bool:
	return _page == Page.INVENTORY and super(event)
