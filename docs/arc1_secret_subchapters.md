# Love Beyond: Secret Subchapters

Seven optional discoveries rejoin the authored story regardless of victory, defeat, or choosing the peaceful answer. Dialogue skip stops at a pending choice; route choices before the fight do not name the secret. Look under Love Beyond → Chapter Select → Secret Subchapters to revisit discovered challenges. To find missed ones, replay their original chapters.

| Part | Encounter | Testable rule |
| --- | --- | --- |
| 4 | The Forest Intruders | Solo Asmodeus with an early kit; three enemies, no injured Haniel. |
| 6 | Trouble at the Gate | Captain protects the guards; guard stance counters restraint. |
| 7 | Uriel vs. Michael | Survive six rounds with Uriel’s lantern kit; unlock Uriel for optional battle. |
| 9 | Alric’s Unwelcome Visitors | Haniel and Alric; split enemy pressure and Guard Ally. |
| 11 | A Lesson in Restraint | Nonlethal Joren/Alric stamina match, guard tells and modest training reward. |
| 16 | Azrael’s Trial of Resolve | Endure gravity control for six rounds with Haniel; Asmodeus remains restrained. |
| 17 | Azrael vs. Michael | Guard charged white flame to expose Michael, whose charge strengthens at half health. Victory unlocks Michael for optional battle only. |

Temporary fighters have no items, reserve swapping, field injury, or standard Bond Ultimates. Chapter replay may durably write only discovery, win record and Uriel/Michael unlock flags. Live rewards are atomic and claimed only once; replay and the direct archive do not award XP, food, gold or training. Existing scripted Azazel/Azrael unlocks are unchanged.

Run `tests/secret_subchapters_test.gd` with `PALEVERSE_ISOLATED_TEST=1` and a temporary `XDG_DATA_HOME`. This covers all authored trigger anchors, both escape paths, four-difficulty win paths, Chapter Select pointer flow with dialogue skip, live cache deduplication, both replay unlock flags and reload of Uriel’s unlock. Physical Android still needs a hands-on check.
