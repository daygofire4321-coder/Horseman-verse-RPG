# Love Beyond — Arc One, Parts 10–17 (Prototype 023)

## Play
1. Fetch and switch to the `arc1-parts-10-17` branch, open the updated Godot project, and press **F5**. The start scene is now `scenes/prototype_story_v23.tscn`.
2. On a save that has cleared **Part Nine: Understanding**, go to **Love Beyond → Continue Story • Part 10: A Weapon**. The Cave Homestead selector and daily routine also offer continuation. Older saves can still finish Parts 1–9 through their existing paths.
3. Each chapter ends at a stopping point. Keep playing, return to Love Beyond, or use **Save and exit** on a dialogue or interaction. **Continue Story** resumes the latest bookmark in the next unfinished part. Existing free-time checkpoints retain their original menu entry and are not rewritten.

## Adaptation boundaries
- Parts 10–17 follow the author-supplied Arc One manuscript. Haniel's signed lines and thoughts use separate labels. The story concludes when Father dismisses everyone but Azrael, with no invented follow-up.
- Help Joren set the beam, inspect the table, walk Toren home, browse a sculpture shop, bring the peacock-otter to the cave, and approach the ruined tower. These use the existing story interface rather than introducing a world map, minigame, or merchant economy.
- The two silver coins are story-only. The handoff, purchase, shelf gift, capture, and release are idempotent story flags. No EXP, gold, new permanent battle allies, or inventory awards are granted. Difficulty still scales optional encounters from completed story progress as in Prototype 022.
- The capture, rescue and Heaven duel are fixed cinematic scenes. No boss menu, timer, or forced battle loss. Optional artwork fails gracefully; the story uses existing art or labeled neutral panels if an asset is absent.

## Art
The continuation looks for environment backgrounds in `assets/love_beyond/curated_chapters/arc1_continuation/` and additional neutral portraits in the existing `dialogue_portraits/` directories. Backgrounds and portraits are staged assets, not additional player-facing mechanics. There are no new combat sprites. Use Godot's existing art check under **Practice & Extras** to inspect portraits.

## QA
- Run the unchanged `tests/smoke_test.gd` suite for the previous prototypes.
- With an isolated temporary Godot user-data directory, set `PALEVERSE_ISOLATED_TEST=1` and run `godot --headless --path . --script res://tests/arc1_continuation_test.gd`.
- New tests cover Part 9 menu and homestead entry, every new interaction, skipping without bypassing interaction gates, repeated clicks, a cold reload inside Part 14, untouched progression/party/inventory, all eight completion flags, and the Part 17 ending.
- For a manual playtest, play through the Chapter 14 shop and gift without skipping, and replay on the smallest supported desktop window. Follow Part 17 through the office, bridge, banquet hall and Father’s chamber to verify transitions and text against the manuscript.
