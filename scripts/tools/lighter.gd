class_name LighterItem
extends ItemInstance
## The lighter: the player's only light. It glows on its own (no need to hold
## F) whenever it's the selected toolbar item, or lying on the floor. Carried
## but not selected, it's off and the player is in the dark. F or left click
## (X or the right trigger on a controller) within reach of a fireplace,
## candle or incense jar set down on the floor lights it (put out a lit fire
## by hand: E or a click; incense just gets picked up - see Incense). Next to
## a ghost candle set down in a house, it asks to light it (Yes starts the ritual - see GhostCandle).
##
## The light itself is res://scenes/lighter_light.tscn (tweak its colour and
## size there). It moves between the player and the lighter's floor node.
## Keep its texture 64x64 (or another power of two like 128): at 60x60 the
## glow grew a square patch on its right once another light's texture (like
## the UV light's) loaded. To resize the glow, use Texture Scale.

const LIGHT_SCENE := preload("res://scenes/lighter_light.tscn")
## Where the light sits on the player (about hand height).
const HELD_OFFSET := Vector2(0, -10)
## Where the light sits on the lighter lying on the floor (its flame, in
## art/overworld/lighter.png).
const FLOOR_OFFSET := Vector2(1, -11)

var _light: PointLight2D


## Keeps the light on the player while the lighter is selected, off while
## it's in a pocket, and on its floor node while it lies on the floor.
func process_always(_delta: float) -> void:
	if holder:
		_attach(holder, HELD_OFFSET, holder.selected_item == self)
	elif is_instance_valid(world_node):
		_attach(world_node, _floor_offset(world_node), true)


## Move the light over straight away, before the floor node is freed or a
## frame passes in the dark.
func on_dropped(node: Node2D) -> void:
	_attach(node, _floor_offset(node), true)


## F (or left click) within reach of a fireplace or candle (a Switchable with
## Kind Lit - see Switchable.in_lighter_reach) lights it, with her
## lighting motion (see Player.light_motion). Lit ones are skipped: the
## lighter doesn't put fires out (E or a click does - see Switchable).
## An unlit incense jar on the floor lights the same way (see Incense).
## Within reach of an unlit ghost candle in a house, asks to light it (Yes starts the
## ritual - see GhostCandle). The closest one, if several. With nothing in
## reach, she plays the lighting motion anyway.
func start_use() -> void:
	if holder == null or holder.is_lighting:
		return
	var best: Node2D = null
	var best_dist := INF
	for thing in holder.get_tree().get_nodes_in_group("ghost_interactables"):
		var fire := thing as Switchable
		if fire == null or not fire.is_lit_type() or fire.changed \
				or not fire.in_lighter_reach(holder):
			continue
		var d := holder.global_position.distance_squared_to(fire.get_footprint().get_center())
		if d < best_dist:
			best_dist = d
			best = fire
	for thing in holder.get_tree().get_nodes_in_group(GhostCandle.GROUP):
		var candle := thing as GhostCandle
		if candle == null or candle.is_queued_for_deletion() or not candle.can_light(holder):
			continue
		var d := holder.global_position.distance_squared_to(candle.get_reach_area().get_center())
		if d < best_dist:
			best_dist = d
			best = candle
	for thing in holder.get_tree().get_nodes_in_group(Incense.GROUP):
		var incense := thing as Incense
		if incense == null or incense.is_queued_for_deletion() or not incense.can_light(holder):
			continue
		var d := holder.global_position.distance_squared_to(incense.get_reach_area().get_center())
		if d < best_dist:
			best_dist = d
			best = incense
	if best is Switchable:
		# Lighting a fire: her lighting motion first; it catches when the
		# flame touches (Player.light_motion).
		holder.light_motion((best as Switchable).get_footprint().get_center(), best.light_with_lighter)
	elif best is Incense:
		# The same for an incense jar.
		holder.light_motion((best as Incense).get_reach_area().get_center(), best.light_with_lighter)
	elif best:
		# A ghost candle asks first (its lighting motion plays in
		# Game.start_ritual).
		best.light_with_lighter()
	else:
		# Nothing in reach: she flicks it anyway, the way she's facing.
		holder.light_motion(holder.global_position + holder.facing, Callable())


## On a table, the light sits up on the table top with the lighter.
func _floor_offset(node: Node2D) -> Vector2:
	var raised: float = node.get("elevation") if "elevation" in node else 0.0
	return FLOOR_OFFSET - Vector2(0, raised)


func on_picked_up(player: Player) -> void:
	_attach(player, HELD_OFFSET, player.selected_item == self)


func _attach(parent: Node2D, offset: Vector2, on: bool) -> void:
	if not is_instance_valid(_light):
		# It lights the world; PlayerLight lights her from it (it's in the
		# "world_lights" group).
		_light = LIGHT_SCENE.instantiate()
	if _light.get_parent() != parent:
		if _light.get_parent():
			_light.reparent(parent, false)
		else:
			parent.add_child(_light)
	_light.position = offset
	_light.visible = on
