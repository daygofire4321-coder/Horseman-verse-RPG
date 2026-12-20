# Arc One: desktop and phone interface

The eight concept mockups informed layout and contrast, not game content. The
existing scenes, backgrounds, portraits, sprites, animations, rules, stores,
items and saves still supply the game.

| Screen | PC layout | Phone layout |
| --- | --- | --- |
| Story | Centered wide dialogue deck over the art | Full-width bottom deck; long dialogue uses explicit pages |
| Routine | Tile deck with a separate status area | Compact action tiles and categories; story/exit stays in reach |
| Party combat | Wide formation and command deck, more options per page | Compact command deck with paged options and battle log; targets stay in place |
| Market and smithy | Catalog beside item details | Category pages, compact details and an explicit purchase button |
| Campaign, party, backpack | Wide menus and sheets where space permits | Fixed controls and page buttons when content exceeds the available height |

Mobile UI also applies to narrow or short viewports. Native phones can rotate
between portrait and landscape. Reflow does not change the story position,
shop selection/stock, action costs, HP, or save schema.

## Playtest

Open the Godot project's main scene. Try **Love Beyond → Begin the Story** and
tap through the introductory pages, then **Practice & Extras → Quick Duel**.
Try **Three-Character Battle Practice** for the party HUD. After Part 6,
**Adventure → Cliffside Free Time** opens routine, and **Cliffside Market →
Alric's Smithy** opens the catalog. Test with a spare save for purchases and
rotate while a skill or shop item is selected. A physical Android device is
still needed to judge screen insets, tap comfort, and the speaker mix.
