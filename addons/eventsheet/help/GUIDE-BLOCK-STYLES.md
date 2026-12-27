# Block Styles - How To Read Every Row

Every block on an event sheet follows one visual grammar: **icons carry KIND, words carry
MEANING, and the two lanes carry the covenant** - branching on the left, effects on the right.
This page is the field guide: each block style, what it looks like, what it is for, and how it
behaves. Hovering any row always shows the exact GDScript behind it.

![Several styles at once: the identity bars, a state-machine reading with diamond badges, and sentence rows](images/code-patterns-lifted-machine.png)

![The patterns as rows: an On ready chain with two Waits, Every 2 to 5 seconds, Toggle, Move toward, turn toward, wrap, bob and within distance](images/pattern-verbs.png)

## The icon legend

The round badges in the icon column are the sheet's alphabet - each is drawn as crisp SVG art
at every zoom:

| Badge | Meaning |
| --- | --- |
| ⟳ (amber) | runs every tick (On Process / On Physics Process) |
| ▶ (green) | runs once (On Ready and other one-shot triggers) |
| ⌨ | fires from input |
| ➜ | a signal fires (triggers and published signal rows) |
| ◆ (blue) | a state - you are looking at a state machine |
| ƒ | a computed check - this value comes from a function, not a variable |

## Head bars - what this file is, before any event

Above the first event sit the bars that answer "what am I looking at?", each collapsed to one
readable line:

- **The head bar** names the object (its `class_name`, else its scene's root node, else the
  file) with its class icon and the scene it lives in. On a behavior pack it names the pack and
  its version; on an autoload it wears the globe and says `autoload (global)`. A chip at its end
  says how much of the file reads as events - `96% reads as events · 3 script blocks ▸` - and
  clicking that chip walks the blocks that stayed code, one per click.
- **Folders** hang under it: `Variables`, one per `@export_group`, `Triggers this pack
  fires`, and `Global variables used here` on a sheet that touches a project global.
- **A behaviour, a global or any other file of a pack has none of these.** It reads in its file's
  own order under the title row an edited sheet has - `SineBehavior  Behaviour · extends Node` -
  and its facts are in the hover of the name.
- **The Input head bar** appears on a file that names any control - `this script uses 4 actions -
  jump, move left, move right, fire · Project ▸ Input Map` - with each control's real bindings
  under it, and a ⚠ on one the Input Map does not have.

## Event rows - the workhorse

![Dragging the boundary between the condition and action lanes: the guide line runs the whole sheet, not just the row](images/divider-guide.png)

Two lanes: **conditions left, actions right**. The trigger leads the condition lane with its
tempo badge; more conditions stack below it; actions list down the right. Sub-events indent one
level per nesting - the canvas indent IS the code's tab. Actions read as sentences
("Set variable score to 0", "Add wave[1] to score") and unmatched calls read object, then what it
does ("TreeItem ▸ Set Collapsed ( true )"). Every event is numbered down the left margin, and the
number is what a bookmark, the Find bar and a Doctor finding all print.

## Identity bars - what this sheet IS

![The head at rest: the enum as one sentence, with the sheet head's bands above it](images/prelude-blocks-closed.png)

Three definition blocks wear the accent band, a left accent edge, and half again the height of
a content row, so they can never be mistaken for one:

- **The head**: one band per line the file opens with, in reading order and always visible -
  the name (bold, with the base class's own editor icon), `extends`, `@icon`, `@tool`, the `##`
  description, an autoload's project entry, a behaviour's host binding, the variables kept
  between runs. Each band states one fact, carries the one control that writes its line
  (`change…` on `extends` is the host picker, the icon swatch a file dialog, `@tool` a switch,
  the description edits in place) and echoes that line at its right edge. Nothing folds: the
  head is its lines, the way the file is, and a `+ add` row under the stack offers only the
  lines this sheet could have and does not. A prelude line carrying an error still surfaces,
  marker and all.
- **Host** (behavior sheets): the `host` variable row names the node this behavior acts on, once -
  the generated `_enter_tree` that binds it draws no row of its own.
- **Enum**: closed, a sentence - "State is one of PATROL, CHASE or FLEE" (long enums say
  "and N more"). Open, one row per value with its number (`PATROL = 0 · default`) and an
  Add value footer. The state list a state machine runs on is a definition, so it gets the bar.

One rhythm across every block that collapses: **a readable line at rest, a list when you lean in**,
one arrow between the two, remembered per row.

## Declare rows - collections as structure

A multi-line dictionary or array declaration is one **Declare** action - a chip header
("Declare waves · Dictionary - 3 entries") with one single-cell row per entry. Entries edit
in place (double-click) or through the Add / Edit / Remove Entry menu; the braces exist only in
the file. Works in function bodies and at file scope (const tables included).

## The switch block - match as rows

A structured `match` never shows code. The event's action lane carries a muted caption
("decides by state · 3 states below"); each case is its own condition/action child row. When
the subject is state-shaped (`state`, `current_state`), cases read as `◆ State: PATROL` rows.
An `if` inside a case body is a CONDITION, so it renders as a nested condition/action child
row - the guard in the condition cell, in plain words (`Can See Player` with the ƒ badge when
the check is computed; `hp < 20` as values), the effect in the action cell. Branching never
appears in the action lane, anywhere.

## The Timeline block - a schedule as rows

"at 0.0s Show Ready · at 1.0s Show GO · at 1.2s Start Round": a muted caption on the event
("timeline · 3 steps") and one child row per beat - the WHEN in the condition cell, the WHAT in
the action cell. Compiles to the await-chain a GDScript author would write; the whole block
suspends, so it lives inside a trigger event (the same rule as Wait). Insert ▸ Timeline adds
one; right-click a beat for "Add Step…".

## Variable rows

One sentence, in this order: **scope word, plain type word, name, value** - `Instance number
speed = 200`, `Constant number MAX_HP = 100`, `Static number spawned = 0` (which adds
`shared by every Player`), `Local text name = ""` inside an event, `Global number Score = 0` on
an autoload, `Field number price = 0` on a Resource script. The type reads in plain words
(number, whole number, text, boolean, vector, color, `list of text`, table, object, scene, any)
with Godot's own spelling one hover away, the value is tinted, and a colour is a live swatch you
can click. Expression defaults show as code, never quoted.

An **Inspector** chip marks the variables a designer can edit; the walrus spelling (`:=`)
round-trips exactly. Right-click for Toggle Constant, Save Choice... (persists via
`user://remembered.cfg`), Add setter / Add getter, grouping, and rename-everywhere. A setter
reads as an `➜ On <name> set` trigger under the row and a getter as an expression block.

## Signal rows

The ➜ badge (bright for a published trigger, dimmed for an internal signal), the friendly name,
one field cell per value the signal passes, and the action lane stating the one thing the left
lane hides: `emits state_changed`, or `internal`.

In an opened plain script the row takes the trigger shape instead - `➜ On Died`, `➜ On Hit  body` -
because there every declared signal simply IS one of the file's triggers, with the values it passes
as chips beside it. "internal" names a distinction only a behavior pack has.

## Function blocks - what this sheet can be asked to do

![A pack's published function read as an event: On function take_damage with its input as a typed line under it, its conditions and actions beside it, and no func signature anywhere.](images/define-rows.png)

A function reads as the trigger it is. Its head is one line in the CONDITION lane - the function
icon, then `On function jump`, the name as written with no object name before it - and each input
is a line of its own under it: the parameter icon, the input's name, its type as written (`height`
`float`). That lane answers "when does this run?" and a function's answer is "when it is called".
Its body is ordinary event rows one level in. Whether it is an action, a condition or an expression,
what it hands back and its flags are said by the name's hover card, never by a word on the row.

An unpublished helper collapses to one line: `ƒ name(params) → return · function - N lines`, and
the helpers gather under one closed **Helpers** folder. The same ƒ marks computed-check guards,
so the symbol teaches once.

## Comments, regions, groups

Comments are their own full-width rows (Reading Mode restyles body comments as italic intent
captions).

### Nouns in a comment are doors

A word in a note becomes a **door** - underlined with a hairline, and clicked to go there - when the
project's own indexes can prove it exists. Five kinds of name qualify:

| What you wrote | What it opens |
| --- | --- |
| `$Sprite`, `%HealthBar` | that node, selected in the Scene dock |
| a function this sheet publishes | that function's row |
| a state this object declares (`PATROL`, or the word `Patrol`) | the `enum State` declaration |
| a mode the game declares | the file that declares the Mode enum |
| a sheet file name (`hud.gd`) | that sheet |

A name nothing matches stays plain prose, with no mark and no message: a door is evidence, never a
guess. Two files called the same thing means the name opens neither, and a word that merely looks
like a state ("retreat", when nothing is called that) is left alone. The lists behind this are the
same ones the completion popup offers - there is no separate scan, and nothing is looked up while
you type or while you hover.

Both spellings get doors, the `##` documentation note and the `#` private one, and so does a comment
written inside an event's action flow. **The comment itself is untouched**: doors exist while you
read the sheet in the editor and nowhere else, and the file still holds exactly the `#` or `##` line
it always did - which is what the echo at the right edge of the row is showing.

![Two comment rows with three doors - PATROL, begin_chase and begin_chase again, underlined - and one plain word, retreat, that matches nothing the project has](images/comment-doors.png)

A **region** is a `#region` / `#endregion` fence pair, and it reads as what it is in the script
editor - a fold mark. The opening fence wears a dashed `#` badge, its name in bold, its description
muted beside it, and the line the file really has echoed at the right edge (`#region Movement`).
Everything it holds sits beside a **dashed** hairline down the left edge in the theme's neutral guide
colour - the same stroke as its badge, and the dashed twin of a group's solid bracket - and no row is
pushed sideways for it. The closing fence is a slim tick whose only text is `#endregion`. Folded, the head
says how much it holds and the echo shows both fences at once: `#region Movement … #endregion`.

A region holds no local variables and has no on/off switch: it is two plain lines of a file, not a
resource. When you want those, **Turn Into Group** on its right-click menu wraps the fenced rows in a
group and drops the fences; **Turn Into Region** on a group head does the reverse. A fence with no
partner gets an amber note under it saying so, with a button that writes the missing one.

A **group** is the sheet's chapter bar, and it reads in one line: a folder mark, the title, the
description muted right beside it, and at the right edge what the group holds ("3 events · 1 local")
followed by its switch. `◍` means active on start and `◌` means off; a ring before the switch means
the group can also be switched while the game runs, which is what `Set group active` needs to reach
it. One click on either mark throws it.

Everything the group holds sits beside a **bracket** down the left edge of the body, a hairline in the
theme's neutral guide colour whatever colour the group's own head wears, running from the head's
bottom to its last row's bottom. Nested groups inset one
step each, and no row is ever pushed sideways to make room for a bracket. A group that is switched
off fades its whole body: it and its rows compile out entirely.

Folded, the head keeps its description and adds the object names inside, so you can decide whether
to open it. Scrolled inside a group, its head pins to the top of the canvas - the same title,
description, counts and switch, still clickable, with the parent chain shortened to the last two
names and the whole chain on hover.

A group's own variables read as **Local rows at the top of its body**, each echoing the `var` line
the compiler writes for it. Add one with `V` while the head is selected.

Right-click a head for the group's verbs: Edit Section… (name, description, Active on start, Can be
switched at runtime, colour), Active On Start, Can Be Switched At Runtime, Runs On, Section Color…,
Turn Into Region, Remove Section - Keep The Rows, Add Local Variable…, Open / Close Section and Open
All / Close All Sections (Ctrl+Shift+G). `G` with rows
selected wraps THEM in a new group and opens the name editor; `G` with nothing selected adds an
empty one.

## Script blocks - the honest escape hatch

Real logic that stays code wears the bright **GDScript** chip and full-strength text - the one
block style that says "this is verbatim code" (an amber ⚠ notes a line the lifter could not
structure, with the reason on hover). Prelude scaffolding never wears the chip: it reads as the
head's bands instead. If a block looks like code and is NOT marked this way,
something is wrong - report it.
