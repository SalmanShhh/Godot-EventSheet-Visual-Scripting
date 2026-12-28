# Updating and Refactoring Without Breaking Your Game

Every tool that generates code eventually asks you to trust it with the code it already generated. A
vocabulary moves on, a pack ships a new version, somebody renames a function, two branches merge -
and the question underneath all of it is the same: *what is going to happen to the sheets I already
have?*

This page is the answer, and the answer is short enough to say before the details: **nothing happens
to them until you press something.**

## Table of Contents

1. [Three promises, and what they cost](#three-promises-and-what-they-cost)
2. [The quiet amber question](#the-quiet-amber-question)
3. [A verb that moved says where it went](#a-verb-that-moved-says-where-it-went)
4. [Migrate: the receipt, and the two gates every rewrite passes](#migrate-the-receipt-and-the-two-gates-every-rewrite-passes)
5. [A worked migration, before and after](#a-worked-migration-before-and-after)
6. [The whole project at once](#the-whole-project-at-once)
7. [Renaming, in both directions](#renaming-in-both-directions)
8. [Replacing a word everywhere](#replacing-a-word-everywhere)
9. [Taking a pack's new version](#taking-a-packs-new-version)
10. [The honest exit: keep it as code](#the-honest-exit-keep-it-as-code)
11. [What a merge leaves behind](#what-a-merge-leaves-behind)
12. [The contracts, as one command](#the-contracts-as-one-command)
13. [Working on this as a team](#working-on-this-as-a-team)
14. [Tips and common mistakes](#tips-and-common-mistakes)

## Three promises, and what they cost

Everything on this page is built on three sentences. They are not aspirations; each one is a gate in
the test suite and a check you can run yourself.

**1. A shipped game cannot break.** A sheet compiles to plain typed GDScript with no reference to this
plugin. Once that `.gd` is in your export it is yours, and nothing here can reach it. Updating the
plugin, updating a pack, or uninstalling the whole thing does not change a line of a game that is
already out.

**2. Old rows compile forever.** A verb's `ace_id`, its generated line and its place in the picker are
a compatibility promise from the day it ships. A verb that has been superseded keeps all three: it is
still in the picker, a row written on it still emits exactly the byte it always emitted, and the pack
that "retired" it retired nothing - it added a forwarding address beside it. There is no deletion in
this design, so there is no version of your project that stops compiling because time passed.

**3. Opening a sheet never rewrites it.** Open a `.gd` as a sheet, save it untouched, and you get the
same bytes back - and that stays true for a file full of spellings nobody uses any more, names nothing
answers to, and verbs the vocabulary has forgotten. Every migration, rename, re-mint and keep-as-code
on this page is an **edit a person approved in a dialog**, applied through the sheet's own undo funnel,
shown as a before-and-after receipt first. There is no code path anywhere in this plugin that rewrites
a sheet on open or on save. If there were, it would be the one bug that makes none of the rest worth
having.

The cost of those three is the thing worth naming, because it explains every design decision below:
**this plugin refuses far more than it accepts.** A rewrite it cannot prove is a rewrite it will not
make. A rename it cannot evidence is a rename it will not guess. That is why so much of what follows
is a list of the things a dialog *declined* to do, with a reason beside each one.

## The quiet amber question

Sheets get a lot of questions asked of them - a verb that moved, a name that went away, a pack that
changed under you. None of that is allowed to shout.

**A finding never renders in the sheet.** No block, no icon, no badge, no inline sentence, no hover
card. A row with something to answer wears the **quiet amber row state** and nothing else, and the
sheet's head grows at most **one counting line**. That is the whole of what a sheet says about itself.

![An event sheet whose head band reads migration, 1 row asks you; the first event's row wears the quiet amber state and carries no icon or inline text](images/migration-amber-row.png)

The words live in two places, and only two:

- **The help strip under the selected row.** Click the amber row and the strip says what happened, what
  the row still reads as, what it still compiles to, and what you can do about it. Nothing is said
  until you ask by selecting.
- **The Doctor's triage inbox** (**Tools > Project Doctor**), which is where you go when you want the
  whole list rather than one row.

There is exactly one exception, and it is a state rather than a finding: a file holding **merge
markers** is not GDScript at all, so it banners at the head and opens read-only. That case is
[further down](#what-a-merge-leaves-behind).

The reason for the rule is not tidiness. A sheet is read by somebody trying to remember how their game
works, and a sheet covered in advisory chrome is a sheet that reads as broken. A row written five
versions ago against a verb that has since moved **is not wrong** - it compiles to the same line it
always did - so it gets the same visual weight as a row typed this morning, plus a colour you can
ignore until you have time.

## A verb that moved says where it went

When a verb is superseded, the old one stays exactly where it is and gains the **address** of the
newer spelling. On a built-in that is one call at the point the descriptor is built:

<!-- no-figure -->
```gdscript
.succeeded_by("Core::GoToState", {"next": "state"})
```

On a pack it is one annotation line, read off the file the way every other `@ace_*` line is:

<!-- no-figure -->
```gdscript
# @ace_succeeded_by(Core::GoToState, renames: next=state, defaults: seconds=1.0)
```

**The map says three things and no more:** the successor's id, what this row's parameters are called
over there, and a value for each parameter the old row never had. That is exactly enough for a
rewritten row to land complete, and it stops well short of anything that would turn a map into a
program. There is no expression to evaluate, no callback, no "conversion script".

Some properties of that worth knowing before you write one:

| Rule | What it means for you |
| --- | --- |
| The address is set where the descriptor is **built** | Definitions are immutable and shared for the whole session once generated, so nothing writes a successor into a cached one afterwards. A pack's address is read off its own file, like its name and its description |
| Chains resolve to the end | A verb superseded twice offers the verb you would write today, with the renames composed through the middle and the values re-keyed at each hop |
| A cycle is a build error | An address nobody is at, a chain that comes back on itself, a rename naming a parameter neither side has, or a successor parameter nothing answers fails `tools/audit_addons.gd` - which prints `successors=N problems=N` - rather than surprising somebody with a sheet open |
| Every address is auto-tested | One harness walks every map the installed vocabulary carries, builds a row on the old spelling, rewrites it, and puts the result through the real emitter and the real compiler: no unfilled slot, every renamed value arriving, the same byte twice |
| Superseded is not deprecated | The two are separate fields and separate ideas. A superseded verb can be a perfectly ordinary thing to have written; a deprecated one may have nowhere at all to go |

**In the sheet, this shows as nothing.** A row in the older spelling grows no amber, no icon and no
badge, because it is not wrong. Select it and one muted line appears on the help strip - *newer
spelling: Go To State* - with no door beside it.

![An event sheet whose head band reads migration, 1 row has a newer spelling; the selected action row Stop sound looks exactly like the ordinary row beside it, and the help strip under the sheet carries one muted line naming the newer spelling, Stop](images/successor-row-strip.png)

The head band is the other half, and it is derived from the rows rather than stored anywhere:

![A sheet head whose identity bar reads Sentry, extends CharacterBody2D, and one counting line - migration, 3 rows have a newer spelling, since 0.14.0](images/migration-head-band.png)

The *since* half comes from one project-level line, `eventsheets/project/vocabulary_version` in
Project Settings, remembering which vocabulary this project's sheets were last edited under. It is
written when a sheet is saved from the editor and only when it would change meaning (the first record, then once per minor release; the save says so on the status line); a project that has never
carried it gets the same band without the version. **Nothing about the plugin is written into a
sheet's own file** - a `.gd` stays a `.gd` a hand author could have typed, with no version header and
no tool marker.

## Migrate: the receipt, and the two gates every rewrite passes

The counting line is a door. Press **Migrate…** and you get a receipt - and that dialog is the *only*
place a migration happens. Not on open, not on save, not automatically, and not from a report.

![The Migrate window: a lead line reading 3 rows would be rewritten in one step you can undo, and a What will be rewritten list showing each row's sentence today beside the sentence it would read and, indented under it, the line it writes today beside the line it would write; Migrate These Rows beside Cancel](images/migration-migrate-dialog.png)

**The receipt is drawn in both languages a row has.** Every row that would be rewritten is shown
twice: the sentence it reads today beside the sentence it would read, and the line it writes today
beside the line it would write. That is deliberate. A receipt showing only the sentence hides the half
a reviewer will read in the diff; one showing only the line hides the half a beginner reads in the
sheet.

**Rows with nowhere to go are listed, not touched**, each with its own reason:

| The reason | What it means |
| --- | --- |
| the vocabulary has no newer spelling for this one | Nothing was ever forwarded. The row stays exactly as written, forever, and that is fine |
| the newer verb keeps state of its own | It has a member, a prelude, a hoisted term or a per-row token, so it has to be **picked** rather than rewritten - the dock bakes those when a row is applied and the compiler never does |
| the rewritten row could not be read back as the same row | The round-trip gate below said no |
| the rewritten line is not something this file would compile | The file gate below said no |

"12 rows migrated" printed over a list that quietly held 13 is how trust goes. So the count in the
lead line is over the rows in the card above it, and the ones it will not touch have their own card.

**Every rewrite proves itself twice before anything commits.**

1. **The row gate.** The rewritten row is emitted through the compiler's own emitter, the line it
   wrote is read back through the importer's own reverse grammar, and the row that comes back has to
   be the same verb writing the same byte. That is the lossless round-trip law asked one row at a
   time: a migrated line has to be a line this editor reads back as the row it just wrote, or the next
   person to open the file gets a different sheet.
2. **The file gate.** Reading a line back is not the same as the line being GDScript. A value that was
   a piece of text under the old verb can land in a slot the new one spells as a name, and emit and
   lift would agree with each other all the way to a file that will not parse. So the candidate is
   compiled into a **copy** of the sheet and the GDScript that comes out is put through Godot's own
   parser.

A row that fails either gate stays on the spelling it has, and the dialog says which gate and why.

**A migrated line reads as one somebody typed.** Values arrive under the names the successor calls
them, with a value for each parameter the old row never had - and nothing else. An argument that would
only restate what the callee already declares as its own default is not written, because it is not an
argument anybody typing the line would write. The row's reading is carried over too, so a migrated row
goes on saying something in the sheet if the pack it now names ever moves in its turn.

**Apply is one undo step.** Every proved row moves inside a single sheet edit, so one Ctrl+Z puts all
of them back with their ids, templates, values and readings unharmed.

## A worked migration, before and after

Here is what one looks like. A pack publishes *Say it*, taking a `message`; a later version publishes
*Announce*, which takes the same value under the name `text` and adds a `seconds` it declares a
default for. The old verb keeps its id, its template and its place in the picker forever, and gains
one line:

<!-- no-figure -->
```gdscript
# @ace_succeeded_by(SpeechPack::method:announce, renames: message=text)
func say_it(message: String) -> void:
```

This is the sheet before, written on the older verb:

<!-- caption: A sheet written on the older spelling -->
```gdscript
extends Node

func _ready() -> void:
	$SpeechPack.say_it("the gate is open")
```

Press **Migrate…** and the receipt shows that row twice over - the sentence it reads today beside the
sentence it would read, and the line it writes beside the line it would write:

| The sentence | Today | Rewritten |
| --- | --- | --- |
| the action | `Say it "the gate is open"` | `Announce "the gate is open"` |

| The line | Today | Rewritten |
| --- | --- | --- |
| the action | `$SpeechPack.say_it("the gate is open")` | `$SpeechPack.announce("the gate is open")` |

Note what is *not* in the rewritten line: `seconds`. The successor declares its own default for it,
and an argument that only restates what the callee already declares is not an argument anybody typing
the line would write. Read the file afterwards as a reviewer would - it is ordinary GDScript, typed
the way a person types it, with no marker saying a machine wrote it and no comment recording that a
migration happened. **That is the standard a rewritten row is held to**: if a row cannot land looking
like that, it does not land at all.

And the last thing a migration does not do: it does not delete the pack, it does not touch the child
node, and it does not go looking for other sheets to fix. It rewrites the rows in the receipt and
stops.

### The four addresses this plugin ships

Four verbs point somewhere today, and they are one story. **Play Sound**, **Stop Sound**, **Set
Volume (dB)** and the general shelf's **Is Playing** landed a day before the Audio shelf existed.
The Audio module then authored the same four questions on the page a reader looks for them on -
against the same node type, with the same parameters and the same emitted call - and the two
spellings have sat side by side ever since. Each older row now names its newer one:

| Written today | Points at | The whole of the map |
| --- | --- | --- |
| *Play Sound* | *Play* | one rename: `from_position` is called `from` over there |
| *Stop Sound* | *Stop* | nothing to rename, nothing to fill |
| *Set Volume (dB)* | *Set Volume* | nothing to rename, nothing to fill |
| *Is Playing* (General Conditions) | *Is Playing* (Audio) | nothing to rename, nothing to fill |

**Nothing about the older rows moved.** Same id, same template, same place in the picker, same
emitted byte. A sheet written on *Play Sound* five versions ago compiles to the line it always did,
and will go on doing so. What the address adds is a muted line on the selected row, a count on the
head band, and a Migrate button that has somewhere to send it.

These four also show the cheapest shape an address can have: **both ends write the same bytes**. A
`.gd` sheet derives its rows from the file every time it is opened, so `play(0.5)` reads back as the
verb that stands there today and no `.gd` sheet gains a migration row at all - nothing to fail a
branch gate, nothing to appear in a diff. A stored `.tres` sheet writes down which verb each row was
picked from, so it reports both rows and says neither asks anybody anything.

That last part is why the round-trip gate accepts a rewrite it cannot read back. *From* is optional,
so a *Play Sound* row whose start time has been cleared writes `play()` - and the reverse grammar
reads a bare `play()` as an ordinary method call, since `play({from})` only matches a call with an
argument in it. Asked whether the rewritten line reads back as *Play*, the gate said no, and a stored
sheet holding that row failed the branch gate over a line nobody had touched. **A rewrite that writes
the byte already in the file is proved without reading anything back**: no file changes, so there is
no new line for the next person to read, and whatever that line read back as before, it reads back as
after. The gate's question is whether the file the next person opens gives them a different sheet,
and a file that did not change cannot.

*Playback Position*, the fifth row of that same family, is deliberately **not** addressed: an
expression is not a row, so nothing could ever act on the address.

### The pair that was turned down, and why that is worth knowing

The pair that came closest and was withdrawn was the **State
Machine** pack's *Go to state* and *Current state is* pointing at the built-in object-state *Go To
State* and *Is In State* - the same questions, one renamed parameter each. It was turned down for
two reasons worth knowing if you are about to write an address of your own.

**The value has to fit the slot as it stands.** The pack's parameter is a state NAME, so a row holds
the quoted literal a text field writes (`"chasing"`). The object-state parameter is a member of the
object's own `State` enum, so a row holds a bare name. A map may say three things - where, what the
parameters are called over there, and a value for what is new - and none of them turns one of those
into the other. The rewrite emitted `state = State."chasing"`, the file gate refused it correctly,
and every real row landed under *Left exactly as they are*. **A map is not a program**, deliberately,
so an address whose two ends store values differently is not an address.

**A coupled family moves together or not at all.** Those four verbs are one machine: *Time in state*
reads the clock *Go to state* stamps, and *On any state change* rides the signal it emits. Neither
has an honest address of its own. Forwarding the other two would have left the two that stayed
reading a member nothing writes any more - a machine that still compiles and no longer works. When a
successor moves a row to different storage than its unmigrated siblings read, the answer is to leave
all of them where they are.

## The whole project at once

One sheet at a time is the safe shape, but "how much of this is there?" is a project question. It has
two doors.

**The Doctor's Migration section** carries one line per sheet - *torch_room.gd - rows that migrate
cleanly: 11; rows that ask you: 1* - which double-clicks through to the sheet, plus one line per row whose verb the
vocabulary no longer has at all.

![The Doctor's triage inbox showing a Migration verb gone warning naming options_screen.tres, three notes under it - two per-sheet lines reading options_screen.tres - rows that migrate cleanly: 3; rows that ask you: 1 - and title_screen.tres - rows that migrate cleanly: 2; rows that ask you: 0 - and a summary line, with a Fix row reading Apply per sheet under the selected sheet line](images/migration-doctor-inbox.png)

The one chip on a per-sheet line is **Apply per sheet…**, and it opens that sheet's own receipt.
**Nothing applies from the report.** A report that rewrote files from a list nobody was looking at
would be the fatal version of this feature, so the report's only power is to open a door.

**`EventSheets.migration_report()`** is the same answer as data - the in-editor twin of the branch
gate, for a Tool sheet, an editor plugin or a script you run from the Godot editor. **It is not what
CI runs.** The command a branch gate runs is `addons/eventforge/cli/verify_sheets.gd`, whose fourth check reads this
exact report and fails on the rows that ask; the recipe is under *The branch gate is two questions*
below.

<!-- no-figure -->
```gdscript
for row: Dictionary in EventSheets.migration_report():
	if row["asks"]:
		print("%s event %d still asks: %s" % [row["sheet"], row["row"], row["before"]])
```

The report reads every stored `.tres` sheet and a capped sample of the `.gd` ones, and the Doctor's
summary line says which. Pass `true` - `EventSheets.migration_report(true)` - to read every script
instead; on a command line that is `addons/eventforge/cli/verify_sheets.gd -- --whole`. It is opt-in because reading
a script means LIFTING it, so a thousand of them is minutes rather than seconds - too slow for a
commit hook, and more than an ordinary branch needs. It IS the right trade twice: on a **release
branch**, where the answer has to be about every file rather than a sample of them, and after a
**migration that touched `.gd` sheets**, where the sample is exactly the half of the project the
migration was about. That is why this repository's own CI runs the sampled form on every push and
`--whole` is a thing somebody runs deliberately, before a release.

The sample is enough for the usual case because a `.tres` sheet WRITES DOWN which verb each row was
picked from while a `.gd` sheet derives its rows from the file every time it is opened, so an older
spelling survives in a stored sheet and a `.gd` one simply reads back as whatever the vocabulary has
today. What the `.gd` half can still find is a vocabulary that disagrees with itself - a lift entry
kept after the verb it lifts to was dropped - which is a pack-authoring mistake worth sampling for
and, when it matters, worth reading every file for.

One entry per row migration has something to say about, sorted and deterministic:

| Key | What it holds |
| --- | --- |
| `sheet` | The file the row lives in |
| `row` | Its 1-based place among that sheet's verb-carrying rows in reading order (conditions before actions, sub-events after their parent, functions last) - an address a person can count to, not a handle |
| `from_id` | `"<provider>::<ace_id>"`, the spelling it is written in |
| `to_id` | The same shape for the spelling it would be written in, empty when the vocabulary has no newer one |
| `before` | The line the row writes today |
| `after` | The line it would write once rewritten - non-empty **exactly** when `asks` is false |
| `asks` | True when a person has to decide |

A row written in the spelling the vocabulary uses today is not in the report at all, which is nearly
every row of nearly every sheet. Nothing is written, nothing is cached, and no entry carries a
timestamp or a machine path, so two machines given the same tree produce the same report. **The shape
is frozen like an `ace_id`** - a reader of it may be your own build script, and it will still be that
shape in five versions.

## Renaming, in both directions

A rename is the other half of refactoring, and it happens in two directions: you rename something, or
somebody else does.

### You rename it

A function's own head row offers **Rename…**, and so does a variable's menu (**Rename Everywhere…**).
The window has a **New name** field and one tree under **Changes**: every place that says the name,
grouped by file, each with a tick.

![The Rename sound_alarm window: the New name field holding ring_alarm, and the Changes tree with guard.gd (this sheet) ticked over three changed lines, then enemy.gd and traps.gd with their lines unticked, and the line 2 other file(s) use this name and are not changed](images/rename-receipt.png)

A ticked line is written by **Rename**. An unticked one is named and left exactly as it is.

- **This sheet** comes first, each line shown as the code it changes. Those ticks are fixed: a rename of
  your own rows is written in full or not at all. A line that says the name only inside a text in quotes
  (`print("speed=")`) stands there unticked, as *Left as it is, in quotes*.
- **Every other script** that says the name follows, line by line, and here the ticks are yours. A line
  that certainly means this name - it is on a variable typed as this script's class - starts ticked. Any
  other line may be calling something else that happens to share the spelling, so it starts unticked.
  Read it, then tick it if it is yours. A sheet saved as a resource (a `.tres`) is only counted: it stands in the tree with its number of places, and none of its lines can be ticked.
- A file with unsaved changes in its own tab is named and not changed.
- The behaviours that ship with the plugin are left out, unless a file refers to your script by its path
  or its class name: each pack has variables and functions of its own. One grey line at the end of the
  tree says how many files were left out.

One short line under the tree says what will not follow along: how many other files use the name and
stay as they are.

**Rename** is the only place a rename happens. The rows of this sheet and the ticked lines of other
scripts are one undo step, so one Ctrl+Z takes all of it back.

**A name a function already uses for something of its own is refused.** Renaming `health` to `amount`
would turn `health -= amount` into `amount -= amount` in a function that takes an `amount`: it loads and
means something else. The window keeps what you typed and says which function of which file uses the
name, and nothing is written. The same goes for a local, a loop variable, a lambda's parameter, a
pattern's binding and a `set` value, in every file the rename would write, and for F2 on a row, the
variable, function, parameter and class windows, and Paste Special. A name that the script, a class
written in it or a sheet that includes it declares itself is refused the same way. A use written
`self.health` in a function with an `amount`, or one on another object, is no clash.

The one thing Ctrl+Z does not reach is another sheet that includes this one: the rename rewrites and saves
it, listed in the tree as *Includes this sheet: rewritten and saved, not undone by Ctrl+Z*. Each such sheet gets a backup before it is written, so you do not need
version control to get its old version back: open that sheet and use **Tools > Sheet Backups**.

**Renaming an exported variable also carries the values your scenes stored for it.** An `@export`
variable keeps what you typed in the Inspector in the scene file, under the variable's name
(`speed = 300.0` on the node). Rename the variable and Godot would no longer find `speed` on the
script, drop every one of those values without a word, and the next save of the scene would remove
them. So when the variable is exported, the Rename window reads the text of the project's scenes and
resources (it loads none of them) and adds each file that stores a value for it to the tree, with how
many values it holds. The button renames the name on exactly those lines
and nothing else - each value is copied exactly as it was - and it is the same single undo step as
the rename: one Ctrl+Z puts the sheet and every scene back, byte for byte. A copy of each scene's old
text is also kept in Godot's user data folder, in `eventsheet_backups`.

A scene that only inherits the value from another scene is not touched; the one that stores it is.
A node whose script has a variable of the same name but is a different script is never touched. A
file that cannot be rewritten with certainty stands in the tree unticked, with the reason beside it: a scene saved in Godot's binary format (`.scn`, `.res`), a scene open in the editor with changes
you have not saved yet, or a node that already stores a value under the new name. **Deleting** an
exported variable asks first when scenes store a value for it, names them, and writes nothing to them.

### Somebody else renamed it

The other direction is the one that used to be silent: somebody renames a function in the script
editor, or a node in the Scene dock, and the rows that pointed at it are suddenly holding a name
nothing answers to. Those rows wear the quiet amber, and the help strip says what happened.

![A sheet whose first event calls sound_alarm and whose second calls open_gate; the first row wears the quiet amber and carries no icon or inline text, and the help strip at the foot reads sound_alarm is no longer declared in guard_calls.gd - it went out of the file in the same save that wrote it, that same save added ring_alarm - with a door in the status bar reading Point the rows at ring_alarm](images/rename-outside-row.png)

**The "did you mean" beside it is evidence, never a guess.** It is offered only when the file's own
last save shows the old name vanishing and one name arriving - one save, one file, one swap:

- A near name that was **already in the file** before the save did not arrive, and is never offered.
- A save that brought several new names is answered only when **exactly one** of them is a near
  spelling of the old one. Two near spellings are two answers, which is none.
- A name that vanished with nothing arriving beside it has no candidate.

Anything weaker is a plainly amber row with the sentence, no door, and a cell you type into - which is
one double-click away and was never the hard part.

**The same rule reads a scene.** A row reaching `$Torch` after the node became `WallTorch` says so the
same way - *$Torch is gone from crypt.tscn. That same save gained $WallTorch* - and the door points
every row of the sheet at the new reference in one undoable step, through the token-safe replace that
knows `$Torch` is not `$TorchHolder`.

**It only ever knows what it watched.** The witness starts empty each session and files nothing on
first sight of a file, so a rename made while the editor was closed - a branch checkout, a pull - is
always the plain-amber case with no offer. That is the honest answer rather than a gap: the evidence
for a rename is a file's identity moving once with a name going out of it, and you have to have been
there to see it. It also means a headless run has watched nothing, so the Doctor's Renames section
reports its summary line and no findings on the command line, and says so.

**A `%name` stops the node half of this happening at all.** Godot's *Access as Unique Name* mark
survives every reparent, so a row written on `%HealthBar` only breaks if somebody renames the node
itself - and `$UI/Bars/HealthBar` breaks the moment anybody moves it. The parameters window
offers **Make %HealthBar unique** right under the field.

## Replacing a word everywhere

A rename in one sheet is a few clicks. A word that is written in forty files is a different job, and
**Tools > Find in Project...** is built for it. The window is called **Find and replace in the
project**: type the word in **Find**, type what it should become in **Replace with**, and press
**Find** (or Enter). Every sheet and every script in the project is searched, and the answer is a
list. Nothing has changed yet.

![The Find and replace in the project window with coin_purse found and wallet typed to replace it: the Event sheets group ticked with two files, the Scripts you wrote group not ticked with one file, each place showing the old text, an arrow and the new text](images/replace-in-project.png)

The list has three groups:

- **Event sheets** are your own sheets. Each file has a tick, and the group starts ticked.
- **Scripts you wrote** are hand-written GDScript. They start unticked, so pressing the button with
  the defaults never rewrites a comment or a string in your own code. Tick a file to include it. A
  `.gd` file that is a sheet but is missing the first line the plugin writes into every sheet it
  saves is listed here too, with a short hint saying so.
- **Behaviour packs** are shown so you know the word is there. They are never changed.

Each file says how many places it has, and each place says where it is. Once **Replace with** holds
something, every place shows `before => after`, so you read the whole change before you make it. The
line above the list counts sheets and scripts separately, and a project with thousands of scripts
still gets a list the window can hold: it shows a bounded number of files and lines and says how many
more there are, and the tick on a group covers all of its files, shown or not.

**Replace in Project** writes the change, and it is careful about how:

- A file that is closed is saved at once, with a backup of the old text in **Sheet Backups**.
- A sheet that is open in a tab changes through that tab, as one undo step, so **Ctrl+Z** in the tab
  takes it back.
- A file whose new text would not parse, or a sheet that would not reopen as exactly what was
  written, is left as it was and counted in the message at the end.

Afterwards a **Put them all back** button appears under the form (and in Sheet Backups), saying how
many files it will restore and when they were written. It puts back exactly the files that replace
wrote. A file you changed since then is left alone. Find ignores capital letters but a replace does
not: a place that differs from your word only in case is listed and not changed.

The window opens wide enough to read a real line, can be resized, and remembers the size you leave it
at.

## Taking a pack's new version

A pack is a folder of ordinary scripts under `eventsheet_addons/`, **copied into your project** on
purpose: once it is there it is your code, to read, edit and ship like anything else. So a newer version
of the plugin leaves the packs in your project as they are, until you ask for the new ones.

**For the packs that come with the plugin**, open **Menu > Sheet > Behaviour library…** and press
**Updates**. The button is there only when a pack in your project differs from the library's, and each row
names the files an update replaces. While Godot is still reading the project, for example after an editor
that was not closed normally, the buttons are off, and they come on by themselves when it is done.

1. Save your scenes, sheets and scripts. An update waits while any of them has unsaved changes.
2. Pick a pack and press **Update**, or press **Update all**. The other packs and helper scripts it needs
   come along.
3. Open scenes, sheets and the picker follow the new files. The values saved in your scenes stay.

A row cannot tell an older file from one you changed yourself, so read the names first if you edited a pack.
Files of your own in the folder stay. The old folder goes to the system trash: to have it back, delete the new
folder, then restore the old one from there. Some USB sticks and other drives have no trash, and there the
system deletes the old files permanently. Ctrl+Z does not undo an update either, so commit first. The Project
Doctor says the same in one note (`behaviour-updates`).

Three things stop an update before anything is touched, and the window says which one it is:

- The project was opened by a network path (`//server/...`), where there is no trash at all.
- The pack's folder has a link in it that leads somewhere else. An update would put a copy in its place.
- An earlier update could not put a folder back, for example because another program had a file open. What you had
  is then kept in `.eventsheet_update`, a folder beside the packs that Godot does not show, and goes back when
  Godot starts again.

**A pack from somewhere else** is updated like any Godot addon: replace the folder's files with the new
version's (from the Asset Library, or a .zip you unpack yourself), and let version control show you what moved.
Removing a pack is deleting its folder, and version control undoes that too.

**Commit before you replace the folder.** Then the diff your version-control tool shows is the honest
answer to "which of these files did I change?" - an edit of yours shows up as a line the new version
rewrote, and you keep or drop each one the way you would any other change. Nothing in the editor keeps
a second record of the pack, so there is no second record to fall out of step with the files.

Three details are worth knowing before you replace anything:

- **Retiring a verb is still a forwarding address, never a deleted template.** A verb the new version
  retires keeps its id, its template and its place in the picker, and every row written on it compiles
  to exactly the line it always did. The row that mentions it opens the migrate dry run one click
  away, rather than asking for anything.
- **A verb the new version drops altogether leaves its rows quiet, not broken.** Each row keeps the
  line and the reading it was given when it was added, so it compiles the same and says the same
  sentence; it wears the quiet amber state, and the Project Doctor's Migration section names every row
  whose verb the installed packs no longer have.
- **What a version retires and adds is a diff of two registry dumps**, never a release note. Dump the
  vocabulary before you replace the folder and again after, and compare the two texts - the next
  section is how.

### The registry dump

The vocabulary diff is not prose, and it is available to you directly:

```
godot --headless --path . --script tools/dump_registry.gd
```

It prints every verb the project publishes as one sorted, stable text - key, type, category, params,
successor, template, tab separated, one verb per line, no timestamps and no machine paths. Two
questions in this plugin are the same question underneath: *what does this pack's new version retire
and add?* and *did this refactor change any verb's identity?* Both are answered by diffing two of
these texts with any tool you already have.

The six fields are the identity a sheet actually depends on. A descriptor's wording, its icon and its
examples may all change without a single emitted byte changing, so they are deliberately not in the
line.

## The honest exit: keep it as code

Sometimes there is no newer spelling, because the verb is simply gone: a pack was uninstalled, or a
studio's own vocabulary dropped it.

**Such a row is not broken.** Its generated template was baked onto it when it was applied, so it
compiles to exactly the line it always compiled to - and its **reading** was baked beside the template,
so it still says exactly what it said. What it has lost is the ability to be edited, re-picked or
explained. That is the whole of what is wrong, and the help strip says exactly that, naming what the
row still reads as and what it still compiles to.

Two doors, because there are two honest answers:

- **See what replaced it** opens the ordinary picker over the row - at the forwarding address when the
  vocabulary carries one, on the words of the old verb when it does not - and you choose.
- **Keep as code** turns the row into the same verbatim block every lift already falls back to.

![The Keep as code window: a paragraph saying this row keeps the line it already compiles to written out as code, As it reads now over Flicker $Lamp by 0.4, As it will be written over a comment line and flicker($Lamp, 0.4), a ticked Leave a comment above it checkbox, and Keep as code beside Cancel](images/migration-keep-as-code.png)

Keep as code shows the receipt first and proves itself before it commits. The sheet is compiled with
the block in place before the edit lands - the code without the comment, because the comment is a line
you asked for - and if a single byte of the rest of the file would move, the row is left exactly as it
is and the status line says so.

Two properties make this an exit rather than a trap:

- **The line comes from the compiler, not from a second emitter.** It is produced by the very call the
  compiler makes for that row, with the compiler's own arguments - the enclosing *With node X:* scope
  and the behaviour host accessor carried down the walk - so a row inside a scope keeps
  `$Enemy.flicker(0.4)` rather than a call on the wrong node.
- **The block re-lifts by itself.** What is written is exactly the shape the lift tables read, so a
  line kept as code today reads back as a picked row the day the vocabulary has the verb again.

The head band counts both halves when a sheet has both: *migration: 2 rows ask you - 12 migrate
cleanly*. The question leads and the reassurance follows, and the two counts are over different rows.

## What a merge leaves behind

Two failure modes are specific to working on sheets with other people, and both used to be silent.

### The doubled local

A verb whose generated line declares a local of its own bakes an eight-digit token into the name -
`__peer_a3f81c02`, `__spawn_1b0c77de` - so two copies of the same row cannot declare the same variable
twice in one function body.

A fresh token is now drawn against **every token the project's own scripts already hold**, not only
the ones this editor minted since it started, so two rows applied a year apart in two files can never
land on the same name. The point is not the collision that avoids, which was already vanishingly
unlikely. It is that a duplicate which *does* turn up cannot have come from ordinary work: it came
from two branches minting in parallel and a merge bringing both in.

So the Doctor reads it off the text and says it plainly - *Two rows both declare `__peer_a3f81c02` in
`_ready` (lines 7, 10)* - and offers one chip: **Re-mint one of them**. The row that was already in
the file keeps the name it had, the row the merge brought in gets a name of its own across all of its
baked fields at once, both rows go on reading exactly as they did, and Ctrl+Z puts it back. It is an
ordinary undoable sheet edit in the sheet's own history, and nothing is ever rewritten from the report.

### The file the merge did not finish with

![A sheet head banner naming the merge marker lines in the open file, with a Show the conflicts button, and the file shown read-only underneath as verbatim Script blocks with nothing lifted into rows](images/merge-guards.png)

A file holding merge markers **opens read-only, and totally**: nothing is lifted into rows, Save is
refused, the unlock is gone, and the head banner names the marker lines. This is the one banner this
editor puts at the head of a sheet, and it is there because this is a **state** rather than a finding -
the file is not GDScript, so there is nothing to be quiet about.

The guard is textual and total, and both words are load-bearing:

- **Textual**, because a merge in trouble does not always leave a tidy region. Half of one gets resolved
  by hand and the closing `>>>>>>>` is left behind; an interrupted rebase leaves `|||||||`. Reading
  only well-formed regions answers "no conflicts" for every one of those files, and the sheet then
  lifts marker lines as code and offers to save over somebody's merge. Any marker line anywhere is
  enough. (A marker must **start** the line: an indented `=======` is a row of equals signs inside a
  comment, and blocking a file over one would be a guard nobody could get past.)
- **Total**, because a partial guard is not a guard. Finishing the merge belongs in the tool you
  started it in, and the banner says so; the side-by-side reading of the two versions is still one
  button away.

### The line endings that make every merge worse

Sheets are written with Unix endings on every platform. That is Godot's own convention, it is what the
compiler emits, and it is what the byte-exact round-trip assumes. A checkout with `core.autocrlf=true`
and no `.gitattributes` line quietly undoes it: every save becomes a whole-file diff, and two people
whose git is configured differently produce different bytes from the same edit, so conflicts become
routine instead of rare.

The Doctor notes which of the two it is looking at and shows the one line to commit:

```
*.gd text eol=lf
```

**This plugin never writes git configuration** - not `.git/config`, not `.gitattributes`, not a global
setting. A tool that reconfigures somebody's version control because it preferred a different answer
is a tool nobody can trust with a repository, so the fix is a line you put in your own diff. The note
is advisory and never a warning: a project that has lived happily with CRLF working copies is not
broken.

## The contracts, as one command

The three promises at the top are properties of the files sitting in your repository, and every one of
them can be checked without opening Godot:

```
godot --headless --path . --script addons/eventforge/cli/verify_sheets.gd
```

It reads your project without writing a byte of it, and it exits 0 or 1. Four checks, each one
sentence of the contract spelled out rather than described:

| Check id | The sentence it is | What a failure means |
| --- | --- | --- |
| `parses` | Every file is valid GDScript | A file nothing loads. Merge markers are named as themselves, with their line numbers |
| `round-trip` | Opening a file as a sheet and saving it untouched reproduces it byte for byte | Saving that file from the editor would change a byte nobody asked to change |
| `duplicate-local-token` | No scope declares one baked local twice | Two branches minted the same token and a merge brought both in. Godot refuses the file |
| `migration-asks` | The migration report holds no row waiting on a human | A row whose verb has moved and whose rewrite nothing can make for you |

A failure prints one line in the shape every compiler prints one, so a terminal that turns those into
links does:

```
res://player.gd:41 [duplicate-local-token] Two rows both declare __peer_a3f81c02 in _ready (lines 38, 41). Godot refuses a file that declares one name twice, so this will not run - it is two branches that minted the same token and a merge that brought both in. Re-mint one of them and both rows go on working. Project Doctor lists this line with one chip on it, Re-mint one of them, and the re-mint is an ordinary undoable sheet edit.
verify: 214 file(s) read, 1 failure(s).
```

**Every failure ends by naming the door in the editor that fixes it**, because this gate deliberately
fixes nothing. It reads; you decide.

`--whole` reads the `.gd` half of the fourth check whole rather than sampling it, for the run that
has to be certain - a release check, or a project whose packs disagree with themselves. The verdict
line says which of the two ran, in both directions, so a flag dropped on the way through a build
script cannot look like a run that read everything.

Two things about it are easy to get wrong, so they are worth stating:

- **The check order looks wrong and is load-bearing.** Merge markers and doubled locals are asked
  *before* the engine's parse, because both of those **are** why the engine refuses the file, and both
  are readable off text the engine rejects. Asking the parser first would report a syntax error nobody
  can act on instead of the sentence that names the token and the chip that re-mints it.
- **Hand it paths and it reads exactly those.** Written the way git prints them or the way Godot writes
  them, both being the same file - which is what makes a pre-commit hook two lines long, at about a
  third of a second per file on top of the engine's start. Hand it nothing and it reads the whole
  project, which is what a branch gate wants. `--skip <prefix>` leaves out a folder of deliberately
  broken fixtures, which is the one thing this gate cannot tell from a real file.

The hook and CI recipes - the exact `pre-commit`, `pre-push` and workflow files, which are yours to
read before you install them - are in the version-control guide, along with the merge driver and the
readable-diff setup.

## Working on this as a team

### Everybody is on the same version, because the version is a commit

The plugin lives in `addons/` **inside your repository**. There is no per-machine install to keep in
step, so "which version of the editor are you on" is answered by `git log` like everything else. An
update is a commit, it is reviewed in a pull request, and checking out last month's commit gives you
last month's editor along with last month's sheets. A pack you attach is copied into the project the
same way, and is your project's code from that moment.

The one thing the plugin remembers about your project across sessions is a single line in
`project.godot`:

```
eventsheets/project/vocabulary_version="0.17.0"
```

Two branches that disagree about it resolve by taking either side: the value only moves forward, and
the next edit rewrites it. There is no sidecar file, nothing machine-local, and nothing anybody has to
remember to commit.

### A branch that has been open for three weeks

Nothing goes stale and nothing breaks. A superseded verb keeps its id, its template and its place in
the picker permanently, so a sheet written in an older spelling compiles to exactly the line it always
did - and no sheet is ever rewritten when it is opened or when it is saved, whatever spellings it
holds.

So a long-lived branch merges as ordinary code. Afterwards the sheet's head shows its counting line
again, **Migrate…** opens the receipt, and you take the rewrite when you want it rather than when a
merge decided for you. If you never take it, nothing is wrong: it compiles, it runs, and the Doctor
says so in one line.

### The branch gate is two questions

**Does it hold the contracts?** The verify command above, in CI, so a branch cannot merge a file that
does not parse, will not come back byte for byte, or declares one local twice.

**Is it leaving a decision for somebody else?** **The same command's fourth check** - there is no
second command to add, and nothing for CI to call into the editor for. It reads the same report
`EventSheets.migration_report()` serves in the editor and fails on the rows that `ask`. A row that
does not ask can be rewritten on one click with a receipt in front of you. A row that asks cannot be
rewritten by anything, so landing a branch full of them moves the decision onto whoever opens the
file next month. That is what the gate is for - not because those rows are broken, but because the
person who should decide is the one looking at the sheet.

### Reviewing the migration commit itself

A migration is an ordinary edit in the sheet's own undo history, so it arrives in review as an
ordinary diff: the rows that were rewritten, and nothing else. **That diff is the receipt**, and it
reads as code somebody typed rather than as machine output. Reviewing it is reviewing GDScript, which
is the only review anybody on the team has to know how to do.

## Tips and common mistakes

- **"Superseded" does not mean "hurry".** A sheet full of older spellings is a working sheet. The
  counting line is information, not a chore list, and a project that never migrates anything is a
  project this design is built to support.
- **Migrating rows does not add the declarations the newer rows need.** As in the worked example above,
  the file gate catches that and refuses - but the fix is yours: declare what the new spelling reads
  from, then migrate.
- **A row that asks is not a broken row.** It compiles and it runs. It is a decision, and decisions
  belong to people.
- **In a rename, only ticked lines change.** The lines of other scripts are found by name. The ones that
  certainly mean yours start ticked; read an unticked one before you tick it.
- **A rename made while the editor was closed has no evidence behind it**, so it gets no "did you
  mean". Type the name into the cell; that path is always open.
- **`%name` prevents the node half of this entirely.** It is worth the one click at the moment you drag
  a node into a field, not later.
- **Deleting a pack's folder does not break the sheets that used it.** The rows keep their line and their
  reading. They go quiet-amber and lose the ability to be edited, which is a different and much
  smaller problem than the one people expect.
- **A file with no newline at its end fails the round-trip check.** Saving it from the editor adds one,
  which is a byte, which is the law. Adding the newline yourself is the whole fix.
- **Hooks are per-clone.** `.git/hooks` is not committed, so a teammate who has not set them up is
  stopped by nothing. Put the same command in CI, where it runs for everybody.
