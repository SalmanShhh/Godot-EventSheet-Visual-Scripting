# Variables, Groups and the Sheet Head

Three parts of a sheet are not events: the **head** at the top (the lines your file opens with), the
**variables** under it, and the **groups** and **regions** that hold the events together. This page
is about those three, and about the two dialogs they lean on most - **Compare** and the
**parameters** dialog every row with a blank opens.

Everything here is a reading of real GDScript. A variable row is one declaration; a head band is one
line of the file; a region is two lines of the file. Nothing on this page invents a line, and every
row shown here comes with the code it compiles to, so you can check.

## Table of Contents

1. [The variable sentence](#the-variable-sentence)
2. [Scope words: where a variable lives](#scope-words-where-a-variable-lives)
3. [Globals used here](#globals-used-here)
4. [Static locals: a local that remembers](#static-locals-a-local-that-remembers)
5. [Type words, and the GDScript they write](#type-words-and-the-gdscript-they-write)
6. [The code echo and the View dial](#the-code-echo-and-the-view-dial)
7. [Add ▸ Declare: every way to give something a name](#add--declare-every-way-to-give-something-a-name)
8. [Adding a variable](#adding-a-variable)
9. [Editing a variable row on the canvas](#editing-a-variable-row-on-the-canvas)
10. [Who owns a variable](#who-owns-a-variable)
11. [Asking a question: the comparison rows](#asking-a-question-the-comparison-rows)
12. [The Compare dialog](#the-compare-dialog)
13. [Invert, or, and else](#invert-or-and-else)
14. [Picking with a test](#picking-with-a-test)
15. [The parameters dialog](#the-parameters-dialog)
16. [The sheet head, band by band](#the-sheet-head-band-by-band)
17. [What the scene adds: keeps in step, spawned by, and the sync mark](#what-the-scene-adds-keeps-in-step-spawned-by-and-the-sync-mark)
18. [The Sheet Type dialog](#the-sheet-type-dialog)
19. [Groups](#groups)
20. [Regions](#regions)
21. [Tips and common mistakes](#tips-and-common-mistakes)

## The variable sentence

![Variable rows in the one sentence: hp, a Movement group holding speed and jump_force, alive, a constant MAX_HP, a static spawned and a local dealt in the event below](images/variable-sentence-head.png)

Every variable reads the same way wherever it appears - a sheet you authored, a `.gd` you opened, a
behaviour pack, the Manual:

```
<scope>  <type>  <name> = <value>      <description, muted>
```

The spans, left to right:

| Span | What it is |
|---|---|
| gutter | empty on a variable row - only events are numbered |
| `x` badge | the kind cue for a declaration, a 15px outlined mark |
| scope word | Global, Instance, Local, Constant, Static, Field or Shared, in the theme's lilac |
| type word | number, whole number, text, boolean, vector, color, list, table, object, scene, any |
| name | bold |
| Inspector mark | only when the value is editable in the Inspector: a gear for a plain `@export`, else the small picture of the look it wears (a slider, a table grid, a menu arrow, a die for a seed, a Color's own colour, an amber "?" when the look's file is not installed). Hover names the look and the declaration line; a click opens the Variable window on the look list |
| `=` and the value | the value edits in place |
| description | muted, on the same line; it ellipsises first when the row is tight |
| code echo | the exact declaration the compiler writes, at the right edge |

So four declarations of a player script read as four rows:

| The row | The line it compiles to |
|---|---|
| `x` Instance whole number **hp** = 100 | `var hp: int = 100` |
| `x` Instance number **speed** = 200 (sliders) Pixels per second. | `@export var speed: float = 200.0` |
| `x` Instance boolean **alive** = true | `var alive: bool = true` |
| `x` Constant whole number **MAX_HP** = 100 | `const MAX_HP: int = 100` |

Two things a reader coming from the older look should know:

- **Scope and type are words, not pills.** The `const` and `static` badges folded INTO the scope
  word: a `const` reads "Constant", a `static var` reads "Static". The only boxes a variable row
  wears now are the `x` kind badge and the Inspector mark.
- **`name : Type = value` is gone from the canvas.** That spelling survives where it belongs - on
  the name's hover, and in the code panel under the rows.

A flat lilac wash and a hairline down the left edge mark every variable row, so a declaration is
recognisable before a word of it is read. Three theme colours dress it (`variable_row_wash_color`,
`variable_row_rule_color`, and `variable_row_wash_end_color` for a theme that wants the wash to fade
across the row - every bundled preset ships it equal to the wash, which is what keeps them flat).

**The order is the order you wrote them in.** The view does not sort. Drag one declaration past
another and the drop WRITES the new order into the file; **Sort A-Z** on the row's right-click menu
writes alphabetical when you ask for it. Variables never fold as a block: the only fold in the list
is a folder you made yourself, an Inspector group, which draws as a slim labelled strip over its
rows with the rows left exactly where they were.

**A folder is a folder wherever the variables live.** An `@export_group("Movement")` in a `.gd` you
opened wears the same labelled strip, over the run of members declared under it - and, exactly as in
the Inspector, the group stays in force for every member after the line that opens it, not only the
first. The rows keep their indent: a folder never pushes what it holds sideways, and the file
re-emits byte for byte, because the strip is a reading rather than a line.

## Scope words: where a variable lives

The scope is **derived**, never stored. Nothing in your sheet records "this is a Global"; the sheet
looks at what the declaration is and at what the file is, and says the word.

| Scope word | What it means | What it is derived from |
|---|---|---|
| Global | One value the whole project shares. | a member of an autoload's script |
| Instance | One per object - each copy in the scene has its own. | a member of an ordinary node script |
| Local | Lives inside the event or function it sits in. | a declaration inside an event body |
| Static local | Only this event reads it, and it keeps its value between runs. | a Local row with **Static local** ticked |
| Constant | Never changes once the game runs. | `const` |
| Static | One value shared by every copy of this object. | `static var` |
| Field | Saved in every resource made from this - a data field, not a live value. | a member of a script extending `Resource` |
| Shared | One for the whole editor, kept between sheets. | a `static var` on a class nothing is instanced of |

Those one-liners are the hover on the scope word. The Add Variable window asks the same thing as
**Belongs to** (This object, This event, The whole project) and as the ticks beside **Keyword**.

**A global reads as its owner.** A row that reaches into an autoload reads with the autoload's name
in the object column and the bare name in the sentence; the `Game.` prefix is dropped from the name
and kept where it is real code - inside expressions, and in the echo:

| The row | The line it stands for |
|---|---|
| `x` Global number **Score** = 0 (from Game) | `Game.Score` |

That echo is deliberately a reference and not a declaration: the declaration lives on the autoload's
own sheet, and echoing it here would claim a line this file does not have.

## Globals used here

A global is declared once, on an autoload, and read everywhere. So the sheet that reads one **shows
it where it is used**: at the very top, above the variables the sheet declares itself, one row per
`Game.X` the sheet names anywhere - in a parameter, in an expression, or in a script block.

```
x  Global  number  Score = 0     from Game            Game.Score
x  Global  boolean Muted = false from Game            Game.Muted
--------------------------------------------------------------- the hairline
x  Instance whole number hp = 100                     var hp: int = 100
```

The hairline under the last of them is the whole point of the block: above it is what this file
**borrows**, below it what this file **owns**.

- **Both spellings of a use are found.** A hand-written or typed `Game.Score` is one string; a row
  you PICKED files the object and the property in separate cells, and there is no `Game.Score`
  anywhere in it. The second shape is paired only when the autoload really declares that name, so a
  value cell reading `0`, or one naming a variable of this sheet, is never mistaken for a global.
- **The type and the value come from the autoload's own script**, read straight off the file - so a
  global reads the same here as it does where it lives, and a name the autoload does not declare
  reads with no type and no value rather than with an invented one.
- **The echo is a reference, not a declaration**: `Game.Score` is the form you would type in THIS
  sheet. The `var Score: int = 0` line belongs to the autoload's own sheet.
- **Editing one opens the autoload sheet**, because that is the only place the declaration can
  change. Nothing on these rows edits in place, and none of them is added to your sheet: they are a
  reading, so the file re-emits exactly as it was.
- **Two places never show them.** The autoload that declares them (its own globals are already its
  rows), and a read-only preview, whose head gathers the same list into one `Global variables used
  here` folder instead.

## Static locals: a local that remembers

A **Local** is made when its event runs and gone when the event ends - which is exactly what you want
for a working total, and exactly what you do not want for a hit counter. In the Add Variable window
turn on **Advanced**, set **Belongs to** to **This event** and tick **Static local** beside
**Keyword** (offered for a variable of an event, and only there). The row keeps its place under the
event while the value survives from one run of that event to the next:

| The row | The lines it stands for |
|---|---|
| `x` Static local whole number **hits_taken** = 0 | `var _hits_taken := 0` at class level, and `_hits_taken` wherever the event names it |

GDScript has no `static` inside a function, so there is nowhere narrower to keep such a value than
the class. The compiler hoists the declaration to a private member - the leading underscore is what
"nothing outside this event should reach for it" looks like in Godot code - and rewrites the event's
uses onto it. Words inside a printed sentence are left exactly as written: `print("hits: ", hits_taken)`
compiles to `print("hits: ", _hits_taken)`, the sentence untouched and the value read from the member.

A `# @static_local:hits_taken` comment above the member says which row it belongs to. That marker is
what lets the file open as the row again: reopen the `.gd` and the member comes back as a Static local
row, and saving it untouched reproduces the file byte for byte. A private member somebody wrote by
hand, with no marker, stays what it always was - an ordinary variable row.

Two rules the sheet holds you to:

- **The tick is offered for the Local scope only.** A member variable wears *Static* instead (one
  value for every copy of the object); a local can never be a `static var`, so the two are never on
  screen together.
- **One event owns the name.** Two events each declaring `hits_taken` would hoist to the same
  `_hits_taken`, so the sheet declares it once and says so in a compile warning rather than writing a
  file that will not parse.

**Moving a local.** Drag a Local row onto another event and it re-scopes there - the declaration
moves, and nothing else does. Drag it onto the sheet head and it is promoted: the Add Variable window
opens on **This object** with everything the local already said filled in, so what you confirm is the new
sentence, and the local is dropped only once you do.

## Type words, and the GDScript they write

| Type word | GDScript | Example value |
|---|---|---|
| number | `float` | `200.0` |
| whole number | `int` | `100` |
| text | `String` | `"hello"` |
| boolean | `bool` | `true` |
| vector | `Vector2` | `Vector2(0, 0)` |
| color | `Color` | `Color("#ff9b3c")` |
| list | `Array` | `[]` |
| table | `Dictionary` | `{}` |
| object | `Node` | `null` |
| scene | `PackedScene` | `null` |
| any | `Variant` | anything |

A declared `int` reads "whole number" because the author said they wanted no fractions; an
undeclared `100` still reads "number". A number the file spelled with a decimal keeps it, so
`200.0` reads `200.0` and the row never lies about the literal.

A colour is always a live swatch: `var tint := Color.WHITE` reads `Instance color tint =` swatch
`white  #ffffff`, and a colour nobody has a word for reads its hex. Picking a new one writes it back
in the spelling the line already used, so a `Color.RED` stays a named constant and a
`Color(1, 0.6, 0.2)` stays numbers.

## The code echo and the View dial

At the right edge of every variable row, muted, sits **the exact line the compiler emits for that
row**. It is the emitter's own string, not a second formatter, so it cannot drift from the file.

It is coloured by a small tokeniser over eight classes - keyword, annotation, type, member, number,
string, symbol, comment - whose colours are read from your Editor Settings
(`text_editor/theme/highlighting/*`), with the sheet theme as the fallback. So it matches whatever
GDScript theme you already read code in.

- It sits at about 60% strength and comes up to full on the row under the pointer.
- It is dropped entirely on a canvas narrower than about 440px, rather than squeezing the sentence.
- Activating it opens the code panel at that line.

**View ▸ Variable rows** dials how much of the row is drawn:

| Setting | What a row looks like |
|---|---|
| sentence | `x` Instance number **speed** = 200  Pixels per second. |
| both (the default) | `x` Instance number **speed** = 200 ... `@export var speed: float = 200.0` |
| code | `x` `@export var speed: float = 200.0` |

In **code** the row IS the line: the sentence spans step aside, the echo comes up to full strength,
and the badge, the wash, the drag, the rename and the dialog are all unchanged. It is a view setting
(*Menu ▸ View ▸ Variable rows*), never a row on the sheet. Simple Mode pins it to **sentence**.

## Add ▸ Declare: every way to give something a name

A sheet names seven kinds of thing, and for most of this plugin's life each one lived on its own
menu somewhere. **Add ▸ Declare** is the one place they are all listed:

| Entry | What it opens |
|---|---|
| **Variable…** | the Add variable dialog described below, on whatever scope you used last |
| **Constant…** | the same dialog with the Constant tick already ticked |
| **Node reference…** | the same dialog with **On ready** already ticked - the `@onready var hero := $Hero` shape |
| **Resource…** | the resource declaration dialog |
| **Enum…** | drops a fresh enum row straight into its editor, ready to be named |
| **Signal…** | drops a fresh signal row straight into its editor, ready to be named |
| **Collection…** | the variable dialog on the List type, whose Items editor is the grid |

Nothing moved and nothing forked. Every entry opens the dialog its scattered sibling already opened,
and every one of those siblings, key and menu still works exactly as it did. The submenu is the place
to **find** them - the answer to "I know this sheet can name a thing, but which menu was it on".

Enum and Signal follow the beat **Add Group** uses: the row lands first and you name it in place,
because a fresh enum with no values and a fresh signal with no name are both easier to see than to
describe in a dialog.

### The Doctor hears a name nothing uses

Two advisory notes ride with this, both on the generated script that declares the name:

- **An enum value nothing ever writes** - *"Enum value Mode.HURT is declared but nothing ever names
  it"*. The corpus is every script in the project, not just this sheet.
- **A signal announced but never heard** - nothing in the project connects it, no scene wires it,
  and no row awaits it.

Both are deliberately generous, and only compiled sheet output is judged. In hand-written code an
unused name is often an offer to code not written yet, a name handed around as a string counts as a
listener, and published packs are exempt because their vocabulary exists to be used by somebody
else's project. Accusing a working game is worse than missing a tidy-up, so neither finding is ever
more than a note.

## Adding a variable

**How you get there.** Right-click the canvas and pick **Add Variable ▸ Global variable… /
Local variable… / Variable…** - "add a variable" is really three questions, and the submenu
asks the one that matters. Double-clicking a variable row, or **Edit Variable** on its menu, opens
the same window titled *Edit Variable*. With a group head selected, `V` adds one of that group's own
locals.

**Variable**, the (x) icon on the Add toolbar, opens the same window for the sheet you are on. For a value the whole
project shares, turn on **Advanced** at the foot and set **Belongs to** to **The whole project**. A
global lives on an autoload script: a new one is added to Project Settings > Globals for you, you stay
on your own sheet, and Edit > Undo takes it out again. Every global of every autoload script is offered
to the search, the variable fields and the Expressions panel, whether or not this sheet uses it yet, as
`Globals.score`.

The window is one plain form. These rows are always there:

| Row | What it is |
|---|---|
| **Name** | Enter confirms. A name already taken here is flagged under the field as you type |
| **Type** | every GDScript type under its own name with plain words beside it (`int · Whole number`, `String · Text`), then this sheet's enums. The magnifier beside it turns the list into a search box: type `whole` or `colour` or the start of a class name |
| **Class** | which class the slot takes. Shown for a node or a resource type |
| **Value** | the value the variable starts at, in the editor the Inspector would give its type: a tick, a swatch, one field per axis |
| **Description** | the muted tail of the row, and the `##` comment above the line |
| **Inspector** | the tick **Show in the Inspector**, which writes `@export` |
| **Code** | the line the compiler will write for those answers |

The **Advanced** switch at the foot shows the rest. It opens by itself when the variable you edit
already uses something behind it:

| Row | What it is |
|---|---|
| **Look** | how the Inspector draws the value (a slider, a dropdown, a file picker). **More…** opens the **Looks** window: every look the type can wear, and what the chosen one asks. Shown once **Show in the Inspector** is ticked |
| **Range** | the ends and the step, for a look that has them |
| **Group** | the Inspector folder. **More…** opens the **Inspector Section** window with Category, Subgroup and **Only names starting** |
| **Belongs to** | **This object** (one per copy in the scene), **This event** (a local) or **The whole project** (a global) |
| **Write into** | which autoload a global lands on. Shown only for **The whole project** |
| **Keyword** | ticks: **Constant**, **Static** (or **Static local** for a variable of an event), **On ready** for a value fetched once the scene is ready, like `$Player`, and **Write the type in code** for a variable placed among the events |
| **Multiplayer** | whether a synchronizer keeps the value in step (see *Keep in step* further down) |
| **On change** | the sheet function called after the value is set. **More…** opens the **When It Changes** window: show and lock rules, validation, a Field button, clamp, read-only, required, a setter and a getter |

Rest the pointer on a row's name or its field and the tooltip says what it is for. Open the Type list
and each type says what it holds before you pick one.

The **Code** line is produced by the same emitter that writes the file, so the window cannot promise a
line the compiled sheet would not write.

Three gates worth knowing:

- **The whole project** reveals *Write into* and confirms straight into that autoload, in one undo step.
- **This event** greys the Inspector tick - a local is never a property - and offers *Static local*,
  the one keyword a local can wear.
- **Constant** greys Static with it - GDScript has no `static const`.

A new variable starts on **This object**. An **edit** never moves a variable behind your back: it opens
on what the variable already belongs to.

## Editing a variable row on the canvas

| Gesture | What happens |
|---|---|
| double-click the value | edits in place, with the type word as the guide rail. A literal the type cannot hold turns amber and is refused |
| double-click anywhere else on the row | opens the Edit Variable window |
| double-click the echo | opens the code panel at that line |
| **F2** | renames the variable in place, with the count of what committing will rewrite beside the field ("renames 6 uses in 2 sheets · Enter to apply · Esc"). Enter is the full Rename Everywhere in one undo step; Esc leaves the file alone |
| hover the name | every other use of it in the same scope lights up, so you can see what reads it |
| Alt+Up / Alt+Down | reorders the declaration, writing the new order |
| drag the row onto another declaration | reorders it, or folds both into one Inspector folder; the drop writes it |
| drag the row onto a parameter's value | fills that parameter with the spelling it needs - bare for this object's own variable or a local, `Game.Score` for a global |

While the game runs, **Live Values** adds a green `now 73` chip after the initial value - after it,
not instead of it, so the declaration still reads as a declaration.

The right-click menu on a variable row:

| Item | What it does |
|---|---|
| Edit Variable | the dialog above |
| Rename Everywhere… (**F2**) | renames the declaration and every use, in one undo step. The key does it in place on the row |
| Find all references | lists every row that reads or writes it, in a results bar under the sheet, grouped by sheet with event numbers. Nothing is changed - it is the answer the rename count is counting |
| Change Type Everywhere… | retypes it and rewrites every row that sets or compares it |
| Convert Scope | moves it between Global, Local and Instance |
| Toggle Constant | `var` to `const` and back |
| Save Choice... | when it is saved - Never, Auto, Load only, Save only or Manually (the head grows a *remember* band) |
| Sort A-Z | writes alphabetical order |
| Copy as Expression | puts the name a field or a hand-written line needs on the clipboard - a global as `Game.Score`, which is the spelling that runs |
| Show in Inspector | one tick that adds or removes the `@export` |
| Inspector look ▸ | the looks its type can wear, ticked at the one it has |
| Group ▸ | the Inspector folder: **New group…**, each group the sheet has, **Group by prefix…** and **End group here** |
| Keep in Step ▸ | whether a synchronizer sends the value to the other players |
| Add setter / Add getter | the two accessor events |
| Export / Import Grid, Export / Import Translations | the spreadsheet and translator round trips, on the variables that have a table |

## Who owns a variable

The object column of a row names **the object that HAS the variable**, because that is what a reader
looks for:

| Row | Object column | Why |
|---|---|---|
| Subtract 10 from `hp` | Player | `hp` is a variable of this sheet's object |
| Set `Game.Score` to 0 | Game | the variable belongs to the autoload |
| Set the event's own `combo` to 0 | System | a local belongs to the event it sits in, and to nothing you can select |

Only the label moved. No `ace_id`, no template and no emitted line changed.

Everything that lists variables lists them by owner, in the same order - this object first, then the
globals, then the locals in view:

- **The picker's Variables group** offers the verbs in the order you reach for them - Set value, Add
  to, Subtract from, Set boolean, Toggle boolean, then the two questions, Compare variable and Is
  boolean set - and each verb names the variables it can take ("Add to · hp, speed"). A verb with
  nothing of that kind in scope says "nothing of that kind yet" before you click it.
- **The expression picker** groups the same way, shows each entry's type word and what it starts at,
  greys an entry whose type cannot go where the parameter is asking, and says under the tree exactly
  what picking it inserts ("Inserts Game.Score").
- **The Anatomy rail** reads "Instance, of Player", "Globals used here, from Game" and "Locals in
  view", each line composed by the same call the rows make.
- **The Inspector** lists every `@export` variable of the script as an ordinary Godot row, under the
  *Edit Event Sheet* button. The sheet adds nothing of its own beside them.

The two boolean verbs complete the family: **Set boolean** writes `{var_name} = {value}` with true
and false already in the list, and **Is boolean set** asks `{var_name}` plainly instead of comparing
against `== true`. Both write exactly the GDScript the older rows write.

**A name the sheet does not have says so in place.** A row naming `hpp` grows a red note under its
event - "hpp is not a variable of Player. Did you mean hp?" - with a **Use hp** button that renames
every use of it in one undo step. A verb handed the wrong KIND of variable grows an amber note
instead ("nickname is text - Add to wants a number. Set value fits."), because that line compiles and
only misbehaves - and it carries a **Change to Set value** button that swaps the verb for the one
that fits, carrying what was typed across to whatever the new verb calls it.

**And the Project Doctor says the same two things, in the same words.** `unknown-variable` (an error)
and `variable-type-mismatch` (a warning) are the row notes above, reported for every sheet the
project scan can see rather than only the one that is open - the sentences come from the same call
the canvas makes, so a problem you met on a row and a line in the report are never two problems.
`region-fence` does it for an unmatched `#region`, in the wording its own orphan note uses.

## Asking a question: the comparison rows

A comparison row shows the symbol a reader means, and the file keeps the spelling GDScript needs:

| Operator | The row shows | The file has |
|---|---|---|
| equal to | `=` | `==` |
| not equal to | `≠` | `!=` |
| less than | `<` | `<` |
| at most | `≤` | `<=` |
| greater than | `>` | `>` |
| at least | `≥` | `>=` |

Equality reads as a single `=` because a sheet row is a question, not an assignment - there is
nothing for the doubled character to disambiguate. So a row reads `hp ≤ 0` and the compiled file
says:

```gdscript
if hp <= 0:
	alive = false
```

Every operator dropdown in the plugin resolves through one list, and that list now leads with the
symbol and says it in words after: `=  equal to`, `≠  not equal to`, `<  less than`, `≤  at most`,
`>  greater than`, `≥  at least`. The token that is actually inserted sits muted beside the choice,
so the friendly wording teaches the spelling instead of hiding it.

## The Compare dialog

**How you get there.** Pick any comparison from the picker (Compare variable, Compare Values, Is
Between Values, Is Outside Range, Values Are Near, or one of the text tests), or edit a comparison
row that is already on the sheet. All of them open the one Compare window, titled **Compare a value on
Player** when the sheet is Player's.

The picker files them the way the dialog treats them: **Compare variable** sits in the Variables
group beside Set value and Is boolean set, because comparing a variable is the question that group
is for, and the other eleven live together under **Variables ▸ All comparisons**. Every one of the
twelve is still registered under its own name, so typing "begins with" or "within" finds that row
directly.

It asks the three things a comparison actually decides:

| Box | What it takes |
|---|---|
| **Compare** | any variable this sheet can name - its own, the globals it reads and the locals in scope - each with its type word and what it starts at, or *Something else…*, which turns the box into free text for any expression. Picking a global writes the `Game.Score` spelling the expression needs |
| **Is** | the operator list, with a **ranges** group at the foot |
| **To** | what to compare against |
| **And** | the other end of a range. Shown for between / not between |
| **Give or take** | how far apart two values may be and still count as equal. Shown for within ± |

Plus two ticks: **Ignore case** (text only) and **Invert**, which asks the opposite question.

The operator you pick decides which existing condition the row becomes. No id changed and no
template changed; the mapping is the whole feature:

| You pick | The row becomes | It compiles to |
|---|---|---|
| one of the six, on a variable | Compare variable | `hp <= 0` |
| one of the six, on a typed expression | Compare Values | `score + 1 > 10` |
| between   two values | Is Between Values | `(1 <= hp and hp <= 50)` |
| not between | Is Outside Range | `(hp < 1 or hp > 50)` |
| within ±   of a value | Values Are Near | `absf(a - b) <= 0.01` |

When the left side is **text**, the operator list becomes the words text uses - is, is not, begins
with, ends with, contains, is one of, matches, is empty - and each writes the text condition that
already exists for it (`.begins_with()`, `.contains()`, `in [...]`, `.match()`, `.is_empty()`).
Ticking **Ignore case** writes `to_lower()` on both sides, which is what a hand-written check does.

The row you will get stands at the top of the window and follows what you pick. Each field explains
itself in its tooltip. At the foot is one **Code** line, the line the compiler will write: it is
produced by handing a throwaway condition to the compiler, so the window cannot promise a spelling the
emitter would not use.

Editing a comparison row reopens it in the same dialog, so turning `hp ≤ 0` into `hp between 1 and
50` is one edit rather than a delete and a re-pick.

## Invert, or, and else

**Inverting flips the question when there is a clean opposite.** A condition marked Invert used to
compile to `not (hp <= 0)` and wear a mark you had to unwrap. All six comparison operators have a
clean opposite, so the row simply says - and emits - the opposite:

| You wrote | The row reads | The file has |
|---|---|---|
| `hp ≤ 0`, inverted | `hp > 0` | `if hp > 0:` |
| `state = "idle"`, inverted | `state ≠ "idle"` | `if state != "idle":` |

Same truth table, one fewer pair of brackets. **Both spellings open as the same row.** A hand-written
`not (hp <= 0)` lifts as that comparison with Invert ticked - it reads `hp > 0` on the canvas, and the
Compare dialog, the operator glyphs and the Invert tick all work on it. The row remembers that your
file wrote the long spelling, so saving it untouched re-emits `not (hp <= 0)` byte for byte.

A condition with **no** clean opposite - begins with, is on floor - is unchanged except for its
mark, which is now the word **not** in the badge column rather than a symbol.

**An OR block says "or".** Two conditions that are OR'd are separated by a small ruled `or` drawn
between them, in place of the badge every condition after the first used to wear. "or" is what sits
between two questions, not a property of one. Right-clicking an event still toggles AND / OR.

**An Else says what it follows.** An Else row says "event 9 did not run" - the number of the event its
chain starts at - because an Else several sub-events below its `if` is the classic reading mistake.

## Picking with a test

A For Each over a group that also narrows reads as the pick it is, with the family in the object
column:

| # | Conditions | Actions |
|---|---|---|
| 12 | Enemy · Pick where hp < 10 · nearest to Player first · top 3 | Enemy · Destroy |

A plain walk over everything is still a For each. This is display only: the loop compiles exactly
as it did.

## The parameters dialog

**How you get there.** Any action or condition with a blank in it - picked from the picker, or a row
whose cell you clicked.

- **The title names the object and the row**: **Player: Subtract from**. Under it stands one sentence
  saying what the row does, with a Help button beside it where the row has a page to read.
- **One row per parameter**, its name on the left and its box on the right. Rest the pointer on the
  name or the box: the tooltip says what the parameter is for, then what this kind of box takes. A
  four-parameter window reads as four rows.
- **One Code line under the rows**: the line the compiler will write for the values as typed. You can
  type in it too, and the boxes follow.
- **The Expressions list beside the form**: double-click an entry to put it in the box you are in.

What the tooltip says about a kind of box comes from a table keyed on the parameter's hint. A few of
them:

| Hint | What the tooltip says |
|---|---|
| `expression` | a number, a variable or an expression, and what is in scope |
| `variable_reference` | one of this object's variables, with its type and (while the game runs) its value |
| `color` | a colour word, a hex, or `Color(1, 0.3, 0.3)` |
| `input_action` | an action from the project's Input Map, with the keys bound to it |
| `group_reference` | a node group, with how many nodes of the open scene are in each |
| `scene_node` | a node in the open scene - drag it in from the Scene dock |
| `angle` | degrees, measured from pointing right and turning clockwise |
| `minutes_seconds` | a length of time, as `3:00` or as plain seconds |

**A choice explains itself, from wherever the choice came from.** An Input Map action reads with the
keys bound to it (`jump    Space - Gamepad A`); a node group with how many nodes of the open scene
are in it (`enemies    14 nodes in this scene`, or `none yet - added at runtime?`); a variable with
its type word and what it starts at; a true/false pair with the token it stands for. A pack's own
list can carry a line per option by declaring `note` beside `key` and `label`.

**A problem is said as you type, under the field it is about.** There are two tones. A red one keeps
**Done** off until it is fixed; an amber one is a warning, and the row can still be written:

| Tone | When | What you get |
|---|---|---|
| red | a required field left blank | "Amount cannot be left blank - the row has nothing to write." |
| red | a name that is not a variable | "hpp is not a variable of Player. Did you mean hp?" plus a **Use hp** button and an **Add hpp…** button that opens the Add Variable window on that very name |
| amber | a literal of the wrong kind | "\"ten\" is text. This needs a number. If you meant to join text, Set value can." |

Coming back from **Add hpp…**, the list has it: the dialog re-reads its catalog when it regains
focus.

**And when nothing is wrong, the window can still offer a plainer reading.** A **Set value** whose
expression only adds to (or subtracts from) the very variable it is setting - `hp = hp + 1` - offers
**read as Add to**; `hp = hp - damage * 2` offers **read as Subtract from**. One press rewrites the
row as that verb, in one undo step, and the compiled line does not change. The offer is withheld
whenever taking it would change what the row computes (`hp - a + b` is not `hp -= a + b`) or when
the expression is somebody else's arithmetic.

## The sheet head, band by band

The head is the top of the sheet, and it is **the head of your file**: one band per line the file
opens with, in reading order. Nothing folds. One fact, one control and one code echo per band.

| Band | What the row shows | The line it stands for | Its control |
|---|---|---|---|
| name | `Player`, bold, wearing the base class's editor icon | `class_name Player` | F2 or double-click renames the class everywhere |
| extends | `CharacterBody2D` | `extends CharacterBody2D` | `change…` opens the host picker |
| @icon | the swatch and the path | `@icon("res://icons/player.svg")` | `change…` opens an image file dialog |
| @tool | "runs in the editor too" | `@tool` | a switch |
| ## | the description | `## The player avatar: movement and health.` | edits in place; Enter commits |
| autoload | the singleton name, `Game` | `project.godot: autoload/Game = "*res://game.gd"` | `Project Settings…` |
| host | "acts on its parent" | `var host: Node2D · _enter_tree: host = get_parent()` | (none - it comes from the kind) |
| remember | "high_score, unlocked saved" | `@onready var __ef_save_boot: bool = _ef_load_saved()` | (the row menu's Save Choice...) |
| include | the included sheets, by file name | (no line - an include is merged at compile time) | `open` |
| keeps in step | `PlayerSync · position, hp always · nickname at spawn · every 0.05 s · seen by everyone` | (no line of the script - the `.tscn`'s `MultiplayerSynchronizer`) | `Replication panel…` |
| spawned by | `Spawner in level.tscn · from spawn_player()` | (no line of the script - the `.tscn`'s `MultiplayerSpawner`) | `select the spawner` |
| files | `user://save.dat - written`, `res://data/items.csv - read`, `asks the player to pick a file` | the row's own first line, e.g. `var __file = FileAccess.open("user://save.dat", FileAccess.WRITE)` | (none - the row itself is the control) |
| states | `Patrol · Chase · Stagger - starts in Patrol` - this object's own states, and while the game runs `current: Chase · 3.2 s` after them | `enum State { PATROL, CHASE, STAGGER }` | `Declare states…` |

Under the stack sits a muted **+ add** row offering only the lines this sheet could have and does
not: `+ add: icon · @tool · description · states`. Never autoload and never host - those come from
choosing a kind, not from adding a line. **states** is offered on every sheet that is not the game's
spine, because an object's states are that object's; a sheet that IS an autoload is the game, and
what a game has is modes. Either way what the band stands for is an `enum` plus a variable this file
declares, and the row it writes is a row you can see, edit and delete.

Three details the head is careful about:

- **Every band matches a real line, and nothing invents one.** An autoload usually has no
  `class_name` at all, so its name band shows the file name muted and echoes
  `# no class_name - the name is the autoload entry`. The include band ships with no echo, because
  an include produces no line of the file.
- **A `@tool` a kind usually carries and this file does not** still shows, with its switch off and
  the echo ghosted, so the control stays findable exactly where it is most often missing. Every
  other sheet is offered it under **+ add**.
- **Renaming says what it will touch first.** F2 on the name band shows "renames 9 uses in 4 sheets"
  before it writes anything.
- **An opened file wears the same stack.** A behaviour pack or any `.gd` opened as a read-only
  preview is not given a second kind of head: it gets these bands, and the head bar under them
  carries only what no band states - that it is an addon pack, its version, the class it behaves on,
  how much of it read as events, which file it is. Nothing on the head is said twice.

**What this sheet touches on disk.** A path is the one parameter whose consequences are invisible
from the row it sits in: a write aimed at `res://` works in the editor and fails in every exported
build, and a read of a file nobody has written yet is a silent empty string. So every path the
sheet's own rows hold is said once at the top - the path exactly as the row holds it, with its place
still on the front, and one word for what the sheet does to it: **written**, **read**, or **read and
written** when the same file is both. A row that stops and asks the player for a file adds one more
band saying so, once, however many rows do it.

The band is **derived, not listed**: path fields are found by the hint every path field carries, and
each row is read as a write or a read by the engine calls its own emitted line makes. A path field a
behaviour pack ships is therefore on the band the day the pack ships. And it obeys the band scale
law - four paths are named and the rest are counted (`and 2 more path(s)`), because a head longer
than the sheet is not a head. Nothing is scanned for it: the rows are already in memory when the
sheet opens.

![A sheet head in the Classic Sheet theme with a files band listing res://data/items.csv - read and user://scores.csv - written, each with the engine call echoed beside it](images/files-band.png)

*Pictured in the Classic Sheet theme, which draws a sheet's file facts as bands; the default look says them in the hover card of the sheet's name.*

**A new sheet's bands ask their questions.** The name band reads `Untitled · name it`, the extends
band `Node · choose what it extends`, and an `attach to a node` prompt row sits under them. Each
prompt is a muted link, not a wizard, and each disappears as it is answered.

## What the scene adds: keeps in step, spawned by, and the sync mark

Godot's high-level multiplayer keeps half its story **outside the script**. A `MultiplayerSynchronizer`
holds the list of properties it sends to the other players; a `MultiplayerSpawner` holds which scenes
it can make. Both live in the `.tscn`, written by the Inspector and by Godot's Replication panel. So a
sheet that only reads the `.gd` would show `hp` as an ordinary variable while the running game is
quietly shipping it across the network twenty times a second.

The sheet reads those facts instead. **Nothing is written into your script for any of it** - the marks
and the bands are derived every time the canvas is drawn, so a `.gd` still round-trips byte for byte,
and a project with no scenes gains nothing at all.

**The two bands.** `keeps in step` appears once per synchronizer that watches this object, and says
one fact each: which properties, in which mode, how often, and who sees them. `spawned by` appears
when some other scene's spawner lists this scene. Both echo the file the fact came from, and both
have the same control - open that scene and select that node, because Godot's own Replication panel
and Inspector are the other editors of the same fact.

**The sync mark.** A 15px badge after the variable's name, a box with two short bars in it. The
stroke says which mode - the three the Replication panel offers:

| Mark | Mode | What it means at runtime |
|---|---|---|
| solid | always | sent every frame, whether it changed or not |
| dotted | on change | sent only when the value moves |
| dashed | at spawn | sent once, with the object, and never again |

Hovering names the synchronizer and the mode ("PlayerSync · on change"). Clicking the variable's
**value** still edits the initial value the way it always did - with `set by the owner` beside the
field, because at runtime the object's owner is where the value comes from and the other players
receive it.

**Changing it.** Right-click a variable row ▸ **Keep in Step ▸** Off / Always / On change / At spawn
only. The submenu leads with the name of the synchronizer holding the mode, and offers
`Add a synchronizer to Player…` when the scene has none. The same choice is the **Multiplayer** row of
the **Edit Variable** window, behind **Advanced**. Either way the write goes into the **scene**, in one step of the
scene's own undo history - so Ctrl+Z in the scene takes it back and the Replication panel shows it
immediately. Nothing is stored twice.

If no scene runs this script on a node, there is nothing to keep in step, and the menu says so rather
than offering a switch that could not do anything.

## The Sheet Type dialog

**How you get there.** **Sheet ▸ Sheet Type…**, or making a new sheet.

**Kind** is a dropdown and it comes first: the six kinds most sheets are, then a divider, then the
kinds that make editor tooling. Each says what it is on hover. Then come **Name**, **Works on** (the
class the sheet builds on, with Godot's own class picker beside it), **Icon**, **Description**,
**Editor** (the tick **Runs in the editor too**) and **Code**, the lines your answers write.
**Autoload name** joins them for an autoload, and **Adds** for an editor plugin.

**Advanced** holds the rest: **Family**, **Tags**, **Includes**, **Uses** and **Requires**. It opens by
itself when one of them is set. Help is each row's tooltip, and what is wrong with a name or a class is
one line under its field.

## Groups

A group is a folder you drew around rows. It is one row on the sheet, the same row in every theme:

| Span | What it is |
|---|---|
| folder mark | in the badge column |
| title | bold, inline-editable |
| description | muted, right beside the title, also inline-editable. A long one shortens with an ellipsis and reads whole on hover |
| counts | at the right edge: "3 events · 1 local" |
| ring | before the switch, when the group can be switched at runtime |
| switch | `◍` active on start, `◌` not. One click throws it |

A folded head keeps the description and adds what is inside it, including the objects the group
touches - which is the sentence you need to decide whether to open it.

**The body wears a bracket, and the rows do not move.** A hairline in the theme's neutral guide colour runs
down the LEFT EDGE of the body, from the head's bottom to its last row's bottom. Nested groups inset
one step each, so where a group ends is visible without counting indents, and nothing is pushed
sideways to make room for it. The rule ends in a slim tick turning right, so the body has a bottom
you can see. A group switched off fades its whole body.

**Off, and switchable.** A group that is off at start and cannot be switched at runtime is left out
of the game entirely, so Set group active cannot reach it; the Edit group window says so before you
press Apply. A group that is off at start but CAN be switched is in the game behind its flag, which
starts false (`var __group_boss_active: bool = false`), and an event turns it on.

**Its colour is saved in the file.** The `# @ace_group(...)` line writes the colour the group
shows (`color="#D9534F"`), so a `.gd` sheet reopens in it.

**How you get there.** `G` with rows selected groups THEM and opens the name editor; `G` with
nothing selected adds an empty group at the cursor. `Ctrl+Shift+G` opens all groups, or closes them
all when any is open.

The group's menu (it says **Section**, or **Group** with **View ▸ Sheet display ▸ Familiar Words** on):

| Item | What it does |
|---|---|
| Edit Section… | name, description, Runs on, Active on start, Can be switched at runtime, and Colour, in one window. The swatch has to open on some colour, so it is written only when you move it - a group that carries none stays uncoloured |
| Runs On | Everyone / The host / The owner, without opening the dialog |
| Active On Start | the tick, without opening the dialog |
| Can Be Switched At Runtime | the other tick, beside it |
| Open / Close Section | fold this one |
| Open All / Close All Sections | `Ctrl+Shift+G` |
| Add Local Variable… | `V` with the head selected does the same |
| Section Color… | paints the badge and the head's tint (the bracket stays neutral) |
| Turn Into Region | with the reason in the item itself when it cannot |
| Remove Section - Keep The Rows | drops the folder, keeps everything in it |

Duplicate and Delete are not repeated here: they are the universal items further down the same menu,
and they act on a group head the way they act on any row. `Ctrl+D` on a selected head duplicates the
group and everything in it, which is the same thing the menu's **Duplicate** does.

**A group can say who runs it.** Over a network the commonest bug is a rule that runs on every peer
when it should run once, or on every copy of a player when only its owner should move it. **Runs on**
answers that once, for the whole group: *Everyone* (the default, which writes nothing at all), *The
host*, or *The owner*. The head shows the answer as one muted word beside the name, and the compiler
wraps the group's events in `multiplayer.is_server()` or `is_multiplayer_authority()` - the same
guard path a runtime-switchable group already used, so a group that is both asks the switch first.
Nested groups inherit until one answers for itself, and then the innermost answer wins. The word
rides the file in the group's own `# @ace_group(name="Scoring", runs_on="host")` header, so a saved
sheet reopens with it. A sheet that never says it compiles to exactly what it compiled to before.

**A group's own variables are rows.** Its local variables render as Local rows at the top of its
body, in the same one sentence, each echoing the `var` line the compiler writes for it.

**Set Group Active picks the group from a list.** The two group rows keep their ids, their templates
and the exact code they emit; their Group field offers this sheet's own groups (switchable ones
first) written as the token the compiler addresses, with a one-click offer to make a group
switchable when the row names one that is not. They read "Set group Tutorial inactive" and "Group
Tutorial is active", and a runtime-switchable group compiles to a plain member and a guard:

```gdscript
var __group_juice_active: bool = true
```

```gdscript
	# @group:juice
	if __group_juice_active and __every_beat_caro >= maxf(0.5, 0.001):
		beat += 1
```

The group itself is one class-scope annotation line, which is how it survives the round trip:

```gdscript
# @ace_group(uid="juice", name="Juice", toggleable=true)
```

**Scrolled inside a group**, what pins at the top of the canvas is that group's own head - title,
description, counts and switch - so it can be folded, switched off or edited without scrolling back
up. The parent chain shortens to the last two names, and the whole chain is the hover.

## Regions

A region is the script editor's own fold mark, `#region` / `#endregion`, and it now looks like one
rather than borrowing the group bar.

| Row | What it shows |
|---|---|
| opening fence | a **dashed** `#` badge, the name in bold, the description muted beside it, and the real line echoed at the right edge: `#region Movement` |
| the body | a **dashed** hairline down the left edge in the theme's neutral guide colour - the dashed twin of a group's solid bracket. No row is pushed sideways |
| closing fence | a slim tick whose only text is `#endregion`. The old "end region" prose is gone |
| folded opener | how much it holds, and both fences at once: `#region Movement … #endregion` |

So a region in the file is exactly a region on the sheet:

```gdscript
#region Movement
func _physics_process(delta: float) -> void:
	velocity.x = Input.get_axis("ui_left", "ui_right") * speed
	move_and_slide()
#endregion
```

The region menu is only what two lines of a file can do - no locals, no on/off switch, no ungroup:

| Item | What it does |
|---|---|
| Rename Region… | also F2 |
| Open / Close Region | fold this one |
| Open All / Close All Regions | every region on the sheet |
| Turn Into Group | wraps the fenced rows in a group and drops both fences |
| Region Color… | a fence stores its colour as the `#rrggbb` its marker line carries |
| Remove Region - Keep The Rows | drops both fences, keeps everything between them |

**Regions and groups trade places.** *Turn Into Group* on an opening fence wraps the fenced rows in
a group, carrying the name, description and colour across; *Turn Into Region* on a group head does
the reverse. One undo step each, nothing inside moves, and the round trip is byte-identical. A group
that a region could not carry says so **in the menu item itself** - "Turn Into Region - has 2
locals" - and is greyed. The three refusals are locals, a runtime switch, and a group that is
switched off (a disabled group compiles out and a region cannot, so converting would silently change
what compiles).

**An unmatched fence says so, with the fix on the row.** An opener with no closer gets an amber note
directly under it - "Debug helpers never closes, so it cannot fold. Add #endregion after the last
row you want inside." - carrying a **Close after row N** button that writes the missing fence after
the last row before the next group or fence. A closer with no opener says "#endregion closes nothing
- there is no #region above it. Remove it, or open a region first." Amber, never red: the file still
compiles.

**A block kind can ask for that look.** `EventSheetBlockKind.row_style(entry)` returns `"section"`
(the default flat block row) or `"region"` (the fold mark), so a kind of your own that stands for
STRUCTURE gets a shape the sheet already has, through a public path rather than a special case in
the renderer. Such a row reads with your kind's own words: its `summary()` is the title and the last
line it emits is the echo.

## Tips and common mistakes

- **The scope word is derived, so change the declaration, not a setting.** There is no "make this
  global" field on a variable row - a variable is Global because it lives on an autoload. *Convert
  Scope* on the row menu is the gesture that moves it.
- **A global's name is bare on the row and qualified in an expression.** The row says `Score`; a
  parameter field needs `Game.Score`. *Copy as Expression* hands you the spelling that runs.
- **"Value" is what the variable starts at.** It is not a limit and not a fallback: the game changes it
  from there.
- **A `≤` on the row is a `<=` in the file.** The symbols are how the row reads; the two-character
  forms are what the templates insert and what the compiler emits. Nothing to convert.
- **Inverting a comparison changes the emitted line.** That is deliberate: `hp > 0` instead of
  `not (hp <= 0)`. If you are diffing generated files after upgrading, that pair is the change.
- **A region cannot hold a local variable or a runtime switch.** If *Turn Into Region* is greyed,
  the item text says which of the three reasons it is.
- **Variables never fold as a block.** If you want a fold, make one: an Inspector group over
  variables, a group or a region over events.
- **The echo is the file, not a preview.** If a row's echo says something you did not expect, the
  file says it too - open the code panel on that row and read it there.
