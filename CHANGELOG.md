# Changelog

All notable changes to Totemruf. Versions follow
[Semantic Versioning](https://semver.org/); dates are YYYY-MM-DD.

## [1.0.0-beta.5] - 2026-12-16

New looks that fit into the game interface, a shock bar, a Maelstrom Weapon
display and a tidied settings window. New files: restart the game after
updating, `/reload` is not enough.

### Added
- **Two new styles that blend into the game interface**: *Native* (ring like
  the minimap with round buttons on it, bar of plain action slots) and
  *Frameless* (soft icons and thin arcs, no plates). Both show the hovered
  totem in the middle of the ring and what is left of a standing totem as an
  arc around the icon or a strip in the slot.
- **Every display has its own style**: ring, bar and shock bar are chosen
  separately on their pages. Your current style is kept for all three.
- **Overall look** (Start): one click sets style and place of all displays -
  Bronze, Dark, Night, Native, Frameless or Player frame. Every part can be
  changed afterwards ("Your own mix").
- **Places**: shock bar and Maelstrom Weapon free, at the cast bar or at the
  player frame; the compact bar in a row, in an arc beside the character or
  at the player frame. Docked displays follow when the frame moves (out of
  combat) and can still be dragged; without that frame they stay where you
  put them.
- **Shock bar as an arc**, and two Maelstrom forms without an icon: *Plain*
  (like the cast bar, docked as wide as its neighbor) and *Arc* (beside the
  character).
- **Style "Night"** (next to Bronze and Dark): night blue surfaces with
  thin gold lines and rounded corners. "No border" works for Dark and Night. On the bar and the shock bar it is the
  "moonlight" look: icons with rounded corners and a rim in the element
  color, a soft glow under standing totems, key badges, the remaining time
  in the middle, the crest as handle.
- **New element symbols**: earth, fire, water and air redrawn; in the open
  styles and on the bar they are painted icons with a ground of their own.
- **Element pictures** (General): drawn symbols or game icons for the element
  tiles of the first ring and the bar; "Automatic" keeps symbols in the ring
  and game icons on the bar.
- **Bar form "Compact"** (Bar -> Look -> Form): tiles without names, each
  with a color strip of its element; an element tile shows the standing
  totem with its remaining time (dimmed without one). Hovering a tile opens
  its row; it closes shortly after the mouse left (out of combat).
- **Combat displays** (pages Shocks and Maelstrom):
  - **Shock bar**: Earth, Flame and Frost Shock and Stormstrike (learned
    ones) as click buttons, round or square; cooldown swipe, red = target
    out of range, blue = not enough mana. Casts only on a click, no keys
    are bound.
  - **Maelstrom Weapon**: stacks up to 5 as dots, a ring, a bar, a plain
    bar or an arc; at 5 everything glows. The game hides the buff from addons in
    combat; then its own aura container fills the display. The color at 5
    stacks can be chosen (six suggestions or any color; default gold), with
    a short preview on the display.
  - Both off by default, each optionally "only in combat"; "Move" shows
    them with a draggable cover, "Reset" puts one back.
- **Grey when too far** (General, on by default): each standing totem turns
  grey in ring and bar while you are out of its reach ("too far" on the
  compact bar). Judged by the distance to where it was placed; where the
  game hides positions (instances), by the totem's buff on you. Totems it
  cannot judge stay in color. `/totemruf info` shows the current state.

### Changed
- **New installs start with** the overall look "Frameless", drawn element
  symbols, Blizzard's totem bar hidden and the call animation off. Existing
  settings stay as they are.
- **Settings window with a side bar** instead of tabs, in groups: Start,
  Displays (Ring, Bar, Shocks, Maelstrom, each with "on" / "off"), Totems
  (Sets, Keys) and Addon (Profiles, General).
  - Every display page has the same order: behavior, look, place. Settings
    that have no effect right now are left out.
  - Choices take one line; pointing at one explains it in the help line at
    the bottom.
  - One button **Move** unlocks every shown display at once; "Done" (or a
    fight, or closing the window) keeps the new places. Each display has its
    own "Reset".
  - Ring and bar have one size each. The size of the bar used to come on top
    of the size under Start; your current size is kept (at most 200 %).
- **Settings window in a new night look** (independent of the chosen style):
  night blue, thin gold lines, rounded buttons; small logo and title in the
  head, gold headings in the WoW font, explanations in cool grey. The window
  font stays Friz Quadrata by default.
- Bar form "One row to page through" is now called "One row".
- **Clearer names and texts** in the settings window. Every page starts with
  one sentence about what it is for (no more info icons).
  - **Start**: view, extra displays, look, content and a new quick check
    "Ready?" (is the key "Open ring / bar" set, which set is active) with a
    button to the keys.
  - **General**: what ring and bar show, game interface, the new **language
    choice** (before only `/totemruf language`), this window and a **help
    button** that prints the diagnostic report (`/totemruf info`).
  - Bar: form, direction and side of the rows as buttons in one row each.
  - New names: display "Classic / Sets" -> content "By element / My sets",
    set behavior "Pick in ring" -> "Pick a totem", "Active in" ->
    "Automatically active in", key "Field 1-8" -> "Slot 1-8", tab "Key
    bindings" -> "Keys". Key bindings and settings stay as they are.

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

[1.0.0-beta.5]: https://github.com/rustybyte-v/totemruf/releases/tag/v1.0.0-beta.5
[1.0.0-beta.4]: https://github.com/rustybyte-v/totemruf/releases/tag/v1.0.0-beta.4
[1.0.0-beta.3]: https://github.com/rustybyte-v/totemruf/releases/tag/v1.0.0-beta.3
[1.0.0-beta.2]: https://github.com/rustybyte-v/totemruf/releases/tag/v1.0.0-beta.2
[1.0.0-beta.1]: https://github.com/rustybyte-v/totemruf/releases/tag/v1.0.0-beta.1
