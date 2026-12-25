# EventSheet Theme + Editability Guide

> Updated 2026-08. A designer-friendly **visual theme editor** (live preview + grouped
> token controls) ships as the **Theme Editor dialog**, and it now covers the marks the
> sheet learned to draw while an opened script was being taught to read like an event
> sheet - see "What a theme reaches now" below.

This editor uses Godot-native resources instead of runtime CSS. The goal is still the same as a Construct-style theme.css workflow: designers can duplicate a theme package, tune tokens, reload the editor, and keep shipping reusable presets.

![The same sheet under the bundled Dracula theme - background, event lanes, region tint, group chrome, and accent all come from one swappable token package](images/theme-dracula.png)

![The same kind of sheet under the default Match Editor look in a light Godot editor: the lanes, the head band and the accents take the editor's own light colours, so nothing needs choosing for a light editor](images/theming-lead-light.png)

Current additions on top of the model below:

- **View ▸ Sheet theme** lists "Match Editor (default)" plus the bundled presets and every theme
  in your project's own `res://eventsheet_themes/` folder, the one this sheet wears ticked - no file
  dialog needed for the common case. The Theme Editor's save dialog starts in that folder.
- **A sheet saved as a resource carries its theme; a sheet saved as a script does not.** A script
  (`.gd`) is plain code, and nothing about how it looks is ever written into it. So a theme, a lane
  split, an object-column width or a Density picked for a script is kept in this project instead
  (in the editor's project metadata, per script path) and put back when the script is opened again.
  A script is never marked changed for it, and **Match Editor (default)** lets go of all of it. The
  Theme Editor's **Apply to Sheet** keeps a theme from a saved file for the script, in the same
  place; a look with no file yet is worn until the script is closed, so save it to a file to keep it. A theme switch, Apply
  included, is never an undo step: undo is for the sheet's content.
- **The Theme Editor edits one theme file.** Its title names the file ("Theme Editor - nord_copy.tres")
  and gains "(changed)" the moment a swatch moves. **Ctrl+Z** and **Ctrl+Shift+Z** step the swatches,
  **Revert** goes back to the file, and the **Theme** field at the top of the form switches to another
  theme without closing the window. Closing the window, or switching theme, with changes asks to
  Save, Discard or Cancel, the way Godot asks for a changed scene. The question appears over the window,
  which stays on screen until you answer: Cancel leaves it as it is, Discard puts the file's colours back and
  closes it.
  - The **Theme** field lists every theme with a swatch of three stripes (its sheet colour, accent and text) and the folder it lives in
    (Godot's drop-down has one text column, so the folder shares the name's line). A tooltip gives the file,
    and one sentence under the field says what the open theme is and what Save does to it.
  - **Save** (or **Ctrl+S**) writes the file the window opened, and every sheet wearing it repaints.
  - **Save As...** makes a new file from what you see, and the window then edits that file.
  - A starter that comes with the plugin, or a theme in `res://demo/`, is never written: the window offers
    **Save a Copy...** instead, which starts in `res://eventsheet_themes/` with a free name, and puts the
    open sheet on the copy.
  - Match Editor has no file. Change a swatch and it becomes an untitled theme; **Save As...** asks where to
    keep it.
  - Godot renumbers the blocks inside a `.tres` every time it saves one, so two saves of the same
    values give the same text only when those numbers are ignored; every value is the same.
- **Right-click a theme file in the FileSystem dock and choose Edit in Theme Editor** to open the window
  on it. Double-clicking a theme is left to Godot, so the Inspector keeps editing it.
- **View ▸ Sheet theme ▸ Use For Every Sheet** names the sheet's theme file as the project's default
  look, kept in the Project Settings entry `eventsheets/theme/default_theme`. A sheet that chose no
  theme of its own wears it; a sheet's own theme always wins. Choose it again to take it off, or clear the
  setting in Project Settings. While a project theme is set, the first entry of the Sheet theme menu reads
  "Project theme: <name>" in place of Match Editor.
- **Every colour has a Dark value and a Light one.** The colours a theme has always held are its dark
  colours, and its file keeps every line it had. A block of the theme (`event_style`, `condition_style`,
  `action_style`, `reading_style`, `chrome_style`, `manual_style`) can also hold `light_colors`, a dictionary
  of token name to colour that names only the colours given a light value of their own. The sheet wears the
  side that matches Godot's editor theme and changes over when you switch Godot; **Preview** above the sample
  sheet in the Theme Editor changes only the sample sheet.
  - A theme opts in to a light look by holding at least one light colour, or by ticking **Follow the editor
    in light** (`follow_editor_greys`). A theme that does neither is drawn in a light editor exactly as it is
    in a dark one, so every theme saved before light colours existed looks as it did.
  - Every colour and size is one row of a tree you can filter by name. A click on a swatch, or Enter on
    its cell, opens the colour picker. A row's tooltip says what it does and the lines it writes.
  - **auto** in the Light column means the theme holds no light colour: its tooltip says whether it is the
    same as Dark or worked out from the editor. Pick a colour there and it becomes the theme's own. A right
    click on a colour (or the Menu key, or Shift+F10) offers **Same in Both**, **Give Light Its Own** and
    **Work It Out From the Editor**.
  - Godot's warning icon beside a value says its words would read under the bar on their ground (4.5 to 1
    for sentences, 3 to 1 for marks and badge letters); its tooltip gives the ratio. Nothing blocks a save.
  - **Recolour All** has a background, an accent and a text colour for dark and for light; the light accent
    moves with the dark one until you pick it on its own, so one accent still works. **Recolour** fills both
    columns at once as one undo step, and anything you change by hand afterwards stays yours. **Reset**
    puts the default look's six colours back, and nothing changes until Recolour.
  - An older build that opens a theme saved with light colours reads every other value and drops the light
    ones the next time it saves, so keep a theme with light colours in a build that knows them.
- The built-in default is **Godot-adaptive**
 (`EventSheetGodotTheme.adapt_to_editor`):
  with no theme assigned, the sheet derives its colors from your editor theme so it looks
  native in any Godot skin.
- Newer semantic tokens include `object_label_color`, `value_highlight_color`,
  `cell_hover_color`, `invert_marker_color`, `gutter_background_color` and
  `gutter_text_color` (the left strip with its line and event numbers), and `behavior_accent_color` (the ⚙ behavior
  banner/tab accent).
- **Published functions** (a behaviour pack's own Actions / Conditions / Expressions) are tinted by which
  KIND they are, through nine tokens. Each role has an ACCENT and a BADGE background:
  `ace_action_accent_color` / `ace_action_badge_background_color`, and the same pair for
  `ace_condition_*` and `ace_expression_*`. The accent is the one with reach - it drives that role's
  badge text and the name's tint, so changing it re-skins the whole role.
  `verb_row_tint_strength` (0.0 - 0.4) additionally washes the WHOLE row - and
  the description caption's band - in the role's colour. It ships at **0.0**: a published function is an
  ordinary event row, and tinting every one of them turned a pack into a wall of coloured blocks.
  Raise it if you want the kinds colour-coded, higher on a pale sheet where a faint tint disappears. `verb_chip_background_color` and
  `verb_chip_foreground_color` paint the action-lane chips (`gives back <type>`, `waits`, `static`,
  `internal`, featured); the quieter chips are mixed from that pair. All nine bundled presets set
  them, so copy one as a starting point rather than beginning from the palette defaults.

## What a theme reaches now

![The event-number margin retinted through the style tokens, so the gutter follows the theme like everything else](images/themed-gutter.png)

Until recently a theme stopped at the row shells and the chips in them. Everything the
"an opened script reads like an event sheet" work added - the chips on a head bar, the
coverage chip, the badge that says how often an event runs, the Script block and ⚠ code
badges, the Inspector mark on a variable (drawn as the picture of its look, in the row's own ink), the guide lines, the wash and number of a broken row,
the bubble that refuses a drop, the Object bar, the status strip, the Manual's pages - was
painted from fixed constants. A pale preset kept the plugin's own dark marks on white
paper, and the Theme Editor could not show them at all.

Three token groups now cover all of it, and they appear in the Theme Editor as their own
sections:

- **Reading marks - chips, badges, guides, stripes** (`EventSheetReadingStyle`): the plain
  chip and its word, the picker-category chip, the Inspector and constant badge plates (a
  variable row's own Inspector cue is a sliders mark, and `const` / `static` fold into its
  scope word),
  the setup and Script block and ⚠ code badges, the "or" divider between OR'd conditions,
  the ⟳ / ⌨ / ▶ badges that say
  how often an event runs, the three text tones, the tints on text and true/false values,
  the error and live-fire washes, the disabled scrim, the breakpoint dot, the bookmark
  pennant, the event-number margin's rail, the indent stops and the tree connector, the drop
  line and the refusal bubble, the swatch outline, the text-selection band, the flat wash
  every variable row wears and its scope word (`variable_row_wash_color`, `variable_row_rule_color`, and
  `variable_row_wash_end_color` for a theme that wants the wash to fade across the row - equal to
  the wash means flat, which is what every bundled preset ships), and how strongly a hovered
  variable lights up its other uses.
- **Bars around the sheet - Object bar, status strip, tab title** (`EventSheetChromeStyle`):
  the Object bar's section headings, its ⚠ on a flagged entry, the wash it throws over the
  rows that use the object you point at and the grab dots on them, the status message and the
  red it turns, the row address, the unsaved ●, and the file path beside a sheet's name; and the whole minimap
  column down the right of a long sheet: its sunken ground, the box over the part you are looking
  at, one tint per kind of event (trigger, every-tick, function, group, comment, script block, the
  rest, and a disabled row), the marks for a bookmark and a flagged row, and the band a group
  paints from its own row to its last.
- **Manual pages** (`EventSheetManualStyle`): the page's paper, its headings, its quiet words,
  the highlight behind a search hit, the contents pill for the page you are on, a deprecation
  note, and the rule under a table's header.

![The Theme Editor's token form scrolled to its new groups: Bars around the sheet, with the Object bar's wash and grips, the status message and the red it turns, the unsaved dot and the file path - and Manual pages below it, where a token left clear means "follow the editor"](images/theme-editor-new-groups.png)

![The Theme Editor open on the Dracula preset, scrolled to the Bars around the sheet card: the Object bar's rows, the status strip, and the minimap column's tints - each swatch carrying Dracula's own palette rather than the plugin's default](images/theme-editor-token-rows.png)

Every Manual token starts with **no opinion** (alpha zero), which means "follow the editor".
A reader who never picks a theme keeps help that looks like the rest of their Godot editor;
give a token an alpha and it takes over.

The bundled themes follow that rule too: only a theme that gives the Manual a paper of its own (High Contrast) also states the Manual's heading, quiet-word and rule colours. The others leave them clear, because a dark theme's near-white heading on a light editor's page - or a pale theme's dark one on a dark editor's - would be a heading nobody can see.

Two surfaces stayed as they were on purpose. A negated condition's `not` mark already had its
own token (`invert_marker_color`) - one red for "this condition is turned around", wherever it
appears. And the debugger's hit-count chips in the event-number margin are lens chrome
rather than sheet paint: they are drawn over whatever the row is and deliberately do not
follow the theme.

## Core model

- `EventSheetEditorStyle` (`.tres`) is the active installable theme package.
- `EventSheetEventStyle` owns sheet/event/group/comment/interaction tokens.
- `EventSheetElementStyle` owns condition/action entry tokens.
- `EventSheetReadingStyle`, `EventSheetChromeStyle` and `EventSheetManualStyle` own the three
  groups above.
- The chrome outside the canvas (the Object bar, the status strip, the Manual) has no path
  back to a sheet, so it reads the active theme through `EventSheetActiveTheme`: the dock
  publishes the style whenever it changes, a panel reads the tokens when it paints.
- The theme tokens above are the single source of truth: the live editor paints every row
  from them via the renderer (there are no per-row scenes to edit).

## Editing flow for designers

1. Duplicate `res://demo/themes/designer_template_theme.tres`.
2. Optionally duplicate `res://demo/themes/designer_template_theme_manifest.cfg` so the package keeps its token notes.
3. Edit the `.tres` resource in the Inspector for structural tokens such as sheet background, group/comment styling, and hover/selection fills.
4. Use the Theme Editor dialog's live preview for lane and chip styling - it is the visual preview path, since rows are painted by the renderer and there are no per-row scenes.
5. Save the resource.
6. Assign the style to `EventSheetResource.editor_style` or load it from the dock's View menu.

## Switching themes

![The dock's View menu open with Sheet theme highlighted, its submenu beside it listing Match Editor (default) - ticked - above the bundled presets: Catppuccin Mocha, Classic Sheet, Designer Template, Dracula, Editor Native, Gruvbox Dark, High Contrast, Mockup Slate, Monokai, Nord, Soft Light and Solarized Light.](images/view-sheet-theme-menu.png)

- In the EventSheet dock's **Menu ▸ View**:
  - **Sheet theme**: pick a bundled preset for this sheet; the active one is ticked.
  - **Load Theme**: pick an `EventSheetEditorStyle` resource.
  - To clear a per-sheet override, pick **Match Editor (default)** under **Sheet theme**.
  - **Reload Theme**: reload the active style from disk.

### Bundled example themes

These themes are bundled in `res://demo/themes/`:

- `high_contrast_theme.tres` - accessibility-focused contrast preset
- `soft_light_theme.tres` - softer default for long authoring sessions
- `designer_template_theme.tres` - neutral starting point meant to be duplicated
- `designer_template_theme_manifest.cfg` - token/package template for designer installs
- plus popular presets: `catppuccin_mocha`, `dracula`, `gruvbox_dark`, `monokai`, `nord`, `solarized_light`

Two more ship inside the addon, in `res://addons/eventsheet/themes/`:

- `mockup_slate_theme.tres` - the slate look the design mockups are drawn in
- `classic_sheet_theme.tres` - **Classic Sheet**, for a reader coming from another event-sheet
  editor: bordered event cards on a slightly lighter ground, numbers in a margin outside them,
  bold group bars, green pinned local-variable rows, a blue plate before every object name, values
  in bold and disabled actions struck through, and a 40 / 60 lane split. It is an ordinary theme
  resource like every other - duplicate it and change anything you disagree with.
- `editor_native_theme.tres` - **Editor Native**, the sheet drawn to sit inside the Godot editor:
  tinted condition and action lanes, cards with a one-pixel edge, 24 px rows, a 92 px object column,
  a note-card comment and a filled gutter on the selected event. It is the one bundled theme with
  `follow_editor_greys` on: its greys are rebuilt from the running editor's base colour, so it is
  dark in a dark editor and light in a light one, and its colours swap to their light partners on a
  light editor. Following only ever touches a token still at the value the starter shipped with - a
  colour you change is yours and stays put. Untick **Follow the editor in light** (`follow_editor_greys`) in the Theme Editor to
  freeze it as saved.
  It also turns on `toolbar_text_labels`, which lays the toolbar out as words (Sheet, Save, Add
  Event, Add Condition, Add Action, Find, Sentences) until you pick a layout yourself under View >
  Text labels, and states `active_tab_edge_color`, the accent line along the top of the open sheet's
  tab. Every bundled theme draws that edge in its own accent; set it clear to keep the tab exactly
  as the editor draws it.
  A group head reads the same in every theme: one line, with the description beside the name.

The native look also brought tokens for marks the sheet is learning to draw (type colours, word
colours, the Shared sheet line, the inner-class block, badges, links). The ones that re-colour something
older default to clear, and clear means "exactly as before", so a theme you saved earlier keeps its
look. Every bundled theme states all of them from its own palette: numbers in its green, text in its
orange, true/false in its blue, vectors and the Shared sheet line in its teal, colours in its pink, enums
and the comment edge in its yellow, lists and the inner-class block in its purple - each checked to
read at 4.5:1 or better on the surface it is drawn on (7:1 in High Contrast), with light values in
the light themes. The rows at the head of a sheet (its class line, variables, Shared sheet lines) are
filled with the theme's own row colours, so a light theme is light there too.

## Density: the six numbers that decide how much room a row gets

Colours are one question, spacing is another, and the two are chosen separately. Six tokens on the
theme resource hold the whole of a sheet's breathing room:

| Token | Where it lives | What it decides |
| --- | --- | --- |
| `minimum_row_height` | event style | how tall an event row is before its text asks for more |
| `horizontal_padding` / `vertical_padding` | condition + action cell styles | the air inside a cell, beside and above its text |
| `event_block_gap` | event style | the gap opened before an event or group that starts a new block |
| `sub_event_indent` + `sub_event_rail_line` | event style | how far a sub-event steps in, and whether a rail line is drawn down its parent's step |
| `condition_object_column_width` / `action_object_column_width` | event style | the fixed object-name column (0 = the text flows after each name) |
| `event_card_border_width` + `event_card_gutter_gap` | event style | the border round a whole event, and the margin kept for its number |

**Menu ▸ View ▸ Sheet theme ▸ Density** picks one of three starters, and ticks the one this sheet's
spacing already matches:

| | Compact | Comfortable (default) | Spacious |
| --- | --- | --- | --- |
| Row height | 28 | 32 | 36 |
| Cell padding (h · v) | 8 · 2 | 8 · 3 | 10 · 5 |
| Between events | 7 | 10 | 14 |
| Sub-event indent | 18, no rail | 28 + rail | 32 + rail |
| Object column | 130 | 96 | 120 |
| Event card border | none | 1 px | 1 px, held 2 px off the gutter |

Comfortable is what a fresh theme already wears. Compact is exactly what the editor shipped with
before the tokens existed, one click away for anyone who liked it that way.

Picking a density copies its six numbers onto a **duplicate** of the sheet's own style, so every
colour that style states survives untouched and a starter shared by two sheets is never edited in
place. A sheet still on **Match Editor** gains a style of its own at that moment: it looks identical
the instant it happens, and simply stops re-deriving its colours from the editor theme afterwards.

### Writing your own density starter

A starter is an `EventSheetDensityStyle` `.tres` in `res://addons/eventsheet/themes/density/` or
`res://demo/themes/density/`. Duplicate one of the three, change the numbers, save it beside them,
and it is in the menu the next time **View** opens - no code, no registration list, no restart. The
menu orders starters by row height, tightest first, so yours lands where its spacing puts it.

Nothing here is a fixed house style. The three that ship are a starting point; the tokens are
yours, and the Theme Editor edits every one of them alongside the colours.

### The event card, the gutter and the rail

With `event_card_border_width` above zero, an event is drawn as one bordered card spanning both
lanes - every row of an OR stack, the padding, the gaps between cells and the band under the shorter
lane are inside the one border, so "which event does this condition belong to" is answered by shape.
The event number stays **outside** the card, in the gutter, where a margin mark belongs, and
`event_card_gutter_gap` widens that margin. A sub-event hangs off a rail line drawn down its
parent's indent step.

All of it is paint: the card, the gutter margin and the rail reserve no width, are never measured
and are never hit-tested, so a theme that draws no card lays out identically to one that does. The
event's click target is unchanged either way - the whole card, gutter included.

### Density and Compact Rows

**View ▸ Compact Rows** stays what it always was and composes with the tokens: it is a per-user,
per-project multiplier on vertical whitespace, applied on top of whatever density the theme states.
Density is the project's choice and travels with the sheet (kept in the project for a script sheet);
Compact Rows is yours and does not.

## Custom theme import/install

- Copy a custom `EventSheetEditorStyle` `.tres` into the project.
- Keep an optional sidecar manifest/config next to it if you want token notes or package metadata.
- Use **Load Theme** and pick the `.tres` file.
- Save the EventSheet resource so the chosen theme stays attached to that sheet.

## Hot-reload behavior

- When the active style resource changes in-editor, the dock refreshes the viewport.
- **Reload Theme** forces a disk reload for external edits.
- This is the closest practical equivalent to reloading a CSS theme file while staying fully native to Godot resources.

## Row density (View > Compact Rows)

Themes retune colours; density retunes metrics. **View > Compact Rows** shrinks row padding
and block gaps to about three quarters of the default so more events fit on screen - text
size never changes, only the air around it, so readability holds. Toggle it off to restore
the comfortable default. The choice is per user and per project (editor metadata, never
committed), independent of whichever theme is active, and it composes with the editor's
display scale - a compact sheet on a HiDPI monitor stays crisp.

<img src="images/compact-rows.png" alt="The same rows twice: Comfortable above, Compact below - the compact rows take less height while every label stays the same text size." width="640">

## Reading it another way (accessibility)

The whole premise of an event sheet is that it reads. These settings keep that promise for readers
the drawn canvas alone does not reach. All four are personal - editor metadata, per user and per
project, never committed - so a way of reading follows you rather than arriving in a teammate's
checkout.

- **Every row's sentence is its accessible name.** The canvas hands the platform the selected row's
  own sentence, updated as the selection moves, so a screen reader says exactly what the row says.
  It is the same text the plain-text listing produces, assembled from the very spans the row was
  drawn with, so eyes and ears are never given two different grammars for one row.
- **View ▸ Speak This Row** reads the selected row aloud through the platform's own voice. On a
  machine with no speech installed it says so instead of appearing to do nothing.
  (The other one already existed: **F1** explains the selected row.)
- **View ▸ Reduced Motion** stops every pulse and every fade in the editor. Nothing is lost -
  a firing event still marks itself, a pointed-at button is still pointed at - it just arrives at
  once instead of over a second. Your operating system's own "reduce animation" preference is
  honoured too, so a reader who has already asked once never has to ask again here.
- **Editor Settings ▸ Eventsheets ▸ Interface** holds two more (switch Advanced Settings on to see
  them). They follow you, not the project. **Dyslexia Friendly Text** opens the letters
  and the word spaces up, which works with any font. **Reading Font Path** points the sheet at any
  `.ttf` or `.otf` already on your machine - OpenDyslexic and Atkinson Hyperlegible are the two
  usually meant. **No typeface is bundled with the plugin**: shipping one would put a font licence
  into every project for a preference most readers never turn on, so left blank the sheet keeps the
  editor's own font and simply spaces it out.

Two more things hold without a setting. A chip is never *caught* in a rectangle smaller than a
target: a one-glyph chip is drawn the size it is drawn, but the area you can press it in is at
least 24x18, claimed only from dead space (a press that lands squarely on any chip always belongs
to that chip). And the bundled **High Contrast** preset is required by the suite to have a value
for every theme token - a token added tomorrow that quietly kept the plugin's own dark default is
exactly wrong on the one theme a reader may be depending on to see the sheet at all.

Every other bundled preset is held to the same promise, in the two halves a preset is made of. The
sheet and its cells are authored: each preset's own file has to state every colour there. The
reading marks, the bars around the sheet and the Manual are derived: each preset either states them
or carries exactly what the shared rule below derives for it, so a new colour reaches all ten
presets the day it ships instead of leaving nine of them in someone else's palette.

A second gate holds every bundled theme to the states a row can be in: for each one, the sentence of each lane still reads over an error, cannot-run or firing wash, those washes are told from a plain cell, and a variable's scope word reads on its row. A theme whose hue would fail one of these is fixed in that theme (the six generated from well-known palettes carry the fix in their builder).

## Bringing an older preset forward

A preset is a `.tres` written against the tokens that existed the day it was saved, so a
new token family would leave it on the plugin's defaults. One shared rule
(`EventSheetThemeDerivation`) derives every new token from the tokens a theme already sets -
its row background, its ink, its lane colours, its accent - and three callers use it: the
bundled-preset builder, the Godot-adaptive default, and a maintenance pass over every
bundled `.tres`:

```
"$GODOT" --headless --path . --script tools/backfill_theme_tokens.gd
```

It is idempotent, so run it again after any token addition. Your own preset picks the new
tokens up the same way: load it, run the pass, save. The pass fills only tokens your file
never stated - the rule decides what "no opinion" looks like, and it decides it in your
palette rather than in EventForge's, while every value you did write is left alone.

## Theme token spec

The Construct-inspired token list and field mapping now live in the **Theme Editor**
dialog (grouped token controls with live preview), which is the canonical reference for
every named token.

## Alignment controls

For layout and stacked-lane tuning details, see:

- `res://docs/internal/SPEC-layout-alignment.md`

## CSS-like template path

True CSS is not a practical runtime format for this editor pass, but the project now provides a CSS-like workflow:

- duplicate `designer_template_theme.tres`
- keep `designer_template_theme_manifest.cfg` beside it
- edit named tokens in the Inspector the way you would edit CSS variables/selectors

This preserves the user goal of designer-friendly theming while fitting Godot’s Resource/Scene workflow cleanly.

## Use cases

- **Match the game you're making.** A horror project edits three tokens (background, lane, accent) into a muted palette so the tool stops fighting the mood board.
- **A high-contrast accessibility preset.** Bump text/background contrast tokens once, save as a package, and every teammate who needs it installs the same preset.
- **Streaming and tutorials.** A big-font, high-contrast theme makes rows legible in a 720p video - switch it on in *Menu ▸ View ▸ Sheet theme* before recording.
- **Ship the team preset in the repo.** The theme package is a folder of `.tres` files; commit it and everyone's editor matches after one pick in *Menu ▸ View ▸ Sheet theme*.
- **Kill eye strain on a late jam night.** Duplicate `soft_light_theme.tres`, warm the background and lane tokens a few clicks, and Reload Theme - the glare drops without you leaving the sheet you were mid-edit on.
- **Client demo in the room's lighting.** A projector washes out the default palette, so you Load Theme the bundled `high_contrast_theme.tres` on the spot; the accent and cell hover tokens stay readable from the back row and you switch back to your normal preset afterward.
- **Tell regions apart at a glance.** A sheet with many stacked lanes gets confusing, so you tune `region_*` tint plus `behavior_accent_color` in the package so the behavior banner and its region chrome read as one color family - grouping becomes obvious without renaming anything.
- **Onboard a non-programmer designer.** Hand them the duplicated `designer_template_theme.tres` and its `_manifest.cfg` token notes; they edit named tokens in the Inspector like CSS variables, never touch a line of GDScript, and hand back a finished package.
- **Match the studio brand.** Marketing gives you a hex palette for screenshots and store pages, so you pour those exact values into background, accent, and `object_label_color` tokens once and every captured sheet is on-brand.
- **Two themes for two hats.** Keep a calm low-contrast package for authoring long sessions and a punchy high-contrast one for pair-review calls; *Menu ▸ View ▸ Sheet theme* flips between them in a click with no file dialog.

## Corner roundness

Two integer tokens control the sheet's corner rounding, editable live in the Theme
Editor like every other token: `event_corner_radius` rounds the event BLOCK (the left
side, including the always-rounded bottom-left, uses the full radius; the right side
half of it), and `cell_corner_radius` rounds individual condition/action cells. Set
both to 0 for the classic square look.
