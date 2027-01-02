class_name ItemPickup
extends Node2D
## An item lying on the floor. Shows the item's floor_sprite (or a small
## version of its icon); E picks it up. Holds the very same ItemInstance that
## was dropped, so picking it back up returns it with its state intact (and the
## item keeps working while it lies here, e.g. a thermometer keeps measuring).
##
## Items whose ItemData.world_scene is set use that scene instead (e.g. the
## doll, which ghosts possess); this is the default for everything else.

const DEFAULT_SCENE_PATH := "res://scenes/item_pickup.tscn"
## Width/height (px) of the item's icon when drawn on the floor.
const FLOOR_ICON_SIZE := 12.0
## Physics layer 3 ("placed_tools"): placed tools. The player's collision
## mask includes it, the ghost's doesn't.
const PLACED_TOOLS_LAYER := 4

## The item lying here (set before the node is added to the scene).
var item: ItemInstance
## How far (px) above its position the item is drawn - e.g. on a table, the
## node sits at the table's front edge (to Y-sort in front of it) and the
## item is drawn up on its top. 0 on the floor. Set before adding the node.
var elevation := 0.0
## On the floor: how far (px) the node sits above its tile's front edge, so
## the item's base is in the middle of the tile. The whole node moves up (not just the art), so it Y-sorts
## from its base like furniture: the player standing just in front of it is
## drawn in front. Set before adding the node (see `place`).
var tile_lift := 0.0


## Puts `item` on the floor at `at` in `world` and returns the node
## representing it (an ItemPickup, or the item's own world scene). Its world
## scene needs an `elevation` property to be placed on tables.
## `lift` centres it on its tile (see tile_lift): the node goes that much
## higher, if its scene has a `tile_lift` property (ItemPickup, Doll and
## GhostCandle do).
static func drop(item: ItemInstance, world: Node2D, at: Vector2, raise := 0.0, lift := 0.0) -> Node2D:
	var scene: PackedScene = item.data.world_scene if item.data.world_scene else load(DEFAULT_SCENE_PATH)
	var node: Node2D = scene.instantiate()
	node.item = item
	node.position = at
	if "elevation" in node:
		node.elevation = raise
	if lift != 0.0 and "tile_lift" in node:
		node.tile_lift = lift
		node.position.y -= lift
	# Lit by the brightest light it touches, like the player.
	node.add_child(BrightestLightTint.new())
	world.add_child(node)
	item.holder = null
	item.world_node = node
	item.on_dropped(node)
	return node


## Places `item` on a tile: `spot` is from House.get_place_spot (and must be
## ok). The tile then counts as taken until the item is picked up.
static func place(item: ItemInstance, world: Node2D, spot: Dictionary) -> Node2D:
	# Centre its base on the tile (see ItemData.footprint and side_footprint): on the floor the
	# node moves up (tile_lift); on a table it rests further back on the top
	# instead (the node stays at the table's front edge, so it still sorts in
	# front of the table).
	var back := DecorSnap.center_lift(item.placed_footprint().y)
	var lift := 0.0
	if spot.surface == null:
		lift = back
	elif Game.current and Game.current.house:
		spot = spot.duplicate()
		Game.current.house.push_back_on_surface(spot, back)
	var node := drop(item, world, spot.position, spot.elevation, lift)
	node.set_meta("place_tile", spot.cell)
	# The tile outline shown when it was placed (lifted onto the table top for
	# a table) - right click shows the same one to pick it up.
	node.set_meta("place_rect", spot.rect)
	node.add_to_group(House.PLACED_GROUP)
	if spot.surface == null:
		var lifted: float = node.get("tile_lift") if "tile_lift" in node else 0.0
		_add_blocker(node, item.placed_footprint(), lifted)
	return node


## Makes a tool placed on the floor solid for the player: a box of the
## item's `footprint` size (ItemData, at most 16x16) in the middle of the
## tile, on the "placed_tools" physics layer. The player collides with that
## layer, the ghost doesn't, so ghosts pass straight over it. It's a child of
## the item's node, so it goes when the item is picked up. (Tools on tables
## don't need one - the table already blocks.)
## `lift`: how far the node sits above the tile's front edge (tile_lift).
static func _add_blocker(node: Node2D, footprint: Vector2, lift := 0.0) -> void:
	var size := footprint.clamp(Vector2.ZERO, Vector2(16, 16))
	if size.x <= 0.0 or size.y <= 0.0:
		return  # no footprint: the player walks over it too
	var body := StaticBody2D.new()
	body.name = "Blocker"
	body.collision_layer = PLACED_TOOLS_LAYER
	body.collision_mask = 0
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = size
	shape.shape = rect
	# The tile's middle (the node sits on its bottom edge, or `lift` above it).
	shape.position = Vector2(0, -8 + lift)
	body.add_child(shape)
	node.add_child(body)


func _physics_process(delta: float) -> void:
	item.process_always(delta)


## Called by the player pressing E. (Nothing happens if the toolbar is full.)
func player_interact(player: Player) -> void:
	if player.pick_up(item):
		queue_free()


## Where the item's picture is drawn, in global coordinates (clicking on it
## picks it up - see Player.right_click_target).
func get_art_rect() -> Rect2:
	var up := global_position + Vector2(0, -elevation)
	var art := item.data.floor_sprite
	if art:
		var frame := floor_frame_region().size
		return Rect2(up + Vector2(-frame.x / 2.0, -frame.y), frame)
	return Rect2(up + Vector2(-FLOOR_ICON_SIZE / 2.0, -FLOOR_ICON_SIZE), Vector2.ONE * FLOOR_ICON_SIZE)


func _draw() -> void:
	var size := FLOOR_ICON_SIZE
	var up := Vector2(0, -elevation)  # raised onto a table
	var art := item.data.floor_sprite
	if art:
		var region := floor_frame_region()
		var frame := region.size
		draw_texture_rect_region(art, Rect2(up + Vector2(-frame.x / 2.0, -frame.y), frame), region)
	else:
		# The item's own icon, shrunk down. Icons are drawn for a 44px toolbar
		# slot, so scale that down to floor size.
		var s := size / 44.0
		draw_set_transform(up + Vector2(0, -size / 2.0), 0.0, Vector2(s, s))
		item.draw_icon(self, Rect2(-22, -22, 44, 44))
		draw_set_transform(Vector2.ZERO)
	if item.count > 1:
		draw_string(ThemeDB.fallback_font, up + Vector2(size * 0.3, 0), str(item.count),
			HORIZONTAL_ALIGNMENT_LEFT, -1, 6, Color.WHITE)


func _process(_delta: float) -> void:
	# A floor_sprite with several frames: redraw so the next frame shows.
	if item.data.floor_sprite and item.data.floor_frames > 1:
		queue_redraw()


## The part of the item's floor_sprite showing right now, in the sheet's
## pixels:
##   - floor art exported from Aseprite with "down", "right", "up" and "left"
##     tags (a JSON next to the PNG): the frame for the way the player was
##     facing when she set it down (ItemInstance.placed_facing). A missing
##     way falls back like furniture (see Prop.FALLBACK_TAGS).
##   - an Aseprite sheet with a "stand" tag instead (like the holy water,
##     whose other frames are for throwing it): that frame. With neither,
##     the sheet's first frame.
##   - no JSON: frames side by side, looping (ItemData.floor_frames).
func floor_frame_region() -> Rect2:
	var art := item.data.floor_sprite
	var sheet := sheet_for(art)
	if not sheet.is_empty():
		for tag: String in Prop.FALLBACK_TAGS[facing_of(item.placed_facing)]:
			if sheet.tags.has(tag):
				return sheet.frames[sheet.tags[tag].x].region
		if sheet.tags.has("stand"):
			return sheet.frames[sheet.tags["stand"].x].region
		return sheet.frames[0].region
	var frames := maxi(item.data.floor_frames, 1)
	var size := Vector2(floor(art.get_width() / float(frames)), art.get_height())
	var shown := 0
	if frames > 1 and item.data.floor_frame_time > 0.0:
		shown = int(Time.get_ticks_msec() / 1000.0 / item.data.floor_frame_time) % frames
	return Rect2(Vector2(size.x * shown, 0), size)


## Which of the four ways (Prop.Facing) a facing direction is closest to -
## the same choice as the player's walk art (sideways wins only when it's
## more sideways than up or down).
static func facing_of(dir: Vector2) -> int:
	if absf(dir.x) > absf(dir.y):
		return Prop.Facing.RIGHT if dir.x > 0.0 else Prop.Facing.LEFT
	return Prop.Facing.UP if dir.y < 0.0 else Prop.Facing.DOWN


## Floor art's Aseprite sheet (see Prop.read_sheet), read once per picture;
## empty if there's no JSON next to it.
static var _floor_sheets := {}

static func sheet_for(art: Texture2D) -> Dictionary:
	if not _floor_sheets.has(art):
		_floor_sheets[art] = Prop.read_sheet(art.resource_path.get_basename() + ".json")
	return _floor_sheets[art]
