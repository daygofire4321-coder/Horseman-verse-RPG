# Blades training and progression expansion

## Training

Twelve new techniques extend the six existing trainable characters. The original
ordered skill IDs are unchanged; all new entries append after the original
curriculum. Existing saves keep points, learned moves, and per-day training gates.
No new training currency, mandatory grinding, or canonical story outcome changes.

| Fighter | New technique (sessions, base damage, cooldown) | Role |
| --- | --- | --- |
| Human Clover | Street Feint (2, 15, 2); Gram: Ember Crescent (3, 39, 3) | Unarmed defensive sidestep / empowered ranged flame |
| Yellow-shirt Calysta | Resolute Step (2, 14, 2); Excalibur Cross (3, 30, 3) | Evasive kick / powered crosscut |
| Half-dragon Clover | Ember Spiral (2, 26, 3); Gram: Talon Rend (3, 44, 4) | Unarmed range / powered high-risk dive |
| Jacket Calysta | Feather Step (2, 13, 3); Excalibur Sunward (3, 22, 2) | Evasion / shield and counter |
| Vyrden | Dusk Flock (2, 23, 2); White Lance (3, 46, 4) | Normal butterflies / focused empowered strike |
| Champ | Six-Claw Rake (2, 30, 2); Shadow Step (3, 12, 3) | Fast attack / near-avoidance counter |

Human additions are chapter 12+; later incarnations' additions are chapter 18+.
All respect the existing form restrictions. The finale incarnations and Binder's
species-specific kit have their established progression, not an extra duplicate
training tree. New animation profiles use unique generated transparent FX tiles,
movement and contact timing in the existing practice/story/trio stages, with a
static reduced-motion presentation.

## Equipment

The established Relic Merchant shop now stocks 20 accessories. The original
twelve retain their icons, prices and effects. Eight new options add cover,
empowered defense, healthy-health thresholds, periodic damage/reduction,
unempowered damage, and Binder companion healing. See `blades_relic_vault.md`
for the shop rules. Existing two-slot restrictions, one-copy ownership, and
save-safe transfer still apply. Equipment affects optional encounters only.

## Balance decisions and regression audit

Kept 25 XP per ordinary completed event, 100 XP per level, the existing level
cap, and the four difficulty tiers: from the tested data, there was no reason
to inflate stats or undo prior progression balancing. The new techniques have
deliberate damage/counter/cooldown tradeoffs, and relic effects are flat and
conditional rather than large percentage multipliers.

The automated tactical sweep uses real combat actions and the existing
models. It trains through daily sessions and purchases a mixed old/new
equipment loadout from earned Relic Marks, rather than injecting combat stats.
It compares recommended-level bare, maximum-level bare, maximum-level trained,
and maximum-level trained/equipped groups across all six optional formations.

| Difficulty | Max bare wins | Max trained wins | Max equipped wins | Average remaining party HP, equipped |
| --- | ---: | ---: | ---: | ---: |
| Story | 108/108 | 108/108 | 108/108 | 84% |
| Normal | 108/108 | 108/108 | 108/108 | 72% |
| Hard | 107/108 | 108/108 | 108/108 | 64% |
| Nightmare | 86/108 | 108/108 | 108/108 | 54% |

These are bounded policies, not exhaustive proofs of optimal play. A bare-party
failure means these tested policies did not win; it does not prove that the
encounter is impossible. Training makes the alternate parties viable without
mandatory equipment. Even fully prepared parties lost 83 of 108 Nightmare
encounters under basic attack-spam play.

* 1,992 configurations in the extended progression sweep, including 156 Vault
  and First Bound prepared configurations, zero failures.
* Existing 760-path balance regression passed, including 28 canonical paths,
  348 early solo configurations and 384 trio configurations. The Tarasque
  test now selects exposed/targeted-round attacks by counter cost rather than
  only largest damage, keeping the Lv4 Nightmare challenge winnable with
  and without training.
* Canonical finale 24 configurations; actual training save/reload/UI,
  equipment state/combat/shop replay, and all difficulty modifiers tested.
* Physical Android input/performance remains for device playtesting.

Run the new suite with an isolated save directory:
`PALEVERSE_ISOLATED_TEST=1 godot --headless --path . --script res://tests/blades_progression_sweep_test.gd`.
