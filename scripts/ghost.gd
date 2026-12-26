class_name Ghost
extends CharacterBody2D
## The ghost haunting the house. It is always somewhere in the house, but
## usually invisible: it drifts around the house, keeps coming back to its
## favourite room, and every so often decides to hunt. A hunt can start from
## anywhere in the house.
##
## During a hunt the ghost can only go after what it has seen:
##   INVESTIGATING  walks (at 75% of the player's speed) to the last place
##                  it saw the player - it remembers this even between hunts
##   CHASING        it can see the player: straight for them. Starts well
##                  slower than the player, speeds up the longer it keeps
##                  sight of them (to 95% of the player's speed at most),
##                  and resets when it loses them.
##                  It pauses briefly on spotting the player (a head start)
##   SEARCHING      reached the last-seen spot and the player isn't there:
##                  prowls nearby until a timer runs out, then the hunt ends
## Seeing the player at any point switches to CHASING; losing sight of them
## switches back to INVESTIGATING. Walls and furniture block its view.
## While it hunts it mostly stays visible, but now and then it flickers out
## for a few seconds (still hunting) - see the Hunt flicker settings.
##
## The player can always walk straight through the ghost, so they never feel
## it while it is invisible. It only collides with walls and furniture.
## Hunts only start once the player's sanity is low enough. During a hunt,
## touching the player catches them, which is game over (see Game).
##
## Appearances: whenever the ghost breaks something (a jar... only below 70%
## sanity) it becomes
## visible for 2-3 seconds where it is. It stays put the whole time: it fades
## in floating, switches to its chase animation once it's fully visible, and
## fades out again in the chase pose. Then it carries on with whatever it was
## doing. It doesn't go after the player and is harmless. It never just
## appears at random.
##
## The node's origin is the floor point under the ghost. What *kind* of ghost
## it is (Banshee, Poltergeist, Sentry, Heretic, Wraith, Phantom, Hell Hound,
## Wendigo, Fae, Beldam, Acolyte, Fury, Imp, Marionette) lives in `behavior` - see scripts/ghost_types/. Every ghost looks the
## same, so the player has to work out the type from how it behaves.

signal hunt_started
signal hunt_ended
signal caught_player
## An appearance began / ended (see start_appearance).
signal appearance_started
signal appearance_ended
## Emitted when the ghost (invisibly) messes with something, e.g. a sink.
signal interacted(item: GhostInteractable)

enum State {
	IDLE,          ## invisible, wandering (mostly around its favourite room)
	HUNT_START,    ## hunt just started: fading in, standing still (harmless)
	INVESTIGATING, ## hunt: walking to where it last saw the player
	CHASING,       ## hunt: can see the player, going straight for them
	SEARCHING,     ## hunt: prowling around the last-seen spot until time runs out
	VANISHING,     ## fading out at the end of a hunt
	RETURNING,     ## invisible, heading back to its favourite room
	POSSESSING,    ## invisible, standing on the doll and possessing it
	RITUAL,        ## pulled into the player's ritual: the cutscene moves it (see begin_ritual)
}

const HUNT_STATES := [State.HUNT_START, State.INVESTIGATING, State.CHASING, State.SEARCHING, State.VANISHING]
## The phases of an appearance (see the Appearances settings). Not a State:
## the ghost carries on in whatever state it was in (wandering, heading home)
## - it just holds still until the appearance is over.
enum Appearance {
	NONE,
	FADING_IN,   ## fading in, floating
	LUNGING,     ## fully visible, in its chase animation
	FADING_OUT,  ## fading out, still in its chase animation
}
const WORLD_LAYER := 1
const VISIBLE_ALPHA := 0.85
## Seconds the ghost stops, facing an object, after using it.
const INTERACT_PAUSE := 1.0
## Light mask layer only the ghost's sprite is on (as well as the world
## layer, so the lighter still lights it). Its Glow light shines on just this
## layer, so the ghost glows softly without lighting anything around it - the
## same trick as the UV light's glow on the player.
const GLOW_LIGHT_LAYER := 4

@export_group("Hunting")
## Chase speed when a chase begins, as a multiple of the player's walking speed
## (<1 = slower than the player).
@export var chase_start_speed_factor := 0.75
## Top chase speed, reached after keeping sight of the player for
## `chase_ramp_time` seconds (1 = as fast as the player walks).
@export var chase_max_speed_factor := 0.95
## Seconds of unbroken sight to go from start speed to top speed. Losing
## sight (ending the chase) resets it - break line of sight quickly!
@export var chase_ramp_time := 7.0
## Seconds the ghost freezes when it first spots the player (every time it
## switches into a chase) - a head start for the player. It can't catch
## anyone during this pause.
@export var chase_start_delay := 0.5
## Investigate speed as a multiple of the player's WALK speed.
@export var investigate_speed_factor := 0.75
## Search speed as a multiple of the player's WALK speed.
@export var search_speed_factor := 0.6
## Seconds the ghost searches around the last-seen spot before the hunt ends.
@export var search_time := 10.0
## How far (px) from the last-seen spot the ghost looks around while searching.
@export var search_radius := 56.0
## Seconds out of sight before a chase turns back into an investigation
## (stops it flip-flopping when the player ducks past a corner).
@export var lose_sight_delay := 0.4
## Chance (0-1) of starting a hunt each `hunt_check_interval` once the ghost
## is off cooldown (and the player isn't too close). It rises steadily as
## sanity drops: `hunt_chance_at_threshold` right at the sanity threshold,
## up to `hunt_chance_at_zero` at 0 sanity.
@export_range(0.0, 1.0) var hunt_chance_at_threshold := 0.03
@export_range(0.0, 1.0) var hunt_chance_at_zero := 0.3
@export var hunt_check_interval := 1.0
## Random wait (seconds) after each hunt - and from the moment the player's
## sanity first drops low enough - before the ghost may hunt again.
@export var min_hunt_cooldown := 20.0
@export var max_hunt_cooldown := 45.0
## The ghost won't start a hunt on its own if the player is closer than this.
@export var min_hunt_distance := 64.0
## The ghost only starts hunts on its own once the player's sanity is below
## this fraction of full (0.7 = 70%).
@export_range(0.0, 1.0) var hunt_sanity_threshold := 0.7
## How long (seconds) the ghost takes to fade in or out - at the start and
## end of a hunt, and of an appearance.
@export var fade_time := 1.0
@export var catch_radius := 10.0

@export_group("Hunt flicker")
## While it hunts (once it's faded in) the ghost mostly stays visible, but
## every so often it flickers out, stays invisible for a while - still
## hunting, and still able to catch the player - then flickers back in.
## Seconds it stays visible between vanishes, picked at random each time.
@export var min_visible_time := 4.0
@export var max_visible_time := 8.0
## Seconds it stays invisible each time, picked at random.
@export var min_vanish_time := 2.0
@export var max_vanish_time := 3.0
## Seconds each flicker (out, and back in) lasts.
@export var flicker_time := 0.6
## How long (seconds) each blink of a flicker lasts, picked at random.
@export var min_blink_time := 0.04
@export var max_blink_time := 0.12

@export_group("Appearances")
## An appearance: the ghost becomes visible for a few seconds where it is,
## but carries on with whatever it was doing - it doesn't go after the
## player and can't catch them. It happens every time the ghost breaks
## something (see Switchable.is_breakable), never at random.
## How long (seconds) an appearance lasts, picked at random each time
## (counted from when it starts fading in).
## It goes through Appearance.FADING_IN (floating, fade_time), LUNGING (its
## chase animation, the rest of that time) and FADING_OUT (chase animation,
## fade_time), standing still throughout.
@export var min_appearance_time := 2.0
@export var max_appearance_time := 3.0
## A hunt can't start during an appearance, nor for this many seconds after
## one ends.
@export var hunt_delay_after_appearance := 15.0
@export_group("Getting more violent")
## Early on the ghost only switches things on and off (sinks...). Once the
## player's sanity is below this fraction of full (0.85 = 85%), it also starts
## knocking things over (book stacks...).
@export_range(0.0, 1.0) var knock_sanity_threshold := 0.85
## Below this fraction of full (0.7 = 70%) it also breaks things (jars...) -
## and every break makes it appear for a moment, so this is also when
## appearances start.
@export_range(0.0, 1.0) var break_sanity_threshold := 0.7
## After breaking something, the ghost can't break anything else for a
## random number of seconds between these, so each break (and the appearance
## that comes with it) is its own event. Switching things on and knocking
## them over carry on as normal.
@export var min_break_cooldown := 30.0
@export var max_break_cooldown := 60.0

@export_group("Wandering")
@export var wander_speed := 22.0
## While in its favourite room: chance (0-1) that the next wander trip goes
## out to another room.
@export var roam_chance := 0.25
## While outside its favourite room: chance (0-1) that the next wander trip
## heads back home (otherwise it keeps exploring other rooms).
@export var return_home_chance := 0.7
## After this many seconds away from its favourite room, the ghost always
## heads home on its next wander trip.
@export var max_time_away := 30.0
@export var min_wander_pause := 1.0
@export var max_wander_pause := 3.5

@export_group("Interactions")
## How often (seconds) the invisible ghost considers messing with nearby
## objects. Each object's own `ghost_interaction_chance` is rolled per check.
@export var interact_check_interval := 1.0
## Chance (0-1) that a wander trip heads to an object (e.g. a sink) in the
## chosen room instead of a random spot, so the ghost actually goes near them.
@export var visit_object_chance := 0.3

@export_group("Holy water")
## How long (seconds) a ghost type that reacts to holy water stands frozen
## after a flask splashes it.
@export var holy_water_freeze_time := 3.0
## The tint while it's frozen.
@export var frozen_tint := Color(0.6, 0.85, 1.0)

## Draw the ghost faintly even while it's invisible. Set from Main's Debug
## Show Ghost setting (Game.debug_show_ghost).
var debug_reveal := false

@export_group("")
## How often (seconds) the ghost recalculates its path to a moving target.
@export var repath_interval := 0.25

var player: Player
var house: House
var type: GhostBehavior.Type
var behavior: GhostBehavior
var favorite_room := ""
var state := State.IDLE
## True while the player can see the ghost (during a hunt or an appearance).
var is_manifested := false
## Which part of an appearance it's in (NONE when it isn't appearing).
var appearance := Appearance.NONE
## True during an appearance (any phase) - see the Appearances settings.
var is_appearing: bool:
	get:
		return appearance != Appearance.NONE
var is_hunting: bool:
	get:
		return state in HUNT_STATES
## True once the player's sanity is low enough for the ghost to knock things
## over (see knock_sanity_threshold).
var can_knock_things: bool:
	get:
		return player == null or player.sanity_ratio < knock_sanity_threshold
## True once the player's sanity is low enough for the ghost to break things
## (see break_sanity_threshold).
var can_break_things: bool:
	get:
		return player == null or player.sanity_ratio < break_sanity_threshold
## True while holy water has it frozen in place (see freeze).
var is_frozen: bool:
	get:
		return _frozen_time_left > 0.0
var _frozen_time_left := 0.0
## Debug: which sanity stages have been announced (see _debug_sanity_stages).
var _announced_knocking := false
var _announced_breaking := false
## Seconds until the ghost may break something again (see min_break_cooldown).
var break_cooldown_left := 0.0
## True if the ghost can see the player this frame.
var sees_player := false
## Where the ghost last saw the player (INF if it never has). Remembered
## between hunts too, while it's invisible.
var last_seen_position := Vector2.INF

var _state_time := 0.0
## Seconds until the ghost may start a hunt on its own (see _try_start_hunt).
## Counts down all the time.
var _hunt_cooldown := 0.0
## True while the player's sanity is too high for hunts. Dropping below the
## threshold starts a fresh cooldown, so a hunt never fires the instant it's
## allowed - the ghost merely *can* hunt from then on.
var _hunts_locked := true
var _hunt_check_timer := 0.0
## Seconds left in the current appearance phase, and how long the LUNGING
## phase lasts this time.
var _appearance_phase_left := 0.0
var _lunge_time := 0.0
## Seconds left of holding still (see hold_still).
var _hold_time_left := 0.0
var _wander_target := Vector2.INF
var _wander_pause := 0.0
var _stuck_time := 0.0
var _time_away := 0.0
var _interact_timer := 0.0
var _out_of_sight_time := 0.0
## Seconds the ghost has kept sight of the player in the current chase.
var _chase_sight_time := 0.0
var _search_center := Vector2.ZERO
var _path := PackedVector2Array()
var _path_target := Vector2.INF
var _repath_timer := 0.0
## Which way the sprite faces: "down", "up" or "side".
var _facing := "down"
## The doll being possessed (or walked to, to possess it), and how many
## seconds of possession are left once the ghost is standing on it.
var _doll: Doll = null
var _possess_time_left := 0.0
## True once a failed ritual has turned it into its chase form (see
## enrage).
var _ritual_enraged := false
## How long (seconds) it takes to fade in or out in the ritual (see
## begin_ritual and appear_for_ritual); fade_time is used the rest of the
## time.
var _ritual_fade_time := 1.0
## The hunt flicker (see the Hunt flicker settings): which part it's in,
## seconds left of it, and during a flicker, whether it's showing and
## seconds left of this blink.
enum Flicker { VISIBLE, FLICKER_OUT, HIDDEN, FLICKER_IN }
var _flicker := Flicker.VISIBLE
var _flicker_left := 0.0
var _blink_on := true
var _blink_left := 0.0
## The hunt states where it flickers (not its fade-in or fade-out).
const FLICKER_STATES := [State.INVESTIGATING, State.CHASING, State.SEARCHING]

## True once the ghost has cried at the player this hunt (it cries the
## first time it starts chasing them in each hunt).
var _cried_this_hunt := false


## Call before adding the ghost to the scene.
func set_type(new_type: GhostBehavior.Type) -> void:
	type = new_type
	behavior = GhostBehavior.create(new_type)
	behavior.ghost = self


func _ready() -> void:
	modulate.a = 0.0
	var glow_layer := 1 << (GLOW_LIGHT_LAYER - 1)
	$Sprite.light_mask = 1 | glow_layer
	$Glow.range_item_cull_mask = glow_layer
	if behavior == null:
		set_type(GhostBehavior.random_type())
	if favorite_room == "":
		favorite_room = house.get_room_names().pick_random()
	_start_hunt_cooldown()
	behavior.on_spawned()


func _physics_process(delta: float) -> void:
	_debug_sanity_stages()
	break_cooldown_left = maxf(0.0, break_cooldown_left - delta)
	_hunt_cooldown = maxf(0.0, _hunt_cooldown - delta)
	if is_frozen:
		_update_frozen(delta)
		return
	_state_time += delta
	behavior.process(delta)
	_update_sight()

	if _hold_time_left > 0.0:
		# Holding still (using something, or appearing) - in any state.
		_hold_time_left -= delta
		velocity = Vector2.ZERO
		move_and_slide()
	else:
		_run_state(delta)

	_update_appearance(delta)
	_update_animation()
	_update_fade(delta)
	queue_redraw()


## What the ghost does this frame in its current state.
func _run_state(delta: float) -> void:
	match state:
		State.IDLE:
			_time_away = 0.0 if house.room_at(global_position) == favorite_room else _time_away + delta
			_wander(delta)
			_try_interact(delta)
			_try_start_hunt(delta)

		State.HUNT_START:
			velocity = Vector2.ZERO
			if _state_time >= fade_time:
				_pursue()

		State.INVESTIGATING:
			if sees_player:
				set_state(State.CHASING)
			else:
				var speed := behavior.get_investigate_speed(player.walk_speed * investigate_speed_factor)
				_follow_path_to(last_seen_position, speed, delta, false)
				if _arrived_or_stuck(last_seen_position, 6.0, delta):
					_start_search(last_seen_position)
				_check_catch()

		State.CHASING:
			if _state_time < chase_start_delay:
				# Just spotted the player: a brief pause before it gives chase.
				velocity = Vector2.ZERO
			else:
				if sees_player:
					_chase_sight_time += delta
				_follow_path_to(player.global_position, get_current_chase_speed(), delta, true)
				_check_catch()
			_out_of_sight_time = 0.0 if sees_player else _out_of_sight_time + delta
			if _out_of_sight_time > lose_sight_delay and state == State.CHASING:
				behavior.on_lost_sight_of_player()
				set_state(State.INVESTIGATING)

		State.SEARCHING:
			if sees_player:
				set_state(State.CHASING)
			elif _state_time >= behavior.get_search_time(search_time):
				end_hunt()  # didn't find them - the hunt is over
			else:
				var speed := behavior.get_search_speed(player.walk_speed * search_speed_factor)
				_follow_path_to(_wander_target, speed, delta, false)
				if _arrived_or_stuck(_wander_target, 4.0, delta):
					_wander_target = _random_point_near(_search_center, search_radius)
				_check_catch()

		State.VANISHING:
			if modulate.a <= _hidden_alpha():
				_start_hunt_cooldown()
				_wander_target = house.random_point_in_room(favorite_room)
				set_state(State.RETURNING)
				hunt_ended.emit()

		State.RETURNING:
			_follow_path_to(_wander_target, wander_speed * 1.5, delta, false)
			if global_position.distance_to(_wander_target) < 4.0:
				_wander_target = Vector2.INF
				_wander_pause = randf_range(min_wander_pause, max_wander_pause)
				set_state(State.IDLE)
			else:
				_try_interact(delta)
				_try_start_hunt(delta)

		State.POSSESSING:
			if not is_instance_valid(_doll):
				end_possession()
			elif not _doll.is_possessed:
				# Still getting onto the doll.
				_follow_path_to(_doll.global_position, wander_speed, delta, false)
				if _arrived_or_stuck(_doll.global_position, 2.0, delta):
					velocity = Vector2.ZERO
					_doll.on_possessed(self, _possess_time_left)
			else:
				velocity = Vector2.ZERO
				# Riding along while the doll walks.
				global_position = _doll.global_position
				_possess_time_left -= delta
				if _possess_time_left <= 0.0:
					end_possession()

		State.RITUAL:
			velocity = Vector2.ZERO



## Plays "chase_*" while the ghost is going after the player (chasing, or
## heading to where it last saw them) and "float_*" the rest of the time.
## The suffix faces the way it's moving: "down", "up" or "side" (the side art
## faces left, so it's flipped for moving right). Keeps the last facing while
## the ghost is standing still.
func _update_animation() -> void:
	var sprite := $Sprite as AnimatedSprite2D
	var move := get_real_velocity()
	# (In the ritual the ritual turns it - see appear_for_ritual. It doesn't
	# walk then, so the last walking velocity is stale.)
	if move.length() >= 2.0 and state != State.RITUAL:
		if absf(move.x) > absf(move.y):
			_facing = "side"
			sprite.flip_h = move.x > 0.0
		else:
			_facing = "down" if move.y > 0.0 else "up"
			sprite.flip_h = false
	var lunging := appearance == Appearance.LUNGING or appearance == Appearance.FADING_OUT \
		or (state == State.RITUAL and _ritual_enraged)
	var chasing := state in [State.CHASING, State.INVESTIGATING] or lunging
	var anim := StringName(("chase_" if chasing else "float_") + _facing)
	if sprite.animation != anim and sprite.sprite_frames.has_animation(anim):
		sprite.play(anim)


## Turns the ghost to face `area` (an object it's using): towards the
## nearest point of it - up, down, left or right. It keeps facing that way
## until it moves again.
func face_toward(area: Rect2) -> void:
	var nearest := global_position.clamp(area.position, area.end)
	var dir := nearest - global_position
	if dir.length() < 0.5:
		dir = area.get_center() - global_position  # standing on it (the doll)
	if dir.length() < 0.5:
		return
	var sprite := $Sprite as AnimatedSprite2D
	if absf(dir.x) > absf(dir.y):
		_facing = "side"
		sprite.flip_h = dir.x > 0.0
	else:
		_facing = "down" if dir.y > 0.0 else "up"
		sprite.flip_h = false
	_update_animation()


## Switches state. Ghost types can call this to force a state change.
func set_state(new_state: State) -> void:
	var old_state := state
	state = new_state
	_state_time = 0.0
	_stuck_time = 0.0
	_out_of_sight_time = 0.0
	_chase_sight_time = 0.0  # every new chase starts at the slow start speed
	_path_target = Vector2.INF
	if new_state == State.CHASING and not _cried_this_hunt:
		# It's spotted the player: a cry, only the first time each hunt.
		_cried_this_hunt = true
		Sfx.play("ghost/ghost_cry", global_position)
	if old_state != new_state:
		behavior.on_state_changed(old_state, new_state)


## Starts a hunt right away (ignores cooldown, distance and line of sight) -
## unless the ghost is in the middle of an appearance.
func start_hunt() -> void:
	if is_hunting or is_appearing:
		return
	_hold_time_left = 0.0
	end_possession()
	_cried_this_hunt = false
	is_manifested = true
	if OS.is_debug_build():
		print("[debug] Ghost: hunt started in the %s" % _room_name())
	Sfx.play("ghost/hunt_start")
	set_state(State.HUNT_START)
	hunt_started.emit()


## The room the ghost is in, for debug output.
func _room_name() -> String:
	var room := house.room_at(global_position)
	return room.to_lower() if room != "" else "space between rooms"


## Chase speed right now: starts a little slower than the player and
## builds up the longer the ghost keeps sight of them.
func get_current_chase_speed() -> float:
	var ramp := clampf(_chase_sight_time / chase_ramp_time, 0.0, 1.0)
	var factor := lerpf(chase_start_speed_factor, chase_max_speed_factor, ramp)
	return behavior.get_chase_speed(player.walk_speed * factor)


## True if nothing solid (walls, furniture) is between the ghost and player -
## and the player is in the house at all (it never sees them outside).
func can_see_player() -> bool:
	if not player.is_in_house():
		return false
	var query := PhysicsRayQueryParameters2D.create(global_position, player.global_position, WORLD_LAYER)
	return get_world_2d().direct_space_state.intersect_ray(query).is_empty()


## Looks for the player and remembers where it last saw them.
func _update_sight() -> void:
	sees_player = not player.is_dead and can_see_player()
	if sees_player:
		last_seen_position = player.global_position


## Once a hunt's fade-in is over: chase if it can see the player, otherwise
## investigate where it last saw them - or, if it never has, search around
## where it is.
func _pursue() -> void:
	if sees_player:
		set_state(State.CHASING)
	elif last_seen_position != Vector2.INF:
		set_state(State.INVESTIGATING)
	else:
		_start_search(global_position)


func _start_search(center: Vector2) -> void:
	_search_center = center
	_wander_target = _random_point_near(center, search_radius)
	set_state(State.SEARCHING)


## Catching the player ends the hunt - and the game (Game._on_ghost_caught_player).
func _check_catch() -> void:
	if state in HUNT_STATES and global_position.distance_to(player.global_position) < catch_radius:
		# Always seen when it gets them, even mid-flicker (the game stops it
		# here, so it stays shown on the end screen).
		_flicker = Flicker.VISIBLE
		modulate.a = VISIBLE_ALPHA
		behavior.on_caught_player()
		end_hunt()
		caught_player.emit()


## Ends the current hunt: the ghost fades out and heads back home.
func end_hunt() -> void:
	if not is_hunting or state == State.VANISHING:
		return
	is_manifested = false
	set_state(State.VANISHING)


## Goes and stands on `doll` and possesses it for `duration` seconds (the
## doll walks about while possessed). The ghost stays invisible and
## won't hunt until it lets go.
func possess(doll: Doll, duration: float) -> void:
	_doll = doll
	_possess_time_left = duration
	set_state(State.POSSESSING)


## Lets go of the doll (it sits back down) and goes back to wandering.
func end_possession() -> void:
	if state != State.POSSESSING:
		return
	if is_instance_valid(_doll) and _doll.is_possessed:
		_doll.on_released()
	_doll = null
	_wander_target = Vector2.INF
	_wander_pause = randf_range(min_wander_pause, max_wander_pause)
	set_state(State.IDLE)


# --- The ritual (see Game.start_ritual) ----------------------------------------

## The ritual pulls the ghost in (the moment the player says Yes - see
## Game.start_ritual): whatever it was doing stops, a hunt included. It
## stops where it is and, if it was showing, fades out there over
## `fade_out` seconds. From now on only the ritual moves it
## (appear_for_ritual, calm, enrage).
func begin_ritual(fade_out := 1.0) -> void:
	end_possession()
	appearance = Appearance.NONE
	is_manifested = false  # fades out (see _update_fade)
	_ritual_fade_time = fade_out
	_hold_time_left = 0.0
	_frozen_time_left = 0.0
	$Sprite.modulate = Color.WHITE
	$Sprite.play()
	velocity = Vector2.ZERO
	set_state(State.RITUAL)


## The ritual pulls it to `spot`, where it fades in (over `fade` seconds)
## in its floating animation, facing the camera (down), floating `height` px up
## off the floor (over the ghost jar). Only the picture and its glow go up:
## its feet - its shadow, and what it's drawn in front of or behind - stay
## at `spot`. Its calmed form floats there too.
func appear_for_ritual(spot: Vector2, height := 0.0, fade := 1.0) -> void:
	modulate.a = 0.0
	_ritual_fade_time = fade
	global_position = spot
	_float_height = height
	$Sprite.position.y = SPRITE_Y - height
	$Glow.position.y = SPRITE_Y - height
	is_manifested = true  # fades in (see _update_fade)
	_facing = "down"
	$Sprite.flip_h = false
	_update_animation()
	Sfx.play("ghost/appear", global_position)


## The ritual holds it still: its floating animation stops where it is (no
## more bobbing) until it transforms (calm or enrage).
func stop_floating() -> void:
	$Sprite.pause()


## The ritual failed: it flares white and, at the brightest moment, turns
## into its chase animation (still facing the camera, where it floats), then
## fades back to its own colours. Takes `time` seconds. The cutscene then
## ends the game (RitualCutscene.catch_player).
func enrage(time: float) -> void:
	Sfx.play("ghost/ghost_cry", global_position)
	var white := Color(3.0, 3.0, 3.0)
	var tween := create_tween()
	tween.tween_property($Sprite, "modulate", white, time * 0.4)
	tween.tween_callback(func() -> void:
		_ritual_enraged = true
		_update_animation())
	tween.tween_property($Sprite, "modulate", Color.WHITE, time * 0.6)


## The ritual worked: it flares white and, at the brightest moment, turns
## into its calmed form (calm_texture), which then fades from white to its
## own colours and keeps playing its animation. Takes `time` seconds. It
## stops moving for good. (It isn't freed - other things still look it up.)
func calm(time: float) -> void:
	set_physics_process(false)
	velocity = Vector2.ZERO
	var calmed := _make_calm_sprite()
	var white := Color(3.0, 3.0, 3.0)
	calmed.modulate = white
	calmed.visible = false
	var tween := create_tween()
	tween.tween_property($Sprite, "modulate", white, time * 0.4)
	tween.tween_callback(func() -> void:
		$Sprite.visible = false
		calmed.visible = true
		calmed.play())
	tween.tween_property(calmed, "modulate", Color.WHITE, time * 0.6)


## The end of a successful ritual: the calmed ghost is sucked into the ghost
## jar at `point` (global) - it shrinks towards it and fades out over `time`
## seconds, its glow with it - then it's gone (hidden; it isn't freed -
## other things still look it up).
func suck_into(point: Vector2, time: float) -> void:
	var target := to_local(point)
	var tween := create_tween().set_parallel().set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	for node in [$Sprite, get_node_or_null(^"CalmSprite")]:
		var sprite := node as Node2D
		if sprite == null or not sprite.visible:
			continue
		tween.tween_property(sprite, "position", target, time)
		tween.tween_property(sprite, "scale", Vector2(0.1, 0.1), time)
		tween.tween_property(sprite, "modulate:a", 0.0, time)
	tween.tween_property($Glow, "energy", 0.0, time)
	tween.chain().tween_callback(func() -> void:
		is_manifested = false
		visible = false)


## Where the sprite and its glow normally sit (px above the feet - as in
## scenes/ghost.tscn).
const SPRITE_Y := -20.0
## How far (px) the ghost floats off the floor in the ritual (see
## appear_for_ritual); 0 the rest of the time.
var _float_height := 0.0

## Frames of a calmed ghost's sheet are this many px wide, side by side.
const CALM_FRAME_WIDTH := 16
## Frames per second of the calmed animation.
const CALM_FPS := 6.0
## Used for any ghost type without its own calmed art yet.
const DEFAULT_CALM_ART := "res://art/ghosts/poltergeist.png"


## The art for a ghost type's calmed form: res://art/ghosts/<type>.png (e.g.
## hell_hound.png, acolyte.png) - a row of CALM_FRAME_WIDTH-px frames,
## any height - or the poltergeist's if that type has none yet.
static func calm_texture(ghost_type: GhostBehavior.Type) -> Texture2D:
	var path := "res://art/ghosts/%s.png" % GhostBehavior.Type.keys()[ghost_type].to_lower()
	return load(path if ResourceLoader.exists(path) else DEFAULT_CALM_ART)


## The calmed form's animation, from its art (pet ghosts use it too - see
## PetGhost).
static func calm_frames(ghost_type: GhostBehavior.Type) -> SpriteFrames:
	var sheet := calm_texture(ghost_type)
	var frames := SpriteFrames.new()
	frames.set_animation_speed(&"default", CALM_FPS)
	for i in maxi(1, sheet.get_width() / CALM_FRAME_WIDTH):
		var frame := AtlasTexture.new()
		frame.atlas = sheet
		frame.region = Rect2(i * CALM_FRAME_WIDTH, 0, CALM_FRAME_WIDTH, sheet.get_height())
		frames.add_frame(&"default", frame)
	return frames


## Builds the calmed-form sprite (hidden until calm() swaps it in), standing
## with its bottom on the ghost's feet.
func _make_calm_sprite() -> AnimatedSprite2D:
	var sprite := AnimatedSprite2D.new()
	sprite.name = "CalmSprite"
	sprite.sprite_frames = calm_frames(type)
	sprite.position = Vector2(0, -calm_texture(type).get_height() / 2.0 - _float_height)
	sprite.light_mask = $Sprite.light_mask  # lit by its own glow, like the ghost
	add_child(sprite)
	return sprite


## Starts a hunt on its own (while wandering or heading home) when ALL of
## these hold:
##   0. the player is in the house (outside is safe - see Outside)
##   1. sanity is below the hunt threshold (hunt_sanity_threshold, or the
##      ghost type's own - GhostBehavior.get_hunt_sanity_threshold)
##   2. the hunt cooldown is over: a random min_hunt_cooldown-
##      max_hunt_cooldown seconds, started when sanity first drops below the
##      threshold and again after every hunt - and never less than
##      hunt_delay_after_appearance after an appearance
##   3. the player is at least min_hunt_distance away
##   4. a roll comes up, once every hunt_check_interval (current_hunt_chance)
func _try_start_hunt(delta: float) -> void:
	if state == State.POSSESSING:
		return  # it just went for the doll this frame
	if not player.is_in_house():
		return  # 0. outside, the player is safe
	if Game.current and (Game.current.ritual_fizzling or Game.current.ritual_started):
		# The player is stuck in a ritual (in the right room the ghost was
		# taken when she said Yes - see Game.start_ritual; in the wrong
		# room a hunt already going carries on).
		return
	var threshold := behavior.get_hunt_sanity_threshold(hunt_sanity_threshold)
	if player.sanity_ratio >= threshold:
		_hunts_locked = true  # 1. the player's mind is still too strong
		return
	if _hunts_locked:
		# Sanity just dropped low enough: hunts are possible from now on, but
		# only after a fresh random wait.
		_hunts_locked = false
		_start_hunt_cooldown()
	if _hunt_cooldown > 0.0:
		return  # 2.
	_hunt_check_timer -= delta
	if _hunt_check_timer > 0.0:
		return
	_hunt_check_timer = hunt_check_interval
	var far_enough := global_position.distance_to(player.global_position) >= min_hunt_distance  # 3.
	if far_enough and randf() < behavior.get_hunt_chance(current_hunt_chance(threshold)):
		start_hunt()


## The chance per check of starting a hunt at the player's current sanity:
## climbs in a straight line from `hunt_chance_at_threshold` (sanity right at
## `threshold`) to `hunt_chance_at_zero` (no sanity left).
func current_hunt_chance(threshold: float) -> float:
	var lowness := 1.0 - clampf(player.sanity_ratio / maxf(threshold, 0.001), 0.0, 1.0)
	return lerpf(hunt_chance_at_threshold, hunt_chance_at_zero, lowness)


## Every `interact_check_interval`, maybe mess with one nearby object.
## Only called while the ghost is invisible and not hunting, so the player
## sees the effect (e.g. a sink turning on) but never the ghost.
func _try_interact(delta: float) -> void:
	_interact_timer -= delta
	if _interact_timer > 0.0:
		return
	_interact_timer = interact_check_interval
	for item: GhostInteractable in get_tree().get_nodes_in_group("ghost_interactables"):
		if not may_use(item) or not item.is_in_ghost_reach(global_position) \
				or not item.can_ghost_interact():
			continue
		if randf() < behavior.get_interaction_chance(item, item.ghost_interaction_chance):
			# Stop for a moment, facing it (then it carries on).
			hold_still(INTERACT_PAUSE)
			face_toward(item.get_reach_area())
			item.ghost_interact(self)
			_after_using(item)
			behavior.on_interacted(item)
			interacted.emit(item)
			return


## Whether the ghost may use `item` at all right now (reach and the object's
## own cooldown aside):
##   - never things it doesn't touch (fires; the doll, unless its type
##     possesses dolls) - the object says (GhostInteractable.ghost_can_use)
##   - knockables (book stacks) only below knock_sanity_threshold
##   - breakables (jars) only below break_sanity_threshold, and not during
##     the break cooldown
##   - everything else (sinks, tubs, the rocking chair) at any sanity
func may_use(item: GhostInteractable) -> bool:
	if not item.ghost_can_use(self):
		return false
	if item is Switchable:
		if item.is_breakable():
			return can_break_things and break_cooldown_left <= 0.0
		if item.is_one_way():
			return can_knock_things
	return true


## What the ghost does after using `item`: breaking something makes it appear
## (and starts the break cooldown); the doll gets possessed.
func _after_using(item: GhostInteractable) -> void:
	if item is Switchable and item.is_breakable():
		start_appearance()
		start_break_cooldown()
	elif item is Doll:
		possess(item, item.random_possess_time())


## Called when a holy water flask splashes the ghost. Only counts while it's
## visible (hunting or appearing). Ghost types that react freeze in place
## for `holy_water_freeze_time` seconds. Returns true if it reacted.
func hit_with_holy_water() -> bool:
	if not is_manifested:
		return false
	var reacts := behavior.reacts_to_holy_water()
	if OS.is_debug_build():
		print("[debug] Holy water hit the ghost%s" % (": it froze" if reacts else " (no reaction)"))
	if reacts:
		freeze(holy_water_freeze_time)
	return reacts


## Stops the ghost dead for `duration` seconds: it doesn't move, think or
## catch anyone, and is tinted icy. A hunt carries on where it left off.
func freeze(duration: float) -> void:
	_frozen_time_left = maxf(_frozen_time_left, duration)
	velocity = Vector2.ZERO
	var sprite := $Sprite as AnimatedSprite2D
	sprite.pause()
	sprite.modulate = frozen_tint


func _update_frozen(delta: float) -> void:
	_frozen_time_left -= delta
	velocity = Vector2.ZERO
	_update_appearance(delta)
	_update_fade(delta)
	if _frozen_time_left <= 0.0:
		_frozen_time_left = 0.0
		var sprite := $Sprite as AnimatedSprite2D
		sprite.modulate = Color.WHITE
		sprite.play()
	queue_redraw()


## Shows the ghost for `duration` seconds (default: min_appearance_time to
## max_appearance_time) without changing what it's doing. Called when it
## breaks something. Does nothing during a hunt. No hunt can
## start until `hunt_delay_after_appearance` seconds after it ends.
func start_appearance(duration := -1.0) -> void:
	if is_hunting or is_appearing:
		return
	if duration <= 0.0:
		duration = randf_range(min_appearance_time, max_appearance_time)
	# `duration` counts from the start of the fade-in to the start of the
	# fade-out; it holds still until it has faded out again.
	appearance = Appearance.FADING_IN
	_appearance_phase_left = fade_time
	_lunge_time = maxf(0.0, duration - fade_time)
	is_manifested = true
	hold_still(duration + fade_time)
	if OS.is_debug_build():
		print("[debug] Ghost: appearing for %.1fs" % duration)
	Sfx.play("ghost/appear", global_position)
	appearance_started.emit()


## Debug: prints once when sanity drops below the knocking and breaking
## thresholds (85% and 70% by default).
func _debug_sanity_stages() -> void:
	if not OS.is_debug_build() or player == null:
		return
	if can_knock_things and not _announced_knocking:
		_announced_knocking = true
		print("[debug] Sanity below %d%%: the ghost can knock things over now" % roundi(knock_sanity_threshold * 100.0))
	if can_break_things and not _announced_breaking:
		_announced_breaking = true
		var hunt := behavior.get_hunt_sanity_threshold(hunt_sanity_threshold)
		print("[debug] Sanity below %d%%: the ghost can break things (and appear)%s now" % [roundi(break_sanity_threshold * 100.0), " and hunt" if is_equal_approx(hunt, break_sanity_threshold) else ""])
		if not is_equal_approx(hunt, break_sanity_threshold):
			print("[debug] (hunts start below %d%%)" % roundi(hunt * 100.0))

## Moves the current appearance on through its phases (see Appearance).
func _update_appearance(delta: float) -> void:
	if appearance == Appearance.NONE:
		return
	_appearance_phase_left -= delta
	if _appearance_phase_left > 0.0:
		return
	match appearance:
		Appearance.FADING_IN:
			appearance = Appearance.LUNGING  # switches to its chase animation
			_appearance_phase_left = _lunge_time
			Sfx.play("ghost/ghost_cry", global_position)
		Appearance.LUNGING:
			appearance = Appearance.FADING_OUT
			_appearance_phase_left = fade_time
			is_manifested = false
			# No hunt straight after an appearance.
			_hunt_cooldown = maxf(_hunt_cooldown, hunt_delay_after_appearance)
			appearance_ended.emit()
		Appearance.FADING_OUT:
			appearance = Appearance.NONE


## Stops the ghost where it is for `seconds` (or longer, if it's already
## holding still), whatever state it's in: it doesn't move, use things or
## start a hunt. Used when it uses something, and during appearances.
func hold_still(seconds: float) -> void:
	_hold_time_left = maxf(_hold_time_left, seconds)
	velocity = Vector2.ZERO


## Called when it breaks something: no more breaking for a while.
func start_break_cooldown() -> void:
	break_cooldown_left = randf_range(min_break_cooldown, max_break_cooldown)
	if OS.is_debug_build():
		print("[debug] Ghost: can't break anything else for %.0fs" % break_cooldown_left)


func _start_hunt_cooldown() -> void:
	_hunt_cooldown = behavior.get_hunt_cooldown(randf_range(min_hunt_cooldown, max_hunt_cooldown))
	_hunt_check_timer = 0.0


## Drift between random points around the house, often heading back to the
## favourite room.
func _wander(delta: float) -> void:
	if _wander_pause > 0.0:
		_wander_pause -= delta
		velocity = Vector2.ZERO
		move_and_slide()  # (so it reads as standing still, keeping the way it faces)
		return
	if _wander_target == Vector2.INF:
		var room := _pick_wander_room()
		_wander_target = house.random_point_in_room(room)
		if randf() < visit_object_chance:
			var spot := _object_stand_point_in(room)
			if spot != Vector2.INF:
				_wander_target = spot

	_follow_path_to(_wander_target, wander_speed, delta, false)
	if _arrived_or_stuck(_wander_target, 4.0, delta):  # (or gives up on it)
		_wander_target = Vector2.INF
		_wander_pause = randf_range(min_wander_pause, max_wander_pause)


## A walkable spot next to a random interactable in `room` that the ghost
## can still do something with (not one it has already knocked over or
## broken), or INF if the room has none.
func _object_stand_point_in(room: String) -> Vector2:
	var items := get_tree().get_nodes_in_group("ghost_interactables").filter(
		func(item): return may_use(item) \
			and not (item is Switchable and item.is_one_way() and item.changed) \
			and house.room_at(item.get_reach_area().get_center()) == room)
	if items.is_empty():
		return Vector2.INF
	var item: GhostInteractable = items.pick_random()
	var spot := item.get_ghost_stand_point()
	if house.is_walkable(spot):
		return spot
	var near := _random_point_near(spot, 8.0)
	if near == global_position and OS.is_debug_build():
		print("[debug] Ghost: wanted to visit %s but there's no open floor next to it" % item.name)
	return near


func _pick_wander_room() -> String:
	var other_rooms: Array = house.get_room_names().filter(func(r): return r != favorite_room)
	var at_home := house.room_at(global_position) == favorite_room
	if at_home:
		if randf() < behavior.get_roam_chance(roam_chance):
			return other_rooms.pick_random()
		return favorite_room
	if _time_away >= max_time_away or randf() < behavior.get_return_home_chance(return_home_chance):
		return favorite_room
	return other_rooms.pick_random()


func _update_fade(delta: float) -> void:
	var target := VISIBLE_ALPHA if is_manifested else _hidden_alpha()
	if is_manifested and state in FLICKER_STATES:
		_update_flicker(delta)
		match _flicker:
			Flicker.HIDDEN:
				modulate.a = _hidden_alpha()
				return
			Flicker.FLICKER_OUT, Flicker.FLICKER_IN:
				modulate.a = VISIBLE_ALPHA if _blink_on else _hidden_alpha()
				return
	else:
		_flicker = Flicker.VISIBLE
		_flicker_left = randf_range(min_visible_time, max_visible_time)
	var time := _ritual_fade_time if state == State.RITUAL else fade_time
	modulate.a = move_toward(modulate.a, target, VISIBLE_ALPHA / maxf(time, 0.01) * delta)


## Steps the hunt flicker on: visible -> flickering out -> hidden ->
## flickering back in -> visible again.
func _update_flicker(delta: float) -> void:
	_flicker_left -= delta
	_blink_left -= delta
	if _blink_left <= 0.0:
		_blink_on = not _blink_on
		_blink_left = randf_range(min_blink_time, max_blink_time)
	if _flicker_left > 0.0:
		return
	match _flicker:
		Flicker.VISIBLE:
			_flicker = Flicker.FLICKER_OUT
			_flicker_left = flicker_time
			_blink_on = false
		Flicker.FLICKER_OUT:
			_flicker = Flicker.HIDDEN
			_flicker_left = randf_range(min_vanish_time, max_vanish_time)
		Flicker.HIDDEN:
			_flicker = Flicker.FLICKER_IN
			_flicker_left = flicker_time
			_blink_on = true
		Flicker.FLICKER_IN:
			_flicker = Flicker.VISIBLE
			_flicker_left = randf_range(min_visible_time, max_visible_time)


func _hidden_alpha() -> float:
	return 0.25 if debug_reveal else 0.0


## True once the ghost has reached `target` (within `close` px) - or has been
## stuck, barely moving, for over a second trying to: either way, time to move
## on. Call once a frame while walking somewhere.
func _arrived_or_stuck(target: Vector2, close: float, delta: float) -> bool:
	_stuck_time = _stuck_time + delta if get_real_velocity().length() < 2.0 else 0.0
	if global_position.distance_to(target) < close or _stuck_time > 1.0:
		_stuck_time = 0.0
		return true
	return false


## Walks along a grid path towards `target`; collision stops it from ever
## passing through walls even if the path is slightly off.
func _follow_path_to(target: Vector2, speed: float, delta: float, moving_target: bool) -> void:
	# If the ghost's body can slide straight there without hitting anything,
	# skip the grid path and go direct (tighter chases, and it can squeeze
	# into any gap its body physically fits).
	var to_target := target - global_position
	if to_target.length() > 0.5 and not test_move(global_transform, to_target):
		_path_target = Vector2.INF  # re-plan if the straight line gets blocked
		velocity = to_target.normalized() * speed
		move_and_slide()
		return

	_repath_timer -= delta
	var stale := moving_target and _repath_timer <= 0.0
	if stale or not _path_target.is_equal_approx(target):
		_repath_timer = repath_interval
		_path_target = target
		_path = house.get_nav_path(global_position, target)
		if _path.size() > 0:
			_path.remove_at(0)  # the cell we're already standing in

	while _path.size() > 0 and global_position.distance_to(_path[0]) < 3.0:
		_path.remove_at(0)
	# Once the path runs out, close the last few pixels directly.
	var next := target if _path.is_empty() else _path[0]
	velocity = global_position.direction_to(next) * speed
	move_and_slide()


func _random_point_near(origin: Vector2, radius: float) -> Vector2:
	for i in 20:
		var p := origin + Vector2(randf_range(-radius, radius), randf_range(-radius, radius))
		if house.is_walkable(p):
			return p
	return global_position


# --- Placeholder art ------------------------------------------------------

func _draw() -> void:

	# Faint shadow on the floor
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.4))
	draw_circle(Vector2.ZERO, 7.0, Color(0, 0, 0, 0.2))
	draw_set_transform(Vector2.ZERO)
