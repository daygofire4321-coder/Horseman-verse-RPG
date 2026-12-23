# Love Beyond Adventure Events (Prototype 028)

**Play:** Love Beyond → Adventure → a daily routine → **Explore**. In Cliffside, Haniel can **Observe the Town**. Once Part Six is complete, **Adventure → Forest Road** lets either lead revisit the forest, including the missing caravan follow-up. The original hunts, patrols and six field stories remain.

- **30 main events:** 10 each in forest, Cliffside and Cave Homestead. Three linked epilogues or deliveries are additional follow-ups. The six original entries and their completion IDs were preserved.
- **Discovery:** Existing six are still named options. The 24 additions rotate through a weighted discovery spot (60% common / 30% uncommon / 10% rare across nonempty tiers). Browsing and backing out cost nothing; the current discovery stays stable until the day or action count changes. Use quiet walks or existing routes even after named encounters are exhausted.
- **Costs:** A new outing costs one action when a choice is committed. Pending follow-ups and later waves do not cost another action. Fishing, weather and picnics use the shared campaign day for their cooldown, so switching leads cannot pay out twice. Story progress and the book's cast do not change.
- **Real battles:** The wolf, forest ambush, false toll, veteran duel, caravan bandits, poacher with boars, and the three-wave camp run on the existing party battle engine. The solo duel takes the highest-attack living member, with no reserve. Difficulty is fixed for an accepted outing; two identical boars still take separate turns. The shrine's ward applies once on the next real optional party battle, not in scripted story combat or practice.
- **Save/reload:** The first battle and daily action save together. Every successful combat turn saves the actor, HP, used items, enemy state, and cooldowns. Pausing between waves keeps wounds and spent supplies. Clear all waves to claim XP and the final cache together. Withdrawal or loss keeps wounds and spent supplies but pays nothing; the scene may be attempted on a later day. Failed save writes restore the previous state instead of claiming a reward or spending a turn.
- **Scope:** The optional stall discount was omitted; the existing general merchants do not have one-use coupons. The crystal uses existing supplies, and the rushed crate option takes a small HP loss rather than spawning a second incidental fight.

Regression: `tests/adventure_expansion_test.gd` checks the event catalog, eligible rarity sampling, Forest Road, all three follow-ups, companion requirements, stale input, recovery, cooldowns, persistent consumables, battle waves, and real Godot pointer input at desktop and narrow portrait/landscape sizes. Device touch/rotation should still be tested on hardware.

## Reward receipts and waves

The result card calls out actual changes from the outing: per-fighter EXP and
level-ups, plus gold, food, or supplies when applicable. A choice may award
nothing; the card doesn't imply equipment drops or change the rewards.
Multi-wave fights show the current wave and make clear that rewards are
pending until the last victory. A reload or unsuccessful write cannot award
a second payout.
