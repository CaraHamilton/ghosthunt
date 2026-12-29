# Ghosts

How the ghost behaves: what it does while invisible, when it hunts, what it
touches, and how each ghost type is different.

Every ghost looks the same. The player works out the type from its
**evidence** (see [evidence-and-tools.md](evidence-and-tools.md)).

> **Where the numbers live:** most settings are on the ghost scene
> (`scenes/ghost.tscn`, Inspector) and default to the values in
> `scripts/ghost.gd`. The scene currently overrides none of them, so the
> values below are the live ones. Per-object settings (interaction chance,
> cooldown) are on each object's scene.

## Ghost types

14 types, picked at random each game. Each shows exactly 3 of the 6 kinds of
evidence. Each type is a small script in `scripts/ghost_types/` that
switches its evidence on. The journal works the evidence out from those
scripts, so it always matches how the ghost really behaves.

| Type | Freezing | EMF 5 | Doll possession | UV residue | Smoke figure | Holy water |
|---|:-:|:-:|:-:|:-:|:-:|:-:|
| Acolyte | | | ✓ | | ✓ | ✓ |
| Banshee | ✓ | ✓ | | ✓ | | |
| Beldam | | ✓ | ✓ | | ✓ | |
| Fae | ✓ | | ✓ | ✓ | | |
| Fury | ✓ | ✓ | | | | ✓ |
| Hell Hound | | ✓ | | ✓ | | ✓ |
| Heretic | ✓ | | ✓ | | ✓ | |
| Imp | | | | ✓ | ✓ | ✓ |
| Marionette | | | ✓ | ✓ | ✓ | |
| Phantom | | | ✓ | ✓ | | ✓ |
| Poltergeist | | ✓ | ✓ | ✓ | | |
| Sentry | ✓ | ✓ | | | ✓ | |
| Wendigo | ✓ | | | | ✓ | ✓ |
| Wraith | ✓ | ✓ | ✓ | | | |

Apart from evidence, all types currently behave the same. `GhostBehavior`
(`scripts/ghost_types/ghost_behavior.gd`) has hooks a type can override to
change hunt chance, speeds, roaming, interaction chance and so on. None of
them do yet.

## Favourite room

Each game the ghost picks a random **favourite room**. It's the room it
keeps coming back to, the coldest room in the house, and the only room where
a lit candle captures it (see
[evidence-and-tools.md](evidence-and-tools.md#the-goal)).

## Wandering (invisible)

The ghost is always somewhere in the house, usually invisible. The player
walks straight through it.

| Setting | Value | Meaning |
|---|---|---|
| Wander Speed | 22 px/s | How fast it drifts around |
| Roam Chance | 0.25 | In its favourite room: chance the next trip goes to another room |
| Return Home Chance | 0.7 | Outside its favourite room: chance the next trip heads home |
| Max Time Away | 30 s | After this long away, it always heads home next |
| Wander pause | 1–3.5 s | Pause between trips |
| Visit Object Chance | 0.3 | Chance a trip heads to an object (a sink) instead of a random spot |

## Touching things (interactions)

Every **1 s** (`interact_check_interval`) the invisible ghost looks at each
object within reach (12 px, `ghost_reach`) and rolls that object's
**Ghost Interaction Chance**. On a hit it stops for 1 s, faces the object
and uses it.

- **Default chance:** 0.2 per check. That adds up to about 65% odds within
  10 s of the ghost hanging around an object.
- **Cooldown:** after the ghost uses an object, it can't use that object
  again for **15 s** (each object's `cooldown`).
- Both are set per object in the Inspector, under the object's
  interaction settings.

What it's allowed to touch gets more violent as the player's sanity drops:

| Player's sanity | What the ghost does | Examples | Setting |
|---|---|---|---|
| Any | Switches things on/off, sets things going | Sinks, tub, rocking chairs | — |
| Below **85%** | Also knocks things over | Book stack, table plant | Knock Sanity Threshold |
| Below **70%** | Also breaks things, and **appears** each time | Jar, vanity | Break Sanity Threshold |

- **Break cooldown:** after breaking something, it can't break anything else
  for a random **30–60 s**. Switching and knocking carry on as normal.
- **Never touched:** fires and candles. Only the player lights those, with
  the lighter, and puts them out by hand (E or a click).
- **Lamps:** the ghost only switches the standing lamp **off**, never on.
  While it's off, the ghost leaves it alone. That's **Ghost Only Switches
  Off** on the object (`scripts/interactables/switchable.gd`; ticked in
  `scenes/furniture/standing_lamp.tscn`).
- **The doll:** only touched by types that possess it (see below).

Each touch can leave evidence: EMF on the object, and UV residue for some
types (see [evidence-and-tools.md](evidence-and-tools.md)).

## Appearances

Every time the ghost **breaks** something, it becomes visible where it is
for **2–3 s**. It never appears at random.

- It fades in floating, switches to its chase pose, then fades out.
- It's harmless: it stays put and doesn't chase.
- The spot where it appeared gives off **EMF 4** (or 5, see evidence).
- A hunt can't start during an appearance, or for **15 s** after
  (`hunt_delay_after_appearance`).

## Doll possession

Types with doll possession go to the doll when they're near it. That's the
player's placed doll, or a toy that starts on the map, like the teddy bear.

| Setting | Value | Where |
|---|---|---|
| Interaction chance | 0.1 per check | `scenes/doll.tscn`, `teddy_bear.tscn` |
| Cooldown | 30 s | same |
| Possession length | 5–10 s | `doll.gd` (Min/Max Possess Time) |
| Walk | 1–3 tiles at 16 px/s | `doll.gd` (Walking settings) |

The doll sits and blinks for part of the possession and walks for the rest.
On a table, or when boxed in, it only sits and blinks. Possessing gives off
no EMF and leaves no UV residue.

## Hunts

### When a hunt can start
- Only once the player's sanity is below **70%** (`hunt_sanity_threshold`).
- After a random **20–45 s** cooldown: from the moment sanity first drops
  low enough, and after every hunt.
- Never when the player is closer than **64 px** (`min_hunt_distance`).
- Once allowed, it rolls every **1 s**. The chance rises as sanity drops:
  **3%** at the threshold, up to **30%** at 0 sanity.

### During a hunt
The ghost only goes after what it has seen. Walls and furniture block its
view.

| Phase | What it does | Speed |
|---|---|---|
| Hunt start | Fades in (1 s), standing still. Harmless | — |
| Investigating | Walks to where it last saw the player (remembered between hunts) | 1× player walk speed |
| Chasing | Can see the player: straight for them. Pauses **0.5 s** on spotting them | 0.75× rising to 1.15× over **7 s** of unbroken sight |
| Searching | Reached the last-seen spot and the player isn't there: prowls within 56 px | 0.6× walk speed, for **10 s**, then the hunt ends |

- Losing sight for **0.4 s** turns a chase back into an investigation, and
  resets the chase speed. Breaking line of sight is the player's main
  defence; there's nowhere to hide.
- **Caught** (within 10 px) = **game over**: the job ends and the player
  drives home (see [evidence-and-tools.md](evidence-and-tools.md#home-and-jobs)).
- The EMF reader goes haywire during a hunt (random 1–4 everywhere).
- **Lamps flicker and go out:** a switched-on standing lamp within **80 px**
  (5 tiles) of the hunting ghost blinks its light and glow on and off at
  random (every **0.04–0.18 s**, about half the blinks dark). If the ghost
  stays close for **1.5 s**, the lamp goes out: it switches off, with its
  switch-off sound, and the player has to turn it back on. Going out this
  way isn't the ghost touching it: it leaves **no EMF and no UV residue**
  (only the ghost switching it off itself does). If the ghost
  moves away or the hunt ends first, the lamp goes steady again. Set per
  object: **Flicker In Hunts**, **Flicker Range** and **Flicker Time**
  (`switchable.gd`; on in `standing_lamp.tscn`); the blink timing is
  `FLICKER_STEP` and `FLICKER_DARK_CHANCE` in the same script.

## Holy water

Types that react to holy water **freeze for 3 s** (tinted icy) when a flask
splashes them **while they're visible**, during a hunt or an appearance.
While frozen they don't move or catch anyone. Other types ignore it.

## Sanity

Not a ghost setting, but it drives most of the above.

- Starts at 100 and drains **0.15/s** while inside the house (full to empty
  in about 11 minutes). It stops, but doesn't recover, outside.
- Hitting 0 isn't game over; it just keeps the ghost hunting at its most
  aggressive.
- Set on the player scene (Sanity settings in `scripts/player.gd`).
