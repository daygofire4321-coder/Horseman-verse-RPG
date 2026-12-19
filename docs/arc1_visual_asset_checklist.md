# Love Beyond Arc 1 · Visual polish checklist

**Playtest implementation:** [Prototype 029 visual polish notes](arc1_visual_polish_029.md) summarize what is now wired into the game and what was deliberately reused.

**Scope:** The current playable Parts 1–17, optional battles and all 30 exploration events. This is an art production list, not new lore or a request to remake every frame.

## Already bundled: keep and build on these

| Group | Reuse first |
| --- | --- |
| Story plates | 46 curated WebP plates: Parts 1–5, 7–9, and 10 continuation plates. The continuation pack already covers Azrael’s chamber, the homestead, the sculpture shop, both ruined tower views, the Heaven bridge and its damaged state, the banquet hall before/after damage, and Father’s chamber. Part 6 uses older Cliffside street/alley images. |
| Portraits | Asmodeus, Haniel, Alric, Joren, Michael, Uriel and Toren already have expression sets. Azazel, Azrael, Gabriel and Father each have one neutral portrait. Confirm staging before commissioning new neutral poses. |
| Sprites | The six playable allies, boar, grizzly, six outlaw types, injured Joren, Toren, and the Heaven cast’s existing combat/story variants. Michael already has a damaged boss variant; Azrael has a boss variant. |
| Gameplay plates | Seven reusable battle/shop backgrounds: thundercloud duel, forest clearing, bear forest, Cliffside alley, forest camp, market street and Alric’s smithy. The optional adventures currently use shared area backgrounds. |

## P0 · Fix the obvious gaps first

- [x] **Gray wolf and forest lynx:** two full-alpha combat sprites in the existing battlefield style, facing the same default direction as the current bear and boar sources. Both have gameplay data but no matching sprite mapping. Wolf is also needed for **A Cornered Beast**. If making an injured/pinned wolf pose, keep it separate from the hunting sprite.
- [x] **Part 6 Cliffside sequence:** a readable approach/ambush plate, a close fight plate, and an aftermath or return-to-street plate. Preserve the daylight and geography from the current street/alley images; keep the two scripted waves distinct. Reuse Asmodeus, Alric, the existing Joren boss/wounded poses, and the outlaw sheets. Add an Alric protect/brace variant only if the current battle read needs it.
- [x] **Haniel signing:** 3 reusable transparent dialogue poses (neutral signing, reassurance, urgent warning), with hands clear of the bottom dialogue panel. Keep her existing expressions, markings, halo and wings. Do not turn signed lines into voiced dialogue.
- [x] **Readability FX pack:** target ring, damage/heal markers, guard/ward, armor exposed, weaken, and burn icons. Design for recognition without relying only on red/green. Preview one-, two-, and three-target battles in desktop and compact layouts.

## P1 · Finish the story beats that currently lean on shared plates

| Parts | New key art or props | Existing art to carry through |
| --- | --- | --- |
| 1–3 · Duel, truce, bear | Only add what a storyboard check exposes: a legible black ice vs. angelic arrow impact and bear interruption/rescue silhouettes. | Storm duel, cave/truce, bear ambush and aftermath plates. |
| 4–5 · Recovery and camp | Bear-fur blanket, water cup, and hide-rack prop crops only if needed for close-ups. | Keep the recovery cave and camp set. |
| 7–9 · Heaven, home, Joren | Check the Joren story-to-battle costume/injury handoff and the homestead’s interior/exterior continuity before ordering new art. | Michael’s office, Heaven approach, Alric’s living room, cave ledge, homestead, corresponding portraits. |
| 10 · A Weapon | Interior palace stair with sealed grey door and two distant seraphim silhouettes; Azrael blindfold and golden-chain overlay with a release VFX. | Lavish chamber and neutral Azrael/Michael. |
| 11–12 · Homestead and Azazel | Beam lift, wobbly table/wood peg prop sheet, forest-overlook silhouette for the overheard conversation. | Existing house plate; keep the beam, table and tools at a consistent construction stage. |
| 13–14 · Care, Toren and the gift | Ice-ringed bush insert; peacock-otter sculpture isolated prop and shelf close-up; optional handoff insert. | Cave ledge, living room, streets and sculpture shop. The story’s two silver coins remain distinct from market gold. |
| 15–16 · Kidnapped / Home | Gravity pin and ice spear FX; Azazel’s arrival; Haniel’s bow confrontation; an embrace/release frame that keeps the canon outcome visible. | Both tower plates, existing cave set, neutral portraits and training sprites. |
| 17 · The Nature of Judgement | A short sequence of distinct action beats: office confrontation, bridge crossing/break, banquet collision/aftermath, Uriel/Gabriel intervention, Father rises. Use clearer angle changes for motion; avoid five static stand-offs. | Bridge and banquet plates in both damage states; damaged Michael and Azrael boss variants. Do not illustrate an invented private conversation afterward. |

**Portrait additions, not replacements:** Azazel (dry amusement / concern / focused), Azrael (stern / tired / gentle; blindfold variant), Gabriel (open grin / serious), Father (resting eyes / awakened / stern). Make an on-model check between book portraits, sprites and cutscene inserts; keep Joren's injuries in the chapters where they belong.

## P2 · Make 30 outings feel distinct without buying 30 backgrounds

Start with **8 shared location plates**, with roomy edges for portrait/mobile crops:
1. Forest trail fork with washout and exposed roots.
2. Fallen tree roots and shaded verge.
3. Forest roadside camp/forgotten shrine clearing; dress separately with crates or shrine.
4. Cliffside market steps and baker’s row, including a clear staging pocket for people.
5. Cliffside side lane/gate with room for a cart or small group.
6. Damaged caravan stop on the forest road.
7. Homestead creek bank, low wall and field edge, with separate crop positions.
8. Homestead hillside/treeline; optional alternate dressing for lone grave or temporary bandit camp.

**Reusable NPC portrait sheet:** traveling musician (same person in forest and square), wounded messenger and receiving relative, elderly guardian, lost/curious child with distinct outfits plus parent, vendor pair, elderly shopper, traveler (angel/demon variants), and a poacher/outlaw portrait. The weakened demon can use the traveler base with a wounded pose. Do not introduce named antagonists or permanent allies.

**Prop/overlay sheet:** fiddle and case, sealed letter, snapped wheel, groceries, rope/supplies, collapsed cart/wagon crate, anonymous shrine carving, fishing rod/fish, flowers and worn marker, glowing crystal, sealed chest, branch handhold, rain/mud, bandit lookout tents and camp smoke. These cover the different choices without needing unique event illustrations. For the camp's three waves, reuse two campsites with altered foreground dressing and readable battlefield silhouettes. A poacher silhouette is optional; the working build uses an existing thug.

## P3 · Polish the gameplay presentation

- [x] **Six-fighter action poses:** add roughly 4 per fighter (attack/cast, guard, struck, low-HP or KO) onto a consistent baseline. Reuse existing idle sprites. Prioritize Haniel’s light arrow/ward, Asmodeus’s black ice/hellfire, Alric’s hammer, Joren’s sling, Azazel’s crimson fire/demonic cover, and Azrael’s gravity/scythe/angelic healing. Keep human techniques grounded and distinct from magic.
- [x] **Shared effects:** black-ice shard/shatter, hellfire ember, light arrow, angelic heal/ward, gravity distortion, scythe arc, demonic smoke, hammer impact and sling trail. Build recolorable effects where appropriate; preserve attack colors and silhouettes.
- [x] **Item/UI icons:** start with 12 silhouettes for shared food, healing supply, gold, supply bundle, training, hunt, market, explore, and four gear families (weapon, focus, armor, accessory). Add distinct Smithy stock icons only after this base set reads well. No text baked into images.
- [x] **Production specs:** export backgrounds as 16:9 WebP plus a labeled safe crop; keep interactive props away from the outer edges. Use transparent portraits and PNG sprites/effects, match facing and ground contact, and verify both dark and light backdrops. Preview at 1280×720 and mobile portrait/landscape before final import. Track each new file against its scene or data ID.

**Suggested first art batch:** Wolf and lynx, three Part 6 plates, Haniel’s three signing poses, and the peacock-otter prop. Those give visible improvements across story, optional fights and dialogue before making dozens of outing illustrations.
