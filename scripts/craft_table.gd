@tool
class_name CraftTable
extends Prop
## The craft table in the trailer (scenes/furniture/craft_table.tscn): a
## piece of furniture like any other Prop (art, footprint, facing...), that
## the player can also click (or press E next to) to open the candle list
## (see CraftMenu). Picking one puts that candle (in its ghost jar) in the toolbar (or the
## inventory, if that's full). It never runs out: take as many as she can hold.


func _ready() -> void:
	super()
	if Engine.is_editor_hint():
		return
	add_to_group("player_clickables")


## Its footprint, in global coordinates - the player must be within reach of
## this to use it.
func get_reach_area() -> Rect2:
	return get_footprint()


## True if a click at `point` (global) is on its picture.
func is_clicked_at(point: Vector2) -> bool:
	return is_art_at(point)


func player_interact(player: Player) -> void:
	Game.current.craft_menu.open(self, player)


## Called by the menu: gives the player the candle for `type`. Returns false
## (and gives nothing) if their inventory is full.
func take_candle(type: GhostBehavior.Type, player: Player) -> bool:
	var jar := ItemDB.create(&"ghost_jar") as CandleItem
	jar.ghost_type = type
	if not player.inventory.has_room_for(jar):
		return false
	player.inventory.add_item(jar)
	var slot := player.inventory.slots.find(jar)
	if slot < Player.TOOLBAR_SLOTS:
		player.select_slot(slot)
	Sfx.play("tools/pick_up")
	if OS.is_debug_build():
		print("[debug] Took the %s" % CandleItem.name_for(type))
	return true
