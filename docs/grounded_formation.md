# Grounded battlefield formation

Party battles now place the closest row on a shared floor just above the command deck. A lone fighter or large Wyvern stays on that floor while a two-row portrait-phone team stacks safely upward. Ordinary desktop frames are 4.5% larger; compact layouts retain their existing fitting limits and no-scroll command deck.

The same 1280×720 practice scene measured 86 px from the lowest fighter frame to the commands before and 18 px after. The actual sprites, all battle rules, target zones, opposing sides, overhead HP (including the Wyvern’s lowered head) and four Bond Ultimate sequences remain intact.

Legacy Forest Hunt now restores its previously hidden action panel when leaving the routine menu, and keeps the fighters above it. The hunt has the same attacks, retreat, HP, daily-action cost and rewards. Blades practice floor is slightly closer to its controls. Episode 0 already seats both poses at the foot of its stage and is unchanged.

`tests/grounded_formation_test.gd` checks live party/solo controls, spacing and target clicks for desktop (1280×720), portrait (360×640) and short landscape (818×360), including 3-vs-3 and the Wyvern. Physical Android playtesting remains open.
