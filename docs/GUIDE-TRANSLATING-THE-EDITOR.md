# Translating the editor into your language

The event sheet editor speaks English by default, and every piece of its interface - buttons,
menus, tooltips, dialogs, the getting-started screens - can be translated by dropping in one
plain CSV file. No code, no registration step, no rebuild.

This page is about translating the EDITOR itself. Translating your GAME's text (the strings
your sheets show players) is a different feature - see GUIDE-TRANSLATING-YOUR-GAME.md.

## Add a language in three steps

1. **Create the file.** Make a folder called `eventsheet_translations` at your project root
   (next to `project.godot`) and put a CSV file in it - any name, for example `french.csv`:

   ```csv
   keys,fr
   Save,Enregistrer
   Add Event,Ajouter un événement
   Add Condition,Ajouter une condition
   ```

   - The first column is the English text exactly as the editor shows it.
   - Every other column is one language, named by its locale code in the header
     (`fr`, `es`, `pt_BR`, `ja`, ...). One file can carry many languages.
   - A cell you leave empty simply keeps its English text - translate at your own pace.

2. **Pick the language.** There is nothing to pick in the plugin: it follows Godot's own
   **Editor Settings > Interface > Editor > Editor Language**, so when that is a language your
   files provide, the plugin speaks it (a regional code such as `de_AT` finds the `de` column).
   If you want the plugin in another language than the editor, type its code into the Editor
   Setting `eventsheets/interface/language_override` (or call `EventSheets.set_editor_language`).

3. **There is no step 3.** An explicit choice is remembered per user, per project -
   it never touches your project files or version control.

## Getting the full list of English strings

Run the extraction tool and it writes a ready-to-fill template containing every string the
editor currently shows:

```
"$GODOT" --headless --path . --script tools/extract_editor_strings.gd
```

Output: `eventsheet_translations/eventsheet_editor_strings.template.csv` - rename the second
column's header to your locale code and start filling cells. A COMPLETE ready-to-fill
template (every key the shipped languages translate, second column empty under a placeholder
`xx` header) also ships at `addons/eventsheet/translations/TEMPLATE.csv` - copy it, rename
the header to your locale, and fill.

The plugin ships eight translations out of the box, so it speaks nine languages in all.
English is the built-in source language, and
`addons/eventsheet/translations/` carries `fr.csv` (French), `es.csv` (Spanish), `it.csv`
(Italian), `de.csv` (German), `ko.csv` (Korean), `ja.csv` (Japanese), `ru.csv` (Russian), and
`zh_CN.csv` (Simplified Chinese), each translating the everyday surface (toolbar, menus,
dialogs, the getting-started screens, the tour). They are why the plugin already
follows the editor into those languages - and the files to copy when starting your own.

Those eight are kept COMPLETE, not sampled: every string the editor asks to translate has a row in
`TEMPLATE.csv`, every shipped locale carries the same key set, and no cell is left blank. The suite
gate that holds them there (`tests/editor_l10n_coverage_test.gd`) reads the plugin's own scripts -
BOTH halves of it, the editor folder and the engine folder, because a user-visible sentence does not
care which one it lives in - so a new message that never reached the CSVs fails the run instead of
quietly showing English in every language. If you keep your own locale file in `eventsheet_translations/`, diffing it against
`TEMPLATE.csv` after an update is the whole "what is new to translate?" answer.

Two conveniences make drop-ins painless: translations **hot-reload** - drop, edit, or delete a
CSV and the catalogs re-read on the editor's next filesystem scan, with open UI re-translating
live (no restart) - and the language follows Godot's editor language, so there is no switch of the
plugin's own to look for.

## Translating an addon pack

Packs localise the same way (the Construct lang.json idea): put a `translations.csv` in the
pack's folder - `eventsheet_addons/<pack>/translations.csv`, same shape, one column per
locale - and its vocabulary follows the editor language everywhere it shows: picker rows and
tooltips, viewport sentences, trigger chips. The keys are the pack's ENGLISH display strings:
display names ("Take Damage"), descriptions, and display templates with their `{slots}` kept
verbatim ("take {amount} damage" translates as one key; every row using it follows). Ids,
categories-as-ids, and the compiled GDScript never translate. Pack files hot-reload like the
editor's own, and a pack can only ADD messages - it can never re-word the editor UI. The
bundled Health pack ships one as a working example.

## Where translation files are picked up

Both folders are scanned, so your translations survive plugin updates:

- `res://eventsheet_translations/` - YOUR files, at the project root (recommended).
- `res://addons/eventsheet/translations/` - files bundled with the plugin.

Ready-made Godot `Translation` resources (`.translation` / `.tres`) in those folders work
too; their `locale` property names the language.

## For addon and extension authors

Everything you show through a Control (a dialog you build, a button you add) translates
automatically - the whole dock shares one translation domain. For the rest:

- `EventSheets.translate(text)` - translate any string you draw or format yourself. It is a
  pass-through in English, so calling it costs nothing and makes the string translatable
  forever. Route every user-facing string of a new feature through it.
- `EventSheets.register_translation_file(path)` - ship translations WITH your pack (any
  folder), merged live into the language catalogs.
- `EventSheets.available_languages()` / `EventSheets.set_editor_language(locale)` - the
  same choice for a script. `set_editor_language("")` forgets the saved choice and goes back
  to following Godot's own editor language.

Your ACE `display_name`s, descriptions, and Custom Block kind titles already flow through the
translation layer in the picker and menus - shipping a CSV whose keys are those English names
localises your whole pack. **Never translate ids** (`ace_id`, `kind_id`, provider ids): they
are compatibility contracts; only display strings localise.

## The rules the system keeps for you

- **English is the default.** A fresh install shows English; no file, no setting needed.
- **English is the fallback.** An untranslated (or newly added) string shows its English
  source instead of a blank or a key.
- **Dropping in a file IS the registration.** If a file provides a locale, the plugin uses it
  whenever Godot's editor language is that one. Deleting the file goes back to English.
- **Your language choice is personal.** It lives in your per-user editor state, never in the
  project - teammates each pick their own.
