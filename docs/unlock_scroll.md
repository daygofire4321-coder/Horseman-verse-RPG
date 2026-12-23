# Unlock scroll

A brief, nonblocking parchment banner appears for newly usable characters and alternate forms, newly discovered Secret Subchapters, and Blades practice fighters after opening completion. The ornaments are Azrael and Azazel. Simultaneous awards queue rather than replacing each other.

The UI observes successful save commits and uses the existing roster gates. It creates no save fields, doesn't announce restored/migrated progress, and shows Chapter Select achievements only when they durably unlock something new. The notification takes no input, auto-dismisses after 2.65 seconds, and respects Reduced Motion.

See `tests/unlock_scroll_test.gd` for progression, compact and desktop UI, real click-through, save migration, repeated replay, and Blades practice coverage.
