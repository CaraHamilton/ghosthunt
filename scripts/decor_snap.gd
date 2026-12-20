class_name DecorSnap
extends RefCounted
## Snapping small decor to the tile it's dropped on - standing on the floor,
## or up on a table's top if a table covers the tile - the same way a placed
## tool goes down (see House.get_place_spot). Shared by Decor (still-life:
## a plate, a vase) and Switchable (decor the ghost or player can use: a
## book stack, candles), which both have a `snap_to_tile` setting.

## The footprint of snapped decor: one whole tile, whatever size its art is.
const TILE_FOOTPRINT := Vector2(16, 16)


## The House `node` is in, or null.
static func house_of(node: Node) -> House:
	var parent := node.get_parent()
	while parent and not parent is House:
		parent = parent.get_parent()
	return parent as House


## The outdoor area (Outside - the yard, the trailer) `node` is in, or null.
static func outside_of(node: Node) -> Outside:
	var parent := node.get_parent()
	while parent and not parent is Outside:
		parent = parent.get_parent()
	return parent as Outside


## Where `node` snaps to: a House.get_place_spot dictionary (ok, position,
## elevation, cell, rect...). On a table if one covers its tile, else
## standing on the floor with its origin at the bottom-centre of the tile.
## Works in the house and in outdoor areas (the yard, the trailer - see
## Outside.decor_spot). Empty anywhere else. Works in the editor too.
static func spot_for(node: Node2D) -> Dictionary:
	var house := house_of(node)
	var area := outside_of(node) if house == null else null
	var map: Node = house if house else area
	if map == null or (house and house.floor_layer == null):
		return {}
	# The map's furniture, straight from the scene (furniture only
	# registers itself as an obstacle once the game runs). Snapped decor
	# isn't furniture - it takes its tile instead (House.PLACED_GROUP).
	var obstacles := []
	for prop: Prop in map.find_children("*", "Prop", true, false):
		if prop.solid and not prop.flat and not (prop is Decor and prop.snap_to_tile):
			obstacles.append(prop)
	# ...and hand-placed Switchables (a sink, a fireplace).
	for other: Switchable in map.find_children("*", "Switchable", true, false):
		if other != node and other.solid and not other.snap_to_tile and other.raise == 0.0:
			obstacles.append(other)
	# 2px up: an origin on a tile's bottom edge (like furniture's), or just
	# below it, means that tile, not the one below.
	var point := node.global_position - Vector2(0, 2)
	if area:
		return area.decor_spot(point, obstacles)
	return house.get_place_spot(house.tile_at(point), true, obstacles)


## The square of floor tile `cell` (from a spot_for dictionary) that `node`
## snapped to, in world space - in the house or outdoors.
static func tile_rect_for(node: Node, cell: Vector2i) -> Rect2:
	var house := house_of(node)
	if house and house.floor_layer:
		return house.tile_rect(cell)
	return Rect2(Vector2(cell) * TILE_FOOTPRINT, TILE_FOOTPRINT)


## Center On Tile, for something placed by hand (furniture, unsnapped
## decor): how far (px) to move `node` so a footprint of `size` (its origin
## at the footprint's bottom-centre) sits in the middle of the floor tile(s)
## it's over - one tile for a lamp, the middle of two for something 20px
## wide. Works in the house and in outdoor areas (the yard, the home plot -
## on the same 16px grid, see tile_rect_for); zero anywhere else.
static func center_shift(node: Node2D, size: Vector2) -> Vector2:
	var house := house_of(node)
	var tile := TILE_FOOTPRINT
	if house:
		if house.floor_layer == null or house.floor_layer.tile_set == null:
			return Vector2.ZERO
		tile = Vector2(house.floor_layer.tile_set.tile_size)
	elif outside_of(node) == null:
		return Vector2.ZERO
	var center := node.global_position - Vector2(0, size.y / 2.0)
	# How many tiles it spans each way (at least one).
	var tiles := Vector2(
		maxf(1.0, ceilf(size.x / tile.x - 0.01)),
		maxf(1.0, ceilf(size.y / tile.y - 0.01)))
	# Where that many tiles would start if centred on it now, moved to the
	# nearest tile edge; the footprint goes in the middle of them.
	var start := center - tiles * tile / 2.0
	var edge := house.tile_rect(house.tile_at(start)).position if house \
			else (start / tile).floor() * tile
	if start.x - edge.x > tile.x / 2.0:
		edge.x += tile.x
	if start.y - edge.y > tile.y / 2.0:
		edge.y += tile.y
	return (edge + tiles * tile / 2.0 - center).round()


## Centring something snapped to a tile (snapped decor, a placed tool): how
## far (px) behind the tile's front edge the front of a base `depth` px deep
## goes, to put it in the middle of the tile. Snapped decor draws its art
## this much higher; a placed tool moves its whole node (ItemPickup.tile_lift).
static func center_lift(depth: float) -> float:
	return roundf((TILE_FOOTPRINT.y - clampf(depth, 0.0, TILE_FOOTPRINT.y)) / 2.0)


## Centring snapped decor at `spot` (from spot_for, ok): how much
## higher to draw its art so a base `depth` px deep sits in the middle of its
## tile. On the floor, center_lift; up on a table, as far back on the top as
## that (or as the table allows - see House.push_back_on_surface), the same
## as a placed tool.
static func snapped_center_lift(_node: Node, spot: Dictionary, depth: float) -> float:
	var back := center_lift(depth)
	if spot.get("surface") == null:
		return back
	var moved := spot.duplicate()
	House.push_back_on_surface(moved, back)
	return moved.elevation - spot.elevation


## Editor: the box showing where snapped decor will go, drawn on `canvas`.
## White on the floor (what it blocks), blue up on a table (where it rests),
## red if it can't go there. `shift` is from the node to where it will
## snap; `lift` is how far up the table's top is.
static func draw_preview(canvas: CanvasItem, size: Vector2, shift: Vector2, lift: float, ok: bool) -> void:
	var r := Rect2(shift + Vector2(-size.x / 2.0, -size.y), size)
	if not ok:
		canvas.draw_rect(r, Color(1, 0.2, 0.2, 0.9), false, 1.0)
	elif lift == 0.0:
		canvas.draw_rect(r, Color(1, 1, 1, 0.4), false, 1.0)
	else:
		canvas.draw_rect(Rect2(r.position - Vector2(0, lift), r.size), Color(0.4, 0.8, 1, 0.7), false, 1.0)
		canvas.draw_line(shift, shift - Vector2(0, lift), Color(0.4, 0.8, 1, 0.4), 1.0)
