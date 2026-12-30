# Sound effects

Drop sound files here with these names and they play in the game. You don't
need to change any code. Any name without a file stays silent.

- Use `.wav` for short sounds (`.ogg` and `.mp3` work too).
- For variety, number the takes: `footstep_1.wav`, `footstep_2.wav`, `footstep_3.wav`...
  The game picks one at random each time and nudges its pitch a little.

## Player
| File | When |
|---|---|
| `player/footstep` | Each step: frames 1 and 3 of the walk animation (Player → Sound → Footstep Frames) |

## Tools
| File | When |
|---|---|
| `tools/set_down` | Putting a tool down (right click or Q) |
| `tools/pick_up` | Picking a tool up |
| `tools/holy_water_throw` | Throwing a flask |
| `tools/holy_water_splash` | The flask landing (in the world, at the splash) |

## UI
| File | When |
|---|---|
| `ui/select_slot` | Changing toolbar slot (1-9, mouse wheel), or moving an item in the inventory or glove box window |
| `ui/blocked` | Trying to place somewhere you can't (the red flash), or moving an item where it can't go in the inventory or glove box window (or taking one out with everything full) |

## House objects (defaults for every switchable)
Each object scene can override these in the Inspector, under **Sound**:
Change Sound, Change Back Sound, and Loop Sound (loops while it's on, lit or rocking).

| File | When |
|---|---|
| `objects/switch_on` / `objects/switch_off` | `_on` things: sinks, tubs |
| `objects/knock_over` / `objects/set_right` | `_knocked` things: the table plant |
| `objects/book_stack_knock.wav` | The book stack being knocked over - set as Change Sound on `book_stack.tscn`, not found by name |
| `objects/break` | `_broken` things: jars, the vanity |
| `objects/running_water` | Loops while a sink is on (`_on` things) |
| `objects/tub_water.wav` | Loops while the tub is on - set as Loop Sound on `oak_tub.tscn`, not found by name (Loop Mode is Forward in its Import tab) |
| `objects/start_playing` | `_played` things: the rocking chair |
| `objects/rocking_creak` | Loops while a rocking chair rocks (`_played` things) - the loop player starts it over when it ends, so no Loop Mode needed |
| `objects/light_fire` / `objects/put_out_fire` | `_lit` things: fireplaces, candles (lighting also plays for the ghost jar's candle in the ritual, and an incense jar) |

## Ghost
| File | When |
|---|---|
| `ghost/appear` | The ghost appears (after breaking something, and over the jar in the ritual) |
| `ghost/ghost_cry` | The ghost cries: as it switches to its chase animation during an appearance, the first time it chases you in each hunt, and as it turns into its chase form when the ritual fails (in the world, at the ghost) |
| `ghost/hunt_start` | A hunt starts (heard everywhere) |

## Ritual
| File | When |
|---|---|
| `ritual/start` | Starting the ritual: Yes to "Light the X Candle?" |
| `ritual/success` | The right candle: the ghost turns into its calmed form (in the world, at the ghost) |
| `ritual/capture` | The calmed ghost is sealed in the ghost jar: the lid goes on (in the world, at the jar) |
| `ritual/fail` | The wrong candle: the ghost turns on you (in the world, at the ghost) |
| `ritual/fizzle` | The ritual sputters out (not in the ghost's favourite room, or outside - e.g. the trailer) |

## Where the sounds came from
Keep track of downloaded sounds here, for their licences.

| File | Source |
|---|---|
| `objects/break` | Mechanical Wave – Glass, `GLASBrk_Glass Break Hit_04_MWSFX_GL.wav` (Sonniss GDC 2024 Game Audio Bundle, part 2; see its licence PDF). Lead-in trimmed (starts 0.09 s in), 48 kHz 16-bit, levelled |
| `objects/tub_water` | Bolt – Immersive Creek, `WATRFlow_Babbling Brook, Snow Melt, Calm, Constant, Bubbling_BOLT_Immersive Creek_RODE NTSF1 XY.wav` (Sonniss GDC 2024 bundle). 0:03–0:08, crossfaded into a seamless loop, 48 kHz 16-bit, levelled |
| `objects/knock_over` | Eiravaein Works – Flask, `OBJCont_Flask,gourd,oblong,medium,plasticsiliconecork,liquid,replace,alt6_EWKR.wav` (Sonniss GDC 2024 bundle). Trimmed to 0.13–0.70 s (the silence before and after cut, short fade out), 48 kHz 16-bit, levelled |
| `objects/book_stack_knock` | Freesound #641759, "Book drop carpet.wav" by eZZin (CC0, no credit needed): https://freesound.org/people/ezzin/sounds/641759/. The fourth drop only, 7.905–8.35 s, mono 16-bit 44.1 kHz, levelled to -2 dB peak, short fade out |
| `objects/rocking_creak` | Freesound #119097, "Rocking chair; creaky_1-2.aif" by domrodrig (CC0, no credit needed): https://freesound.org/people/domrodrig/sounds/119097/. Stereo 24-bit AIFF mixed to mono 16-bit 48 kHz, quiet hiss between creaks gated down, levelled to -3 dB peak, 5 ms fades at the ends |
| `objects/light_fire` | Freesound #417766, "Light and Heavy Woosh" by JonasTisell (CC0, no credit needed): https://freesound.org/people/jonastisell/sounds/417766/. The second (heavy) woosh only, 1.745–2.09 s, mixed to mono 16-bit 48 kHz, levelled to -6 dB peak, short fades |
