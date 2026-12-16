# Development

How to work on Totemruf: setup, conventions, tests, textures and releases.
For the structure of the code see [ARCHITECTURE.md](ARCHITECTURE.md), for
facts about the game client see [CLIENT.md](CLIENT.md).

## Setup

- **Editor:** any editor works. With VS Code, install the *Lua* extension
  (LuaLS by sumneko). The repository's `.luarc.json` sets Lua 5.1 and the
  WoW globals, so hover docs and type checks work out of the box.
- **Python 3** with `pip install lupa pillow`:
  - `lupa` runs the Lua tests outside the game,
  - `pillow` generates the textures.
- **Game:** WoW Forever (see [CLIENT.md](CLIENT.md)). For a test in game,
  copy the `Totemruf/` folder to
  `World of Warcraft/_forever_/Interface/AddOns/`.

## Conventions

- **Language:** code, comments and developer documents in US English.
  Player-facing texts only through `Core/Locale.lua` (enUS and deDE, both
  complete).
- **File header:** every Lua file starts with a comment block: path, purpose,
  responsibilities, important constraints (secure code, combat).
- **Docs:** public functions and data types carry
  [LuaLS annotations](https://luals.github.io/wiki/annotations/)
  (`---@param`, `---@return`, `---@class`); local helpers at least a one-line
  `---` comment.
- **Layers:** game API calls belong in `Client/`. Logic that can be tested
  without the game belongs in `Core/` and gets unit tests.
- **Secure code:** restricted snippets live in `Core/SecureSnippets.lua` (or
  next to their frame in `Client/Bar.lua`) and are covered by
  `tests/test_secure.lua`. Never hook into secure clicks; follow the secure
  state by polling instead.
- **Combat:** anything that changes secure frames goes through `Deferred()`
  (`Client/Ring.lua`). Never compare values that may be "secret" in combat;
  check them with `issecretvalue` first.
- **No automation:** one key press places at most one totem.
- **Bindings:** Totemruf never assigns keys itself; only a key the player
  picks in the key capture replaces its previous action (with a notice). Keys set in Totemruf are saved with
  `ns.SaveTotemrufBindings()` (character-specific bindings).
- **Style:** 4 spaces, LF line endings, UTF-8 (`.editorconfig`). Locals over
  globals; the only globals are the saved variables, frame names and the
  slash command.

## Tests

```
python tools/run_tests.py
```

| Suite | What it checks |
| --- | --- |
| `tests/run.lua` (Lua 5.1 and 5.4) | Unit tests of `Core/` and `Themes/` plus the secure snippets (`tests/test_*.lua`). |
| `tests/smoke_client.lua` (Lua 5.1) | Loads the whole addon against a fake WoW API and clicks through the settings window. Catches nil calls, typos and wiring mistakes - not in-game behavior. |

Without Python, a plain Lua 5.1 interpreter works too: `lua tests/run.lua`
and `lua tests/smoke_client.lua`.

Add or adjust tests with every change. The smoke test's fake API knows the
client rules found so far (e.g. no tex coords on masked textures); extend it
when a new rule turns up in game.

### Testing in game

1. Copy `Totemruf/` into `Interface/AddOns/`.
2. `/reload` picks up Lua changes. **New** files (Lua or textures) need a
   full restart of the game.
3. `/totemruf info` prints client, build and key information;
   `/totemruf debug` prints the results of ring clicks.
4. Lua errors of the client are written to
   `World of Warcraft/_forever_/Logs/General.log` (search for "Totemruf").

## Textures

All textures in `Totemruf/Media/` are generated:

```
python tools/generate_media.py
```

The script draws the ring, wedges, element symbols (`tools/element_icons.py`), frames, buttons and the scroll bar
with Pillow and converts the logo exports in `logo/PNG/` into game textures.
It writes 32-bit uncompressed TGA files with power-of-two sizes. When adding a
texture, add a function to the script, call it from the `__main__` block and
remember that the game only finds new texture files after a restart.

## Releases

1. Update the version in `Totemruf/Totemruf.toc` and `CHANGELOG.md`.
2. Run `python tools/run_tests.py` and test in game (out of combat and in
   combat).
3. Build the ZIP with `python tools/build_zip.py`: it writes
   `dist/Totemruf-<version>.zip` with the folder `Totemruf/` at the archive
   root (only the addon folder, no development files).
4. Unpack the ZIP into an empty `Interface/AddOns/` and start once with fresh
   saved variables.
