# Playtesting on Android

There is no public Android release or hosted playtest link for this branch.
For a phone-only development test, install the official
[Godot Android editor](https://play.google.com/store/apps/details?id=org.godotengine.editor.v4).
[Download the playtest branch ZIP](https://github.com/daygofire4321-coder/Horseman-verse-RPG/archive/refs/heads/arc1-progression-balance.zip),
extract it, then import `project.godot` and tap **Play**. This is an editor
workaround, not a standalone APK. See [Godot's Android editor guide](https://docs.godotengine.org/en/stable/tutorials/editor/using_the_android_editor.html).
Desktop saves are not automatically copied to the phone.

For a browser playtest, use matching Godot export templates and export the
project as **Web** using the Compatibility renderer and single-threaded
export. Under **Resources**, export all resources and include `*.json` in
the non-resource filter so FileAccess can load story, shop and encounter data.
Host the resulting folder over HTTPS and open its `index.html` in Chrome.
Tap once to let the browser play audio. Browser saves are separate from
desktop saves and scoped to the browser and site; they may not survive
private browsing or clearing site data. See [Godot's Web export guide](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_web.html)
and [export resource options](https://docs.godotengine.org/en/stable/tutorials/export/exporting_projects.html#resource-options).

## Opening duel
On a short screen, the First Duel uses smaller portrait cards and a
scrolling combat log so the attack buttons stay in view. This also applies
to the older bear and Cliffside story battle controls. If you downloaded
the project before this change, import the updated branch ZIP to get the fix.
