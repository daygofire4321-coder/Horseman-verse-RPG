# Bond Ultimate presentation pass

All four Bond Ultimates now have an independent cinematic sequence. The existing battle engine resolves and saves the attack before the first frame; the presentation only reads resolved values and the sprite/backdrop snapshot. Skip and Reduced Motion do not change damage, status, spending, action order, rewards or saves.

| Team | Staging |
| --- | --- |
| Asmodeus & Haniel | Black ice opens a path and ember pressure builds. Haniel releases a radiant arrow through the ribs, breaking them across the targets. |
| Asmodeus & Azazel | Azazel pulls the enemy toward a demonic sigil, black ice traps the opening, and Asmodeus drives hellfire through it. |
| Haniel & Azrael | Gravity lifts the enemies; Haniel’s arrow crosses Azrael’s scythe before mercy light reaches allies. |
| Joren & Alric | Joren times a sling stone to meet Alric’s hammer. The contact reads as physical stone/metal, dust and grit rather than magic. |

The runtime layers authored sequential illustration cards, RGBA effects, original battle sprite poses, dynamic battle-backdrop framing, per-target impact/fade, and original four-part SFX on the existing volume bus. Reduced Motion uses a short, steady cut-in and exact combat readout.

Check via **Love Beyond → Practice & Extras → Three-character Battle Practice**, with the relevant pair in the active party. Practice starts their meter charged. The existing Bond engine, UI, and integration suites plus `tests/bond_cinematic_acceptance_test.gd` cover real clicks, narrow screens, replay/skip safety and exact outcomes for each pair.
