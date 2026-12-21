# December 21 playtest fixes

| Report | What happened | Fix and test |
| --- | --- | --- |
| Blank dialogue, especially Part 11 onward | The no-scroll reader clipped its text but gave the label no usable height. Some long chapter headings also made the panel wider than a portrait phone viewport. | Reserve the height of one visible page and wrap headings in the compact layout. Tested the real Continue Story route, including a Part 11 bookmark and resume, 256 lines through Part 17, all six story interactions, and both portrait and landscape phone-size layouts. Blades uses the same line-height rule. |
| Training should be limited to unlocked people | The routine filtered the menu, but the training engine could grant points before a companion joined. The practice callback could also bypass the opening gate in Blades. | Check the story roster at the award, and reject stale training calls from another campaign. Tests cover pre-recruitment, both Part 16 recruits, reserves, older saves, and unchanged food and progress when blocked. |
| Defeated enemies stayed on screen | The old battle UI left an empty enemy HP bar and a downed sprite in their original formation. | Play the finishing feedback, retire the defeated foe and HP bar, and keep living enemy slots stable. Tested group KOs, duplicate foes, live enemy targeting, the intro duel, and story-alley fights. |
| Portraits floated; battles looked still | Full-screen portrait slots centered their pictures above the panel, and some story fighters only shifted their idle silhouette. | Dock speaking cutouts against the dialogue panel, leave Haniel's hands unobscured, and add subtle breathing. Make battle stances more distinct, reuse existing attack poses on legacy stages, and make enemy hits and departures easier to read. |

No chapters, save schema, combat numbers, story outcomes, or training costs changed. The test viewport sizes are simulated, not a replacement for a physical Android playthrough.

## Chapter backgrounds and Blades practice

Ten Love Beyond backdrops now use cleaner silhouettes and lighting, matching the visual readability of Blades without changing the story setting. The new cave truce and campfire wide shots leave room for live cutouts. Cliffside retains its dirt road, baskets, and crate; the homestead stays unfinished; the ruined tower keeps its geography and spiral stairs. The character-led action illustrations are unchanged.

**Blades → Weapon Partner Practice** now shows the original Calysta and Clover sprites. Strike lunges, Guard braces, and Excalibur and Gram have different activation effects. Practice still awards no story progress or saved rewards.
