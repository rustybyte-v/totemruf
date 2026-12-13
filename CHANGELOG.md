# Changelog

All notable changes to Totemruf. Versions follow
[Semantic Versioning](https://semver.org/); dates are YYYY-MM-DD.

## [1.0.0-beta.4] - 2026-12-13

### Added
- **One row to page through** (Bar -> Layout): the bar shows one element
  or set at a time with all its totems, at a fixed width. Blizzard-style
  arrows with the page number, or a click / right click on the page tile,
  switch the page; with sets the page is the active set. Works in combat.
- **Dark style** (General -> Display -> Style): ring and bar in a flat
  black-and-grey look with thin frames, plain key labels and a gray logo,
  to match flat action bar addons; option "No border" hides the grey edges
  as well.

### Changed
- The keys "Next / previous set" are now "Next / previous set / element":
  with the display "classic" they open the next or previous element (ring:
  its totem ring, bar: its row or page), also in combat. Existing key
  bindings stay.
- Remaining time in the totem ring: the number now sits on the darkened
  totem icon instead of a plate below it, so it no longer overlaps the
  center, neighboring totems or key plates.
- `/totemruf info` lists everything a bug report needs: Totemruf version,
  client, design, profile, sets and their behaviors, visibility and keys.

## [1.0.0-beta.3] - 2026-12-13

### Added
- **Bar gesture** like the ring: hold the key, point at an element or set
  (its row opens without a click), release over a totem to place it. A set
  key with "Pick in ring" opens its row the same way. A quick tap leaves the
  bar open for clicking.

### Changed
- In the bar design, whether the key hides the bar again now follows the
  bar's own visibility setting (before: the ring's).

## [1.0.0-beta.2] - 2026-12-12

### Added
- **Shamans only:** on every other class Totemruf stays inactive (no ring,
  bar or minimap button); `/totemruf` explains why.

### Changed
- Key bindings set in Totemruf are saved **per character**
  (character-specific key bindings), so they never occupy keys on other
  characters.

## [1.0.0-beta.1] - 2026-12-12

First public version, released as a beta: every planned feature is done and
tested in game, but feedback from other shamans is very welcome before 1.0.0.
Tested with WoW Forever 1.60.1 (build 71346, interface 16001).

### Added
- **Rune Circle:** element -> totem ring at a fixed place. Hold the key, point,
  release; or tap the key and click. Right click goes back or cancels. Utility
  spells (Totemic Call, Totemic Recall, Call of the Elements) at the ring,
  optional rank fan with every learned rank.
- **Bar:** Blizzard-style totem bar with element or set tiles and totem rows,
  horizontal or vertical, own size and spacing, optional logo and set names,
  rank columns, cooldowns and tooltips.
- **Totem sets** (1-8 totems each): pick in a ring, one totem per key press in
  sequence, or all at once via Call of the Elements. Own set icons from the
  Blizzard icon selection. Active set chosen by hand or switched automatically
  by situation (world, dungeon, raid, PvP).
- **Key bindings:** open ring/bar, active set, next/previous set (also in
  combat), field keys 1-8, one key per set; key capture in the settings.
  Totemruf never assigns a key by itself; a key the player picks that is
  already bound is taken over (like Blizzard's key bindings), with a notice.
- **Visibility** per design: only with the key, on mouseover or always
  (default: always, so the ring is visible right after installing). Bar totem
  row after placing: close, fade or keep open. Switching sets briefly shows
  the new set.
- **Remaining totem time** in ring and bar, also in combat.
- **Profiles:** standard profile with recommended sets (Solo, Dungeon, Raid,
  PvP), new/copy/rename/delete, export and import as text.
- **Settings window** organized by use case (General, Ring, Bar, Sets, Key
  bindings, Profiles) with explanations in English and German, scrolling
  pages, window size and font options.
- Welcome message on the first start, minimap button, call animation when a
  totem stands, option to hide Blizzard's totem bar, chat commands
  (`/totemruf`).

### Known limitations
- Totem durations in combat come from durations learned out of combat: place
  each totem once out of combat. A totem destroyed in combat is only noticed
  after the fight.
- Settings that change secure buttons (design, profiles, editing sets) are
  applied after combat.
- One key press places at most one totem (game rule).

[1.0.0-beta.4]: https://github.com/rustybyte-v/totemruf/releases/tag/v1.0.0-beta.4
[1.0.0-beta.3]: https://github.com/rustybyte-v/totemruf/releases/tag/v1.0.0-beta.3
[1.0.0-beta.2]: https://github.com/rustybyte-v/totemruf/releases/tag/v1.0.0-beta.2
[1.0.0-beta.1]: https://github.com/rustybyte-v/totemruf/releases/tag/v1.0.0-beta.1
