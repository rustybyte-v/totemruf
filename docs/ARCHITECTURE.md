# Architecture

This document explains how Totemruf is organized: which file does what, how
data flows and where the boundary between secure and insecure code lies.
Read it first when you come back to the code after a while.

## Repository layout

```
Totemruf/                 the addon (this folder is what players install)
  Totemruf.toc            metadata and load order
  Bindings.xml            key bindings (all CLICK bindings of secure buttons)
  LICENSE.txt             license shipped with the addon
  Core/                   pure Lua, no game API - unit tested outside the game
  Themes/                 theme registry and the two built-in designs
  Client/                 game binding: frames, events, settings window
  Media/                  self-made textures (generated, see tools/)
tests/                    unit tests, secure snippet tests, client smoke test
  support/                test-only helpers (reference model of the gesture)
tools/                    developer tools (texture generator, designer sheet
                          import import_designer_atlas.py, test runner)
logo/PNG/                 logo exports used by the texture generator
docs/                     developer documentation and README images
```

## Layers

| Layer | Folder | Rules |
| --- | --- | --- |
| **Core** | `Core/`, `Themes/` | Pure logic and data. No game API calls (only optional ones guarded by `if`), so every module runs in plain Lua and is covered by `tests/`. Dependencies are passed in (e.g. `Catalog.Build(resolveName, resolveIcon, learned)`). |
| **Client** | `Client/` | Talks to the game: frames, events, spells, bindings, saved variables. Kept thin; decisions live in Core whenever possible. |

All files share one addon namespace `ns` (the second value of `...`). Each
module registers itself as `ns.<Module>` and is used by later files in the
load order of `Totemruf.toc`.

## Modules

### Core

| File | Responsibility |
| --- | --- |
| `Core/Locale.lua` | All player-facing texts (enUS, deDE); `ns.L`, `ns.SetLanguage`. |
| `Core/Elements.lua` | The four elements, their ring direction and colors. |
| `Core/Geometry.lua` | Ring math: segments, hit testing, rank fans, satellites, screen clamping. |
| `Core/Settings.lua` | Saved-variable defaults, repair and clamping of values. |
| `Core/Catalog.lua` | Totem catalog (stable keys, spell IDs, elements); builds the ring content from the spellbook. |
| `Core/SecureSnippets.lua` | Restricted-environment code of the secure buttons and the attribute table it reads. |
| `Core/Timers.lua` | Remaining totem time, duration arc, combat-safe totem tracker. |
| `Core/Sets.lua` | Totem sets: editing, behaviors, Call of the Elements marks, macros, situations. |
| `Core/Keys.lua` | Field key actions, short key texts for key caps. |
| `Core/Codec.lua` | Safe serializer and Base64 for profile export/import. |
| `Core/Profiles.lua` | Profiles: standard profile, migration, renames, export/import. |
| `Core/Range.lua` | Reach of a standing totem: distance to its drop spot, buff fallback. |
| `Core/Combat.lua` | Combat displays: shock list and tint state, Maelstrom stacks, their settings. |
| `Core/Looks.lua` | Styles per display, places, presets ("Overall look"), dock positions. |
| `Themes/Themes.lua` | Theme registry and the "Rune Circle" and "Bar" definitions. |

### Client

| File | Responsibility |
| --- | --- |
| `Client/SpellBook.lua` | Learned totem spells and ranks from the spellbook. |
| `Client/Skin.lua` | Night look of the settings window (texture registry, 9-slice frame). |
| `Client/Dock.lua` | Reads where player frame and cast bar are (never anchors to them) and lets docked displays follow out of combat. |
| `Client/Range.lua` | Remembers drop spots, judges every standing totem every 0.2 s (guarded aura / position reads). |
| `Client/AuraStacks.lua` | Stacks of an own buff in combat: the client's aura container moves clipping windows, Lua never sees the number. Windows of lower stacks slide out at full stacks, so blue and gold never overlap. |
| `Client/Combat.lua` | Shock bar (secure click buttons) and Maelstrom display; state drivers for "only in combat", move mode. |
| `Client/Bar.lua` | The bar design (secure tiles, rows, utility buttons, fade/hover). |
| `Client/Ring.lua` | The ring design and all secure frames behind both designs; display, timers, previews, edit mode. |
| `Client/Options.lua` | Settings window frame, side bar, shared widgets, blocks (hidden while they have no effect), pages Start / Ring / Bar / Shocks / Maelstrom / General. |
| `Client/OptionsSets.lua` | Pages Sets and Keys. |
| `Client/OptionsProfiles.lua` | Page Profiles (list, actions, export/import). |
| `Client/IconPicker.lua` | Icon picker for set icons. |
| `Client/Minimap.lua` | Minimap button. |
| `Client/Effects.lua` | "Call" animation after a successful placement. |
| `Client/Init.lua` | Glue: saved variables, profile proxy, events, slash commands. |

## Startup and data flow

1. **ADDON_LOADED** (`Client/Init.lua`): `Settings.PrepareAccount` and
   `Settings.PrepareCharacter` repair the saved variables, `Profiles.Setup`
   picks the character's profile. `ns.db` / `ns.charDB` become proxies that
   route profile fields (`Profiles.KEYS`) to the active profile and
   everything else to the account/character tables.
2. **PLAYER_LOGIN**: on characters that are not shamans Totemruf stops here
   (`ns.inactive`; nothing is created, the slash command only explains why).
   Otherwise `Ring.Create()` builds all frames. `RebuildTotems()`
   scans the spellbook (`SpellBook.ScanTotems`), builds the ring content
   (`Catalog.Build`) and hands it to `Ring.SetTotems`, which resolves the sets
   (`Sets.Resolve`), writes the secure attributes
   (`SecureSnippets.BuildAttributes`), configures the set keys and lays out
   the bar (`Bar.SetContent`). `ns.ApplyTheme()` applies design and
   visibility, `Ring.ApplyPosition` scale and position.
3. **Later events** keep it current: `SPELLS_CHANGED` (new totem learned),
   `PLAYER_REGEN_ENABLED` (apply deferred work), `UPDATE_BINDINGS` (key caps,
   binding names), `PLAYER_ENTERING_WORLD` / `ZONE_CHANGED_NEW_AREA`
   (automatic set switch), `UNIT_SPELLCAST_SUCCEEDED` (totem tracker, call
   animation), `SPELL_UPDATE_COOLDOWN` (bar cooldowns).

## Secure and insecure code

WoW only lets addons cast spells through Blizzard's secure templates, and in
combat only secure code may show/hide those frames or change their
attributes. Totemruf therefore splits every interaction:

```
key / click ──> secure button ──> restricted snippet ──> attributes on TotemrufRing
                                         │                    ("view", "element", "set", ...)
                                         └─> type/spell ──> the game casts (one spell per press)
                                                              │
watcher (OnUpdate, insecure) <── polls the attributes ───────┘
   └─> TotemrufDisplay draws the ring, timers, tooltips (may change in combat)
```

- The snippets live in `Core/SecureSnippets.lua` as strings, so
  `tests/test_secure.lua` runs exactly the code the client runs.
- No insecure code runs inside a secure click; the display follows by
  polling. Hooks into secure clicks could taint the spell cast.
- Changes to secure frames go through `Deferred()` in `Client/Ring.lua` and
  are applied after combat when necessary.
- One key press places at most one totem. "In sequence" uses
  `/castsequence`, "all at once" uses Blizzard's *Call of the Elements*.

### Combat restrictions handled in code

| Restriction | Handling |
| --- | --- |
| Secure frames are locked in combat | `Deferred()`; settings show a notice and apply after the fight. |
| Auras are refused to addons in combat ("secret") | `CustomAuraContainerTemplate` with `SetApplicationBar` fills an invisible status bar; everything else hangs on the end of its fill (`Client/AuraStacks.lua`) |
| `GetTotemInfo` and cooldowns return "secret" values in combat | Never compared (`issecretvalue`); the totem tracker uses learned durations; cooldowns use duration objects handed to the cooldown frame unread. |
| Masked textures must not use tex coords | Round icons use an inset mask and a larger texture (`ns.RoundIcon`). |

## Saved variables

| Variable | Scope | Content |
| --- | --- | --- |
| `TotemrufDB` | account | position, scales, bar layout, window size/font, language, minimap, learned totem durations, `profiles`, `profileRenames` |
| `TotemrufCharDB` | character | `profile` (name of the character's profile); legacy fields read once for migration |

A profile (`Profiles.DEFAULTS`) holds design, display mode, behavior options,
utility spells, sets, active set and automatic switching.

## Tests

- `tests/run.lua` loads every non-Client file of the TOC plus
  `tests/support/SelectionModel.lua` and runs the `tests/test_*.lua` suites.
- `tests/test_secure.lua` executes the secure snippets against fake frame
  handles.
- `tests/smoke_client.lua` loads the whole addon against a fake WoW API and
  clicks through the settings window; it catches nil calls and wiring
  mistakes, not in-game behavior.

See [DEVELOPMENT.md](DEVELOPMENT.md) for how to run them.
