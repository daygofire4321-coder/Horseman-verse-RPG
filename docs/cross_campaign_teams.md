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
