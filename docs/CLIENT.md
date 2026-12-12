# Target client: WoW Forever

Facts about the game client that shaped the implementation. Keep this file
up to date when a new client rule turns up.

## Version

Confirmed in game with `/totemruf info` (2026-12-11):

| Item | Value | Source |
| --- | --- | --- |
| Product | `wowf` | `.build.info` |
| Version / build | 1.60.1.71346 (Dec 7 2026) | `GetBuildInfo()` |
| Interface | 16001 | `GetBuildInfo()`, other Forever addons |
| `WOW_PROJECT_ID` | 18 | in game |
| Client folder | `_forever_` | installation |
| Lua | 5.1 (modern Classic engine) | |

## Rules found in game

| Rule | Consequence in Totemruf |
| --- | --- |
| Spells can only be cast through secure templates, one spell per hardware event (plus the global cooldown). | Secure buttons with restricted snippets; "in sequence" places one totem per press via `/castsequence`; "all at once" uses *Call of the Elements*. |
| Secure frames cannot be shown, hidden or changed by insecure code in combat. | All such changes are deferred until after combat; the ring display only follows the secure attributes. |
| `SecureActionButtonTemplate` supports `useOnKeyDown`. | Set to `false`: the spell is cast on release. |
| `GetTotemInfo`, `C_Spell.GetSpellCooldown` and similar return **secret values** in combat; addon code must not compare or test them. | `issecretvalue` checks; totem timers come from durations learned out of combat; cooldowns use `C_Spell.GetSpellCooldownDuration` + `SetCooldownFromDurationObject`. |
| There is no `Interface\CharacterFrame\TempPortraitAlphaMask`. | Own mask textures (`CircleMask`, `CircleMaskInset`). |
| Masked textures must not use tex coords ("Cannot set tex coords when texture has mask"). | Round icons: inset mask plus an enlarged texture (`ns.RoundIcon`). |
| Scroll frames do not clip child frames by default. | `SetClipsChildren(true)` on the option pages. |
| New files (Lua or textures) are only found after a full restart; `/reload` reloads changed Lua files. | Mentioned in DEVELOPMENT.md. |

## Spells

- The spellbook lists every rank with its own spell ID, e.g. Stoneskin Totem
  ranks 1-3 = 8071 / 8154 / 8155, Searing Totem ranks 1-2 = 3599 / 6363.
- A specific rank is cast with the name form `"Name(Rank N)"`.
- Forever-specific utility spells: Totemic Call (437009), Totemic Recall
  (36936). Call of the Elements (66842) exists in this client.
- Fire Nova Totem (1535) is not resolved by the client and therefore not shown.
- Blizzard's totem bar (multi-cast): action slot = 132 + totem slot (fire 1,
  earth 2, water 3, air 4) on the Call of the Elements page; confirmed earth
  134, fire 133, water 135, air 136. `SetMultiCastSpell` exists.

## In-game test log

| Date | Build | Case | Result |
| --- | --- | --- | --- |
| 2026-12-11 | 71346 | Ring: element -> totem -> release (keyboard, mouse) | works |
| 2026-12-11 | 71346 | Error flood "Addons are experiencing a large number of errors" | caused by secret values in combat; fixed |
| 2026-12-12 | 71346 | Bar: field keys with "keep open" in combat | row stays open (fixed) |
| 2026-12-12 | 71346 | Round icons without square edges | fixed with inset mask |
