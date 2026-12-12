# Changelog

All notable changes to Totemruf. Versions follow
[Semantic Versioning](https://semver.org/); dates are YYYY-MM-DD.

## [Unreleased] - 0.8.0-dev

First feature-complete version, not yet released.

### Added
- Rune Circle design: element -> totem ring with hold/point/release, click
  selection, right click back/cancel, utility spells at the ring, rank fan.
- Bar design: element or set tiles with totem rows, horizontal or vertical,
  own size, spacing, logo option, set names, rank columns.
- Totem sets (1-8 totems): pick in a ring, one per press in sequence, or all
  at once via Call of the Elements; own set icons; active set with automatic
  switching by situation (world, dungeon, raid, PvP).
- Key bindings: open ring/bar, active set, next/previous set (also in
  combat), field keys 1-8, one key per set; key capture in the settings.
- Visibility per design: only with the key, on mouseover, always; totem row
  after placing: close, fade, keep open.
- Remaining totem time in ring and bar, also in combat.
- Profiles with a standard profile (recommended sets), copy, rename, delete,
  export/import as text.
- Settings window organized by use case, with info texts in English and
  German, scrolling pages, window size and font options.
- Minimap button, call animation, Blizzard spell tooltips, option to hide
  Blizzard's totem bar.

### Fixed
- Error flood in combat caused by secret values (totem info, cooldowns).
- Round icons showed square edges on the WoW Forever client.

### Developer
- Pure logic in `Core/` with unit tests; secure snippets tested in plain Lua;
  client smoke test with a fake WoW API.
- Code documented with LuaLS annotations; architecture and development docs.
