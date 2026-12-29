class_name ItemInstance
extends RefCounted
## One actual copy of an item (or one stack of a stackable item). It points
## at its shared ItemData and holds its own state. The same object moves
## between the inventory and the floor, so its state always comes along.
##
## To make a new item with behaviour: extend this, override the hooks below,
## then make an ItemData .tres in res://items/ pointing at the script.

## The shared definition (name, icon, stack size...).
var data: ItemData
## How many are in this stack (always 1 for unstackable items).
var count := 1
## The player carrying it, or null when it's lying on the floor.
var holder: Player
## Its node in the world while it's on the floor, otherwise null.
var world_node: Node2D
## The toolbar slot it goes back to on the drive home (and to a job): the slot
## it had when she set off, or where she last had it at home. -1 = none yet
## (a jar just made on a job). See Game._pack_items.
var home_slot := -1
## If true, the player stands still while using this item.
var blocks_movement := false
## If true, it's in use the whole time it's the selected toolbar item - no
## button to hold (the thermometer, EMF reader and UV light). Set in the
## item's _init.
var always_on := false
## The way the player was facing when she set it down (her `facing`). An
## item whose floor art has "down", "right", "up" and "left" frames shows
## that one (see ItemPickup); the UV light shines that way.
var placed_facing := Vector2.DOWN


## The footprint it was set down with: ItemData.side_footprint if she was
## facing left or right (and it has one), else ItemData.footprint.
func placed_footprint() -> Vector2:
	var facing := ItemPickup.facing_of(placed_facing)
	var sideways := facing == Prop.Facing.LEFT or facing == Prop.Facing.RIGHT
	if sideways and data.side_footprint != Vector2.ZERO:
		return data.side_footprint
	return data.footprint


var display_name: String:
	get:
		return get_name()


## Where the item physically is: the holder's position, or where it lies.
func get_world_position() -> Vector2:
	if holder:
		return holder.global_position
	if is_instance_valid(world_node):
		return world_node.global_position
	return Vector2.ZERO


func can_stack_with(other: ItemInstance) -> bool:
	return data.max_stack > 1 and other.data == data


## Takes `amount` off this stack as a new instance (for dropping one of many).
func split(amount: int) -> ItemInstance:
	var piece := ItemDB.create_from_data(data)
	piece.count = amount
	count -= amount
	return piece


# --- Hooks: override these in an item's script ------------------------------

## The name shown to the player (display_name).
func get_name() -> String:
	return data.display_name


## Called when the player starts using the item (F / left mouse - or, for
## an always_on item, as soon as it's selected).
func start_use() -> void:
	pass


## Called when the player stops using it (or switches away / drops it).
func stop_use() -> void:
	pass


## Called every frame while the item is being used.
func process_use(_delta: float) -> void:
	pass


## Called every frame wherever the item is - in an inventory or on the
## floor (e.g. a sensor that keeps measuring).
func process_always(_delta: float) -> void:
	pass


## Text shown above the toolbar while the item is in use ("" for nothing).
func get_readout() -> String:
	return ""


## False if the item can never be put down right now, wherever it would go
## (ItemData.can_place, unless an item has its own reasons).
func can_be_placed() -> bool:
	return data.can_place


## False if the item can't be put down at `spot` (from House.get_place_spot,
## already ok), if the item is fussy about
## where it goes. (None are right now.)
func can_place_at(_spot: Dictionary) -> bool:
	return true


## Called after the item is dropped and its world node is in the scene.
func on_dropped(_node: Node2D) -> void:
	pass


## Called after the player picks the item up.
func on_picked_up(_player: Player) -> void:
	pass


## Draws the item's icon (ItemData.icon), or a gray square if it has none.
func draw_icon(canvas: CanvasItem, rect: Rect2) -> void:
	if data.icon:
		canvas.draw_texture_rect(data.icon, rect, false)
	else:
		canvas.draw_rect(rect.grow(-rect.size.x * 0.25), Color.GRAY)
