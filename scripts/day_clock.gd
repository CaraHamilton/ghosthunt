class_name DayClock
extends RefCounted
## The time of day, shared by every scene so it carries on across home, the
## drive and jobs. A day is 24 frames of the time of day dial (see TimeDial),
## counted from 0 (pointer straight up) clockwise. The numbers below
## say how long a frame lasts and when dusk, night, dawn and day come, for
## every scene. Game moves the clock on (advance) and lights the world from
## daylight().
##
## The day, as the numbers below set it:
##  - frame 0: sunrise (which ends a job), the light fades up from 40% to
##    full daylight;
##  - frames 1-11: day, full daylight;
##  - frames 12-13: dusk, the light fades out (jobs can be started from
##    frame 12, until sunrise);
##  - frames 14-22: night, fully dark;
##  - frame 23: dawn, the light comes up to 40%.

## Frames in a day (the dial's frames).
const FRAME_COUNT := 24
## How many real seconds the time of day dial stays on each frame. A whole
## day takes 24 times this (30 s = a 12-minute day).
const SECONDS_PER_FRAME := 30.0
## The frame dusk starts: the daylight starts fading out, and jobs can be
## started from here until sunrise.
const DUSK_FRAME := 12
## The frame night starts: fully dark.
const NIGHT_FRAME := 14
## The frame dawn starts: the light starts coming back, reaching DAWN_LIGHT
## by sunrise (frame 0, which ends a job).
const DAWN_FRAME := 23
## How light it is at sunrise (0 = night, 1 = full daylight): as light as a
## job ever gets.
const DAWN_LIGHT := 0.4
## The frame full daylight is back: after sunrise the light carries on
## fading up from DAWN_LIGHT to full daylight until here. (At least 1.)
const DAY_FRAME := 1
## The light colour outdoors in full daylight (white = no darkening at all).
## At night each outdoor area uses its own Darkness setting.
const DAY_LIGHT := Color.WHITE
## The light colour indoors (the house, the trailer) in full daylight -
## dimmer than outdoors. At night it's the Darkness node's colour.
const INDOOR_DAY_LIGHT := Color(0.72, 0.7, 0.68)

## Seconds of the current day so far. Below zero means the clock hasn't
## started yet (it starts on the Game node's Clock Start Frame).
static var day_time := -1.0


## Starts the clock on the Game node's Start Frame the first time a scene asks.
static func start_if_needed() -> void:
	if day_time < 0.0:
		day_time = Game.current.clock_start_frame * SECONDS_PER_FRAME


## Moves the clock on by `delta` seconds. Returns true if the sun just rose
## (the day went round past frame 0).
static func advance(delta: float) -> bool:
	start_if_needed()
	var day_length := FRAME_COUNT * SECONDS_PER_FRAME
	var next := day_time + delta
	day_time = fmod(next, day_length)
	return next >= day_length


## How far through the day it is, in frames (e.g. 12.5 = halfway through
## frame 12).
static func frames() -> float:
	return maxf(day_time, 0.0) / SECONDS_PER_FRAME


## The frame the dial's pointer is on now (0-23).
static func frame() -> int:
	return int(frames()) % FRAME_COUNT


## True from dusk until sunrise: when jobs can be started.
static func jobs_open() -> bool:
	return frames() >= DUSK_FRAME


## How light it is: 1 = full daylight, 0 = night. Fades down through dusk
## and back up through dawn and sunrise.
static func daylight() -> float:
	var f := frames()
	if f < DAY_FRAME:
		return lerpf(DAWN_LIGHT, 1.0, f / float(DAY_FRAME))
	if f < DUSK_FRAME:
		return 1.0
	if f < NIGHT_FRAME:
		return 1.0 - (f - DUSK_FRAME) / float(NIGHT_FRAME - DUSK_FRAME)
	if f < DAWN_FRAME:
		return 0.0
	return DAWN_LIGHT * (f - DAWN_FRAME) / float(FRAME_COUNT - DAWN_FRAME)
