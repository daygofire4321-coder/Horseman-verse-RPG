# Love Beyond Bond Ultimate tuning

The catalog is `data/bonds/love_beyond.json`. Stable IDs are independent
of display names and identify one unordered relationship each. Turn rules,
battle state, gauge accounting and eligibility beyond milestones are owned
by the combat engine; the catalog does not create a relationship score.

## Unlock choices

- **Eclipse of Heaven and Hell — Part 4:** the cave truce and recovery have
  established cooperation. The technique is available only in optional
  party combat, not in the scripted cave, bear or original duel encounters.
- **Like Father, Like Son — Part 9:** Joren's roster unlock follows his
  confrontation. It still requires Alric and Joren in the active lineup.
- **Infernal Conspiracy, Judgment and Mercy — Part 16:** after Azazel
  answers the call and Azrael reconciles. The existing roster gates still
  govern whether either can be selected. The skills do not change canon.

## Damage envelope

These are catalog **powers**, not promises of final damage. Regular hits
add modest ATK/level bonuses and subtract armor; trained techniques often
get cooldowns or secondary effects. Alric/Joren's baseline power is 16+15,
rising to roughly 24+20 on a trained burst round; 61 power is approximately
1.39 times that trained burst before ATK/level, armor and weaken. Asmodeus/
Azazel have 23+20 base and 27+21 on a trained pairing; 64 power is roughly
1.33 times their trained burst before the value of piercing armor and the
next-hit opening. The single-turn powers compare against two **trained**
burst turns rather than doubling one participant's strongest strike. That
leaves room for each Ultimate's secondary effects, and using one spends
both actions, including a possible Guard or recovery action.

The AoEs deal 38 and 32 power **per living foe**: against one target, this
is less raw power than two strong attacks, so single-target bonds keep
their role. Against two targets the raw totals are 76 and 64, and against
three they are 114 and 96. That damage is distributed, not the equivalent
of quickly removing one threatening foe. Eclipse trades damage for a 28%
party ward; Judgment trades more damage for 20% weaken and 12 HP of capped
healing on each living ally. Neither should revive a KO'd ally or stack
another copy of its existing status. The implementation gives the hit both participants'
ATK/level bonuses and their applicable household bonuses before armor,
expose and the grounded modifier. The actual engine formula remains
authoritative for modifiers and phase interactions.

A Nightmare Wyvern at the early Cliffside three-ally budget has roughly
326 maximum HP (base 174, four level increments of 9, then ×1.55).
Even a 64-power Infernal Conspiracy in the Wyvern's +35% grounded
window is about 97 damage with two level-four allies, no gear, and no
pre-existing expose: 64 + 4 + 4, fully pierce its 4 armor, then add
floor(72 × 0.35) = 25. That is not an instant kill; Eclipse and Judgment should not outperform focused
damage into a single grounded foe. This is a tuning estimate, not a
substitute for an integrated engine simulation.

## Gauge pacing

With a fresh zero gauge and no acceleration, at +8 per qualifying direct attack and one reward per action, two hits
per round reach 96 at the end of round 6 and 100 partway through round 7;
with both turns required, the first attack-only opportunity is **round
8**, not round 7. One qualifying +10 finishing reward replacing a +8 hit
still leaves 98 by round 6. Repeated actual Guard Ally blocks (+10) or
partner heals (+12) can move that earlier. Two gains per round averaging
10 each allow a round-6 use. That means short fights often end before an
Ultimate, intentionally. Practice can demonstrate the system without
persisting gains. The +10 block is awarded only when the guard actually
protects the intended bond partner, not on selecting the command, and
is not an extra +12 protection reward.

The Cliffside Wyvern and three-wave outings set direct-action gain to
225% to avoid forcing artificial stalling: two +18 direct hits per round
can charge the first ultimate by round 4, if both turns remain. Successful
Guard Ally blocks still give exactly +10; assisted finishes are also fixed.
The same pair cannot spend the ultimate twice between waves of one outing.
Outside the current encounter gauges are not saved, and practice fights
begin charged without affecting the campaign. Old in-flight saves finish
under their original rules; new fights derive unlocks automatically.

## Where to try it

From **Love Beyond → Practice & Extras → Three-Character Battle Practice**,
bring an unlocked pair and select **Bond**. Either partner can initiate if
both actions are unused. In optional battles, use **Guard → Guard Ally**
to protect a teammate from part of one incoming hit that round. Blocking
for a bonded partner grants +10 only when it protects them. Each cut-in is
about 3.4 seconds, with a **Skip animation** button. Skipping never changes
damage, turn spending, or rewards.
