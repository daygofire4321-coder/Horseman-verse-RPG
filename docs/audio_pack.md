# Optional creator audio pack

The public source tree does not redistribute stock sound recordings or the creator's private songs. The game runs without the pack, using its existing baked combat effects and intentionally silent music/ambience. With the creator's private pack installed, it uses normalized copies of those supplied recordings.

## Install for a local playtest

1. Pull the latest Godot project.
2. Extract the privately supplied **Pale_Horseman_Sound_Pack.zip** into the same folder as `project.godot` (the zip contains `assets/audio_pack`).
3. Open the project in Godot and let Godot import the audio. Run with F5. Pause → Options has separate Music and Sound effects volume controls.

The sound folder is intentionally gitignored, so normal updates keep your installed local pack. A mobile Godot project can use the same folder structure. If sharing/distributing the game, verify the original sources' license terms, any required credits, and whether source-file redistribution is allowed; the package's source_manifest.json records the creator-supplied filenames and source digests. The sound pack is not a new license.

## Cue direction

- Blades: Calysta's "I Know How to Rise" on her opening heroic choice and first confrontation, Clover's "I Know How to Stand" on his grocery-store turning point and later battles; Tournament of Heroes for ordinary battles/Hydra; Arena of Heroes for practice; Somber Reflections after the savings reveal. The Chapter 14 Bond ultimate layers wing, magic, launch, impact and rubble cues timed to its animation. Blade strikes, kicks, claws, transformations, guards, and the hydra's breath each have their own sounds.
- Love Beyond: Tempest of the Fallen during Episode 0; Tournament of Heroes during party battles and other encounters; supplied effect cues where appropriate for black ice, arrows, fire, grabs, gravity, healing and Bond Ultimates. Existing sound effects serve as fallback.
- The audio context follows the current screen and does not restart on viewport changes. Music is not written into a campaign save. Moving between screens stops or crossfades the previous track. Story effects are keyed by authored page.
- Quiet scenes retain silence or subtle ambience. Ordinary Magic is included as a reserved cue until its intended placement is decided. Nell's song remains in the original creator archive for a future campaign.
