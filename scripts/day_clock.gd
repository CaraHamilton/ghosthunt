class_name DayClock
extends RefCounted
## The time of day, shared by every scene so it carries on across home, the
## drive and jobs. A day is 24 frames of the time of day dial (see TimeDial),
## counted from 0 (pointer straight up) clockwise. The Game node's Clock
## settings say how long a frame lasts and when dusk, night, dawn and day
## come; Game moves the clock on (advance) and lights the world from
## daylight().
##
## The day, with the default settings:
##  - frame 0: sunrise (which ends a job), the light fades up from 40% to
##    full daylight;
##  - frames 1-11: day, full daylight;
##  - frames 12-13: dusk, the light fades out (jobs can be started from
##    frame 12, until sunrise);
##  - frames 14-22: night, fully dark;
##  - frame 23: dawn, the light comes up to 40%.

## Frames in a day (the dial's frames).
const FRAME_COUNT := 24

## Seconds of the current day so far. Below zero means the clock hasn't
## started yet (it starts on the Game node's Clock Start Frame).
static var day_time := -1.0


## Starts the clock on the Game node's Start Frame the first time a scene asks.
static func start_if_needed() -> void:
	if day_time < 0.0:
		day_time = _game().clock_start_frame * _game().clock_seconds_per_frame


## Moves the clock on by `delta` seconds. Returns true if the sun just rose
## (the day went round past frame 0).
static func advance(delta: float) -> bool:
	start_if_needed()
	var day_length := FRAME_COUNT * _game().clock_seconds_per_frame
	var next := day_time + delta
	day_time = fmod(next, day_length)
	return next >= day_length


## How far through the day it is, in frames (e.g. 12.5 = halfway through
## frame 12).
static func frames() -> float:
	return maxf(day_time, 0.0) / _game().clock_seconds_per_frame


## The frame the dial's pointer is on now (0-23).
static func frame() -> int:
	return int(frames()) % FRAME_COUNT


## True from dusk until sunrise: when jobs can be started.
static func jobs_open() -> bool:
	return frames() >= _game().clock_dusk_frame


## How light it is: 1 = full daylight, 0 = night. Fades down through dusk
## and back up through dawn and sunrise.
static func daylight() -> float:
	var g := _game()
	var f := frames()
	if f < g.clock_day_frame:
		return lerpf(g.clock_dawn_light, 1.0, f / float(g.clock_day_frame))
	if f < g.clock_dusk_frame:
		return 1.0
	if f < g.clock_night_frame:
		return 1.0 - (f - g.clock_dusk_frame) / float(g.clock_night_frame - g.clock_dusk_frame)
	if f < g.clock_dawn_frame:
		return 0.0
	return g.clock_dawn_light * (f - g.clock_dawn_frame) / float(FRAME_COUNT - g.clock_dawn_frame)


static func _game() -> Game:
	return Game.current
