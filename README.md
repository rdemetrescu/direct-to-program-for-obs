# Direct to Program for OBS Studio

A Lua script for **OBS Studio 30+**: hotkeys that put a scene **straight into
Program**, without touching the preview or the selection in the scene list.

The problem: to put "Speaker full" on air you had to select it in the preview, and
the selection in the scene list jumped there, losing your place in the slides (14,
15, 16…).

The solution: a hotkey that puts the scene **straight into Program**, without going
through the preview. The selection stays where it was.

Setup (once):

1. Add the scene name to the [script's list](#the-scripts-scene-list). There may be
   several scenes, each with its own key.
2. In **Settings → Hotkeys**, type `Direct to Program` in the **Filter** field. Each
   scene shows up as `Direct to Program: ‹scene› (keep preview)`. Set the key
   there (e.g. F12 or a Stream Deck button).
3. Recommended: in the gear next to the **Transition** button, uncheck
   **Swap Preview/Program Scenes After Transitioning**.

Example of use:

```
Talk 15 on air, you peek at 14/16/17 in the preview with the arrows
[hotkey]     → Speaker full goes on air; the preview stays where it was
arrows       → keep peeking at 16, 17…
ENTER        → the preview's slide goes on air
down arrow   → next slide, and so on
```

The hotkey uses the current transition (e.g. fade), just like ENTER.

On **Linux with Wayland**, OBS hotkeys only work with its window focused.

Made for fixed scenes, whose names do not change. To use it with a scene generated
by [Sequence to Scenes](https://github.com/rdemetrescu/sequence-scripts-for-obs), turn off
that script's trail: its marks change the scene names.

If you rename a listed scene in OBS, the hotkey goes along. If the log says "Hotkey
scene not found", the listed scene no longer exists.

This is an independent project, not affiliated with or endorsed by the OBS Project.

## Requirements

- OBS Studio 30 or newer (Windows, Linux or macOS).
- Nothing else: Lua is built into OBS (no Python needed).
- Made for **Studio Mode**; outside it, the hotkey just switches scenes.

## Installation

1. Copy the script (`direct-to-program.lua`) to a fixed folder (e.g.
   `Documents/OBS/scripts`). OBS stores the file's path: if you move or rename the
   file later, you will have to add it again.
2. In OBS: **Tools → Scripts → `+`**, and pick the file.
3. Select the script in the list on the left to see its options on the right.

After updating the `.lua` file, click **↻ (Reload Scripts)**.

The screens, hotkey names and log messages are in English or Portuguese (Brazil).
By default they follow the language of the OBS interface; to fix one, use the
**Language / Idioma** option at the top of the script's screen. Hotkey names
change the next time **Settings** is opened.

**Before the first use**, back up your collection (**Scene Collection →
Duplicate**) and test on the copy.

## The script's scene list

The script has its own list, on its screen, and only acts on the scenes in it, one
per row. Use the list's own buttons to add (**+**), remove, edit and reorder, and
type the name exactly as in the OBS scene list, with accents and upper/lower case.

If a name matches no scene, a ⚠️ warning shows right below the list. The row stays
there, so you can fix it or create the scene later. The warning is checked when the
list is edited and when the script is selected. A repeated scene leaves the list by
itself, also with a warning.

If you rename the scene in OBS, the list follows by itself. The Scripts window may
keep showing the old name until you edit the list, select another script and come
back, or reload the scripts; this does not affect how it works.

## Where to see the log

- **Tools → Scripts → Script Log**: a window that can stay open on the side and shows
  at once what the script writes.
- The same messages go to the general log: **Help → Log Files → View Current Log**.

## Common messages

| Message | What to do |
|---|---|
| Hotkey scene not found | The listed scene no longer exists. Fix the name in the list or remove the row. |

## Reporting bugs

Open an [issue](https://github.com/rdemetrescu/direct-to-program-for-obs/issues) with what you did, what
you expected and what happened. Include the OBS version, the operating system and the
messages from the [log](#where-to-see-the-log).

## Use of AI

This script was developed with the help of Claude (Anthropic), which wrote much of the
code, tests and documentation. The author defined the features and behavior and
tested the script in OBS Studio.

## Development

The script is a single file, ready to load in OBS, but its texts come from
`locale/` (one `.ini` file per language). `tools/sync.py` copies them into the
script, between the `-- >>> BEGIN` and `-- <<< END` marks: do not edit that part in
the script. After changing `locale/`, run:

```
python3 tools/sync.py           # updates the script
python3 tools/sync.py --check   # only checks (also run on every push)
```

and click **↻ (Reload Scripts)** in OBS. The check also reports texts missing in a
language and `%s` that differ between languages.

To release a version, add its section to `CHANGELOG.md` (`## [1.2.0] - date`), then
tag it (`git tag v1.2.0`) and push the tag. The Release workflow writes the version
into the script and publishes it with the changelog notes.
