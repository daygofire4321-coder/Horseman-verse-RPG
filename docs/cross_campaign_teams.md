# Cross-campaign roster and teams

## Foundation: implemented
The title menu's Roster & Teams screen reads the selected profile's existing
Love Beyond and Blades unlock rules into one 27-entry roster. Fighter IDs are
namespaced by campaign; distinct variants remain distinct. Locked entries
show a generic question mark. The grid has campaign filters, pages for small
screens, three selectable slots, automatic names for known combinations
(order-independent), and a preview of compatible **existing** Bond Ultimates.
Custom names are optional. Three saved presets are isolated per profile;
invalid/locked fighters cannot be loaded or written. This screen does not
modify either campaign's story save or grant rewards.

## Next implementation gate: real mixed-party combat
- Keep Canon Team as the default on story encounters; Custom Team is an
  explicit opt-in. Canonical forced outcomes, staged transformations,
  dialogue, introductions and cinematic participants remain authored.
- Build and verify the shared combat adapter in a noncanonical battle first.
  It must translate Love Beyond's party sheets and Blades' techniques,
  equipment, abilities and transformation gauge without treating their
  currently different damage and recovery formulas as interchangeable.
- Bind familiar and Tremor Binder mechanics to their native constraints.
  Preserve helmet protection, guard/cover, statuses, cooldowns, AoE/splash,
  healing, transformations and Bond gauges. Keep each existing Bond's exact
  partners and turn cost, including Threefold Dawn's once-per-battle limit.
  Finale forms retain their intentional lack of Blade Mode and Bond Ultimates.
- Replay and optional fights can use unlocked custom characters without
  overwriting the canonical team or story flags. Do not award loot twice or
  transfer one campaign's currency to the other. Choose XP/equipment scope
  deliberately before enabling reward-bearing custom battles.

## Unified balance (after the adapter is functioning)
Measure every playable fighter at equal effective levels and across actual
unlock levels. Compare useful damage per turn over multiple cooldown cycles,
durability, support/healing, speed, control, weapon modes and Bond burst.
Test single targets, crowds, long boss battles and mixed-role teams on all
four difficulties. Validate normal teams and off-meta combinations, including
humans, support characters and companions. Check that full-power variants
feel rewarding without making the rest of the roster obsolete. Recheck
native encounters and old saves; adjust only justified outliers based on
results. Nightmare should remain hard but achievable.

The current milestone is a working roster/preset editor, not a claim that
mixed battle actions, shared rewards or cross-roster balance are complete.

## Playable mixed-team practice (second milestone)
Roster & Teams → Practice opens an actual mixed-party battle session. Pick a
bandit skirmish, Tremor pack or Tarasque practice echo, and the difficulty.
Only unlocked selected-profile fighters are projected; native learned moves,
weapon/white-butterfly modes, equipment modifiers and passives are used.
Full-power forms remain separate. The Binder commands its already-bound
creature (or supports allies without making a personal attack); practice cannot
capture a new creature. Love Beyond's Bonds remain once per encounter and
Blades pairs can recharge; Threefold Dawn remains once per battle. Both
participants' unused turns are required, and the tri-Bond consumes all three.
No practice XP, loot, injuries, or story changes persist.

Cross-only scaling uses a shared level range of 1–9 (existing higher Love Beyond
levels remain saved, but do not exceed 9 in this mode). Native campaign combat
and save curves are unchanged. Health uses each fighter's native base scaled
with six points per shared level, bounded armor, and role-specific move scales.
Late variants retain stronger moves but extreme area attacks are attenuated,
so ordinary damage, defense and support remain valuable. Difficulty scales
opponent HP and attack, with marks and the Tarasque's armored/recovery rhythm.

This is a working mixed-combat foundation for arena, chapter replay and
optional campaign encounters. The latter two still need their own encounter
and story-reward adapters; the fixed canon campaign encounters continue to use
their native parties. A successful practice run does not count as a canonical
win or a special-bounty completion.

Future hidden achievements (creator suggestions, not yet implemented):
- Beartrapped: beat the opening bear with Asmodeus despite its expected outcome.
- Isekai'd: Clover and Calysta first fight together in a Love Beyond encounter.
  Do not award merely for selecting them or practice previews.

### Initial cross-roster tuning results
Deterministic policy uses the strongest available suitable attack (and healing
when effective), activates charged modes, uses ready Bonds, and does not try to
optimize the boss's telegraphs. 27 rotating mixed-team lineups × three
encounters × four modes, measured using actual unlock-level fixtures:

| Difficulty | Wins / 81 | Mean rounds |
| --- | ---: | ---: |
| Story | 81 | 4.44 |
| Normal | 80 | 5.70 |
| Hard | 78 | 6.62 |
| Nightmare | 69 | 7.48 |

All 27 fighters' equal-level-6 Hard Tremor comparison teams won, with differing
roles rather than identical damage. E.g. Joren 28 damage/turn, Asmodeus 24.6,
half-dragon Clover 24.1; Haniel restored 249 HP during her trial. The initial
Merlin damage outlier fell from 51.5 to 34.0, while full corruption Clover's
area damage remained strongest (53.8 in the three-enemy trial). A separate
fully-trained fixture executed 174 individual native moves and guard actions,
including zero-damage Pocket Sand; all succeeded. All 27 sprite paths exist.
The test also verifies native Bond partner turns, mode activation, cooldowns,
save isolation, and finite encounters. Results are for the new cross rules,
not a claim that every possible lineup or physical phone is tested.
