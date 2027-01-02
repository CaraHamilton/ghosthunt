extends Control
## Stardew-style toolbar along the bottom of the screen. Shows the first
## slots of the player's inventory, highlights the selected one, and shows
## the active item's text readout, if it has one, above it
## while in use. Stacks show their count in the corner.
##
## The bar (slot numbers included) is res://art/overlay/toolbar.png and the selection
## res://art/overlay/toolbar_select.png. They can be exported at 1x or any bigger
## size: they're always drawn ART_SCALE times their Aseprite size. The
## constants below say where the slots are in the bar art, in its 1x pixels.
##
## Stack counts are drawn with res://art/overlay/numbers.png: the ten digits
## stacked top to bottom (or side by side), all the same size, in the order
## of DIGIT_ORDER. Unlike the bar, they must be exported at 3x.
const BAR := preload("res://art/overlay/toolbar.png")
const SELECT := preload("res://art/overlay/toolbar_select.png")
const DIGITS := preload("res://art/overlay/numbers.png")
## Which digit each cell of DIGITS shows, first to last (0 is drawn last).
const DIGIT_ORDER := "1234567890"
## How far (1x px) each digit of a count is from the next. Digits are 5 wide
## with an outline, so 4 lets neighbours share their outline.
const DIGIT_STEP := 4.0
## How far in (1x px) a count sits from its slot's bottom-right corner.
const COUNT_INSET := Vector2(1, 1)
## How much bigger the art is drawn than its Aseprite pixels.
const ART_SCALE := 3.0
## Size of the bar and the selection's canvases in Aseprite.
const BAR_SIZE := Vector2(204, 28)
const SELECT_SIZE := Vector2(24, 24)
## Top-left of the first slot's box.
const FIRST_SLOT := Vector2(4, 4)
## Distance from one slot to the next (box + gap).
const SLOT_STEP := 22.0
## Width/height of a slot's box. Icons (16px) sit in the middle.
const SLOT_SIZE := 20.0
const ICON_SIZE := 16.0

## How see-through the bar's background is (1 = solid, 0 = invisible). The
## icons, counts and selection box stay solid.
@export_range(0.0, 1.0) var background_opacity := 0.8:
	set(value):
		background_opacity = value
		queue_redraw()

var player: Player:
	set(value):
		player = value
		player.inventory.changed.connect(queue_redraw)
		queue_redraw()

@onready var readout: Label = $Readout


func _process(_delta: float) -> void:
	if player == null:
		return
	var item := player.selected_item
	var text := item.get_readout() if player.is_using_item and item else ""
	readout.text = text
	readout.visible = text != ""


## Slot `i`'s box, in screen pixels relative to the toolbar.
func slot_rect(i: int) -> Rect2:
	var pos := FIRST_SLOT + Vector2(i * SLOT_STEP, 0)
	return Rect2(pos * ART_SCALE, Vector2.ONE * SLOT_SIZE * ART_SCALE)


## Slot `i`'s box in the BAR picture, in that picture's own pixels (whatever
## size it was exported at).
func slot_source(i: int) -> Rect2:
	var export_scale := BAR.get_width() / BAR_SIZE.x
	return Rect2((FIRST_SLOT + Vector2(i * SLOT_STEP, 0)) * export_scale, Vector2.ONE * SLOT_SIZE * export_scale)


func _draw() -> void:
	if player == null:
		return
	draw_texture_rect(BAR, Rect2(Vector2.ZERO, BAR_SIZE * ART_SCALE), false, Color(1, 1, 1, background_opacity))
	for i in Player.TOOLBAR_SLOTS:
		var rect := slot_rect(i)
		var item := player.inventory.get_item(i)
		if item:
			item.draw_icon(self, rect.grow(-(SLOT_SIZE - ICON_SIZE) / 2.0 * ART_SCALE))
			if item.count > 1:
				draw_count(self, item.count, rect.end - COUNT_INSET * ART_SCALE)
	# The highlight is centred on the selected slot (it can be bigger than it).
	var selected := slot_rect(player.selected_slot)
	var select_size := SELECT_SIZE * ART_SCALE
	draw_texture_rect(SELECT, Rect2(selected.get_center() - select_size / 2.0, select_size), false)


## Draws `count` in pixel digits (DIGITS) on `canvas` (this toolbar, or a slot
## in the glove box's window), its bottom-right corner at `corner` (screen
## pixels relative to it).
func draw_count(canvas: CanvasItem, count: int, corner: Vector2) -> void:
	var vertical := DIGITS.get_height() > DIGITS.get_width()
	var cell := Vector2(DIGITS.get_width(), DIGITS.get_height() / 10.0) if vertical \
		else Vector2(DIGITS.get_width() / 10.0, DIGITS.get_height())
	var text := str(count)
	var right := corner.x
	for i in range(text.length() - 1, -1, -1):
		var index := DIGIT_ORDER.find(text[i])
		var source := Rect2(Vector2(0, cell.y * index) if vertical else Vector2(cell.x * index, 0), cell)
		canvas.draw_texture_rect_region(DIGITS, Rect2(Vector2(right - cell.x, corner.y - cell.y), cell), source)
		right -= DIGIT_STEP * ART_SCALE
