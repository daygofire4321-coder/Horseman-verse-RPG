# Blades innate abilities

Every combatant has three fixed passive-ability slots. A fighter may have one,
two or three effects; the other slots remain explicitly empty. These are not
equippable moves and do not consume turns, training, currency or food.

In combat, Weapon Partner Practice, Finale Forms and the Tremor party screen,
select **Abilities** and select a combatant. The inspector describes all three
slots and shows the last activation feedback. An illuminated marker on the
Abilities button means an effect activated. Reading it does not spend a turn.

## Profiles

* Playable profiles are keyed by incarnation, not by character name: human
  Clover and Calysta, dragon Clover, jacket Calysta, Vyrden, Champ, Arthur's
  memory duel, and the four native finale incarnations.
* Enemy profiles use their encounter sprite ID. The six street-criminal
  archetypes have grounded traits (Cheap Shot, Haymaker, Quickstep,
  Read the Motion, Gang Pressure, Desperation). Warehouse criminals have
  their own mob abilities. All authored Tremor foes, rare Tarasque, bosses
  and practice enemies have profiles. Noncombat folkloric creatures also
  have definitions for future encounters; no peaceful investigation
  automatically becomes a fight.
* Boss and playable profiles are intentionally separate. Champ's wild
  invisibility and pounce differ from the adopted companion's momentum and
  loyalty. Mordred's boss rage and player armor do not share a charge.
* Existing special mechanics such as Excalibur's ward, Fafnir's Armor,
  Hydra regeneration and the Tarasque shell are marked as native abilities.
  The runtime never applies them twice.

## Runtime contract

`scripts/blades/passive_abilities.gd` owns profile definitions and trigger
resolution. `configure` copies a fresh encounter's roster; `begin_action`
clears feedback only. `spent` holds single-use triggers and must be preserved
in any battle search snapshot. No passive state is written into campaign
saves. Attack modifiers are applied before the appropriate defense or guard
multipliers; direct-hit defensive modifiers cannot reduce a damaging hit to
zero. Only a native armor ability can nullify a hit. A one-time recovery
cannot revive a knocked-out fighter. Poison/residual damage, weapon charge,
Bond gauge and story checkpoint logic retain their separate rules.

The story, duel, team and practice engines all call this shared runtime.
Bond damage retains its own formula; an enemy's mitigation may still affect it.
Fixed story outcomes and the Hydra's joint-finisher requirement take
precedence over passive damage.

## Balance and QA

The hardest mode already scales base enemy stats. Do not compound this with
another difficulty multiplier on passive effects. Story softens additional
enemy effects. Nightmare daily encounters have enough pressure to punish
unthinking repeated strikes, while legitimate guard/activation/cover/Bond
routes remain available without mandatory grinding.

`tests/blades_passive_abilities_test.gd` covers all authored combat profiles,
three-slot UI, real trigger consumption, recovery, retry/reset and save
isolation. The passive-aware balance solver retains exact current HP,
periodic phases, cooldowns and once-per-encounter state, and replays each
winning route against the actual engine.
