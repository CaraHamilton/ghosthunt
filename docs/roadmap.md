# Roadmap

The broad order to build the full game in. Unlike the other pages here, this
is a plan rather than a description of how the game plays now.

## The full game

You start with character customisation. Your character is new in town,
having taken a job as a candlemaker, and soon finds out they were hired to
hunt and capture ghosts too. Most of the game is hunting ghosts and
collecting every type. Captured ghosts are kept like farm animals: they
produce byproducts you collect and use in candlemaking. The town's NPCs each
have their own storyline, completed over time at your own pace. There's no
real end: you slowly unlock more of the town, and there are extra projects,
like restoring the saloon with candles you can only make once you've
collected certain ingredients.

## The rule behind the order

**Build each system before the systems that feed on it.** Candlemaking needs
ghost byproducts, byproducts need ghosts that stay captured, and that needs a
game that remembers things between days. So the town-and-NPC parts come
last, even though they're what make it feel like a cosy life sim.

## Phase 0: Finish the hunt (current)

Hunting is most of the game, so it has to be fun on its own first.

- Polish one full hunt: evidence, hunts, the ritual, winning and losing.
- Make 2–3 houses play differently (`tutorial_map`, `house_2`, plus one more).
- Make sure all 14 ghost types can be told apart and feel distinct.
- **Done when:** you'd happily play 10 hunts in a row.

## Phase 1: The day loop

Turn a single hunt into a repeatable day:

- Wake in the trailer, pick a job, travel to the house, hunt, come home,
  sleep.
- Add a clock and day counter, and decide what happens if you run out of
  time.
- Winning sends you home with a captured ghost instead of showing a win
  screen. Losing costs you something (money, a lost tool) instead of ending
  the game.
- Add money, a job board with rewards, and a basic shop to buy tools.
- **Done when:** day 3 differs from day 1 because of what you did on days 1
  and 2.

## Phase 2: Saving and the ghost collection

**This is when to add saving: the moment anything has to carry over from one
day to the next.** Captured ghosts are the first such thing. If you wait
longer, every system built in the meantime has to be retrofitted, which is
painful.

- Add a ghost-collection book that shows which types you've caught.
- Add a **SaveManager autoload**. Each system turns its state into a plain
  dictionary (`to_dict` / `from_dict`), and the whole save goes to
  `user://save` as JSON, through `SaveFiles.path()` (`scripts/save_files.gd`),
  so the **Debug Clean Save** setting clears it.
- **Put a version number in the save file from day one,** so later updates
  can upgrade old saves.
- Give everything a **stable ID** (ghost types, items, NPCs) and save that
  ID, not node paths or scene references. The `items/*.tres` setup suits
  this: add an `id` field to each resource.
- From this point on, ask "what does this save?" for every new feature.

**Start now:** keep game state (what you own, what you've caught, the day)
separate from scenes. Scenes should read state when they load rather than
being the state. That makes Phase 2 mostly plumbing.

## Phase 3: The ghost ranch

- Give captured ghosts a home in the yard or trailer, where you can see them.
  (Done: they live in the ghost homes on the home plot, and are saved.)
- Each ghost produces a byproduct on a timer or each day, perhaps with a care
  or happiness factor.
- Different types produce different things, which gives you a reason to
  catch them all.

## Phase 4: Candlemaking

- Turn the craft table in the trailer into crafting: recipes take byproducts
  and give candles.
- Close the loop: candles either sell for money or help your hunts (better
  ritual candles, calming candles, sanity candles).
- **Done when:** hunting → ghosts → byproducts → candles → better hunting
  works as a full loop. That's the game's core.
- The end of this phase is a good point for a demo: it has the whole core
  loop without the town.

## Phase 5: Town and NPCs

- Build the town map, the shops and a few NPCs.
- Add a dialogue system and friendship levels, both saved.
- Write the opening story: arriving in town for a candlemaking job, then
  discovering the ghost work. It can go here now that both halves exist.
- Start with 3–4 NPCs that have short storylines, to prove the system works.

## Phase 6: Progression and unlocks

- Add restoration projects like the saloon, completed by turning in special
  candles.
- Gate areas behind progress: parts of town, new houses, harder ghosts.
- This phase is mostly content built on the earlier systems, so it moves
  fast once they're solid.

## Phase 7: Character creation and the front of the game

- Add character customisation, the title screen, the intro cutscene and
  settings.
- It's late because it's mostly art and doesn't change how the game plays.
- **The exception:** decide early whether the player sprite is built from
  layers (body, hair, clothes) before drawing many more player animations.
  Otherwise they'll need redrawing later.

## Phase 8 and beyond: Content and polish

- Add more NPC storylines, houses, seasons and festivals, and ghost variants.
- Balance the economy, run playtests, and make sure saves from older versions
  still load.

## In every phase

- Keep the `docs/` pages current.
- After each phase, play it as a player for a while before starting the
  next.
