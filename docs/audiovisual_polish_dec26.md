# Whole-game audiovisual review — December 26

Scope: Love Beyond Arc One, Blades chapters 1–26 and postgame, shared title/options, battles and bond cinematics, optional investigations, homestead and minigames. Presentation-only: no story, stat, difficulty, combat outcome, economy, reward, or save-schema changes.

## Findings and repairs

- **Packed artwork could disappear.** The optional art resolver only checked original source files, which are intentionally omitted from a Godot export when an imported texture is packed. Reproduced with both a miniature exported PCK and an isolated mounted imported-only resource. Check the texture resource before checking raw files; preserve freshly extracted and nested ZIP fallbacks. The new packed optional art suite covers imported-only direct/nested paths, freshly copied raw art, missing resources and traversal rejection.
- **Tavia's dialogue artwork was a reference card.** The old crop included lettering and architecture. The replacement is a transparent, on-model waist-up portrait; the original reference remains retained. Checked both arms, pointed ears, amber irises, uniform and hair.
- **Stray portrait in Blades adventure dialogue.** When a narrator or another speaker spoke, the acting protagonist's portrait could still appear. Only show a protagonist when actually speaking; retain explicit event art and portraits, and avoid revealing later partners early.
- **Reduced-motion settings were incomplete.** The Episode Zero duel still displaced combatants and animated rain; regular story enemy hits could still stagger the sprite. In reduced motion, preserve the idle pose, readable hit tint and damage number without the moving pose/recoil/rain/stagger. Existing normal animation and timing remain intact.
- **Invalid unused authoring artifact.** The raw Haniel windup PNG was truncated at exactly 120,000 bytes and had invalid import metadata. No source, manifest or UID references use it. Remove only that broken raw file and its invalid metadata from the release tree; the valid authored gameplay pose and repository history are retained.
- **Quiet missing effects.** Menus, story cues, battle-result signals, unlocks, gardening, fishing and carving now have restrained sound feedback, including original short nonmusical foley. Public installations use safe existing/synthesized effect fallbacks when the creator's optional sound pack is absent. Cue triggers are bounded and garden/fishing feedback follows successful actions.
- **Finale and Camelot cue coverage.** Add scene-appropriate cues and distinct synchronized bond sounds; preserve quiet story beats and the original themes. Pausing no longer consumes an unheard story-page cue. Guardian/Twin baked bond clips receive a modest gain correction rather than replacing recordings.
- **Private audio stays private.** All 59 creator-pack files and 40 public recordings decode without clipped samples; the private pack was tested outside the Git checkout and is not redistributed. Original tracks retain their loop settings and crossfade/volume behavior. Music remains optional until the user installs the supplied pack.

## Review method

- Decoded and verified 1,302 raster assets at baseline; one invalid unused raw file above. Character and effect sprite alpha checks found no blank/fully opaque alpha-channel textures in the 473 inspected files.
- Reviewed location plates and homestead art contact sheets, including garden assets, furniture, fishing spots, kitchen, sculpting and wyvern-care CGs. Kept intended people-bearing illustrations separate from location plates.
- Audited Blades chapter/adventure/boss art references and tested representative actual entry points in desktop, portrait and compact landscape viewports.
- Checked private-track decode, peak levels, Godot load and loop flags, crossfade retirement and optional/private-over-public cue resolution in a separate project. The cloud run does not replace an actual device listening test.

## Remaining verification

Headless Godot exercises the actual UI and scene/animation state but does not produce an on-device visual/audio experience. Physical Android and Windows presentation/listening checks are still recommended, especially sound balance on phone speakers, GPU animation and export packaging.
