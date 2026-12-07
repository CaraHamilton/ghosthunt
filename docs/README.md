# ghosthunt docs

How the game plays and where each setting lives. Kept up to date alongside
the code: any change to gameplay updates the matching page here in the same
commit.

| Page | Covers |
|---|---|
| [ghosts.md](ghosts.md) | Ghost types and their evidence, wandering, interactions, appearances, doll possession, hunts, sanity |
| [evidence-and-tools.md](evidence-and-tools.md) | The goal and the ritual (candles and ghost jars), controls, the 6 kinds of evidence, every tool, room temperatures, EMF levels |
| [house-objects.md](house-objects.md) | Furniture, decor and switchables, what the ghost and player can do with each, placement and centering |
| [roadmap.md](roadmap.md) | The plan: the full game idea and the order to build it in, including when to add saving |
| [../audio/sfx/README.md](../audio/sfx/README.md) | Every sound effect name and when it plays |

## Conventions for these pages

- Give the **value** and **where it's set** (the setting's name in the
  Inspector, and its script or scene). For example: Interaction chance 0.2,
  **Ghost Interaction Chance** on each object.
- Values are the live ones, including any scene overrides. When a scene
  overrides a script default, say so.
- Explain what a number *means* in play where it isn't obvious (0.2 per
  check ≈ 65% odds within 10 s).
- Describe how the game plays, not how the code works. Code detail belongs
  in the scripts' `##` comments.
