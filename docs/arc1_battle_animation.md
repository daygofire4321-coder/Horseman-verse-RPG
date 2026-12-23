# Arc 1 battle sprite animation

The six party fighters (Asmodeus, Haniel, Alric, Joren, Azazel and Azrael) now have subtle alternate idle poses and attack windups in optional party battles. Each idle loop uses the existing character art and one new frame. Attacks use anticipation, the existing strike or cast, and a return to stance. Idles are staggered so the whole party does not move in lockstep.

- **Where to see it:** Fetch the playtest branch, press **F5**, and start a party practice battle, an outlaw patrol, or a combat outing. Wait a moment to see the idle changes, then pick a target and watch the attack. The six characters use the same unlocks as before.
- **What's unchanged:** Turn processing, targeting, HP, rewards, and saves. Animations are visual only and never lock the controls. The authored opening duel, bear and alley sequences are untouched.
- **Art:** Each new transparent PNG stays on the original fighter model, faces the same way as the strike source, and lines up to the same battle floor. Original PNGs used by earlier builds stay in place.

## Opposing sprites

Enemies animate using their existing pixel art. Idle timing varies by species
and slot, so even two copies of the same enemy move on different beats. On a
real counter, animals coil into a charge or pounce, melee foes lean into a
strike, and ranged opponents use a shorter motion. Battle-engine cues are
transient and not saved. A shader changes rendered vertices only: combat
controls, HP, turn timing, and saved data are untouched.

You'll see this in party practice, patrols, adventure fights, solo hunts,
the duel, bear encounter, and Cliffside waves. Knocked-out party opponents
don't play an idle or attack. The older story fights keep their existing
outcomes and FX; their animations also stop when the scene changes.

To check: choose Party Battle Practice → Cliffside Drill. End a round against
both thugs and watch them strike in sequence. Try retargeting after a few turns
and check that the same button still selects the same enemy.

## Technique animation

The six playable fighters now have move-specific effects for their starting
kits and all 20 trained techniques in optional party combat. Godot draws brief
trails, sweeps, and impacts rather than swapping in additional character art.
Black ice rises in shards, hellfire throws embers, and a focused arrow visibly
flies across the field. Gravity rings contract; heals rise while wards open
outward. Ricochet's stone bounces to its actual second target, and Judgment
Arc leaves a second sweep if it grazes a foe. The enemy phase also shows
claw, charge, blade, and heavy impact cues on the allies actually hit.

Only presentation is paced: HP, turn progression and saves still resolve
immediately. Effects never gate input or delay a victory/story transition,
and disappearing panels automatically clear their pending effects. The
scripted solo/duel story fights keep their existing effects and presentation.

## Combat audio

The optional party fights use 15 original short, baked WAV cues. Black Ice
cracks and scatters, the hammer hits low, and Ricochet has two distinct stone
clicks on its actual impacts. Cues share their timing with the visuals; they
do not block input, hold a scene open, or affect the rules. Volume is on a
dedicated effects bus under **Audio Settings** at the campaign selector;
zero mutes it. The setting is independent of the master mix and campaign
saves. No soundtrack was added in this pass. The WAV files can be rebuilt
with `python tools/render_combat_audio.py` without external samples.

## The First Duel

Begin the story or choose **Love Beyond → Practice & Extras → Quick Duel**
to play Haniel versus Asmodeus in the thunderclouds. The opening fight has
its own sprite and casting poses, subtle hovering and rain, two small HP
cards, and a separate scrollable combat log on compact screens. Haniel's
arrow travels across the stage; Asmodeus's black ice erupts on impact.
Heals, guard and opponent responses use brief visual and sound cues.
The story still continues to the cave with either outcome. Difficulty,
damage, healing, and the move list come from the original duel engine.

### Compact battlefield update

The First Duel places the player on the left and the opponent on the right,
with small name and HP gauges immediately overhead. Basic attacks show a
wind-up, dash and recoil; Divine Arrow and Black Ice switch to the casting
pose after a short anticipation beat. Counterattacks also animate on the
right before the UI returns control. The duel engine and story are unchanged.
Party practice, patrols, and adventure battles use the same left/right
convention and overhead HP. On short screens, commands come before the log;
on narrow screens, a three-fighter group uses two rows without crossing over
to the other side. The sprite buttons keep their own hitboxes.

### Turn cues and the First Duel ending

- Party fighters get a gold corner outline when they can act. The command header names the active fighter and previews the next living ally in the current round, or the enemy phase.
- Hammer and Black Ice use a roughly four-frame impact hold. Only their local effects pause; damage, turn order, hitboxes, and other moves keep their timing.
- The First Duel drops any installed battle music at the last blow and holds briefly on rain and thunder before the regular story result. The storm uses the normal Combat SFX volume setting.

### Combat movement pass

- In the First Duel, Haniel braces into shots and recoils on release; Asmodeus lowers his stance into Black Ice. Basic attacks travel toward the opposing fighter and back. Feather and cloak motion use the existing sprite art. Receiving a hit pushes the sprite away without shifting its HP bar.
- In party fights, melee advances toward the selected target while ranged and support moves stay near the home slot. Enemies respond with their own charge, pounce, or ranged stance; the actual hit recipient recoils. The field, party command order, health, and target rectangles do not move with the art.
- In hunts and scripted encounters, the grizzly lowers into a heavy rush, the boar drives straight in, and the wolf and lynx pounce at different heights. Cliffside gives Alric a hammer follow-through and Joren a ranged release, with hit reactions on the damaged fighters rather than on the first sprite.
