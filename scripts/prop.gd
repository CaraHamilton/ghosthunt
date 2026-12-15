@tool
class_name Prop
extends StaticBody2D
## A piece of furniture placed in the editor: bed, dresser, closet, rug,
## bookcase... Solid props block the player, the ghost and its line of sight
## (useful cover to break away behind during a hunt); flat ones (rugs) are
## walked over and always drawn under everything else.
##
## Each piece of furniture has its own scene in res://scenes/furniture/ with
## its art and footprints set; houses place instances of those and pick
## which way each one faces.
##
## The node's origin is the bottom-centre of its footprint (for Y-sorting).
## The art is drawn with its bottom-centre on the origin, so anything standing
## up off the floor (a headboard, the front of a bookcase) sticks up above
## the footprint. Until it has art, a prop shows a coloured placeholder box.
##
## Art can be a single picture, or an Aseprite sheet with one frame per
## direction: export it with File > Export Sprite Sheet, with JSON Data
## (Meta: Tags) saved next to the PNG under the same name (bed.png +
## bed.json), and tag the frames "down", "right", "up" and "left". Every
## frame's floor area should sit at the bottom-centre of the canvas. Not
## every direction needs a frame: a missing "left" shows the "right" frame
## (and vice versa), and a missing "up" shows "down", as does anything else
## missing.
##
## A sheet can also hold animations: tag a run of frames (e.g. "lit") and set
## `animation` to that tag's name to loop it, with each frame shown for as
## long as its duration in Aseprite. The animation replaces the facing frame.
##
## Pixels that glow (a cigarette's lit tip, a screen) go in `glow_art`.

enum Facing { DOWN, RIGHT, UP, LEFT }

## Frame tags to look for for each facing, in order: its own, then the
## frames shown instead when the sheet doesn't have one for that way.
const FALLBACK_TAGS := [
	["down"],
	["right", "left", "down"],
	["up", "down"],
	["left", "right", "down"],
]

## The prop's picture or sheet (1x art). Leave empty for a placeholder box.
@export var art: Texture2D:
	set(value):
		art = value
		queue_redraw()
## Pixels that glow, drawn over `art` at their full colour whatever the
## darkness, but without lighting anything up around them (e.g. a
## cigarette's lit tip). A copy of `art` - the same size and frames - with
## only the glowing pixels drawn and everything else transparent. Its frame
## changes with the art's. (Switchables have their own Glow Art, shown only
## while switched on.)
@export var glow_art: Texture2D:
	set(value):
		glow_art = value
		queue_redraw()
## Which way the furniture faces (which frame of the sheet is shown, and
## which footprint is used).
@export var facing := Facing.DOWN:
	set(value):
		facing = value
		queue_redraw()
## Name of a tag in the sheet whose frames loop as an animation (e.g. "lit").
## Leave empty to show the facing frame instead.
@export var animation := "":
	set(value):
		animation = value
		set_process(animation != "")
		queue_redraw()
## Area on the floor (width, depth) in px when facing down or up. Blocks
## movement and the ghost.
@export var footprint := Vector2(32, 16):
	set(value):
		footprint = value
		queue_redraw()
## Area on the floor when facing right or left. Leave at (0, 0) to use
## `footprint`.
@export var side_footprint := Vector2.ZERO:
	set(value):
		side_footprint = value
		queue_redraw()
## Move it so its footprint sits in the middle of the floor tile(s) it's over,
## instead of along the front edge - for furniture smaller than its tiles,
## like a standing lamp. Draw the art standing on the bottom of its canvas as
## usual; this moves the art along with the footprint. The editor draws it
## where it will end up; the node itself only moves when the game starts.
@export var center_on_tile := false:
	set(value):
		center_on_tile = value
		queue_redraw()
## Colour of the placeholder box (unused once the prop has art).
@export var color := Color("8a5a3b"):
	set(value):
		color = value
		queue_redraw()
## Solid props block movement and the ghost's pathfinding and sight.
@export var solid := true
## Flat props (rugs) are walked over and drawn underneath everything.
@export var flat := false:
	set(value):
		flat = value
		z_index = -1 if flat else 0
		queue_redraw()
## Tables, desks, counters...: the player can place items on top (one per
## floor tile the footprint covers), instead of the prop blocking them.
@export var surface := false:
	set(value):
		surface = value
		queue_redraw()
## How far (px) the top of the surface is above the floor in the art: items
## on it are drawn this much higher (and a lighter lights from up there). In
## the editor, the blue box shows where the top is - line it up with the art.
@export var surface_height := 12.0:
	set(value):
		surface_height = value
		queue_redraw()


## Cached sheet (see _sheet), and when it was read.
## A CPU copy of `art`, for is_art_at (made the first time it's needed).
var _art_image: Image
var _art_image_of: Texture2D
var _sheet_cache := {}
var _sheet_path := ""
var _sheet_time := 0
## Where glow_art is drawn: a canvas item over the prop's own, unaffected by
## the darkness and lights (made the first time it's needed).
var _glow_item := RID()
static var _unshaded: CanvasItemMaterial


func _ready() -> void:
	set_process(animation != "")
	if Engine.is_editor_hint():
		# Redraw when moved, to show where center_on_tile puts it.
		set_notify_transform(true)
		return
	global_position += tile_center_shift()
	collision_mask = 0
	collision_layer = 0
	if solid and not flat:
		add_to_group("nav_obstacles")
		collision_layer = 1
		var size := current_footprint()
		var shape := CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		rect.size = size
		shape.shape = rect
		shape.position = Vector2(0, -size.y / 2.0)
		add_child(shape)


## The footprint for the way the prop is facing.
func current_footprint() -> Vector2:
	if (facing == Facing.RIGHT or facing == Facing.LEFT) and side_footprint != Vector2.ZERO:
		return side_footprint
	return footprint


## The prop's area on the floor, in global coordinates.
func get_footprint() -> Rect2:
	var size := current_footprint()
	return Rect2(global_position + Vector2(-size.x / 2.0, -size.y), size)


## With center_on_tile: how far (px) to move it so its footprint is in the
## middle of the floor tile(s) it's over - one tile for a lamp, the middle of
## two for something 20px wide. Zero with it off, or outside a house.
func tile_center_shift() -> Vector2:
	if not center_on_tile:
		return Vector2.ZERO
	return DecorSnap.center_shift(self, current_footprint())


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSFORM_CHANGED and center_on_tile:
		queue_redraw()
	elif what == NOTIFICATION_PREDELETE and _glow_item.is_valid():
		RenderingServer.free_rid(_glow_item)


func _draw() -> void:
	# In the editor, draw it where center_on_tile will put it (in the game
	# it has already moved there).
	var at := tile_center_shift() if Engine.is_editor_hint() else Vector2.ZERO
	draw_set_transform(at)
	var size := current_footprint()
	var r := Rect2(-size.x / 2.0, -size.y, size.x, size.y)
	if art:
		_draw_art(at)
		# Show the footprint in the editor, to help line it up with the art.
		if Engine.is_editor_hint():
			draw_rect(r, Color(1, 1, 1, 0.4), false, 1.0)
			if surface:
				draw_rect(Rect2(r.position - Vector2(0, surface_height), r.size),
					Color(0.4, 0.8, 1, 0.7), false, 1.0)
		return

	# Placeholder box
	if flat:
		draw_rect(r, color)
		draw_rect(r.grow(-4), color.lightened(0.15), false, 2.0)
	else:
		draw_rect(Rect2(r.position + Vector2(2, 3), r.size), Color(0, 0, 0, 0.25))
		draw_rect(r, color)
		draw_rect(Rect2(r.position, Vector2(r.size.x, 4)), color.lightened(0.2))
		draw_rect(r, color.darkened(0.4), false, 1.0)


# --- Art and sheets -------------------------------------------------------

func _process(_delta: float) -> void:
	# Redraw while animating, so the frame advances.
	if art and _frames_to_show().size() > 1:
		queue_redraw()


## The area its art covers on screen, in global coordinates (the whole frame
## canvas). Without art, its footprint.
func get_art_rect() -> Rect2:
	if art == null:
		return get_footprint()
	var frames := _frames_to_show()
	var size := Vector2(art.get_size()) if frames.is_empty() else (frames[0].canvas as Vector2)
	return Rect2(global_position + Vector2(-floorf(size.x / 2.0), -size.y), size)


## True if `point` (global) is on a drawn pixel of the art - not the
## see-through parts of its frame. Without art, inside the footprint.
func is_art_at(point: Vector2) -> bool:
	if art == null:
		return get_footprint().has_point(point)
	var local := point - global_position
	var pixel: Vector2
	var frames := _frames_to_show()
	if frames.is_empty():
		var corner := Vector2(-floorf(art.get_width() / 2.0), -art.get_height())
		if not Rect2(corner, art.get_size()).has_point(local):
			return false
		pixel = local - corner
	else:
		var f: Dictionary = frames[0]
		var canvas: Vector2 = f.canvas
		var region: Rect2 = f.region
		var corner: Vector2 = Vector2(-floorf(canvas.x / 2.0), -canvas.y) + f.offset
		if not Rect2(corner, region.size).has_point(local):
			return false
		pixel = region.position + (local - corner)
	if _art_image == null or _art_image_of != art:
		_art_image = art.get_image()
		_art_image_of = art
		if _art_image and _art_image.is_compressed():
			_art_image.decompress()
	if _art_image == null:
		return true
	var p := Vector2i(pixel.floor()).clamp(Vector2i.ZERO, _art_image.get_size() - Vector2i.ONE)
	return _art_image.get_pixelv(p).a > 0.1


## Draws the art's current frame. `at` is where the caller's
## draw_set_transform has moved it to (glow_art is drawn there too).
func _draw_art(at := Vector2.ZERO) -> void:
	var frames := _frames_to_show()
	if frames.is_empty():
		# A single picture.
		var corner := Vector2(-floorf(art.get_width() / 2.0), -art.get_height())
		draw_texture(art, corner)
		_draw_glow(Rect2(corner + at, art.get_size()), Rect2(Vector2.ZERO, art.get_size()))
		return

	var f: Dictionary = frames[0]
	if frames.size() > 1:
		# Pick the animation frame for now: all props share one clock.
		var total := 0
		for fr: Dictionary in frames:
			total += fr.duration
		var t := Time.get_ticks_msec() % maxi(total, 1)
		for fr: Dictionary in frames:
			if t < fr.duration:
				f = fr
				break
			t -= fr.duration
	var canvas: Vector2 = f.canvas
	var region: Rect2 = f.region
	# Place the frame's canvas bottom-centre on the origin (`offset` is where
	# the frame sits on its canvas, if Aseprite trimmed it).
	var pos: Vector2 = Vector2(-floorf(canvas.x / 2.0), -canvas.y) + f.offset
	draw_texture_rect_region(art, Rect2(pos, region.size), region)
	_draw_glow(Rect2(pos + at, region.size), region)


## Draws glow_art's `region` at `rect` (relative to the prop), unshaded so the
## darkness doesn't dim it. Clears it when there's no glow_art.
func _draw_glow(rect: Rect2, region: Rect2) -> void:
	if glow_art == null:
		if _glow_item.is_valid():
			RenderingServer.canvas_item_clear(_glow_item)
		return
	if not _glow_item.is_valid():
		if _unshaded == null:
			_unshaded = CanvasItemMaterial.new()
			_unshaded.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
		_glow_item = RenderingServer.canvas_item_create()
		RenderingServer.canvas_item_set_parent(_glow_item, get_canvas_item())
		RenderingServer.canvas_item_set_material(_glow_item, _unshaded.get_rid())
	RenderingServer.canvas_item_clear(_glow_item)
	RenderingServer.canvas_item_add_texture_rect_region(_glow_item, rect, glow_art.get_rid(), region)


## The frames to draw: the `animation` tag's frames if it has one, else the
## single frame for `facing` (or the sheet's first frame). Empty if `art` is a
## single picture.
func _frames_to_show() -> Array:
	var sheet := _sheet()
	if sheet.is_empty():
		return []
	var frames: Array = sheet.frames
	var tags: Dictionary = sheet.tags
	var key := animation.to_lower()
	if key != "" and tags.has(key):
		var span: Vector2i = tags[key]
		return frames.slice(span.x, span.y + 1)
	var tag := facing_tag()
	if tag != "":
		return [frames[(tags[tag] as Vector2i).x]]
	return [frames[0]]


## True if `art`'s sheet has a tag called `tag` (any case).
func has_tag(tag: String) -> bool:
	return art != null and _sheet().get("tags", {}).has(tag.to_lower())


## The tag of the frame shown for `facing` ("right" for a "left"-facing prop
## with no "left" frame...), or "" if the sheet has none of them.
func facing_tag() -> String:
	for tag: String in FALLBACK_TAGS[facing]:
		if has_tag(tag):
			return tag
	return ""


## `art`'s sheet, read from the Aseprite JSON next to it: {frames, tags}.
## frames: each {region, canvas, offset, duration (ms)}, in order.
## tags: tag name (lower case) -> Vector2i(first frame, last frame).
## Empty if `art` is a single picture.
func _sheet() -> Dictionary:
	var json_path := art.resource_path.get_basename() + ".json"
	# Read it once; in the editor, again whenever it's re-exported.
	var time := FileAccess.get_modified_time(json_path) if Engine.is_editor_hint() else 0
	if json_path == _sheet_path and time == _sheet_time:
		return _sheet_cache
	_sheet_path = json_path
	_sheet_time = time
	_sheet_cache = read_sheet(json_path)
	return _sheet_cache


## Reads an Aseprite JSON sheet (see _sheet). Also used for items' floor art
## (ItemPickup).
static func read_sheet(json_path: String) -> Dictionary:
	if not ResourceLoader.exists(json_path):
		return {}
	var mode := ResourceLoader.CACHE_MODE_REPLACE if Engine.is_editor_hint() else ResourceLoader.CACHE_MODE_REUSE
	var json := ResourceLoader.load(json_path, "JSON", mode) as JSON
	if json == null or not json.data is Dictionary:
		return {}
	var data: Dictionary = json.data
	# Aseprite saves frames as a list or as a dictionary (Hash), in order.
	var raw: Variant = data.get("frames", [])
	var list: Array = (raw as Dictionary).values() if raw is Dictionary else raw
	if list.is_empty():
		return {}

	var frames := []
	for f: Dictionary in list:
		frames.append({
			region = _rect(f.frame),
			canvas = Vector2(f.sourceSize.w, f.sourceSize.h),
			offset = _rect(f.spriteSourceSize).position,
			duration = int(f.get("duration", 100)),
		})
	var tags := {}
	for t: Dictionary in data.get("meta", {}).get("frameTags", []):
		var first := clampi(int(t.from), 0, frames.size() - 1)
		var last := clampi(int(t.to), first, frames.size() - 1)
		tags[(t.name as String).to_lower()] = Vector2i(first, last)
	return {frames = frames, tags = tags}


static func _rect(r: Dictionary) -> Rect2:
	return Rect2(r.x, r.y, r.w, r.h)
