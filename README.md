<p align="center">
  <img src="docs/images/logo-crest.png" alt="Totemruf logo" width="128">
</p>

<h1 align="center">Totemruf</h1>

<p align="center">
  Place totems with a single gesture – ring menu and totem bar for shamans on <b>WoW Forever</b>.<br>
  Version 1.0.0-beta.4 (beta) · tested with WoW Forever 1.60.1 (build 71346, interface 16001)
</p>

> **Hobby project.** Totemruf is made in my spare time. It is carefully tested but may still contain bugs. If you notice something, please let me know – see [Bug reports and feedback](#bug-reports-and-feedback).

[Deutsch](README.de.md) · **English**

---

## Contents

- [What is Totemruf?](#what-is-totemruf)
- [Screenshots](#screenshots)
- [Installation](#installation)
- [Quick start](#quick-start)
- [Usage](#usage)
- [Totem sets](#totem-sets)
- [Key bindings](#key-bindings)
- [Settings](#settings)
- [Profiles and sharing](#profiles-and-sharing)
- [Chat commands](#chat-commands)
- [Good to know](#good-to-know)
- [Bug reports and feedback](#bug-reports-and-feedback)
- [For developers](#for-developers)
- [Author, rights and license](#author-rights-and-license)

---

## What is Totemruf?

Totemruf replaces hunting for totems in crowded action bars with a quick choice:

- **Rune Circle** – a ring menu at a fixed place. Hold the key, point at an element, release, then pick the totem.
- **Bar** – a Blizzard-style totem bar. A click on an element or set opens its totems above it.
- **Classic or sets** – either element → totem, or your own **totem sets** (e.g. Solo, Dungeon, Raid, PvP) with 1 to 8 totems.
- **Utility spells** – Totemic Call, Totemic Recall and Call of the Elements at the ring and in the bar.
- **Durations** – the remaining time of placed totems, right in the ring and in the bar.
- **Ranks** – optionally every learned rank of a totem, not only the highest.
- **Profiles** – settings and sets as profiles, also for several characters, shareable as text.
- **English and German** – every text in both languages.

Totemruf changes **none** of your Blizzard key bindings and makes no decisions for you: every key press or click places at most one totem, as the game rules require.

---

## Screenshots

### Rune Circle

|                                  Set choice                                  |                                 Totems of a set                                 |                              Classic: elements                               |
| :--------------------------------------------------------------------------: | :-----------------------------------------------------------------------------: | :--------------------------------------------------------------------------: |
| ![Rune Circle with the choice of four sets](docs/images/ring-set-choice.png) | ![Rune Circle with the totems of the set Solo](docs/images/ring-set-totems.png) | ![Rune Circle with the four elements](docs/images/ring-classic-elements.png) |
|         Every set with its own icon; the star marks the active set.          | The set icon in the center, the totems around it. Unlearned totems show a lock. |     Earth, water, air and fire. The utility spells sit outside the ring.     |

The small key caps (R, T, F, G) show the bound field keys 1–4 (up to 1–8).

### Bar

|                                  Horizontal with sets                                  |                               Horizontal, classic                                |                                        Vertical                                        |
| :------------------------------------------------------------------------------------: | :------------------------------------------------------------------------------: | :------------------------------------------------------------------------------------: |
| ![Horizontal bar with sets and an open totem row](docs/images/bar-horizontal-sets.png) | ![Horizontal bar with the four elements](docs/images/bar-horizontal-classic.png) | ![Vertical bar with a totem row opened to the side](docs/images/bar-vertical-sets.png) |
|                    The totem row of the chosen set opens above it.                     |                      The small numbers show a totem's rank.                      |                   The row opens to the side, the set name below it.                    |

The Totemruf logo sits on the left: a click collapses and expands the bar. The utility spells follow after the divider on the right.

---

## Installation

1. Download the ZIP from the project page.
2. Extract it into `World of Warcraft/_forever_/Interface/AddOns/`. Afterwards the folder `Interface/AddOns/Totemruf/` with the file `Totemruf.toc` must exist.
3. Start WoW Forever and enable **Totemruf** in the AddOns list of the character selection.

Updates work the same way: replace the old `Totemruf` folder. Your settings are kept.

---

## Quick start

After installing, the Rune Circle is shown in the middle of the screen and works with the mouse right away.

1. Type `/totemruf` in the chat or click the Totemruf button at the minimap. The settings window opens.
2. Under **General**, pick the design: **Rune Circle** or **Bar**.
3. Pick the display: **Classic** (element → totem) or **Sets**. A standard profile with the sets Solo, Dungeon, Raid and PvP is already there.
4. Under **Key bindings**, bind **"Open ring / bar"**, e.g. to the middle mouse button.
5. Move the ring or bar where you like it (*General → Size & position*) and choose under *Ring* or *Bar* whether it is shown only with the key, on mouseover or always – done.

---

## Usage

### Rune Circle

| You do …                                                               | … and this happens                                    |
| ---------------------------------------------------------------------- | ----------------------------------------------------- |
| **Hold** the key, **point** at an element (or set), **release**        | The ring with its totems opens.                       |
| Hold the key again, point at a totem, release – or simply **click** it | Exactly this totem is placed.                         |
| Just **tap** the key                                                   | The ring stays open and works with the mouse.         |
| **Right click** on the ring                                            | Cancel – or, with "Stay in the ring", one level back. |
| Release in the center or outside                                       | Cancel, nothing is placed.                            |
| Click a utility spell outside the ring                                 | Totemic Call, Totemic Recall or Call of the Elements. |
| Press field key 1–8                                                    | Picks field 1–8 of the open ring – like a click.      |

The right click only acts while the mouse is over the visible ring. Everywhere else it stays your normal camera and movement button.

### Bar

- A click on an element or set opens its totem row above it (vertical bar: beside it). A click on a totem places it.
- **Gesture like the ring:** hold the key "Open ring / bar" – the bar appears. Point at an element or set: its row opens without a click. Release over a totem: it is placed. Release anywhere else: the bar stays open for clicking, the next key press hides it again.
- A set key with "Pick in ring" opens its set's row right away; release over a totem to place it.
- The logo on the left collapses and expands the bar. Switching sets expands it again automatically.
- **One row to page through** (*Bar → Layout*): the bar shows one element or set at a time with all its totems (up to 8), always at the same width. The arrows next to it (up: next, down: previous) or a click / right click on the first tile switch the page – with sets this also switches the active set, just like the keys "Next/Previous set".
- Field key 1–8 places totem 1–8 of the open row.

---

## Totem sets

![Sets tab: set list on the left, editor on the right](docs/images/settings-4-sets.png)

A set is a list of **1 to 8 totems** in a fixed order. The order is also the position in the ring (starting at the top, clockwise).

- **Icon and name** – a click on the icon opens the selection of Blizzard icons. "Auto" uses the icon of the first totem.
- **Totems** – click a row to change the totem. Sort with the arrows, remove with the red symbol.
- **Behavior** – what the set key does:

| Behavior         | Effect                                                                                      |
| ---------------- | ------------------------------------------------------------------------------------------- |
| **Pick in ring** | Opens a ring with the totems of the set.                                                    |
| **In sequence**  | Each key press places the next totem of the list. After an adjustable pause it starts over. |
| **All at once**  | Places the checked totems (one per element) with _Call of the Elements_.                    |

- **Active set** – the star marks the set used by the key "Active set". Switch by clicking the star, shift-clicking a set, with the keys "Next/Previous set" or with `/totemruf set Name`.
- **Active in** – with "Switch automatically", a set becomes active by itself when you enter the world, a dungeon, a raid or PvP. You can always switch by hand.
- When the set changes, the ring briefly shows the new set and the bar opens its row.

---

## Key bindings

![Key bindings tab](docs/images/settings-5-keybindings.png)

All keys can be set in the **Key bindings** tab (click a field, press a key, ESC cancels) or in Blizzard's key bindings under _AddOns → Totemruf_.

| Action                     | Effect                                                                      |
| -------------------------- | --------------------------------------------------------------------------- |
| **Open ring / bar**        | Opens the ring or the bar (hold, point, release).                           |
| **Active set**             | Uses the active set – according to its behavior.                            |
| **Next / previous set / element** | Sets: makes the next or previous set active. Classic: opens the next or previous element. Also in combat. |
| **Field 1–8** (expandable) | Picks a field of the open ring or row, otherwise a totem of the active set. |
| **Set 1–6** (advanced)     | One key per set.                                                            |

Totemruf never assigns a key by itself – you choose every key. If you pick a key that is already bound, Totemruf takes it over, just like Blizzard's key bindings do, and tells you which action lost it. Its keys are saved **for the character only** (character-specific key bindings), so your other characters keep their keys.

---

## Settings

Open the settings window with `/totemruf` or the minimap button. Every tab covers one use case. An info icon (ⓘ) at each section explains it in detail.

| Tab              | Content                                                                                                                                                                             |
| ---------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| **General**      | Design, size and position, display (classic/sets), show (durations, ranks, tooltips, call animation), interface (minimap button, Blizzard totem bar), settings window (size, font). |
| **Ring**         | Show (only with the key / on mouseover / always), behavior after placing, utility spells at the ring with position.                                                                 |
| **Bar**          | Show, totem row after placing (close / fade / keep open), size, spacing, orientation, set names, logo, utility spells in the bar.                                                   |
| **Sets**         | Create and edit sets (see [Totem sets](#totem-sets)).                                                                                                                               |
| **Key bindings** | All keys in one place.                                                                                                                                                              |
| **Profiles**     | Choose, create and share profiles (see [Profiles and sharing](#profiles-and-sharing)).                                                                                              |

<details>
<summary><b>Screenshots of all tabs</b></summary>

|                      General                       |                         General (scrolled)                          |
| :------------------------------------------------: | :-----------------------------------------------------------------: |
| ![General tab](docs/images/settings-1-general.png) | ![General tab, scrolled](docs/images/settings-1-general-window.png) |

|                     Ring                     |                    Bar                     |
| :------------------------------------------: | :----------------------------------------: |
| ![Ring tab](docs/images/settings-2-ring.png) | ![Bar tab](docs/images/settings-3-bar.png) |

|                         Bar (appearance)                          |                       Profiles                       |
| :---------------------------------------------------------------: | :--------------------------------------------------: |
| ![Bar tab, appearance](docs/images/settings-3-bar-appearance.png) | ![Profiles tab](docs/images/settings-6-profiles.png) |

</details>

The screenshots show the German or English interface depending on the game language.

**Move it:** under _General → Size & position_, check "Edit position", drag the ring or bar with the mouse, click "Lock position".

**On mouseover:** ring or bar stay invisible until the mouse is over their place. The invisible area still takes clicks.

---

## Profiles and sharing

- A **profile** holds sets, design, display, behavior and utility spells. Several characters can use the same profile.
- **Not** in a profile: size, position, minimap button, language and key bindings. Someone else's profile never moves your ring and never changes your keys.
- **Standard** comes with recommended sets for Solo, Dungeon, Raid and PvP. "Recommended sets" restores them at any time.
- **Export** turns the active profile into text to copy (Ctrl+C). **Import**: paste a text with Ctrl+V, check the preview, apply. An import always creates a new profile and is only read as data, never run as code.

---

## Chat commands

| Command                                       | Effect                                                     |
| --------------------------------------------- | ---------------------------------------------------------- |
| `/totemruf`                                   | Open the settings.                                         |
| `/totemruf set <name or number>`              | Choose the active set.                                     |
| `/totemruf theme runes \| bar`                | Switch the design.                                         |
| `/totemruf language de \| en \| auto`         | Choose the language (takes effect after `/reload`).        |
| `/totemruf preview [earth\|water\|air\|fire]` | Preview of the ring.                                       |
| `/totemruf close`                             | Close an open ring.                                        |
| `/totemruf scan`                              | List the recognized totems and utility spells in the chat. |
| `/totemruf info`                              | Client and addon information – useful for bug reports.     |
| `/totemruf debug`                             | Extra messages for troubleshooting on/off.                 |

---

## Good to know

- **One press, one totem.** WoW does not let addons cast several spells automatically in a row. That is why "In sequence" places one totem per key press and "All at once" uses Blizzard's spell _Call of the Elements_.
- **In combat** ring, bar, keys and sets work normally. Settings that change secure buttons (design, profiles, editing sets) are applied after the fight.
- **Durations in combat:** the client does not hand totem durations to addons in combat. Totemruf therefore remembers each totem's duration once you have placed it out of combat and keeps counting with it in combat. If a totem is destroyed in combat, Totemruf only notices after the fight.
- **Shamans only:** on other classes Totemruf stays inactive – no ring, no bar, no minimap button.
- **Dark style:** under *General → Display → Style* ring and bar switch from bronze to a flat black-and-grey look (thin frames, plain key labels, gray logo) that sits well next to flat action bar addons. *No border* hides the grey edges as well.
- **Only learned totems** can be placed. Unlearned ones appear faded with a lock and become usable automatically once learned.
- **Blizzard's totem bar** can be hidden ("General → Interface"). _Call of the Elements_ keeps working.

---

## Bug reports and feedback

Totemruf is a hobby project. I appreciate every message – bugs as well as ideas.

**How to report a bug** (in the comments of the CurseForge project page):

1. What did you do, what happened, what did you expect?
2. The output of `/totemruf info`.
3. If WoW shows a Lua error: its text (e.g. caught with the addon _BugSack_).
4. A screenshot, if possible.

Please be patient if an answer takes a while – the project runs next to work and everyday life.

---

## For developers

The code is documented in English. Start here:

- [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) – structure, modules, data flow, secure and insecure code
- [docs/DEVELOPMENT.md](docs/DEVELOPMENT.md) – setup, conventions, tests (`python tools/run_tests.py`), textures, releases
- [docs/CLIENT.md](docs/CLIENT.md) – peculiarities of the WoW Forever client
- [CHANGELOG.md](CHANGELOG.md) – changes per version

---

## Author, rights and license

**Author:** rustybyte-v

© 2026 rustybyte-v. **All Rights Reserved.**

The **Totemruf Custom License 1.0** governs how you may use the addon. The English version in [LICENSE](LICENSE) is authoritative. The file also includes a German translation.

- **Use and customize** – You may download, install and automatically update Totemruf free of charge through authorized channels such as the CurseForge project page and app. You may use and modify the addon for personal, non-commercial use.
- **Show and review** – You may feature Totemruf in screenshots, videos, livestreams, tutorials and reviews, including monetized content. You may not redistribute the addon, claim it as your own or falsely imply that the author endorses your content.
- **Redistribution and reuse** – You need the author’s prior written permission to redistribute any part of the addon, upload it elsewhere or publish modified versions or translations. This also applies to using the code, graphics, logo or text in other projects and to commercial uses the license does not expressly permit.
- **Warranty** – The author makes no guarantee about functionality, compatibility or future updates. Statutory rights remain unaffected.

### AI use and graphics

The Totemruf logo and its variants were generated with ChatGPT’s image generation (OpenAI) and prepared for use in the addon.

The `tools/generate_media.py` script generates the other project-specific graphics. Third-party rights remain with their respective holders.

### Third-party content

World of Warcraft®, World of Warcraft®: Forever™, Warcraft® and Blizzard Entertainment® are trademarks or registered trademarks of Blizzard Entertainment, Inc. in the United States and/or other countries. Spell icons and spell names are loaded dynamically from the game client at runtime and are not distributed as part of the Software. Totemruf is an independent, unofficial fan project and is not affiliated with, endorsed by or sponsored by Blizzard Entertainment, Inc.
