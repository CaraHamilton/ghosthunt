# House objects

Furniture, decor and the things the ghost and player can use, plus how
everything is placed on the tile grid. The house is a grid of **16 px
tiles**.

## Kinds of object

| Kind | Script | Examples | Notes |
|---|---|---|---|
| **Furniture** | `prop.gd` | Bed, wardrobe, couch, monstera, standing lamp | Placed by hand. Solid unless `flat` (rugs). Tables are `surface` |
| **Still-life decor** | `decor.gd` | Plate and fork, ashtray with a cigarette | Snaps to a tile; nobody can use it |
| **Switchable** | `switchable.gd` | Sinks, tub, books, candles, jar, rocking chairs | Has a second look the ghost and/or player switches to |
| **Toy** | `doll.gd` | Teddy bear, placed doll | Possessed and walks (see [ghosts.md](ghosts.md#doll-possession)) |
| **Placed tool** | `item_pickup.gd` | Anything from the toolbar | See [evidence-and-tools.md](evidence-and-tools.md) |

**Animated and glowing art** (furniture and decor): set **Animation** to a
tag in the Aseprite sheet to loop those frames, each for its Aseprite
duration (the cigarette loops `smoke`, frames 1–5 at 0.2 s). **Glow Art** is
a copy of the sheet with only the pixels that glow (the cigarette's lit tip,
`art/house_decor/cig_glow.png`): they show at full colour however dark it
is, but light nothing up around them. Switchables have their own **Glow
Art**, shown only while switched on (the standing lamp's bulb,
`art/furniture/oak/standing_lamp_glow.png`).

## Layers (house, yard and trailer)

Each map draws its floor under everything, and its walls and furniture
level with the player, so the player passes in front of and behind them:

- The map's root node has **Z Index −10** and **Y Sort** on, so its
  floor layer (Floor in a house, Ground outside) draws under everything.
- Its **Walls** and **WallDecor** layers, and a **Furniture** node holding
  every piece of furniture and decor, have **Z Index 10** (back to 0, level
  with the player) and **Y Sort** on.

**Night:** the house's darkness is the Darkness node's colour in
`scenes/main.tscn`. Each outdoor area has its own `darkness` (lighter
moonlight in the yard), or uses the house's with **Same Darkness As
House** ticked (on in the trailer). That's the night colour: through the
day it fades up to daylight and back (see "Time of day" in
`docs/evidence-and-tools.md`).

Put new furniture in the map's Furniture node. Snapped decor (candles, a
plate) snaps the same way outdoors as in the house, onto a table's top if
one covers its tile (`DecorSnap.spot_for`, `Outside.decor_spot`). Outdoors
it doesn't need Allow Placing, which is only for tools. The yard
(`scenes/outside/yard.tscn`) holds the trailer building
(`scenes/furniture/rv/trailer.tscn`); the trailer's inside is
`scenes/outside/trailer.tscn` (see `scripts/outside.gd`). The
character's **home plot** is `scenes/outside/home_plot.tscn` (512x336 px,
Allow Placing on), with its own tileset, `home_plot_tileset.tres` (grass:
the four tiles of `art/house_tiles/grass.png`). It has the trailer building
and a `TrailerDoor` (door id `trailer`), placed against the trailer like the
yard's. It's in the home scene, `scenes/home.tscn` (with the trailer's inside),
where the game starts (see
[evidence-and-tools.md](evidence-and-tools.md#home-and-jobs)).

An outdoor area's edges come from the **Size** setting on its root node
(`scripts/outside.gd`), not from the painted ground: after painting more
tiles, set Size to the tiles across and down x 16, or the player stops at
the old edge. Extra ground has to go right of or below the root node's
origin, as Size is measured from there.

**Cobblestone walls** (art in `art/natural_walls/`) are tiles, painted on the
home plot's **Walls** layer from `home_plot_tileset.tres`:

- **Cobblestone wall:** the left column is a wall running left to right,
  2 tiles tall (its top, then its front). The right column is a wall running
  up and down.
- **Cobblestone corner:** the top-left corner, 2x3 tiles. Flip it (X while
  painting) for the top-right one. Its right side joins a left-to-right wall
  and its bottom joins an up-and-down one.
- **What blocks:** only the wall's base. The upper tile of a left-to-right
  wall doesn't, so the player can walk behind it and is hidden by it; the
  corner blocks along its slant. That's the Physics Layer 0 shape on each tile.
- **What's in front:** each tile's **Y Sort Origin** is set to the wall's
  base, so the player is drawn behind or in front correctly. Copy both
  settings when adding similar walls.

**Fences** (`scenes/furniture/fence.tscn`, art
`art/furniture/fences/fence.png`) mark out boundaries outdoors, in the yard
or the home plot. Each piece is one 16 px tile of fence, a solid Prop with
a thin **16x6** footprint, so the player can walk right up to it and stands
in front of or behind it. Drop the pieces in the area's Furniture node anywhere over
the tiles you want: **Center On Tile** is ticked, so when the game starts
each one snaps into the middle of the 16 px tile it's over (the editor
shows where), and pieces on neighbouring tiles join up. (The area's edge
walls already stop the player leaving it; fences are for boundaries inside.)
Center On Tile works outdoors as well as in the house
(`DecorSnap.center_shift`).

**Trees** (`scenes/foliage/tree.tscn`, art `art/foliage/tree.png`, 64x64)
are solid Props with a **16x8** footprint at the trunk's base and Center On
Tile ticked, so they snap to a tile like fences. Only the trunk blocks: the
player walks behind the leaves. Outdoor plants and trees go in
`scenes/foliage/`. Doors pair by
door id, so only one outdoor area with a `trailer` door should be in a scene.

**Ghost homes** (`scenes/ghost_home/`, art in `art/ghost_home/`) are the
little houses that caught ghosts live in, set in the home plot's Furniture
like any Prop: `basic_tree.tscn` (the "Oak Stump", 32x32) and
`fairy_tree.tscn` (the "Fairy Tree", 16x32, footprint **16x8**; not on the
plot yet). Both have Center On Tile ticked. Settings, on the home itself
(`scripts/ghost_home.gd`):
- **Home Name**: the name on the button when choosing a ghost's home.
- **Max Ghosts**: **6**.
- **Room Scene**: the room inside. Both use `basic_tree_room.tscn` for now.
- **Home Id**: the name its ghosts are saved under. Empty = the node's name.

**Going in:** clicking the home (or E next to it), but only from the
**front**, near its little door: that's **Front Width** (8 px) on its `Door`
node. Walking into the gap in the room's bottom wall goes back out.

**The room** (`basic_tree_room.tscn`) has **8x6 tiles** of floor (128x144 px
with its walls). It's an indoor area like the trailer's inside, painted with
`trailer_tileset.tres` for now, with a Furniture node for objects. The
player **can't set items down** in it (Allow Placing off). **Every home on the plot gets its own copy** of its Room Scene
when the home scene starts (`_build_ghost_rooms` in `scripts/game.gd`), so
two oak stumps are two homes with 6 ghosts each. The rooms aren't in
`home.tscn` in the editor: open the room scene to paint or furnish it. (An
area placed in `home.tscn` by hand has to be at a **multiple of 16**, or items
set down in it (with Allow Placing on) land half off its tiles, and at least 400 px from the others,
since each draws darkness that far around itself.)

**Pet ghosts** roam their room in their calm form, like chickens in a barn: up
to **4 tiles** in a straight line at **14 px/s**, then a stop of **1-5 s**
(**Max Walk Tiles**, **Walk Speed**, **Min Pause** and **Max Pause** on
`scenes/ghost_home/pet_ghost.tscn`). They go around furniture
and each other, and keep off the doorway. The player walks through them. Their
art is `art/ghosts/<type>.png`; a type without any (**Phantom**) uses the
poltergeist's.

**Saving:** who lives where is saved as soon as a home is chosen, and is
still there after closing the game (`scripts/pet_ghosts.gd`, in
`user://save/pet_ghosts.json`). (The toolbar, inventory and
glove box are saved too: see [evidence-and-tools.md](evidence-and-tools.md#home-and-jobs).) To start over, tick
**Debug Clean Save** (see Starting with a clean save in
[evidence-and-tools.md](evidence-and-tools.md#home-and-jobs)). If a home is
deleted from the plot or renamed (with no Home Id), its ghosts move into any
home with space. Any that don't fit stay in the save until there's space.

**To add a ghost home:** duplicate `fairy_tree.tscn`, swap its art, set its Home
Name, line its `Door` box up with the picture, and put it in the home plot's
Furniture.

## Switchables

A switchable's **Kind** (set in the Inspector, at the top of
`scripts/interactables/switchable.gd`'s settings) decides what it is and who
can use it. Its art only decides how it looks: the other look is the Aseprite
tag named after the facing plus the kind's ending (e.g. `down_on`,
`right_played`). Without that tag it keeps its normal look either way, which
is fine when its light or Glow Art does the showing (the standing lamp is a
plain PNG with no JSON).

| Kind (tag ending) | Example | Ghost | Player (E / click) | Sanity needed (ghost) |
|---|---|---|---|---|
| On Off (`_on`) | Sinks, tub, standing lamp | Switches it either way | Either way | Any |
| Played (`_played`) | Rocking chairs | Sets it going (plays `play_time` s, default 5) | Same | Any |
| Knocked (`_knocked`) | Book stack, table plant | Knocks it over (one way) | Knocks over and sets right | Below 85% |
| Broken (`_broken`) | Jar, vanity | Breaks it, then **appears** | Can't use it | Below 70% |
| Lit (`_lit`) | Fireplace, candles | Leaves it alone | Lights it with the lighter (F) only; puts it out with E or a click (holding anything), not the lighter | — |

Current objects:

| Object | Kind | Player can use |
|---|---|---|
| Green bath sink, oak kitchen sink, oak tub | On Off | ✓ |
| Standing lamp (starts off; its light, `LampLight`, and its Glow Art show only while on; the ghost only switches it off, and it flickers then goes out near a hunting ghost - see [ghosts.md](ghosts.md#during-a-hunt)) | On Off | ✓ |
| Oak / purple rocking chair | Played | ✓ |
| Book stack, table plant | Knocked | ✓ |
| Empty jar, oak vanity | Broken | — |
| Gray fireplace, candles | Lit | ✓ (lights with the lighter; puts out by hand) |

All use the default **Ghost Interaction Chance 0.2** and **Cooldown 15 s**
(see [ghosts.md](ghosts.md#touching-things-interactions)). The EMF each
leaves is in [evidence-and-tools.md](evidence-and-tools.md#emf-reader).

### Sounds
- **Change sounds:** each kind has a default change sound, e.g.
  `objects/switch_on`.
- **Loop sound:** plays while it's in its other look. Sinks loop
  `objects/running_water` by default; the tub (`scenes/furniture/oak_tub.tscn`)
  has its own, `objects/tub_water.wav` (a gentle 5 s creek loop).
  Rocking chairs loop `objects/rocking_creak` while they rock. Untick
  **Use Default Loop** for something silent while on: the standing lamp
  (`scenes/furniture/standing_lamp.tscn`) has it unticked, so it doesn't
  play running water.
- **Overrides:** set per object under **Sound** in the Inspector. The book
  stack knocks over with `objects/book_stack_knock.wav` (a book dropping on carpet). Sinks and
  the tub play the loop at −6 dB and the clicks at −6 dB.
- Every sound name is listed in [`audio/sfx/README.md`](../audio/sfx/README.md).

## Placement and centering

**Art rule:** draw every object standing on the **bottom of its canvas**,
centred left to right, with no padding underneath. The code positions it
from its **Footprint**, the size of its base in px (width, depth).

| What | How it's centred |
|---|---|
| **Placed tools** (including ghost candles) | Always. The base is centred on the tile. On a table it rests further back on the top instead |
| **Toys** (doll, teddy) | Always, the same as tools, including every tile they walk to |
| **Snapped decor** (decor, switchables with Snap To Tile) | Always. It still takes the whole tile, but the art is drawn so its base is centred. On tables too |
| **Furniture**, unsnapped switchables | Only with **Center On Tile** ticked. Then the footprint and art move to the middle of the tile(s) it covers. Off by default, so hand-placed pieces don't move |

**Tools with floor art for each direction** (the UV light): set
**Footprint** for the up and down frames and **Side Footprint** for left and
right, in the item's `.tres` (`scripts/items/item_data.gd`). The one for the
way it was set down is used to centre it and for its bump box. Side
Footprint (0, 0) means Footprint is used every way. The UV light: Footprint
(8, 12), Side Footprint (12, 8).

How far an item moves: `(16 − footprint depth) ÷ 2` px, rounded. A
16 px-deep footprint doesn't move.

| Footprint depth | Moves back |
|---|---|
| 16 | 0 px |
| 12 | 2 px |
| 10 | 3 px |
| 8 | 4 px |
| 6 | 5 px |

**Objects whose shape changes with state** (books knocked over): set the
footprint to cover the object in **both** states, and draw every frame
relative to that same base, so the object doesn't jump when it changes.

**Snapped decor and tools always take their whole tile:** nothing else can
be placed there, whatever their footprint.

**Draw order on a table:** everything on a table is drawn in front of the
table. Between things on the same table, the one on the nearer row is
drawn in front (a candle at the front of a counter covers a jar behind
it). Set in `House.get_place_spot`.

Code: `DecorSnap` (`scripts/decor_snap.gd`) does the centering maths.
`House.get_place_spot` and `House.push_back_on_surface`
(`scripts/house.gd`) work out tile and table spots.

## Window light

Each window with **window_light** ticked on its tile (TileSet > Paint >
Custom Data) gets a beam of light down onto the floor below it
(`scenes/window_light.tscn`, script `scripts/window_light.gd`).

- **Art:** `art/lights/window_beam.png`, the beam's frames side by side,
  all the same width. Its top lines up with the top of the window.
- **Shimmer:** it loops the frames for ever, **0.3 s** each
  (`frame_time`; `frame_count` is **4**), set on the WindowLight scene. The
  4th frame repeats the 2nd, so the beam goes back and forth.
  Every window shows the same frame at the same time.
- **Colour and brightness:** the scene's Color and Energy.

**Side-wall windows** aren't lit automatically. Place a beam by hand: drag
`scenes/window_light_side.tscn` onto the map's WallDecor node and move it
until its floor shape is where you want it (it shimmers in the editor). Its
art, `art/lights/window_beam_side.png`, has 4 frames side by side (Frame Count
**4** on that scene), looped like the window beam's (0.3 s each, inherited):
a beam with no window at the top, leaning as if from a window on the **right** wall. Set its **Scale** x
to **−1** for a window on the left wall. It inherits `window_light.tscn`, so
it shares its colour, brightness and frame time.
