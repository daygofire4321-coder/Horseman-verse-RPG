# Pale Horseman: Beyond the Page — title screen

The game starts on a dedicated home screen. Desktop puts the narrow, lightly
shaded menu in the original illustration’s right-hand sky. Portrait displays
the whole illustration above the controls. Short screens use a compact,
no-scroll arrangement; the artwork file is untouched.

- **Continue** is only available when a campaign has resumable progress. When
  both campaigns have a save, it asks which one. It uses the existing campaign
  entry paths and checkpoints rather than writing a new save at the title.
- **Campaigns** opens the existing campaign selector. **Back to Title** returns
  here. The pause menu’s title exit now returns to this screen.
- **Character Collection** is read-only. It shows Love Beyond’s current unlocked
  roster and the Blades leads reached in the opening.
- **Settings** opens the existing options overlay. Going back returns
  directly to the title. **Credits** and **Discover the Original Stories**
  link to the creator’s [YouTube channel](https://www.youtube.com/@Thepalehorsemanreads).

Opening the title, collection, settings, or campaign selector does not begin
a campaign. Love Beyond and Blades save files remain separate.

The project and player-facing branding changed from the earlier working title in December 2026. The legacy user-data folder remains `Godot/app_userdata/paleverse` on Windows/macOS and `godot/app_userdata/paleverse` on Linux, so existing saves and settings retain their location. The game content and repository name are unchanged. An already-installed Android APK must retain its previous package/unique_name and signing key on export; do not use a project-name-derived package ID for an update. The Android editor and actual APK update still require device testing.
