# Autocomplete, and typing a row as a sentence

The plugin already knows every name your sheet can say: it compiles them all. This is about the
editor giving them back to you as you type - in the dialogs, in the rows themselves, and in the Add
picker, with one list behind all of them and one set of keys to learn.

Two features, one seam:

- **Autocomplete** offers the names a field can hold, filtered as you type. It rides the value
  fields in dialogs, the value you double-click inside a row, the name fields, the type fields and
  the file fields.
- **Quick add** lets you type a whole row into the Add picker's search box - object, verb and value,
  in any order - and press Enter.

## Contents

- [The keys](#the-keys)
- [What completes where](#what-completes-where)
- [Typing inside a row](#typing-inside-a-row)
- [Quick add: type the sentence, get the row](#quick-add-type-the-sentence-get-the-row)
- [The same field answers, as well as adds](#the-same-field-answers-as-well-as-adds)
- [Code boxes keep Godot's own completion](#code-boxes-keep-godots-own-completion)
- [For pack authors: the completions seam](#for-pack-authors-the-completions-seam)
- [Why it stays fast on a big project](#why-it-stays-fast-on-a-big-project)

## The keys

The same four, everywhere a suggestion list appears:

| Key | What it does |
|---|---|
| **Tab** or **Enter** | accepts the highlighted suggestion |
| **Escape** | closes the list and keeps exactly what you typed |
| **Up** / **Down** | move the highlight (it wraps at both ends) |
| anything else | ordinary typing - the list narrows as you go |

They are Godot's own code-completion keys on purpose. If you already write GDScript in this editor
you knew them before you met this feature, and if you do not, you learn them once and they work in
the next field along.

The list ranks best-first: the whole name you typed, then a name starting with it, then a name whose
*word* starts with it (`shader` finds `set_shader_parameter`), then a name containing it, then a hit
in the explaining line beside it. Three letters or more also match letters-in-order, so `stt` finds
`Set Time Scale`. Under three letters that tier is off - `hp` is inside half the engine's method
names, and finding all of them would bury the variable you meant.

## What completes where

| Where | What it offers |
|---|---|
| A **value** field (the `ƒx` boxes, and the value you double-click in a row) | your sheet's variables with their scope and type, the members of the class it extends, `Autoload.member` globals, the parameters your own functions declare, and GDScript's own `max()`, `clamp()`, `randf()` and friends |
| After a **dot** | just that thing's members: `hp.` offers what an `int` can do, `$Sprite.` offers that node's, `State.` offers the enum's values |
| After **`$`** or **`%`** | the open scene's node paths, and its unique names |
| A **name** field | the sheet's functions (a Call row), its signals (an emit row), node groups with how many nodes are in each, an enum's values, and the project's Input Map actions with the keys bound to each |
| A **type** field (the Sheet Type window's *Works on*, the variable dialog's `@onready` type) | the classes that make sense there - your project's own `class_name` scripts first, then the engine's - each with the editor's own icon beside it |
| A **file** field | `res://` paths, filtered to the resource type the field takes (a scene field offers scenes, a sound field offers sounds) |

A dial of a shader material completes by name in the field that asks for one. It does not complete
inside a value field, because `effect.dissolve` is a *reading* the row shows rather than something
you can write in GDScript - the code is `material.get_shader_parameter("dissolve")`, and the row is
what writes that for you.

## Typing inside a row

Double-click a highlighted value in a row and you get the same list, and the same keys, that the
dialog showing that parameter gives you. That is the whole point of there being one seam: the fast
gesture is not the blind one.

An important difference between the two kinds of field, which the popup handles for you:

- In a **value** field, accepting swaps only the word under the caret. `health + ma` **Tab** becomes
  `health + max()`, and everything you already wrote stays.
- In a **name**, **type** or **file** field, accepting replaces the field, because the field holds
  one value and you have just chosen which.

## Type what you mean

The Add window and the Quick add box run one search, so the same words give the same row in both.

- **Your own names.** A node of the open scene, a variable or a key named in the sentence is filled
  in already: `player touches coin` is Coin's On Body Entered, `add 1 to score` adds to your
  variable, `space pressed` is the key condition on Space.
- **Other words for one thing.** `delete` and `destroy` are Queue Free, `make invisible` is Hide,
  `show text` is Set Text. A quiet **Read as** line under the box names what was understood when a
  name of yours or another word was used.
- **The order.** A row's exact name first, then rows that fit the window, then the thing you named,
  then this sheet's node. A word found only in a row's help text can list it and never put it first.
- **Nothing highlighted** means no row says what you typed. Enter adds nothing until you pick one.
- **A node you name is the node acted on.** `hide coin` hides the coin with the row its class has, and is
  never aimed at another node. When the node has no row for it, nothing is added and the line says so.
  `hide that old coin` means the same coin, `reddoor` is RedDoor, and in `move player to door` the door never moves.
- **A thing that is not there** is named back to you: `hide the box` with no box adds nothing, and nor does a
  name typed half. `hide score` with only a variable of that name says it cannot be done. Quick add also
  never writes a row whose own field points at a node the scene does not have.
- **Behaviours you do not have yet** are listed beside your own rows, three at most. Picking one
  opens Add behaviour on it; nothing is added from the Add window.
- A condition that reads the input event, such as a key press, is added together with On Input.
  Under another trigger it is not offered: **space pressed** there is Key Is Down.
- In the Quick add box, a sentence that states or asks something (`player touches coin`,
  `animation playing`, `coin disappears`, `is on floor`, `button clicked`, one starting with `if`, `when`, `does` or `on`,
  or ending in `?`) is a condition or an event, also with an event selected. When none says it
  (`score increases`), nothing is added. The boxes the E and C keys open read it the same way. A
  condition joins the selected event; an event it has no room for starts after it. A sentence that
  tells something to happen (`destroy coin`, `add 1 to score`) is an action on the selected event.
- A sentence that could be either, such as `coin visible`, shows both lines under the box, each saying
  which it is. Enter takes the first, and the line under the sheet names the other. So does one word
  such as `start` with no event selected: On Ready first, then the action.
- A value keeps the letters you typed: `print "Hello!"`, `print MyScore`.
- A signal your sheet's class does not have, such as **button clicked**, is aimed at a node of the
  scene that has it.

- **A line of GDScript** works too: `velocity.y = -400` finds the row that writes that line, marked
  **from your code**, with its values filled in. In a place for actions, a line no row writes can be kept as code.

The word lists are English. The order and your own names work in every language.

## Quick add: type the sentence, get the row

Open Add action and type what you want to happen:

```text
boss fla 0.4
```

The picker reads that as three things: `boss` and `fla` are words that FIND a row, and `0.4` is a
VALUE that FILLS one. **Boss ▸ Flash white for 0.4 s** comes first, with the 0.4 already in it -
press **Enter** and the parameters dialog opens on a filled field, or press **Tab** to step into the
parameters and change one.

The rules, so it never surprises you:

- Words match in **any order**, as whole words, against any part of the row: its name, the node it is
  aimed at (a picker shelf entry's `$Boss`), its category and its keywords. Small words such as
  `the` and `my` are not asked of a row.
- A **value** is a number (`0.4`, `12`) or text in quotes (`"hello"`). Nothing else - a bare word is
  always a word, because typing `red` means you are looking for a row about red, not filling a field
  with it.
- A value lands in the **first parameter that can take it** and has not already been answered: a
  number in a number or expression field, quoted text in a text field. A dropdown, a colour swatch
  or a node reference takes none, so nothing lands somewhere it cannot be shown.
- Anything a shelf entry already chose for you - the node an effect row is aimed at, the function a
  Call row calls - is never overwritten by a value from the query.

Nothing about this is a second Add flow. It is the same picker, the same Enter, the same parameters
dialog. It is only faster than the mouse.

## The same field answers, as well as adds

A name crossing your mind is not always a row you want to add. `chase` is as often *where is Chase*
as it is *put a Chase row here* - and answering that used to mean remembering which window knows:
the Ctrl+P window for a function, Find in Project for a row, the Project Doctor for a finding, the
sheet head for a state. So the **Quick add or find** field in the toolbar answers as well as adds.

Type two characters or more and a list opens under it. Every line says **what kind of thing it is**
and **where it lives**:

![The Quick add or find field with "chase" typed: an Add row line first, then grouped answers -
States, Variables, Functions, Rows and Findings - each labelled with its kind and the sheet it
lives in](images/ask-field.png)

- **Enter still adds the row.** The first line of the list is the sentence exactly as you typed it,
  and it does what the field has always done. Nothing you already type has changed meaning.
- **Down arrow reaches the answers**, and Enter on one goes there. **Escape** closes the list and
  keeps what you typed. It is the same four keys as every other suggestion list in the plugin.
- The answers are **grouped**, and the group holding the best answer leads. Type a state's name and
  **States** is at the top; type a phrase out of a finding and **Findings** is. An exact name always
  outranks the same word found inside a sentence.
- A group shows a few and says how many it holds - **Rows - 4 of 9** - so a long list never buries
  the group under it.

What it can answer with:

| Kind | Where it comes from | What Enter does |
|---|---|---|
| **State** | the states each open sheet declares on its head | opens that sheet and goes to the `State` declaration |
| **Row** | the rows of the sheet you are reading | goes to the event, across tabs |
| **Variable / Function / Signal** | what each open sheet declares by name | goes to the row that declares it |
| **Mode** | the game's declared modes | opens the autoload that declares them |
| **Finding** | what the **last Project Doctor run** reported | opens the sheet the finding is about |

Two boundaries, both said out loud rather than guessed at:

- **Rows are the rows of the sheet in front of you.** What a sheet *declares* is a handful of names
  and is answered across every open tab; what a sheet *says* is every parameter of every row, and
  ranking thousands of sentences per tab per keystroke is how a search stops being used. So the
  **Rows** group ends in **Find "chase" in every sheet…**, which opens the Find in Project window on
  the same query - and that one really does read every sheet.
- **Findings are the last audit's, and typing never starts one.** Run **Tools ▸ Project Doctor**
  once and its findings are searchable from the field for the rest of the session. With no run
  behind it there is simply no Findings group. A finding you have since fixed still lists, so opening
  one lands you on its sheet and says the row it named is not there any more, with the reason - the
  door always tells you where it got to.

Nothing is indexed for any of this. Every answer is a read of a list the editor already holds - the
same per-sheet lists that fill the completion popups, the same collection the Find window matches
on, the same findings the Project Doctor window lists - joined when you ask and thrown away after.

## Code boxes keep Godot's own completion

A **Script block** is a GDScript editor, and it stays one: it keeps the engine's completion popup,
its icons and its keys. So does the `ƒx` value box in a dialog, which is a code editor too, and so
do the pick-filter fields. What the plugin adds to all three is the *vocabulary* - your sheet's
variables, functions, enums, parameters and host members, from the same seam every other field asks
- so a name completes the same way whichever box you are typing in.

That is also why the keys can be the same everywhere: the plugin's own popup copies the engine's
model rather than inventing a second one, and there is no second completion engine anywhere in this
plugin to disagree with the first.

## For pack authors: the completions seam

One public call answers every field:

```gdscript
EventSheets.completions_for(sheet, field_kind, prefix) -> Array[Dictionary]
# -> [{"text": "hp", "detail": "Player · Instance whole number hp = 100", "kind": "variable"}, ...]
```

`text` is what accepting inserts, `detail` is the line shown beside it, and `kind` is a stable id
naming what sort of thing it is (`variable`, `member`, `function`, `signal`, `group`, `action`,
`node`, `class`, `file`, `dial`, `enum`, `builtin`).

**`field_kind` is your parameter's own `hint`.** A parameter you ship with
`"hint": "input_action"` completes against the project's Input Map without you writing a line, and
one with a hint nobody has heard of completes with nothing, which leaves it an ordinary typed field
rather than one offering somebody else's list. Three kinds have no hint behind them and are named
directly - `"function_name"`, `"class_name"` and `"file"` - and a kind may carry an argument after a
colon, exactly as the hints already do: `"file:PackedScene"`, `"enum_value:State"`.

To answer a kind of your own (or to sharpen one the plugin already answers):

```gdscript
EventSheets.register_completion_source("my_pack.quest_id", func(sheet, _kind) -> Array:
	# Return entries, or plain Strings for the simplest case.
	return [{"text": "quest_intro", "detail": "the tutorial one", "kind": "variable"}])
```

And to put the popup on a field in a dialog of your own, with the same keys as everywhere else:

```gdscript
EventSheets.attach_completions(my_line_edit, "my_pack.quest_id")
```

`prefix` is what has been typed. For `"expression"` pass the whole text **before the caret** (`hp.`
and `hp` want different answers, and only that can tell them apart); for every other kind pass the
word itself.

## Why it stays fast on a big project

Building a list is allowed to be slow. Typing is not. So each kind's list is built **once** - the
first time a field of that kind is completed - and every keystroke after that only filters what is
already in hand. A keystroke never scans your project, opens a scene or reads a file.

The lists are dropped again at exactly the two moments an answer can change: when you **edit the
sheet** (a variable added, a function renamed) only that sheet's lists go, and when the **filesystem
changes** (a scene saved, an action added in Project Settings, a shader edited) all of them do. The
answers about the project - the Input Map, the node groups, the class list, the file list - are held
once and shared by every open tab, so ten tabs asking for the Input Map is one Input Map.

The field that **answers** rides the same contract. What a sheet declares and what a sheet says are
two more lists of exactly this kind, built once per sheet and dropped by exactly these two moments -
which is why a keystroke can join six kinds of answer and still land inside a frame. The suite pins
that with a budget, measured against a project far larger than this one.

## No walls: a greyed entry is a fix, and no result is ever empty

An entry the picker cannot honestly offer yet is never hidden. It stays listed, greyed, with the
one-line reason on it - and selecting it turns the Add button into the fix itself. A behavior-host
verb off a plain sheet offers to make the sheet a behavior; an Editor verb on a game sheet offers
to switch Tool on; a verb whose node the open scene lacks offers to add that node (through the
editor's own undo, so Ctrl+Z takes it back); a node trigger on a sheet no scene carries offers to
attach the sheet. Press the fix and the row's own dialog opens right after, as if nothing had ever
been in the way.

![The Add Event picker with a behavior-host condition selected: the description panel explains
Host Is Valid, and the dialog's confirm button reads "Make this a behavior sheet…" instead of
Add](images/picker-gate-fix.png)

A search that matches nothing is not a dead end either. The same ranker relaxes - a word that
found nothing no longer disqualifies an entry - and the nearest entries stand under a **Nearest
matches** section. Under them, **Recipes**: whole worked examples drawn from the guides' own
figures, inserted into the sheet as real rows in one undo step, ready to retune.

![The Add Event picker after a query with no exact match: a Nearest matches section listing wall
and jump entries, then a Recipes section offering a worked example from a guide](images/picker-recipes.png)
