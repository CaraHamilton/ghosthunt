# Evidence and tools

How the player works out which ghost it is, and what each tool does. For
which ghost type shows which evidence, see the table in
[ghosts.md](ghosts.md#ghost-types).

## Home and jobs

The game starts at **home**: inside the player's trailer, parked on her
**home plot** (`scenes/home.tscn`, the project's main scene). Home is
**safe**: no ghost, no sanity bar (**Is Home** on the Game node). It follows
the time of day like everywhere else (see [Time of day](#time-of-day)). The
craft table works, and items can be set down in the trailer and on the plot.

- **Driver seat:** click the top car seat in the trailer (or press E next
  to it). At home it opens the **Jobs** list; on a job it asks **"Abandon
  job?"** (see Abandoning a job). It's `scripts/driver_seat.gd` on
  `CarSeat` in `scenes/outside/trailer.tscn`.
- **Jobs:** one button per job, which only works from **dusk** (frame 12,
  frame 13 on the dial, until sunrise). Earlier in the day the buttons are
  greyed out and it says "Ghosts only come out at night. Come back at
  dusk." For now there's one, **Tutorial House** (`scenes/main.tscn`).
  The list is `JOBS` in `scripts/ui/job_menu.gd`: each job's name and scene.
- **Driving there:** picking a job fades to a **loading screen** ("Driving
  to Tutorial House...") for at least **2 s** (`MIN_SHOW_TIME` in
  `scripts/ui/loading_screen.gd`; fades take **0.4 s**, `FADE_TIME`), then
  the hunt starts in the trailer in the yard.
- **The toolbar and inventory come along**, both ways, and the game **never rearranges
  them**: every item stays in the slot she has it in when she drives off (a jar
  keeps its ghost type). Items are remade fresh. The journal starts a clean
  page.
- **Set-down items stay** on the **home plot** and in the **trailer**: same
  tile, facing the same way, after a job and after closing the game. The
  trailer is the same one at home and on every job, so what's in it rides
  along both ways. So a tool left on the plot isn't on the job unless she
  picks it up first. Incense is unlit again each time. If an item's tile is
  no longer free (new furniture, say), it goes in her first empty slot (toolbar
  first, then inventory), or the glove box if both are full. If something sits right where she starts, she
  starts on the nearest free tile. The areas are listed in `KEEPS_ITEMS` in
  `scripts/game.gd`; anywhere else (a house), her things are collected at the
  end of the job.
- **The toolbar, inventory, glove box and set-down items are saved** (`scripts/saved_items.gd`, in
  `user://save/items.json`), and are still there after closing the game. At
  home they're saved at every change; on a job, only when it ends, so closing
  the game mid-job goes back to what she set off with. Only a new game starts
  with the starting toolbar: after that, whatever was used up on a job (a
  burnt candle) stays used up, except holy water (next).
- **Holy water refills in the glove box:** every time she comes home from a
  job, however it ended, the glove box is topped up to one full stack of
  **10 flasks**: none becomes 10, 5 becomes 10, and 10 stays 10. What she
  carries isn't looked at or changed, even if it has room or already has holy water.
  This happens at no other time. A new game starts with 10 in the toolbar and
  none in the glove box. `REFILLED_ITEMS` in `scripts/game.gd` lists what
  refills (`_refill_glove_box`); the 10 is **Max Stack** on
  `items/holy_water.tres`.
- **After a job:** there's no end screen. Once a caught ghost has
  a home (see below), it catches the player (a failed ritual included), or the **sun comes
  up** (frame 0), the game waits **2 s** (`END_WAIT` in `scripts/game.gd`),
  then drives home by itself to the trailer on the home plot. (After
  choosing a home there's no 2 s wait. A sunrise during the ritual doesn't
  end the job: the ritual plays out first.)
- **Keeping the ghost:** when the right candle has turned the ghost into its
  calm form, the camera stays zoomed in on it and a window asks "Do you want
  to keep this <type>?" **No** lets it go and drives home straight away (no
  2 s wait). **Yes** seals it in the jar, then asks where it should live. Esc
  doesn't skip it, and the clock stops meanwhile. It's asked **1.9 s** into
  the `success` animation (the `ask_to_keep` key in
  `scenes/ritual_cutscene.tscn`), even if every home is full. The window sits
  above the ghost, or below it when the ghost is near the top of the screen
  (**180 px** from the middle, `ASK_SHIFT` in `scripts/ui/confirm_menu.gd`).
- **Choosing the ghost's home:** once the player keeps the ghost, the screen fades
  to a view of the home plot, centred on a ghost home, asking "Where should the
  <type> live?" The button at the bottom has the home's name (**Home
  Name**, e.g. "Oak Stump"), and pressing it moves the ghost in. With more
  than one home to choose from, an arrow next to it goes to the next one.
  Homes that are full (**6** ghosts, **Max Ghosts**) aren't offered. Esc
  doesn't skip it, and the clock stops meanwhile
  (`scripts/ui/home_picker.gd`). The plot is lit by `HOME_VIEW_LIGHT` in
  `scripts/game.gd`, so it's easy to see at night. If every home is full it says
  "There is no home for this <type>" for **3 s** (`NO_HOME_WAIT`, same script), the job
  ends and **the ghost is lost**. See Ghost homes in
  [house-objects.md](house-objects.md) for what they do there.
- **Starting with a clean save (testing):** tick **Debug Clean Save** (off;
  Debug group on the Game node, the top node of `scenes/home.tscn`) to delete
  everything saved each time the game is run. It happens once, at the start,
  so what's saved while playing lasts until the next run. Only the scene the
  game starts in counts, and an exported release build ignores it. It clears
  the whole save folder, `user://save` (Project > Open User Data Folder), so
  **anything new that's saved must go there**, through `SaveFiles.path()`
  (`scripts/save_files.gd`).
- **Abandoning a job:** on a job, the driver seat asks "Abandon job?". Yes
  drives home straight away (no 2 s wait). It can't be asked once the
  ritual's candle is lit. Driving back to the job later means a **new
  ghost**: a fresh random type and favourite room, like every job.
- **Collecting your things:** however a job ends, every item she set down
  in the house (on the floor or a table) goes into her empty slots, from
  the front of the toolbar and then the inventory, in no special order ("Collecting your things and
  driving home..."). What she's carrying stays where it is. If all 27 slots are
  full, the rest goes in the glove box. Lit or burnt jars aren't items any
  more, so they stay. This is `_pack_items` in `scripts/game.gd`.
- **Glove box:** the small door on the trailer's dashboard, below the
  steering wheel (`scripts/glove_box.gd` on
  `scenes/furniture/rv/dashboard.tscn`). It holds whatever didn't fit in the
  toolbar or inventory at the end of a job, plus the holy water refill, and it's the same glove
  box at home and on a job. Click the door (**Door Area**, plus **2 px**
  around it, **Click Margin**), or press E next to it, to open a window laid
  out like a Minecraft chest: the glove box's slots, then the inventory's 18,
  then the toolbar's 9. Items move as in the inventory (see
  [Inventory](#inventory)), between her own slots too, except that **items
  only come out** of the glove box. While anything is on the pointer the glove
  box's slots are greyed out and do nothing. Something picked up from it can
  go on any empty slot or a matching stack, but can't be swapped with another
  item. It can't be picked up unless all of it fits ("Your inventory is
  full"). Shift + click sends it to the first free slot, toolbar first;
  1–9 sends it to that toolbar slot if it's empty. Closing the window with it
  on the pointer puts it in the first free slot. I or Esc (B on a controller)
  closes the window. It has **27 slots**
  (`GLOVE_BOX_SLOTS` in `scripts/game.gd`) and grows a row of 9 when it's
  full, so nothing is lost; past 5 rows the window scrolls
  (`scripts/ui/glove_box_menu.gd`). It's saved with the toolbar.

### Time of day

The dial in the top-right corner shows the time. Its pointer steps
clockwise through **24 frames** (one per hour), each lasting **30 s** of
real time (`SECONDS_PER_FRAME` in `scripts/day_clock.gd`), so a whole day is
**12 minutes**. Frame 0 is the pointer straight up.

| Frames | Time | Light |
|---|---|---|
| 0 | Sunrise | Ends a job (the ghost fades away and she drives home); the light carries on from 40% to full daylight over this frame |
| 1-11 | Day (gold on the dial) | Full daylight |
| 12-13 | Dusk (brown) | Fades from daylight to night over the 2 frames; jobs can be started |
| 14-22 | Night (blue) | Fully dark; jobs can be started |
| 23 | Dawn | The light comes up from dark to **40%**; jobs can still be started |

With the defaults that's **6 minutes** from dusk to sunrise (frames 12-23)
to finish a job. These are set at the top of
`scripts/day_clock.gd`, once for every scene: `DUSK_FRAME` (12, also when
jobs open), `NIGHT_FRAME` (14), `DAWN_FRAME` (23), `DAWN_LIGHT` (0.4, how
light it is at sunrise, so the lightest a job gets) and `DAY_FRAME` (1, when
full daylight is back). A new game starts on **Clock Start Frame** (0, so it
opens at sunrise; on the Game node, in the scene the game starts in). The time carries on across home, the drive and jobs,
and stops while a job is ending.

- **Outdoors**, full daylight is `DAY_LIGHT` (white, no darkening); at
  night each outdoor area uses its own **Darkness** (see
  `docs/house-objects.md`).
- **Indoors** (the house, and outdoor areas with **Same Darkness As House**
  ticked, like the trailer), daylight is dimmer: `INDOOR_DAY_LIGHT`
  (0.72, 0.7, 0.68). At night it's the Darkness node's colour.

The clock is `scripts/day_clock.gd`; `_update_daylight` in
`scripts/game.gd` fades the Darkness colour. The dial is
`scripts/ui/time_dial.gd`, drawing `art/overlay/time_dial_full.png`
(exported at 3x, shown 1:1). The colours above are in
`scripts/day_clock.gd` too.

## The goal

1. Find the ghost's **favourite room** (the coldest room).
2. Collect evidence and mark it in the **journal** (I) until one ghost type is
   left.
3. Take that ghost's **candle** from the craft table in the trailer. (at
   home before setting off, or on the job) It
   comes in a **ghost jar**.
4. **Put the jar down** on a floor tile in the favourite room (not on a
   table, not outside), then **light its candle with the lighter**. A
   pop-up asks "Light the <type> Candle?" (the player can't move while
   it's open). No
   leaves it unlit. Yes starts the ritual, and from then on the player
   can't move:
   - The moment you say Yes, the ghost **stops where it is** and, if it's
     showing (in a hunt, say), **fades out over 1 s**
     (`RITUAL_GHOST_FADE_OUT` in `scripts/game.gd`). **Lighting the candle
     ends a hunt** (in the favourite room; see Wrong room below).
   - After **0.5 s** (`RITUAL_LIGHT_DELAY` in `scripts/game.gd`), she lights
     it (her lighting motion - see [Lighter](#lighter)) and **stays where
     she is**.
   - The camera **slowly zooms in** very slightly, just enough to show
     it's a cutscene: from normal to 1.1× over 5 s, right up until the
     ghost transforms. At the same pace it glides in a straight line to
     centre on the jar, arriving as the zoom ends (`camera_zoom` and
     `camera_focus` keys in the `build` animation of
     `scenes/ritual_cutscene.tscn`; the centre point is `focus_height`,
     16 px above the jar's base). It never shows past the edges of the
     house: with the jar near a wall, it centres as close as it can.
   - 1 s into the zoom the ghost **fades in** (over 2 s, `ghost_fade_time`, so it's fully
     visible at 3 s) in its floating animation, **facing the camera**,
     **12 px** above the jar (`ghost_height`). Its shadow stays on the floor under the jar.
   - At 4 s the ghost **stops bobbing** (its floating animation pauses
     where it is: `still_ghost`) while the camera keeps closing in. It
     holds still for **1 s**, then at 5 s the zoom stops, `build` ends and
     it transforms.
   - **Right candle** (`success`): the ghost flares white and turns into
     its calm form (1.5 s). 1.9 s in, everything holds there while the player
     is asked whether to **keep it** (`ask_to_keep`); No drives home. After
     Yes, at 2 s, it's **sucked into the jar** (it shrinks
     into it and fades, over 0.6 s), the lid goes on, and the jar shows
     the ghost sealed inside. Then you win, and choose which
     ghost home it lives in (see [Home and jobs](#home-and-jobs)).
   - **Wrong candle** (`fail`): the ghost flares white and turns into its
     **chase animation** (0.8 s, `enrage_ghost`), the camera shakes, and
     the candle burns out (the jar is left open and empty). 1.6 s in it's
     **game over** (`catch_player`). The ghost doesn't move.
   - **Wrong room** (`fizzle`): shorter. The camera zooms in at the same
     pace, so it looks the same at first, but only for 3 s (reaching 1.06×,
     60% of the way to the jar). The ghost isn't taken. At 3 s the candle
     burns out and nothing comes (no message says why), the camera eases
     back over 1 s, and then the player can move again. The jar is used up.
   - In the wrong room the ghost isn't taken: a hunt already going
     carries on, and it can catch you while you can't move.

Being **caught during a hunt** is the other way to lose. Running out of
sanity isn't. Winning or losing, the player then drives home (see
[Home and jobs](#home-and-jobs)).

## The 6 kinds of evidence

| Evidence | How to find it | Tool |
|---|---|---|
| **Freezing** | The favourite room drops **below 0 °C** | Thermometer |
| **EMF 5** | The EMF reader hits **5** near something the ghost did | EMF reader |
| **Doll possession** | The doll stands up and walks | Doll |
| **UV residue** | Green handprints glow under UV light on things the ghost touched | UV light |
| **Smoke figure** | A ghostly figure shows up in incense smoke while the ghost passes through it | Incense, lit |
| **Holy water** | A visible ghost **freezes** (icy tint) when splashed | Holy water |

Defined in `scripts/evidence.gd`. Each ghost type's script turns its 3 on
(see `scripts/ghost_types/`).

## Starting toolbar

Lighter, thermometer, EMF reader, doll, UV light, incense, holy water
(10 flasks). Set in `STARTING_ITEMS` in `scripts/game.gd`; each
item's settings are in `items/*.tres`. It's what a new game
starts with: with a saved toolbar, changes to this list don't show until the
save is cleared (**Debug Clean Save**). A job starts with whatever she brought from home (see
[Home and jobs](#home-and-jobs)).

**Always on in hand:** the thermometer, EMF reader and UV light work as soon
as they're the selected item, with no button to hold.

One item per tile. Lighter, thermometer, EMF reader and UV light can also
go on tables.

**Where items can go down:**

| Area | Tools and ghost jars | Holy water |
|---|---|---|
| Houses | Yes | No |
| Trailer | Yes | No |
| Home plot | Yes | No |
| Yard | No | No |
| Ghost homes' rooms | No | No |

Never on a wall, under furniture, under a door or where the player comes out
of one. House floor always allows it. Any other area needs **Allow Placing**
ticked (off; `scripts/outside.gd`; on in `scenes/outside/trailer.tscn` and
`scenes/outside/home_plot.tscn`). A jar's candle only lights in a
house (`can_light` in `scripts/interactables/ghost_jar.gd`). Holy water is only
thrown (**Can Place** off on `items/holy_water.tres`).

**How set-down items are lit:** like the player, by the **brightest
light** at the middle of the item's picture, not every light added
together (two candles light it no more than one). World lights don't light
the art directly; it's tinted to match instead. This covers every item set
down: floor pickups, the doll, the incense jar (not its smoke) and ghost jars.
Code: `scripts/items/brightest_light_tint.gd`, added in `ItemPickup.drop`;
it measures with `PlayerLight.brightest_at`.

**Floor art with directions:** if an item's floor art is an Aseprite sheet
with `down`, `right`, `up` and `left` tags (PNG plus JSON, like furniture),
the item shows the frame for the way the player was facing when she set it
down. A missing direction falls back like furniture (`left` for `right`).
Code: `ItemPickup.floor_frame_region`. The UV light uses this.

## Controls

| Action | Keyboard and mouse | Controller |
|---|---|---|
| Walk | WASD / arrows (Shift runs) | Left stick / D-pad |
| Use the selected item | F / left click | X / right trigger |
| Use a house object, pick up a tool | E / Space | A |
| Put the selected item down | Q (hold to see the tile, let go to place), or right click | Y (hold, let go to place) |
| Change toolbar slot | 1–9 / mouse wheel | LB / RB |
| Aim holy water | Mouse | Right stick |
| Open or close the inventory and journal | I | B |
| Close a window | Esc | B |

The game switches between the two automatically: it hides the mouse
pointer on a controller, and hints show the right buttons. Controller
buttons are in **Project Settings → Input Map**; see `scripts/controls.gd`.

**Doors:** going *into* a building, the player uses the door: the
trailer's door (to leave the trailer) and the yard's door into the house
have to be left-clicked, or E / Space (A on a controller) pressed while
standing next to it, within the same 8 px reach as house objects
(`Player.USE_REACH`). That's **Click To Open** on the door
(`scripts/door.gd`; ticked on `TrailerDoor` in
`scenes/outside/trailer.tscn` and `FrontDoor` in
`scenes/outside/yard.tscn`). With it ticked, the door's **Size** box is the
part you click, so it should cover the door's picture (in the yard it
covers the door and its steps). The home plot's tree home is click to open
too, only from the front (see Ghost homes in
[house-objects.md](house-objects.md)).

Leaving the house is a walk-on trigger: walking into the front doorway
takes the player to the yard (`HouseFrontDoor` in `scenes/main.tscn`).
The yard's and home plot's door into the trailer's back (`TrailerDoor`,
door id `trailer`) is walk-on for now. During a hunt the house's front door
is locked: an invisible wall stops the player at the doorway.

**The trailer's passenger door** (door id `trailer_side`) is a second way
in and out, on the trailer's right-hand side (the cab door you see from
outside). Outside, it's click to open: `TrailerSideDoor` in
`scenes/outside/yard.tscn` and `scenes/outside/home_plot.tscn`, its box
over the cab door in the trailer's picture, 26 px right of and 16 px above
the trailer node; the player comes out 12 px below the trailer. Inside,
leaving is walk-on: walk down into the gap in the bottom wall (like the
house's front doorway) - `SideDoor` in `scenes/outside/trailer.tscn`, a
16x4 strip at the bottom of the gap; she arrives just inside it. If you
move the trailer in an area, move its two doors with it.

## Tools

### Lighter
The player's only light.
- On whenever it's the selected toolbar item, or lying on the floor. Carried
  but not selected, it's off, and the player is in the dark.
- Set down, its flame flickers: `art/overworld/lighter.png` holds 2
  frames side by side (16×16), looped every **0.225 s**, the pace of lit
  candles (their Aseprite frames are 0.2 s and 0.25 s). Set by **Floor
  Frames** (2) and **Floor Frame Time** (0.225) in `items/lighter.tres`
  (0.2 by default);
  any item can use these for animated floor art.
- F next to an unlit fireplace or candles plays her **lighting motion**
  and they catch on its **second frame**. She can't move until it ends
  (2 frames × **0.22 s**). The lighter never puts a fire out:
  F ignores lit ones (with nothing else in reach it plays the motion,
  lighting nothing). She puts a lit fire out by hand, like using anything
  else in the house: E or a click on it, holding any item (the fireplace
  counts even though its Player Can Use is off; see
  `Player._is_house_object`).
  - Settings: `light_frame_time` (0.22) and `light_catch_frame` (1,
    counting from 0) under **Lighter** on the Player.
  - Art: `art/player_light.png`, a row each for `light_down`, `light_up`,
    `light_side` (16×32 frames, side faces left). The lighter is drawn
    in her hand there; the held-lighter overlay hides while it plays.
- F next to an unlit incense jar on the floor lights it the same way (see
  [Incense](#incense)).
- F next to a ghost jar on the floor asks "Light the <type> Candle?"; Yes
  starts the ritual, which plays the same lighting motion (see
  [The goal](#the-goal)).
- Light settings: `scenes/lighter_light.tscn`.

### Thermometer
Reads the temperature of the room it's in, as a scale with no number,
shown whenever it's in hand.
- It keeps measuring in your pocket or on the floor, so you can leave one in
  a room and come back.
- It's slow to settle, like a real one: 20 °C → 5 °C takes about 20 s.
  (`response_rate` 0.15, at most 0.8 °C/s.)

**Room temperatures** (`scripts/room_temperatures.gd`):

| Room | Heads towards |
|---|---|
| Normal room | 20 °C (±0.8 per room) |
| Any room the ghost is passing through | 10 °C |
| Favourite room, ghost inside (non-freezing types) | 1 °C |
| Favourite room, ghost inside (**freezing** types) | −3 to −6 °C, rolled each visit |
| Favourite room, ghost away | Never warms above 12 °C |

Rooms cool at 3% of the gap per second and warm back at 1%. The favourite
room starts 60% of the way cold, since the ghost was there before you
arrived.

### EMF reader
Reads 0–5 within **32 px** of where the ghost did something. The EMF comes
from what the ghost did, never from the ghost itself, and fades after
**60 s** (`EMF_DURATION` in `scripts/game.gd`).

| What the ghost did | Level | Chance it's a **5** instead (EMF 5 types only) |
|---|---|---|
| Switched something on/off (sink) | 1–2 | 10% |
| Knocked something over (books) | 2–3 | 30% |
| Broke something / appeared (jar) | 4 | 50% |
| Possessed the doll | none | — |

During a hunt it goes haywire: random 1–4 everywhere, never 5.

### UV light
Shines a purple beam about 4 tiles ahead whenever it's in hand. **UV residue** glows
green where the beam falls.
- **Set down, it stays on**, pointing the way the player was facing when
  she set it down (rounded to down, right, up or left). The floor art shows
  that direction's frame (`art/overworld/uv_light_overworld.png`, tagged
  `down`, `right`, `up`, `left` in Aseprite) and the beam starts at that
  frame's lens (its brightest pixels; with none, the middle of that edge). It
  shows residue there just like in hand, so it can watch a spot. Picking
  it up puts the beam back in her hand. Code: `UVLight.on_dropped`
  (`scripts/tools/uv_light.gd`).
- Residue-leaving types leave it on **50%** of the things they touch.
- It fades after **90–120 s**. A fresh touch restarts that.
- Never on the doll.
- Where it shows on each object: that object's **UV Residue** settings
  (position and picture) in the Inspector.

### Incense
A jar of incense. Put it down, then light it with the lighter: F (or left
click) within 8 px of its tile, with the same lighting motion as a
fireplace. It's always unlit when it's set down.
- **Lit**, the jar glows and smoke fills the 4 tiles beside it (left, right,
  up, down), with a wisp over the jar's own tile. Walls and solid furniture
  block a side. It works in the trailer too: smoke fills any tile items
  could be set down on (`House.is_tile_open`), so not under the trailer's
  door, craft table or walls.
- **It can't be put out.** Pick it up (E or right click, lit or not) and it's
  unlit the next time it's set down.
- Smoke-figure types show as a figure that fades in while their feet are in
  the smoke on one of those 4 tiles (not the jar's own tile).
- Only while the ghost is wandering. Not while it's hunting, heading home
  after a hunt, possessing the doll or appearing.
- It burns silently; only the lighting makes a sound (`objects/light_fire`).
- **Settings:** `scenes/incense.tscn` (script `scripts/tools/incense.gd`):
  `smoke_frame_time` (0.1 s), `smoke_opacity` (1 = as drawn),
  `figure_fade_time` (0.4 s).
- **Art:** `art/overworld/incense_jar.png` (tags `lit`, `unlit`) and
  `art/overworld/incense_smoke.png` (tags `up`, `left`, `down`, `right`,
  `middle`; each tag's frames loop), 16×16 frames, each with its JSON.
  Frames are found by the tag in their **name**, so export with the tag in
  the item filename (`{title} #{tag} {tagframe}`), as they are now.

### Doll
No use in hand; put it down. Possessing types may possess it (see
[ghosts.md](ghosts.md#doll-possession)). It remembers when the ghost last
touched it, even if you pick it up.

### Holy water
A stack of **10** flasks. It can't be put down, only thrown (`can_place`
is off in `items/holy_water.tres`). F throws one at the mouse pointer (on a
controller, X or the right trigger throws where the right stick aims), up
to **8 tiles** (128 px) away. It splashes a 32×32 px area. A box shows where it
will land and turns red where it can't (a wall, furniture, behind a wall,
off the floor). It can land on the house floor, in the trailer or on the home plot (the
same ground items can be set down on: `House.can_hold_items`).

If the splash hits the ghost **while it's visible**, holy-water types freeze
for 3 s. Invisible ghosts aren't affected.

Art: `art/overworld/holy_water_overworld.png` with its Aseprite JSON. The
`stand` frame (a flask set down on the floor) isn't shown any more, since
holy water can't be put down. The `thrown` frames loop
(0.08 s each, `flask_frame_time` in `scripts/tools/holy_water_flask.gd`)
while a flask flies.

### Inventory
The player has **27 slots** in all (`INVENTORY_SIZE` in `scripts/player.gd`):
the **9** of the toolbar (`TOOLBAR_SLOTS`) and **18** more. **I** (B on a
controller) opens the inventory window at any time, at home too (the
`open_journal` action in Project Settings → Input Map). It has five icon
tabs, **Inventory**, **Journal**, **Ghosts**, **Relationships** and **Jobs**,
and always opens on Inventory. The last three are empty pages for now. The inventory
page shows the 18 slots with the toolbar's 9 under them. (The toolbar at the
bottom of the screen hides meanwhile.) Only toolbar items can be used.

Items move like in Minecraft:

| | Mouse and keyboard | Controller |
|---|---|---|
| Pick up a stack, put it down, add it to a matching one, or swap | Left click | A |
| Pick up half a stack, or put one down | Right click | X |
| Jump between inventory and toolbar | Shift + left click | Y |
| Swap with a toolbar slot | 1–9 over a slot | – |
| Change tab | Click it | LB / RB (goes round at the ends) |

On a controller the left stick or D-pad moves between slots. **Holding** it
keeps going: after **0.35 s** (`HOLD_DELAY`) it moves on every **0.1 s**
(`HOLD_STEP`, both in `scripts/ui/slot_window.gd`) and stops at the edge. The
journal's rows and the glove box do the same.

An item still on the pointer when the window closes (or the tab changes) goes
back where it was picked up. Nothing can be dropped on the floor from here.
**New items** (picked up, crafted, from the glove box, collected after a job)
go in the toolbar first, then the inventory. The window is
`scripts/ui/inventory_menu.gd`; the slots and how items move, shared with the
glove box, are in `scripts/ui/slot_window.gd`.

**Tab art** (`art/menu/`): `tabs.png` holds the tab itself, 22×20, in frames
tagged `open` and `closed` (PNG plus JSON). Each icon is its own 16×16 PNG
(`inventory`, `journal`, `ghosts`, `relationships`, `jobs`); their JSONs aren't
read. All exported at 1× and drawn at 3×. Which icon goes with which page, and
their order, is `PAGE_ICONS` in `scripts/ui/inventory_menu.gd`.

**Colours:** the inventory, the empty pages and the glove box match the journal
page: light yellow in a three-line purple border. They're read from
`toolbar.png` when the game starts (`scripts/ui/slot_window.gd`), so
recolouring the toolbar recolours them too. Keep `journal_page.png` and
`tabs.png` the same colours. Ruled-out text in the journal is `GRAYED_INK`
(`8c8a70`) in `scripts/ui/journal_panel.gd`; change it if the page colour
changes a lot.

**Toolbar art:** `toolbar.aseprite` (204×28) and `toolbar_select.aseprite`
(24×24), in `art/toolbar_icons/`, are exported to `art/overlay/`. Any export
size works; the game always draws them at 3×.

### Journal
The journal isn't an item: it's the second tab of the inventory window (**I**,
B on a controller; see above). The player can't move while it's open, but the game
keeps running. Mark each kind of evidence **found** (✓) or **ruled
out** (✗). It lists the ghost types that still fit. I or Esc (B on a
controller) closes the window; there's no Close button. The marks last for the whole
job; each job starts a clean page (`scripts/journal.gd`, shown by
`scripts/ui/journal_panel.gd`).

### Candles (ghost jars)
Taken from the **craft table** in the trailer, one candle per ghost type,
and it never runs out. Esc (B on a controller) closes the craft table's
window; there's no Close button. Each comes in a **ghost jar**: put the jar down on a
floor tile in the house, then light its candle with the lighter to start
the ritual (see [The goal](#the-goal)).
- Until it's lit, E or right click picks it back up.
- While the candle burns, it gives off the same warm light as the house's
  candles (the **FlameLight** node on `scenes/ghost_jar.tscn`; copied from
  `scenes/house_decor/candles.tscn`). It's a world light, so it also lights
  the player and set-down items nearby. It goes out when the candle burns
  out or the ghost is sealed in.
- Burnt out (wrong candle or wrong room), the jar stays open and empty for
  **3 s** (`burned_linger`), then fades over **1 s** and frees its tile.
- **A caught ghost** doesn't go in the toolbar: if the player keeps it, they choose a home for
  it on the home plot (see [Home and jobs](#home-and-jobs)). Its jar is used
  up.
- It goes down on the ground wherever other items can (see "Where items can go
  down"), but not on tables. **Its candle only lights inside a house**: in the
  trailer or on the home plot the lighter ignores it.
- **Art:** `art/overworld/ghost_jar.png`, rows of 16×16 frames. Which row
  is which: unlit 0, lit 1 (the flame, 3 frames) and burned 2 are under
  **Sheet rows** on `scenes/ghost_jar.tscn`; each caught ghost's row is in
  `CAPTURED_ROWS` in `scripts/interactables/ghost_jar.gd` (rows 4-15, in the
  order of the Aseprite file's tags). **Heretic** and **Phantom** have no
  row yet, so they show the closed, empty jar (row 3, `CLOSED_ROW`). To add
  one, draw its row, then add a line to `CAPTURED_ROWS`.
- Toolbar icon: the unlit frame of the same sheet (`items/ghost_jar.tres`).
