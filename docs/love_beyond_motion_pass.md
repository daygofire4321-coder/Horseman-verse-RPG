# Love Beyond battle motion and encounter tuning

This private playtest extends the grounded battlefield build. It retains the story, saves, roster, and move rules. Blades and all four Bond Ultimate sequences are unchanged.

## Motion
* The animation table covers every starter, learned, secret-roster, and Episode 0 move. A display profile controls stance, anticipation, release, recovery, the local impact effect, and the strength of the punch.
* Individually painted charge, travelling, and impact beats complement the existing game-native cues. The first stone and its bounce use real, different targets; ward and heal stay separate, and close attacks leave their hit area fixed.
* Positions, facing, controls, and combat outcomes are built from the actual battler state, not from an animation event. Reduced Motion bypasses travelling textures and sprite displacement. Loading, saving, passives, cooldowns, and enemy actions are not driven by effects.
* The Winged boss's windup, landing, health bar, and readable grounded state are unchanged apart from an additional recovery pose. Legacy hunts and scripted stages reuse compatible new poses instead of moving controls or using the wrong weapon.

## Enemy levels
* New Cliffside Wyvern battles add two enemy levels within the existing difficulty profile. The guard value, loot, XP, and encounter odds stay unchanged.
* The Bandit Encampment's lookout wave is one level lower, wave two is unchanged, and the finale is one level higher on Story and Normal only. Hard and Nightmare finales are unchanged; raising them further was not justified by the party simulations.
* The modifiers are local to a new wave. In-progress combat snapshots resume with exactly the same levels and health; opening an old save does not rebalance it. Progression floors, XP across all settings, the intro duel, regular patrols, wolves, and secret encounters are unchanged.

## QA
Godot regressions cover live target input, compact and standard layouts, move recovery, independent hurt/attack timing, animation cleanup, Reduced Motion, current saves, and wave transitions. The deterministic balance pass also tested underlevelled and wounded parties rather than requiring every optional fight to be safe when starting at low HP. Phone-size viewports are not a substitute for physical Android playtesting.
