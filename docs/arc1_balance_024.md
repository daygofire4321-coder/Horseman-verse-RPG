# Arc One progression and combat balance — Prototype 024

## Playtest
Fetch and switch to `arc1-progression-balance` in GitHub Desktop, then press **F5** in Godot. This branch includes Parts 10–17. Pick **Love Beyond → Adventure → Challenge Settings**; the saved Story / Normal / Hard / Nightmare choice applies to optional battles. Starting from an older save does not require a reset.

## EXP and levels
- Keep the legacy EXP curve: from level L, the next level costs **30 × L**. Total EXP to reach L is **15 × L × (L−1)**; Lv1–6 therefore start at 0 / 30 / 90 / 180 / 300 / 450 EXP.
- A level gives +8 max HP and restores that same 8 HP; existing missing HP is not erased. Existing team stat growth (+2 attack and defense, +1 speed per level) stays intact.
- Minimum party level at completed Parts **3 / 6 / 9** becomes **2 / 3 / 4** for unlocked characters. It does not rise again through Part 17, and doesn't reduce already higher levels or spend saved partial EXP. Returning saves apply the same floor on story progression or accessing a party/free-time screen. This is a floor, not farmable story EXP.
- Global character stats win over older location snapshots; day, action counts, and local activities remain local. After Part 6, **one Rest action heals up to 35 HP for each active fighter**, including Alric. It doesn't heal reserves or give EXP.
- Patrol victory gives the POV its reward and the same amount to every teammate who spent a real turn. Switching uses that turn; a replacement must act before earning EXP. Hunts reward the hunter. Practice, losses and retreats award no EXP. All difficulty settings give the same EXP.
- Patrol payouts: Asmodeus **18 / 22 / 28 / 42**; Haniel **12 / 18 / 28 / 42** in encounter order. Wildlife remains boar **12**, wolf **18**, lynx **22**.

### Expected successful encounters per level
For a uniformly selected pool with all fights won, solve `E(0)=0` and `E(r)=1+mean(E(max(0,r-reward)))`. These are expected **wins**, not attempts or a required amount of grinding. Assumes zero EXP carried into the listed level.

| Pool | Mean EXP | Lv2→3 (60) | Lv3→4 (90) | Lv4→5 (120) |
| --- | ---: | ---: | ---: | ---: |
| Part 4 forest | 15.0 | 4.31 | 6.32 | 8.32 |
| Part 5 forest | 17.33 | 3.96 | 5.68 | 7.40 |
| Homestead boar | 12.0 | 5.00 | 8.00 | 10.00 |
| Asmodeus patrol | 27.5 | 2.62 | 3.83 | 4.87 |
| Haniel patrol | 25.0 | 2.97 | 4.21 | 5.37 |

Before this pass, Lv4→5 averaged 5.28 / 5.54 patrol wins for Asmodeus / Haniel. After this pass it takes about five for either lead, without increasing the payout for Haniel's easy single-thug encounter.

## Enemy strength
Enemy level is based on regional story progress, **never copied from the party's current level**. It is `max(1, 1+floor(min(completed part, regional ceiling)/3)+offset)`. Cliffside caps at Part 9, the early forest at Part 5, and homestead wildlife at Part 6. Once those ceilings are reached, revisiting the same areas after Part 17 does not raise their target.

| Mode | Level offset | Patrol HP / damage | Hunt HP / damage |
| --- | ---: | ---: | ---: |
| Story | −2 | 0.80 / 0.72 | 0.80 / 0.75 |
| Normal | −1 | 1.00 / 1.00 | 1.00 / 1.00 |
| Hard | 0 | 1.23 / 1.22 | 1.14 / 1.12 |
| Nightmare | +1 | 1.55 / 1.45 | 1.30 / 1.25 |

- Each enemy level beyond 1 adds **8 HP and 2 damage** for patrols and **5 HP and 1 damage** for hunts, before multipliers. Hunts gain half the armor ramp of patrols and use a single player damage growth coefficient (+2 per level). Their guard now protects against a share of the scaled hit. Retreating keeps wounds.
- Live patrols with one / two / three living fighters start at **52% / 82% / 100%** of full patrol HP and **38% / 78% / 100%** of damage. Roster size is assessed at the start only, not mid-fight. Practice retains the full-team enemy budget and costs neither HP persistently nor items or XP.
- The playable opening/quick duel has a separate preset table so both leads can win on Nightmare. The bear remains a scripted rescue and all story outcomes remain fixed. The second alley wave also now has its own Nightmare budget (140% HP / 135% damage), so winning the battle is possible despite Alric’s injury.

### Nightmare benchmark (untrained, no gear, no consumables)
At Part 9, the high-tier patrol starts at **350 total enemy HP and 73 raw damage per enemy phase** with three players. The fresh Lv4 trio focused the more dangerous enemy, healed once, and won in **six rounds with 162/382 combined HP**. Spreading basic attacks lost; starting at 60% HP also lost with the same tactical policy. The default two leads cleared in **eight rounds** with 80 combined HP left. Solo clears were tight: 11 HP left for Asmodeus, 8 for Haniel. The same enemy packs give identical results after Part 17. In the opening duel, both fighters won in six turns; Haniel finished at **5 HP** and Asmodeus at **24 HP**. The second alley wave has a seven-turn win: focus the thugs, attack Joren, guard on turn six, then finish. Alric survives at **3 HP**.

## Verification
- Run the existing smoke and Parts 10–17 continuation tests, then run `tests/arc1_balance_test.gd`.
- Use Godot 4.7.2 and isolate save tests with a fresh `XDG_DATA_HOME` and `PALEVERSE_ISOLATED_TEST=1`.
- The deterministic matrix covers **324** duels/hunts/patrols across difficulty, both leads, party sizes, and story milestones, plus real entry points for the difficulty menu, hunts/retreat, daily rest and patrol payouts. It verifies save compatibility, level thresholds and reserve-turn credit. This is engine testing; Windows feel, animation readability, and player preferences still need a human playtest.

### December stress pass

The integrated build added 64 trained, ungeared matchups at the Part 16 floor: all four difficulty modes, the hardest patrol from each POV, both leads plus each of the four companions in turn, and both Hungry (−2) and Well Fed (+2). All 16 rested Nightmare trials cleared with focused skills and healing. The original unfavorable untrained/wounded benchmark remains intentionally punishing.

Twelve alternating Homestead routine saves/reloads preserved the story bookmark, gear, shared pantry, and training. The test also exposed two disk writes on a patrol victory: the first granted gold and lead EXP, the second companion EXP. Victory now commits all rewards together. The recovery backup retains the pre-victory state, not half of a payout.
