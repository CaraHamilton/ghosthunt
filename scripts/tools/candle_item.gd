class_name CandleItem
extends ItemInstance
## A candle in a ghost jar, for capturing one type of ghost, taken from the
## craft table in the trailer (see CraftTable). Put the jar down on a floor
## tile in the house (right click or Q - not outside, and not up on a
## table), then light its candle with the lighter (see GhostJar, its floor
## version). That starts the ritual (Game.start_ritual): it burns, the ghost
## appears on it and transforms. The right candle: the calmed ghost is
## sucked into the jar and sealed in. The wrong one: it attacks. Lit in any
## other room than the ghost's favourite, it just burns out and nothing
## comes.
##
## Every type's candle shows the same toolbar icon: ItemData.icon in
## items/ghost_jar.tres (the unlit frame of art/overworld/ghost_jar.png).
##
## Once a ghost is caught, the player gets its jar back with `captured` set:
## the icon shows that ghost in the jar (GhostJar.captured_row), and the jar
## can't be put down any more.

## A colour for each ghost type's candle, used for the craft table's button
## text and its "Took the X." note.
const COLORS := {
	GhostBehavior.Type.BANSHEE: Color("b94e9c"),
	GhostBehavior.Type.POLTERGEIST: Color("e08a2e"),
	GhostBehavior.Type.SENTRY: Color("8a8f9e"),
	GhostBehavior.Type.HERETIC: Color("c23b3b"),
	GhostBehavior.Type.WRAITH: Color("6b1a1a"),
	GhostBehavior.Type.PHANTOM: Color("7c6fd6"),
	GhostBehavior.Type.HELL_HOUND: Color("d9662b"),
	GhostBehavior.Type.WENDIGO: Color("7fd3f0"),
	GhostBehavior.Type.FAE: Color("6fcf6a"),
	GhostBehavior.Type.BELDAM: Color("b8b04a"),
	GhostBehavior.Type.ACOLYTE: Color("e8d9a8"),
	GhostBehavior.Type.FURY: Color("e0303a"),
	GhostBehavior.Type.IMP: Color("9b3fd1"),
	GhostBehavior.Type.MARIONETTE: Color("d98fb8"),
}

## Which ghost this candle captures.
var ghost_type := GhostBehavior.Type.BANSHEE
## True once that ghost is sealed inside (see Game.take_captured_jar).
var captured := false


## "Banshee Candle", etc.
static func name_for(type: GhostBehavior.Type) -> String:
	return "%s Candle" % GhostBehavior.type_name(type)


static func color_for(type: GhostBehavior.Type) -> Color:
	return COLORS.get(type, Color.WHITE)


## "Banshee Candle", or just "Banshee" once it's caught.
func get_name() -> String:
	return GhostBehavior.type_name(ghost_type) if captured else name_for(ghost_type)


## A jar with a ghost in it is never put down.
func can_be_placed() -> bool:
	return super() and not captured


## The jar with the ghost inside once it's captured, else the candle.
func draw_icon(canvas: CanvasItem, rect: Rect2) -> void:
	if not captured:
		super(canvas, rect)
		return
	var size := GhostJar.FRAME_SIZE
	canvas.draw_texture_rect_region(GhostJar.ART, rect,
		Rect2(Vector2(0, GhostJar.captured_row(ghost_type) * size.y), size))


## Only inside the house - never the yard or the trailer.
func can_place_at(spot: Dictionary) -> bool:
	var house := Game.current.house if Game.current else null
	return house != null and house.is_inside((spot.rect as Rect2).get_center())

