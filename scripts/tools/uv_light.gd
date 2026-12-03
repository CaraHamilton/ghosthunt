class_name UVLight
extends ItemInstance
## A UV flashlight. While it's in hand (no button needed) it shines a purple beam of
## real light about 4 tiles in front of the holder. Ghost residue (left by
## some ghost types on things they touch) glows green wherever the beam falls
## on it - see UVBeam.
##
## The beam starts at the flashlight's lens in the held art: the brightest
## pixels of each frame of the held_sheet, so it follows the hand's bob and
## any redraw. Frames with no lens showing (facing up, the light is in front
## of her) use the facing-down lens, mirrored to her other side.
##
## Set down, it stays on, shining out of the floor art's lens (see
## on_dropped).


## Always in use while it's in hand - no button to hold.
func _init() -> void:
	always_on = true


## Where the beam starts if the held art has no lens to find (player space).
const DEFAULT_LENS := Vector2(0, -6)
## Pixels at least this bright (0-1), and within LENS_TOLERANCE of the
## brightest pixel in the frame, count as the lens.
const MIN_LENS_BRIGHTNESS := 0.4
const LENS_TOLERANCE := 0.05

var _beam: UVBeam
var _held_image: Image
## Lens centre per frame, in frame pixels: Vector2i(row, frame) (held art)
## or the frame's Rect2i (floor art) -> Vector2,
## or Vector2.INF if that frame has no lens.
var _lens_cache := {}


func start_use() -> void:
	_attach_beam(holder)
	_beam.set_player_glow(true)
	_beam.visible = true


func stop_use() -> void:
	if _beam:
		_beam.visible = false


func process_use(_delta: float) -> void:
	_beam.position = _lens_position()
	_beam.rotation = holder.facing.angle()


## Set down, it stays on, pointing the way the player was facing when she
## set it down (placed_facing, rounded to down, right, up or left). The floor
## art shows the frame for that way (art/overworld/uv_light_overworld.png,
## tagged in Aseprite - see ItemPickup.floor_frame_region), and the beam
## starts at that frame's lens (its brightest pixels). A frame with no lens
## showing starts it at the middle of the art's edge on that side. It lights
## residue there like in hand.
func on_dropped(node: Node2D) -> void:
	_attach_beam(node)
	_beam.set_player_glow(false)
	var facing := Vector2.DOWN
	match ItemPickup.facing_of(placed_facing):
		Prop.Facing.RIGHT:
			facing = Vector2.RIGHT
		Prop.Facing.LEFT:
			facing = Vector2.LEFT
		Prop.Facing.UP:
			facing = Vector2.UP
	_beam.rotation = facing.angle()
	var pickup := node as ItemPickup
	if data.floor_sprite and pickup:
		var region := pickup.floor_frame_region()
		var lens := _find_floor_lens(region)
		if lens == Vector2.INF:
			lens = region.size / 2.0 + facing * region.size / 2.0
		# ItemPickup draws the frame bottom-centre on the node, raised by
		# `elevation` on a table.
		var corner := Vector2(-region.size.x / 2.0, -region.size.y - pickup.elevation)
		_beam.position = corner + lens
	else:
		_beam.position = DEFAULT_LENS
	_beam.visible = true


## Back in hand, the beam goes back to her (start_use turns it on while the
## light is selected).
func on_picked_up(player: Player) -> void:
	if _beam:
		_attach_beam(player)
		_beam.visible = false


## Makes the beam if needed and moves it onto `parent`.
func _attach_beam(parent: Node2D) -> void:
	if _beam == null or not is_instance_valid(_beam):
		_beam = UVBeam.new()
		parent.add_child(_beam)
	elif _beam.get_parent() != parent:
		_beam.reparent(parent, false)


## The centre of the lens (brightest pixels) in `region` of the floor art, in
## that frame's pixels, or INF if there's none.
func _find_floor_lens(region: Rect2) -> Vector2:
	var key := Rect2i(region)
	if not _lens_cache.has(key):
		_lens_cache[key] = _brightest_centre(data.floor_sprite.get_image(), key)
	return _lens_cache[key]


## Where the lens is right now, in the holder's space.
func _lens_position() -> Vector2:
	var sprite := holder.sprite
	var row := Player.HELD_ROWS.find(sprite.animation)
	if row == -1 or data.held_sheet == null:
		return DEFAULT_LENS
	var lens := _find_lens(row, sprite.frame)
	var frame_width := float(data.held_sheet.get_width()) / holder.held_item.hframes
	if lens == Vector2.INF and Player.HELD_ROWS[row] == &"hold_up":
		lens = _find_lens(Player.HELD_ROWS.find(&"hold_down"), sprite.frame)
		if lens != Vector2.INF:
			lens.x = frame_width - lens.x  # the hand on her other side
	if lens == Vector2.INF:
		return DEFAULT_LENS
	if sprite.flip_h:
		lens.x = frame_width - lens.x
	var frame_size := Vector2(frame_width, float(data.held_sheet.get_height()) / holder.held_item.vframes)
	return sprite.position - frame_size / 2.0 + lens  # the sprite is centred


## The centre of the lens (brightest pixels) in one frame of the held sheet,
## in that frame's pixels, or INF if there's none.
func _find_lens(row: int, frame: int) -> Vector2:
	var key := Vector2i(row, frame)
	if _lens_cache.has(key):
		return _lens_cache[key]
	if _held_image == null:
		_held_image = data.held_sheet.get_image()
	var size := Vector2i(_held_image.get_width() / holder.held_item.hframes,
		_held_image.get_height() / holder.held_item.vframes)
	var result := _brightest_centre(_held_image, Rect2i(Vector2i(frame, row) * size, size))
	_lens_cache[key] = result
	return result


## The centre of the brightest pixels in `area` of `img`, in the area's own
## pixels, or INF if nothing there is bright enough to be a lens.
func _brightest_centre(img: Image, area: Rect2i) -> Vector2:
	var corner := area.position
	var size := area.size
	var brightest := 0.0
	var pixels: Array[Vector2i] = []
	var levels: Array[float] = []
	for y in size.y:
		for x in size.x:
			var color := img.get_pixelv(corner + Vector2i(x, y))
			if color.a < 0.5:
				continue
			pixels.append(Vector2i(x, y))
			levels.append(color.get_luminance())
			brightest = maxf(brightest, color.get_luminance())
	var result := Vector2.INF
	if brightest >= MIN_LENS_BRIGHTNESS:
		var sum := Vector2.ZERO
		var count := 0
		for i in pixels.size():
			if levels[i] >= brightest - LENS_TOLERANCE:
				sum += Vector2(pixels[i]) + Vector2(0.5, 0.5)  # pixel centres
				count += 1
		result = sum / count
	return result
