# Shared Hunger — Prototype 025

Daily routines now show one hunger bar and one pantry for Asmodeus and Haniel. Switching the current character, opening the menu, or moving between routines does not change either number.

- **Food:** Existing saves start with 4 food and 30/100 hunger. A wildlife victory adds 3 food from a boar or 2 from a wolf or lynx, alongside the usual EXP. Practice fights, losses, and retreats add none. Cliffside market also sells 3 shared food for 6 gold. These provisions are separate from equipped battle-healing items.
- **Meals:** Share a Meal uses 1 pantry food and reduces hunger by 35, with no daily action cost. Hunger rises by 25 when you actually advance a day in a routine. Hunger stays between 0 and 100; it never drains HP or stops the story.
- **Combat:** At 20 hunger or below, the couple is Well Fed (+2 outgoing damage); at 65 or above they are Hungry (−2 damage). These modifiers only affect Asmodeus and Haniel in real optional hunts and patrols. Companions, practice and scripted story fights are unchanged.
- **Training:** Pick any unlocked character as before. Successful practice costs 2 shared food and **zero daily actions**. The picker still opens at zero daily actions, so you can practice as long as you're stocked. Existing technique prerequisites and progress carry over unchanged.

## Playtest
Pull the latest `arc1-progression-balance`, press F5, and enter a daily routine. Try sharing a meal, exhausting daily actions, and training a different unlocked character. At the Cave Homestead, use Asmodeus's routine to hunt; after a win, verify the pantry is the same on Haniel's routine. In Cliffside, look for **Buy shared food** in the market.

The automated test uses Godot 4.7.2 with an isolated save directory. It exercises shared-state persistence, meals and day transitions, zero-action training, affordability, a live wildlife win/loss/retreat, market purchases, and who receives combat modifiers.
