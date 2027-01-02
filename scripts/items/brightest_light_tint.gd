class_name BrightestLightTint
extends Node
## Lights an item set down in the world the same way the player is lit (see
## PlayerLight): by the brightest light it's touching, not every light added
## together. ItemPickup.drop gives every set-down item one of these.
##
## World lights (the lighter, candles, fireplaces, window beams) stop lighting
## the item's art directly. Instead, each frame this measures the brightest
## of them at the middle of the item's picture and tints the art to match:
## in the dark it looks like the room around it, under one candle it's lit
## like that candle, and under two candles it's no brighter than one.
##
## What it tints: the item's own drawing (the floor pickup, the incense jar)
## and a child named "Sprite" (the doll, a ghost candle). Anything else on the
## item, like the incense's smoke, is left alone.

## Light mask for the tinted art: a layer no light uses, so no light adds
## on top of the tint.
const UNLIT_LAYER := 0

var _targets: Array[CanvasItem] = []


func _ready() -> void:
	var item := get_parent()
	if item is ItemPickup:
		_targets.append(item)
	var sprite := item.get_node_or_null("Sprite") as CanvasItem
	if sprite:
		_targets.append(sprite)
	for target in _targets:
		target.light_mask = UNLIT_LAYER
	_process(0.0)


func _process(_delta: float) -> void:
	var item := get_parent() as Node2D
	if item == null or _targets.is_empty():
		return
	# Measured at the middle of the item's picture.
	var point := item.global_position + Vector2(0, -8)
	if item.has_method("get_art_rect"):
		point = item.get_art_rect().get_center()
	elif _targets[0] is Node2D:
		point = (_targets[0] as Node2D).global_position  # the sprite's middle
	var best := PlayerLight.brightest_at(get_tree(), point)
	# The Darkness already darkens the art to its colour; scale the art up
	# from there to the brightest light's colour (never darker than the
	# room).
	var amb := PlayerLight.ambient()
	var tint := Color.WHITE
	if amb != Color.BLACK:
		tint = Color(_scale(best.r, amb.r), _scale(best.g, amb.g), _scale(best.b, amb.b))
	else:
		# No Darkness showing: everything is already fully lit; lights add.
		tint = Color(1.0 + best.r, 1.0 + best.g, 1.0 + best.b)
	for target in _targets:
		if is_instance_valid(target):
			target.self_modulate = Color(tint, target.self_modulate.a)


func _scale(light: float, room: float) -> float:
	return maxf(light, room) / maxf(room, 0.01)
