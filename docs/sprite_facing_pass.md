# Battle sprite facing and enemy motion

The game now distinguishes where a battler faces on-screen from the direction
a source image was drawn. Left-side allies face right and right-side foes face
left. Authored wind-ups, strikes and guard frames use their own source
orientation, so the sprite does not look the wrong way when a pose changes.
This also applies to the First Duel, legacy story/hunts and Bond Ultimates.

Enemy counterattacks have a readable preparation, strike and landing/recovery.
Hunters pounce, chargers brace and run, and the wyvern dives. New enemy
pose textures for the knife thug, wolf, and boar supplement the existing designs; the engine keeps the original
idle and falls back to its sprite-motion timing when there is no pose strip.
Enemy targeting, KO rules, damage, stats, cooldowns, and saves are unchanged.

Try *Love Beyond → Practice & Extras* for the legacy preview, or a party
practice/outing for enemy counters. Reduced motion suppresses the new pose
and lunge animation without suppressing the result cue.
