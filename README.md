# Direct to Program for OBS Studio

A Lua script for **OBS Studio 30+**: hotkeys that put a scene **straight into
Program**, without touching the preview or the selection in the scene list.

**The problem.** Imagine a talk presented in Studio Mode, with one scene per slide
(`Talk 01`, `Talk 02`, …) and a scene with the speaker's camera in full screen
(`Speaker full`). You go through the slides with the arrow keys in the scene list and
put each one on air with the **Transition** button or the key you gave it.

With `Talk 15` on air, you want to show the speaker for a moment. Normally you would
select `Speaker full` in the scene list and transition. But now the selection is on
`Speaker full`, far from the slides: to continue, you have to scroll back and find
`Talk 16`, in the middle of the talk.

**The solution.** Give `Speaker full` a hotkey. It goes straight into Program, while
the preview and the selection stay on the slides, ready for the next one.

Setup (once):

1. Add the scene name to the [script's list](#the-scripts-scene-list). There may be
   several scenes, each with its own key.
2. In **Settings → Hotkeys**, type `Direct to Program` in the **Filter** field. Each
   scene shows up as `Direct to Program: ‹scene› (keep preview)`. Set the key
   there (e.g. F12 or a Stream Deck button).
3. Recommended: in the gear next to the **Transition** button, uncheck
   **Swap Preview/Program Scenes After Transitioning**. With it on, the
   preview shows another scene for an instant, until the script puts it back at the end
   of the transition.

Example of use:

```
Talk 15 is on air and Talk 16 is selected in the preview
[hotkey]     → Speaker full goes on air; the preview stays on Talk 16
arrows       → look at other slides in the preview, if you want
[Transition] → the slide in the preview goes on air
down arrow   → next slide, and so on
```

The arrows need the focus on the scene list: if they stop working, click a scene there.

The hotkey uses the current transition (e.g. fade), just like the **Transition**
button. That button has no key by default; to set one, look for `Transition` in
**Settings → Hotkeys**.

If the scene is already in Program, the hotkey transitions to it again. That puts on air
the changes you made to the scene in the meantime (e.g. a camera you moved), whatever is
in the preview. This needs **Duplicate Scene** checked, as it is by default, in the gear
next to the **Transition** button; with it off, changes to the scene on air show at once.

On **Linux with Wayland**, OBS hotkeys only work with its window focused.

Made for fixed scenes, whose names do not change. To use it with a scene generated
by [Sequence to Scenes](https://github.com/rdemetrescu/sequence-scripts-for-obs), turn off
that script's trail: its marks change the scene names.

If you rename a listed scene in OBS, the hotkey goes along. If the log says "Hotkey
scene not found", the listed scene no longer exists, or the name belongs to a source and
not to a scene.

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

If you remove a scene from the list, its hotkey stops working. The key is remembered: add
the scene back and it works again. To forget it, clear the key in **Settings → Hotkeys**
before removing the scene.

## Where to see the log

- **Tools → Scripts → Script Log**: a window that can stay open on the side and shows
  at once what the script writes.
- The same messages go to the general log: **Help → Log Files → View Current Log**.

## Common messages

| Message | What to do |
|---|---|
| Hotkey scene not found | The listed scene no longer exists, or the name belongs to a source (e.g. an image) and not to a scene. Fix the name in the list or remove the row. |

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
