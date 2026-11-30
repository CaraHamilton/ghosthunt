class_name PoulticeItem
extends ItemInstance
## A poultice for capturing one type of ghost, taken from the craft table in
## the trailer (see CraftTable). Put it down on a floor tile in the house
## (right click or Q - not outside, and not up on a table), then light it
## with the lantern (see Poultice, its floor version). That starts the ritual
## (Game.start_ritual): it burns, the ghost appears on it, and if it matches
## the ghost the ghost is calmed; if not, it attacks. Lit in any other room
## than the ghost's favourite, it just burns out and nothing comes.
##
## Every type shows the same toolbar icon: ItemData.icon in items/poultice.tres
## (art/toolbar_icons/poultice.png).

## A colour for each ghost type's poultice, used for the craft table's button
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

## Which ghost this poultice captures.
var ghost_type := GhostBehavior.Type.BANSHEE


func _init() -> void:
	# Nothing to press: being "in use" while selected just shows its name
	# above the toolbar.
	always_on = true


## "Banshee Poultice", etc.
static func name_for(type: GhostBehavior.Type) -> String:
	return "%s Poultice" % GhostBehavior.type_name(type)


static func color_for(type: GhostBehavior.Type) -> Color:
	return COLORS.get(type, Color.WHITE)


## Only inside the house - never the yard or the trailer.
func can_place_at(spot: Dictionary) -> bool:
	var house := Game.current.house if Game.current else null
	return house != null and house.is_inside((spot.rect as Rect2).get_center())


## Shown above the toolbar while it's selected: which poultice it is.
func get_readout() -> String:
	return name_for(ghost_type)
