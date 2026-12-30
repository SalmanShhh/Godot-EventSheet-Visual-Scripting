# Changelog

The work not yet released is listed first, under `[Unreleased]`. Each released version keeps its full notes in its own file under `docs/changelog/`, and the index at the bottom of this file lists them newest first. A release moves its section out of `[Unreleased]` into `docs/changelog/vX.Y.Z.md` when it is cut.

## [Unreleased]

### Fixed: a copied or cut event lost its loop, and more

An event with a `for`, a `while` or a For Each came back from a paste without the loop, and after a cut the loop was gone from the sheet. Its With node target, a match, comment or variable among its actions, its breakpoint and several smaller notes were lost the same way. A copied text now holds everything the row holds, for every kind of row, in the same sheet, in another one and after a cut. Texts copied by earlier versions still paste. A text copied by this version is refused by an earlier one, which would have pasted a part of it.

What a text cannot hold, such as a whole function, is named in the status bar and nothing is copied or cut, also when only one of the selected rows is concerned. A pasted variable, signal, enum or class whose name the sheet already has is refused: declared twice, the script did not load. And a pasted text that names a script or an object is no longer read, since Godot runs a script that a text names. The same goes for pasted Juice cards and for a list or dictionary in a script you open: it stays in the file as it is written.

### Fixed: a comment above the functions was drawn below them

In a script with functions below its events, a comment that the file has between the two was drawn at the end of the sheet. So was the comment at the top of a script that holds only functions. It is drawn where the file has it now. The file itself was right and is not changed.

### Fixed: a loop with a note behind its header and an empty line in its body was two rows of code

A loop such as `for i in 3:  # words` opens as code. With an empty line in its body it was two rows, and switching off only the first saved a script that could fail to load. It is one row now, empty lines included. So are a `while`, a `match` and an `else` that open as code.

### Fixed: a copied signal event lost its signal, and one put under another event ran on the spot

An event such as "On pressed" of `$Play`, copied or cut and then pasted, came back as a function nothing connected. The copied text now carries the node, the connect line and the values the handler takes, so the pasted event runs on the same signal, in one handler with the first when both are in the sheet. Pasted beside a handler that has the same name for another node, it is refused. So is a paste into a sheet without the variable or the signal that the event listens to: the script would not load.

A copied event that declares a variable, such as `var k := 1` or an object it makes, joined a function that had the variable already, and Godot did not load the script. That was so for `_ready`, `_process` and `_input` too, and with Duplicate or a Ctrl+drag. The variable of the copy, and every use of it in the copy, now takes a free name such as `k2`. A copy that needs none is pasted word for word. Where a block of code uses the name the copy is refused, and one line says which name.

Dragged or indented under an event that something else runs, a signal event kept its rows but lost its signal: they ran whenever the other event did. That is refused now, with the reason in the status bar and no undo step. It still goes under an event of the same signal.

### Fixed: a script with Windows line ends wrote its first lines twice when saved as a .tres

A script with Windows line ends and `@tool` or `@icon` in it, saved as a .tres, had those lines twice in the script that sheet writes, and Godot did not load it. A `## @ace_tags` line and a one-line description were doubled too. Each is written once now, also when a file mixes the two line ends. `class_name` and `extends` were not doubled.

### Fixed: a connect event moved to the top of a sheet could leave a script that did not load

A `signal.connect(func(): ...)` inside a function is drawn as an event there. Taken out to the top of the sheet with the indent keys or a drag, its line was written into a function that the signal calls: the connection was made only once the signal had fired, and when the line used a variable of the function it came from, Godot did not load the script. Cut and pasted, it lost the node it listened to. The move or the paste is now refused, the sheet stays as it was, and one line says that the event has to stay inside a function or another event. Copied and pasted inside a function or an event, it is written as the connect line it was, where its actions ran on the spot before. A connect at the very top of `_ready` is an event at the top of the sheet already, and nothing changed for it.

### Fixed: saving a .tres sheet as a script lost some rows that were off

Events, groups, comments and actions that are off were kept behind their markers, but a signal, an enum, a function, a code block outside an event's actions, a loop's list or a branch of a match that was off was left out of the .gd without a word, and an Every X Seconds condition with a warning. Saving as a .gd now stops before a file is written and the status line names those rows. Switch them on, delete them, or save as .tres. A group that is off and has a comment above its first event no longer comes apart when the script is opened.

### Fixed: an event switched off in a script could be drawn as on after reopening

An event whose body stands on the header's line, such as `if score > 1: return`, was written behind `# @off` and `if false and` when it was switched off, and drawn as an event that is on, with a condition `false`, when the script was opened again. So was an event with a note behind its `if`. An `elif` or `else` on one line became a line of code. These events now reopen as they were, off. A loop that is off no longer comes back inside an event of its own, and an `if` over several lines keeps those lines while it is off.

- An `else` on one line with a comment above it, such as `else: lives = 3`, is an event of the chain now. Switched off as the line of code it was, it left a script that Godot did not load.
- An `else` with a note behind it is still a line of code. Switching that event off in a script is refused with one line, and so is saving a .tres sheet as a script while it is off, because both left a script that did not load.
- The note behind an `if` stays in the file while the condition it follows is off.
- An action that is off in such a line stays there, as `if score > 1: pass  # @off: return`, so switching it on again gives the file its first bytes.
- A `match` that is off is kept in a script behind `# @off:`, where it was left out of the file, and its branches are drawn as off.

### Fixed: a comment above an else, or above an event that is off, moved inside it at the next save

A comment written directly above `else:`, or above an event switched off, was moved under it by saving the script without an edit. A line reading `# @group:` and a name, typed by hand inside a loop or an event, was left out of the file. Both now stay where they were written, and the comment is a row between the two events. The check that a script comes back byte for byte when it is opened now covers these lines too: a function it cannot write back opens as a block of code instead.

### Fixed: a line after a loop or an event could turn a whole function into code

With a connect that is off inside a loop or an `if`, a next line such as `_else = 1` or `orelse(1)` was taken for an `else`, and the function opened as one block of code. An `elif` or `else` followed by a tab was not seen as one.

### Fixed: an action switched off inside a connect left a script that did not load

In `b.pressed.connect(func(): score += 1)`, switching the action off, not the event, put `# @off:` in front of the closing bracket, so the bracket became part of the comment and Godot did not load the script. So did a note typed on the last action, a connect whose bracket stands at the end of its last line, and one left with nothing but comments. The bracket now stays outside the comment. The action comes back switched off when the sheet is opened again, and switching it on and saving gives back the line as it was. A one-line connect that gets a note is written over several lines and stays that way.

### Fixed: switching an action off dropped the note at the end of its line

An action with a note, such as `score += 1  # words`, was saved without the note when it was switched off. The note is now kept, in a connect and in any other event. An event whose actions are all off with a comment between or under them no longer gains a `pass` row when it is opened again.

### Fixed: an edit in a long sheet could throw you far away from the row you were editing

In a sheet of more than a hundred rows with long comments or texts, any edit (Ctrl+/, a value, a row added or deleted, an undo) could leave the view thousands of pixels away. The row at the top of the view now stays there, at the same share of its height, also when rows were added or deleted above it. When that row itself is deleted or moved, the first row under it that stayed keeps its place instead, and an undo or redo beside rows in view leaves the view alone. A row you drag or move with Alt+Up and Alt+Down is followed when it would leave the view, also by the undo and redo of that move. The same goes for both panes of a split view, and for a script read again after its file changed on disk: while its events are worked out it shows the code of that function, then the row you were at.

### Fixed: switching back to a long sheet's tab lost the place

A long sheet shows the minimap beside it and a short one does not. Coming back to a long sheet with wrapping rows, such as long comments, from a short one, the place was put back before the minimap took its width, so the rows wrapped again and the view landed somewhere else, further off the more the sheet was zoomed. The width is now settled first, and the row at the top of the view is the one that was there, also with the code panel or the split view open. The rows are not wrapped twice on the way any more, so going back to a sheet of thousands of rows is quicker too. The view also stays put when the rest of a long sheet's rows are built a moment later, which could move it a few rows up, with or without a change of tab.

### Fixed: Ctrl+/ switched off rows that a script cannot keep, and the save dropped them

A signal, an enum, a code block or a function switched off with Ctrl+/ was left out of the .gd at the next save without a word. A script has no place for such a row while it is off, so Ctrl+/ now leaves it on, and the rows under it that a click selects with it stay as they are. The status line says that only events, groups and comments can be disabled, after the number of rows that were toggled when there are any. A row that is already off can be switched on, and a sheet kept as a .tres switches them both ways as before. A block row, which could not be disabled before either, now leaves the rows inside it alone in the same way. A variable row has no on and off, so it stays as it is in either kind of sheet while the rows selected beside it switch; in a .tres such a selection used to stop half way, with no undo step.

### Fixed: switching off a connect event in a script lost its lines at the next save

A `signal.connect(func(): ...)` written below the top of `_ready`, or in any other function, is drawn as an event. Switching that event off with Ctrl+/ and saving a .gd removed its lines from the file. They now stay behind `# @off` and `if false:`, so the signal is not connected while the event is off, and the sheet reads them back as the same event, switched off.

### Fixed: a new sheet holding comments but no event and no function lost them at its first save

Saving such a sheet as a .gd wrote the file without the comments, and the rows were gone from the screen. They are written into the file again, and the sheet reads them back. A sheet with a function keeps its comments where it did before. A comment stays on the screen after the save when it stands beside one with an empty line in it or one that is switched off, and a comment switched off comes back as that comment. The same goes for a comment ticked to show in the manual, for one that opens with an @, for a comment of 60 characters or more that is the sheet's last, and for the comments and events below one with three double quotes in it. In a script you open, a `##` paragraph with an empty line above and below it, such as the one that describes the class under `extends`, is now a comment row too, unless it opens the file or has an empty `##` line in it.

The card on the sheet's name no longer says a long `#` comment at the end of a file as its description: it is a comment row, and Edit description… leaves it alone.

### Fixed: changing a script's name, base, icon or description broke its first lines

Edit description…, the Class window, the Behaviour settings, the Sheet Type form and the fields of the sheet's head now write a script's first lines through one piece of code, and it checks its own work: an edit is kept only when the file would differ in the line you changed and nowhere else among those lines, and when it reads back what you typed. When it does not, the sheet stays as it was, there is no undo step, and the status line says to edit the line in the script.

- With a comment, a `#region`, `@abstract` or `@warning_ignore_start` line among the first lines, or with `class_name` and `extends` on one line, giving the class another base wrote a second `extends` or nothing at all, and the script no longer loaded or kept its old base. The base that is there is changed now, and the rest of its line stays. Renaming such a one-line class keeps its base. Saving a script with such a comment as a .tres writes `extends` once.
- When a script's description is a `##` paragraph of its own, or stands above `class_name` or `@abstract`, the forms opened with an empty field, and an edit left the file with two or three descriptions. They open with that text now, and an edit changes it where it stands or takes it away. With several `##` paragraphs the first is the description, as in Godot. A description of several lines directly under `extends` still opens with its first line in a one-line field, and an edit there changes that line alone.
- Taking away a description that has an empty line on both sides takes one of the two with it.
- The `##` lines that run on to a script's first member are about that member, as in Godot, also when one of them is a `## @tutorial` line. The card on the sheet's name does not say them as the description, and no description edit touches them.
- A description added to a script that had none was written twice, above and below `extends`. It is written once, directly under `extends`, or above `class_name` in a script with no `extends` line of its own, also when a base is given to it later.
- A `## @tutorial`, `## @deprecated` or `## @experimental` line below the description stays in the file when the description is changed or cleared.
- **Apply** in the Sheet Type form took the `##` line under `extends` out of a script without a class name, with nothing changed. It changes nothing now. A name, a base, an icon or **Runs in the editor too** changed in that form is written into the script; before, only a new name for a class that had one was. A field the chosen type hides is left as the script has it. **Apply** also works for a script that extends another by its path, where it was off.
- An icon given to a script that has `extends` above `class_name` is written above both, where Godot wants it.
- The `@tool` switch and **Runs in the editor too** see an `@tool` that shares its line with a note or with `class_name`, and turn it off. They wrote a second `@tool` before.

### Fixed: zooming with the mouse wheel threw you to another part of the sheet

On a sheet that was scrolled down, a Ctrl+mouse wheel notch could land thousands of pixels away from what you were looking at, and near the foot it could be cut short. The row under the pointer now stays under it, at the same share of its height, also for several notches at once, and sideways as far as the sheet can scroll.

### Fixed: the sheet could not be scrolled to its end after zooming with the mouse wheel

After a Ctrl+mouse wheel zoom the scroll bar kept the length the sheet had before it, so zooming in left the lower part out of reach until you changed tabs. Closing the split view could leave the opposite: a scroll bar longer than the sheet, scrolling into empty space. The scroll bar now matches the sheet in both cases.

### Fixed: the missing node warning looked at the saved scene, not the open one

A node added, renamed or removed in the editor was only seen by the sheet's checks after the scene was saved, so the sheet warned about a node that was there, or said nothing about one that was gone. A scene that is open, in front or in a tab behind, is now read as it stands, and the sheet checks again when its nodes change. A closed scene is read from its file as before. Godot 4.6 reads the open nodes of the front scene only.

### Fixed: a search on one node's page of the add window

On the page of a picked node, **destroy** found nothing although the full search finds **Queue Free** for it, and **Add** stayed on with a row left over from an earlier search. The node's page now answers to the words the full search answers to, in the same order, and **Add** is off whenever no row is highlighted, on every list of that window.

### Fixed: the first save of a new sheet made its earlier undo steps useless

After a new sheet was saved for the first time, or a sheet was saved under another name, Ctrl+Z did nothing for the steps made before and said they belonged to a tab that had been closed. Those steps can be taken back again, and saving afterwards writes the file the tab stands on now.

### Fixed: rows saved in the sheet were lost when the same script was saved in Godot's Script tab

Godot reads a changed file again only when its window gets the focus back, so after a sheet was saved the Script tab still showed the old text, and Ctrl+S there wrote it over the new rows. Every script the plugin writes is now brought up to date in Godot at once, also when it is written twice within a second, as by a quick undo and redo. A Script tab holding typing you have not saved is not replaced: Godot asks what to do, with its own window. **Reload from disk** takes the sheet's rows, and **Ignore external changes** writes the tab's text over the file.

### Fixed: what the README and the uninstall guide say

- The uninstall guide told you to wait for a Doctor verdict it never gives, with a command a normal install does not have. It now shows the line at the top of the Doctor's window, says to wait until the check is finished and that no errors is enough, and names all three folders.
- The README called the MCP server opt-in. It is on from the start and can be switched off.
- Godot 4.7 is the oldest version tested; the README said 4.6 or newer.

### Fixed: For Each over a list of plain values with a Wait

- A **For Each** over numbers, texts, vectors, enums or other plain values, in an event with a **Wait**, wrote a script Godot refused to load. The check for objects freed during the wait is now written in a way Godot takes for any list, and left out over a variable declared to hold plain values.
- That check now also works in a game run from the editor. A freed object in the list stopped the event with "previously freed instance", there and in a **For Each** spread over several frames.
- A script saved before keeps the check it has until the loop's list is changed. A waiting **For Each** in a script, with or without the check, now opens as a row instead of code.

### Fixed: Juice waits in a recorded movie, an older Juice pack, and a new save folder

- With Movie Maker, the delay and the repeats of a juice card, a **Pause**, a **Hold** and a **Loop Back** now wait in film time: half a second is half a second of the movie, at most one frame more, however long its frames took to make. Play Juice and Wait, the cooldown and the progress of a play count the same way. A game started with `--fixed-fps` but without Movie Maker keeps real time for all of these.
- In a normal run these waits count from the moment they were asked for and end in the first frame that reaches their length, give or take two thousandths of a second, also in `_ready` after a slow load, with several waits open at once and through a slow frame. The **Wait Between** of a looping list, and a card that changes something for a time, count as they did before: after a slow frame they can end early. Update the Juice pack to get both.
- A Juice pack from before typed cards no longer shows "0 juice cards" and red lines in the Inspector: its cards are counted as before.
- **Save System** makes its save folder before it writes. A **Save Directory** such as `user://saves` that did not exist saved nothing. A folder that cannot be made still fires **On Save Failed**, and says so. Update the Save System pack to get it.

### Fixed: going back to a long sheet showed a blank page and lost your place

Switching from a short sheet back to a long one could show a mostly blank sheet with no scroll bar, and every switch back started at the top again. A tab now comes back whole and scrollable, at the place you left it, across and down, also at the very end of a sheet and after the sheet changed in the meantime. After a zoom on another tab, the row that was at the top of the view is back at the top, or as near to it as the end of the sheet allows.

### Changed: copy, cut and paste of conditions and actions

- Paste now gives what was copied last. After copying a row and then one action, Ctrl+V pasted the row again: conditions and actions now go to the system clipboard too, so they paste in another project or editor window, and text copied in another program is not answered with an older row.
- **Cut** with a condition or action selected takes that cell only. It deleted the whole event.
- Ctrl+click several conditions and actions, in one event or in several, and Copy or Cut takes them all in the order of the sheet. Paste adds them to the selected event, conditions with the conditions and actions with the actions.
- A new condition or action now lands under the selected one instead of at the end: from the add window (several with Shift+Done), from a quick add, from a typed line and from a paste. With none of that list selected, or from a **+ Add** link, it goes to the end as before.
- A condition or action pasted back into its own event gets local variable names of its own, as a pasted event does. A copied **Play Sound** declared the same variable twice, and the saved script did not load.
- **Copy**, **Cut** and **Delete** take what is selected. An event right-clicked earlier, even on another tab, was taken in place of the one selected since.
- With only a branch of a match selected, **Copy** and **Cut** say there is nothing to copy and leave the clipboard as it was. They wrote an empty snippet over it.
- After a quick add of a new event, its first value opens on that event. A later event with the same condition was opened and selected instead.

### Added: a call to your own function leads there and explains itself

A condition or action that calls a function of the sheet now has **Go to Function** on its right-click menu, and Ctrl+click on the function's name goes there too, unfolding what hides it. Ctrl+click elsewhere on the cell still adds it to the selection. The hover words of such a call list the parameters that have a description, with their types.

### Changed: undo and redo say what changed, and show it

The status line names the step and the event, as in **Undid: Delete Row, event 12**, and says how many rows changed when it is more than one. A changed row that is off screen is brought to the middle of the view, unfolding what hides it, and it pulses once (not with Reduced Motion). A row already on screen leaves the view where it is.

### Changed: a found row lands in the middle of the view

Find, bookmarks, the Doctor, the Outline and the other places that lead to a row now put a row that was off screen, or cut by an edge, in the middle of the view instead of at its edge. Arrow keys scroll as before.

### Fixed: closing a tab that is not in front switched the sheet you were reading

Closing a tab behind the front one now leaves the front sheet as it is, with its selection and scroll place. Saving from the close prompt of such a tab brings you back too.

### Fixed: Play after "Check the project" could print script errors and leave the plugin half working

Pressing Play or Save shortly after **Check the project** could print `Could not find script for class` errors, on a project Godot was still reading for the first time. A script of the plugin that failed stayed broken until the editor was restarted, and with it, for some of them, saving unsaved sheets on Play. The plugin had been marking some of its own scripts as edited, so Godot rewrote and reloaded them on every Save and Play. It no longer does.

### Fixed: closing the editor could end in an access violation

Godot could end with error 0xC0000005 while closing, after the plugin had unloaded, when one of the two background reads of the workspace (the behaviour library's search list, the guides' recipes) had not been taken back. Godot itself can still end that way when it is closed during the first open of a project, while it reads every script for its help: it does so without the plugin too.

### Fixed: a second event on the same signal no longer connects it twice

Adding another event with a trigger to a sheet that had been saved and reopened could write its `connect` line a second time, and Godot then reported the signal as already connected on every start. The two events now share one line and one handler. A line of your own that asks for `CONNECT_ONE_SHOT`, `CONNECT_DEFERRED` or `.bind()` keeps its handler to itself, and the new event gets its own. A file that already has the line twice keeps it: delete one of the two in its `_ready` code.

### Faster: checking the kind of a value while you type, in a large sheet

On the largest pack, 438 functions, checking an accepted value takes about 32 ms instead of 100 ms, and the first check of the whole sheet about 0.7 s instead of 1 s. The answers are the same.

### Fixed: the guides say what the Expressions panel and autoload packs do

- The pack guides describe where the Expressions panel lists a behaviour, and the **Behaviour lookups** setting. The Self group they named is gone.
- Guides for packs that use a resource say to add the resource pack from the Behaviour library.
- The guides no longer mention an fx button that is gone, list yes/no readings in the Expressions panel, or say that the guarded lookup finds a child added from code under any name. The loader behaviours are named as packs to add from the Behaviour library, and the Drunken Walkers readings are written as they are typed.
- A guide written by **Write this guide** reads an autoload pack by its autoload name, never by a node path.

### Fixed: a raycast row's window, some hover help and batch edit

- A new row no longer opens with a value of the last row that names what this sheet does not have, such as a variable of another sheet. That box opens on its default, so Done is not off before anything is typed.
- When a variable box has nothing to offer, the head of the window names the class that is missing instead of saying the sheet has no variables, and says nothing when the empty box says it itself. **New variable...** is the one button beside the box, and it starts with the name the row expects.
- The hover help of boxes that refuse an empty box says what to write instead (`""` or `null`): Copy Values From, Matches Properties Of, Instantiate Scene's group, Preview Table Rolls, Set Draw Style and others.
- In batch edit, a box whose "all" tick is off is not written, so emptying it no longer keeps Done off, and what it holds is not remembered: the next new row of that action opens with the default.

### Fixed: dragging a parameter's name refreshes the window

- The Code line, the red text and the hints kept the number from before the drag, because the box never said it had changed. Done already wrote the dragged number.

### Fixed: a global added in Project Settings is recognised

- Godot's Project Settings saves a global by id (`uid://`), and the plugin read the path. A global added there is now the same as one added by the plugin, whether it is a scene or a script: its rows write the global's name instead of asking for a node, and the picker, autocomplete, the Project Doctor and saving an autoload sheet find it. A global added, renamed or removed while the editor is open is noticed. An **On ...** trigger of a pack whose global is a scene now connects. An event made before this that warns `connection skipped` is mended by picking its trigger again (if it reopened as a function, add the trigger again and move its actions into it).

### Changed: the Add toolbar is icons

- The eight ways to add something are flat icon buttons with a rule between the pairs, drawn like Godot's own strips and following the editor's theme and scale: Event, Sub-event, Condition, Action, Group, Comment, Variable, Function. Resting the pointer shows the name, what it does and its key, including a key you have rebound since in Editor Settings. Function names its F, and Variable names the window's own field for making one the whole project shares. **View ▸ Text labels** brings the words back beside the icons; with words the strip takes two lines where it does not fit on one.

### Fixed: a new group asks for its name

- On a sheet not yet saved as a script, the Group button and `G` added the group and printed an error in Output, and no window opened. **Edit group** now opens with the name selected, for an empty group and for one wrapped around the selected rows, and what you type is kept.

### Fixed: Save & Quit writes your unsaved sheets

- After any edit to a sheet, Godot quit, reloaded or returned to the project list with "Save modified resources before closing?", whose Save button writes resources only, so the sheet was not written. Godot now asks its question that names each unsaved sheet, and its Save button writes them. A sheet already saved is no longer asked about. The same goes for a sheet left unsaved after you added a behaviour from the Behaviour library, turned a global on or off, named a physics layer or added a control: Godot no longer counts those as unsaved, because they are on disk already.
- A sheet that cannot be written (never saved, say) is named with the reason, and Godot asks again after its Save button until you choose Don't Save or Cancel. After Don't Save it is offered at the next start.
- Godot does not name the sheets when something else of yours is unsaved too, and tells plugins nothing there. With a resource edited in the Inspector, "Save modified resources before closing?" still appears and writes no script sheet. With a scene, Don't Save on its question quits without writing a script sheet. The sheets left unwritten are offered again at the next start. A `.tres` sheet is a resource, and Godot writes it itself, even after Don't Save on the scene.

### Fixed: the parameters window gives back the word and the number a row holds

- A dropdown whose list does not have the word the row holds shows that word, and Done writes it back. It used to select the first choice and write that.
- A custom block's number box and a shader dial show the exact number, and a value typed into it counts even when it is the number already shown, so an empty value can be set to 0. The arrows, the wheel and a drag still move by the step, and a dial's slider and box agree on its ends.

### Added: the EventSheet tab can be a window of its own in Godot 4.8

- Right-click the **EventSheet** tab and pick **Make Floating**, as with Godot's own 2D, 3D and Script screens. Closing the window puts the tab back with its sheets, and the editor starts with it floating where you left it. A window made before the tab was ever opened is given a usable size. Godot 4.6 and 4.7 are unchanged.

### Added: ray, point and shape checks that fill a result you keep (Godot 4.8)

- Conditions **Intersect Ray Into**, **Intersect Point Into** and **Intersect Shape Into**, 2D and 3D, for games that cast many times a frame. The check is the condition: its actions run only when something was hit. After a miss a ray result still holds the previous hit, so read it only under the check; a point or shape result is empty, with an Intersection Count of 0.
- Expressions **Ray Into Position**, **Ray Into Normal**, **Ray Into Collider**, **Intersection Count** and **Intersection Collider** read it.
- The picker offers them on Godot 4.8 and newer only. A script that uses the calls opens and saves unchanged on an older Godot, and its row says which version it needs. Older rows are unchanged.
- Each of their variable boxes offers only variables of the class it needs, made with `new()` or with `create(...)`. **New variable...** beside an empty one opens Add Variable with the class, its `new()` and the Inspector box off, so the script loads.

### Changed: the packs that cast rays reuse their query

- **Line Of Sight**, **Line Of Sight 3D**, **Targeting**, **Targeting 3D**, **Bullet** and **Bullet 3D** make one ray query and fill it in again before each cast, as Godot's class reference advises, instead of making a new one every time. What they answer is the same.

### Added: UI that moves with things in the world

- **Keep Above** and **Stop Keeping Above** of the HUD Kit pack keep a control, such as a health bar, above a 2D or 3D object, in the same drawn frame, on a CanvasLayer that is moved, scaled, rotated or follows the view (with Follow Viewport Scale at 1).
- New expressions: **Screen Point To World (3D)**, **World Point For UI**, **World Point For UI (3D)** and **World Point Under UI**, for controls on a CanvasLayer that is moved, scaled or follows the view (with Follow Viewport Scale at 1). The descriptions of World Point To Screen, Project To Screen (3D) and Set Control World Position say where they stop.

### Added: five screen effects that stay on

- **Set Screen Effect** of the Screen FX pack keeps chromatic, directional blur, motion blur, radial blur or invert on until it is turned off, for an options checkbox or a state that lasts, and **Screen Effect Is On** asks. A pulse of a kept effect comes back to the kept amount, and Clear Screen Effects turns it off.

### Added: Retro 3D, the look of the first 3D consoles

- A new behavior, **Retro 3D**. Put it under a 3D model, or under the root of a level, and every surface wears the look while the game runs: corners that wobble on a coarse screen grid, textures that bend and show their pixels, light on corners instead of pixels. Textures, colours, holes, see-through parts and outlines come along.
- Dials for the wobble, the lines of the grid and the bend of the textures, and one row, **Pulse Wobble**, for a hit or an explosion. A pulse on one copy of a model leaves the other copies alone, also when the copy is made while the game runs.
- The model's files are not changed. **Retro Enabled** off gives the model its own materials back.
- For models with a skeleton, MultiMesh and GridMap, in the Compatibility, Mobile and Forward+ renderers. It needs Godot 4.7 or newer. In Mobile and Forward+ a surface with the look shows the shadows of the sun but not those of lamps, as with every material Godot lights per vertex. The shaders are ordinary `.gdshader` files that a ShaderMaterial can wear without the behavior.
- Two look files come with the pack: a screen look with dither (and scanlines, switched off) for **Use Look**, and an `Environment` with fog close by for any `WorldEnvironment`.
- A guide, [How to Make a Game Look Like the First 3D Consoles](docs/GUIDE-HOW-TO-MAKE-A-GAME-LOOK-LIKE-THE-FIRST-3D-CONSOLES.md), shows the whole look in four steps, the 320 by 240 picture as a project setting among them. A new showcase, **Retro Room**, wears all of it.

### Added: update the behaviors a project already has

- A newer version of the plugin leaves the behaviors in your project as they were. **Sheet > Behaviour library…** now has **Updates** when some of them differ from the library's. Each row names the files that would be replaced, **Update** does one, **Update all** does them all, and nothing is updated by itself. Nothing of the plugin loads a behaviour's scripts until Godot has registered its new classes, so adding or updating one prints no red parse errors.
- The other behaviors and helper scripts it needs come along. Values saved in scenes stay, files of your own in the folder stay, and open sheets, scenes and the picker follow the new files. The old folder goes to the system trash, or is deleted permanently on a drive that has none. When a file cannot be written, an open scene, sheet or script has unsaved changes, the folder has a link in it or the project was opened by a network path, nothing is updated and the window says why.
- A file you changed yourself looks the same as an old one, so read the names first. Ctrl+Z does not undo an update.
- Right after an editor that was not closed normally, Godot reads every script of the project again, and in that minute new files can crash Godot 4.7. The window opens and lists as always, and its buttons come on by themselves when Godot is done. The same holds for everything else that makes files: a saved template, a shared sheet, a data table, a global, a tool, a rename with a scene open. The file is there at once or, in a new folder, when Godot is done, and the status line says so. The wait ends about ten seconds after Godot has read the last script.
- The Project Doctor has one note about it, with a door to the window.

### Fixed: Godot no longer crashes after one of the plugin's windows was open during an import

- Godot has one progress window, which it shows inside the window that is open just then and leaves in there. When that window was thrown away, Godot crashed the next time it had progress to show, so opening Welcome a second time could end in a crash, and in a project without the behaviors it was adding. The progress window goes back to the main window as soon as it is hidden, whichever window it was shown in.
- Switching between a dark and a light editor theme and then turning the plugin off and on again no longer closes Godot while it redraws the plugin's icons.

### Changed: screen effects cost less by themselves

- Shockwave, the fades, Chromatic Pulse, the smears and Invert of the Screen FX pack, and what the Juice and Juice 3D behaviours draw over the screen, no longer ask Godot for the softer copies of the screen that only Blur needs. Blur asks for them while it plays. There is nothing to choose and nothing to change in a project.
- The pictures stay what they were, also where a script or an animation turns the `blur` of the shader itself. A chromatic kick of a Juice behaviour can differ by a few steps of 255 along sharp edges. A shader of your own on the rectangle, or a material file of your own, is left alone.
- The first shockwave and the second colour effect no longer stutter on a PC or in a browser that has not drawn them before: the Screen FX layer builds those shaders while its scene loads. An effect added at strength 0 is built then too.

### Added: an effect on some 2D objects only

- Four ready-made materials come with the Screen FX pack: `group_blur.tres`, `group_pixelate.tres`, `group_desaturate.tres` and `group_dither.tres`. Put the objects under Godot's own `CanvasGroup`, give it one of them, and only those objects change. See-through and soft edges stay as they are, and the blocks and dots move with the group.
- The effect rows and the Shader Value card of a Juice Player turn them, so there is nothing new to learn. The files need neither the plugin nor a Screen FX layer. The Screen FX guide has the steps, with a picture.

### Added: choose which Screen FX a Juice Player plays on

- For a scene with more than one Screen FX: pick a node in the new **Screen Fx** property of a Juice Player, and all its cards play on that one. A list file needs nothing in it, so one file serves scenes with different layers. The Juice behaviour has the same property for its moments. Empty is the first one in the scene, as before.
- A **Hold** card or moment step gives its effect back to the Screen FX it was held on. Stop, Restore and Revert wrote the strength to whichever Screen FX was found by then, so another one could lose an effect of its own or keep one it never had. When the held one is gone, nothing is written.

### Changed: Load Scene In The Background loads any file, a Juice list too

- The first play of a Juice list, or the first spawn of an enemy that has one, reads the card kinds, sounds and scenes of the list in that frame, 25 to 90 ms on the PC it was measured on. **Load File In The Background**, the new name of Load Scene In The Background, loads them behind a loading screen, and the first play takes 1 to 4 ms. **File Has Finished Loading** says when the file is there. Every row uses it as before.
- The folder button beside the file lists every kind of file, a file that is not there is said beside the box, and the picker finds the row by **load juice early** and **preload** too. Projects that use the old rows open and run unchanged: the line they write is the same.
- In a web game exported without threads the row loads the file at once, and the game waits. The Juice guide has the rows for a loading screen.

### Added: find a way across a grid

- Eight **Grid Pathfinding** rows for tactics, roguelikes and tower defence, on Godot's own `AStarGrid2D`. **Make Grid From Tilemap** reads the walls from a TileMapLayer, **Route Between Cells** gives the way as a list for a For Each, and **There Is A Route** and **Cell Is Free** answer questions. **Block Cell**, **Free Cell**, **Set Cell Cost** and **Set Diagonal Movement** change the grid. A cell outside the grid gives no route, without the error Godot prints.
- The grid is an ordinary variable, and `AStarGrid2D` is in the type list of Add Variable. Scripts that already use it open as these rows where the line is the same.
- For square tiles and for isometric tiles with a Diamond tile layout. Hexagons and the other isometric layouts do not work.
- Three examples in the guide Tiles, Streaming and Mods: a unit that shows and walks its route, an enemy that takes one step each turn, a tower that may not close the last way.

### Fixed: opening and closing a row's window keeps what the row holds

A number or an on/off value of a behaviour's row could be changed by opening its window and pressing Done: a variable or
expression became `0.0` or `false`, and a number such as `0.35` was rounded to `0.4`. A number is now typed in the
expression field, on or off in a box that offers `true` and `false` and takes a variable, and a value you leave alone is
written back exactly as it was. While such a box is empty, Done stays off. A
physics mask written as a name, a shader dial's number and a custom block's fields are kept the same way. A row that
already lost its value has to be typed in again.

A box emptied where the row needs something, such as the seconds of **Wait**, is now said under the box with Done off,
instead of being written as a line that does not parse; the value editor on the sheet and a custom block's number and
on/off boxes say the same. A box that may be empty still may be: an optional argument, or words between quotes. A comma
in a box for one value is refused too, and `1,5` says to write `1.5`; boxes that take a list of arguments take one as
before, and so does a box of your own verb that starts on several values or writes a whole array or vector. A row that already held such a value can be closed unchanged.

### Fixed: a behavior from the library brings every file it needs

- Juice added on its own came without the Moment files that its six ready-made moments are made of, and every export printed errors about them. Screen FX, Codex, Prompts and Status Effects had the same gap. Each now brings the other behavior, and the Behaviour library names it before you add. In a project that already has Juice, add **Moment Resource** from the Behaviour library.
- Juice and Object Pool also bring the small helper scripts they load, `bus_mix.gd` and `pooled_nodes.gd`. Without `pooled_nodes.gd` a Remove Node card freed a node of a pool and did not hand it back.
- **Tidy behaviours** ticks two behaviors that only use each other, as nothing else in the project does.

### Fixed: adding a behavior no longer asks a node to be a file

- Adding Stat Forge said "this pack expects a StatSheetResource - the Doctor will say so until it has one". That is a kind of file, which no node can be. The note is now given only for a pack that needs a kind of node.

### Fixed: editing a row keeps the variable it names

- A row that names a parameter or a local of its function (`items.append(cell)`, `board.set_point_solid(cell)`) was moved to a variable of the sheet when its window was opened and closed with Done. Where the sheet had no variable of that type, Done stayed off. The window now keeps the name, also in Edit Values Across Selection, and the Properties bar shows it.

### Added: the Doctor names file paths with the wrong capitals

- A path such as `res://art/hero.png` for a file that is `res://Art/Hero.png` opens in the editor on Windows and is not found by any exported game, the Windows one included. The Project Doctor's Ship It section now names each one: the file, the line, what is written and what the file is called. It reads scripts, event sheets, scenes, resources, shaders, `project.godot` and import settings.
- **Use the real name** under the finding corrects the capitals of that path and touches nothing else on the line. The old version of a script or a sheet is in Sheet Backups, and a project setting is one Ctrl+Z.
- Two files or folders that differ only in capitals are named too: Windows cannot hold both.

### Added: a save knows which version of the game wrote it

- The Save System records the game version (Project Settings > Application > Config > Version) and the time on every save, with no row for it. **Slot Game Version**, **Slot Saved Time** and **Slot Is From A Newer Version** read them for any slot without loading it. A record that is damaged or edited by hand answers "" and 0 for what cannot be read.
- **On Save Is From A Newer Version** fires inside Load Game before anything is applied. **Stop This Load** in it leaves the save alone, and nothing writes over that slot until the game goes on with it. After that the slot is this game's own, also when the file has a higher Save Version. A project that does not use the trigger loads as before, with one warning in Output.
- The record is one more key in the save file, `__saved_by`. Read All, List Save Keys and Save Key Count do not list it. A game built with an older Save System does list it if it opens such a file.

### Fixed: an exported game no longer carries the plugin

- With Godot's default export preset, every game shipped the plugin's own files too: about 20 MB, for a game that never uses them. They are left out now, in a normal export, a pack only export and an export on a build server. Behaviours, looks and everything else in your project's own folders ship as before.
- A file of the plugin that your game uses is still exported, with what it needs in turn: one that a scene, a script, an autoload or a project setting names, a class of the plugin used in a script, or a sheet saved as a `.tres` that the game can load. A file or a table that names the whole `res://addons` folder keeps all of them. One line in Output says how many files were left out, how many were kept, and which file of yours needs them.
- **Project Settings > Eventsheets > Export > Leave Out Plugin Files** (Advanced Settings on) is the way back, for a game that should carry them all.

### Fixed: an autoload of your game no longer stops a behaviour from loading

- An autoload called `ShotMode`, `Directions`, `DirectionMode`, `HoverMode` or `BounceMode` stopped Camera Rail, Camera Rail 3D, Drag & Drop or the Virtual Cursor from loading, because Godot reads a type as an autoload first. They load beside one now. The names are unchanged, so `CameraRailBehavior.ShotMode.FLY` in a script of yours works as before.
- Four private helper classes have longer names, because Godot refuses a class beside an autoload of its name: `Walker` and `Mark` of Drunken Walkers (now `DrunkenWalker` and `WalkerMark`), `Beat` of Encounter Timeline (`EncounterBeat`) and `Storylet` of the Storylet Weaver (`StoryletRecord`). A script of your own that names `DrunkenWalkersAddon.Walker`, `DrunkenWalkersAddon.Mark`, `EncounterTimelineBehavior.Beat` or `StoryletsAddon.Storylet` has to use the new name.

### Changed: screen effects copy the screen less often

- In the Screen FX post stack, **vignette**, **letterbox** and **scanlines** no longer need a copy of the screen: they are laid over the picture. Colour effects that follow each other (**saturate**, **desaturate**, **colour grade**, **dither**, **film grain**, **See As** and **Correct Colours For**) share one copy and one pass, up to eight of them. Before, every effect that was on took a copy and a pass of its own. Bloom, pixelate, fisheye, glitch, ghosting and double vision still do.
- The picture, the order of the stack, every row, saved looks and saved scenes stay as they are, and Post Effect Count still says how many effects are on. Rounding can differ by one step of 255 for each effect, and a dither over other colour effects can then fall the other way on a few pixels.
- For scripts: `post_vignette.gdshader`, `post_letterbox.gdshader` and `post_scanlines.gdshader` blend over what is there and do not read the screen, with or without a BackBufferCopy. On a rectangle of your own in a see-through window they leave the window see-through, where they used to make it solid. An effect drawn together with its neighbours has its own rectangle hidden. Its material still holds its dials, and a dial set there still shows. A node of your own that you move between two effects is still drawn between them, also one held by a plain Node.

### Added: choose when Targeting checks a held lock

- Targeting and Targeting 3D have **Process Callback** in the Inspector: Physics checks a held lock on the physics tick, as before, and Idle checks it on every drawn frame, for targets moved in On Process or by a Tween. It can be changed while the game runs.

### Fixed: Targeting no longer locks a target that is being deleted

- An enemy freed with Queue Free is still in its group until the end of the frame, so a Lock On To Nearest under **On Target Lost** took the dying one again, and one death was announced two or three times. A target waiting to be deleted is now stepped over by Lock On To Nearest, Lock On To, Cycle Target, Snap On Aim Down Sights, Assisted Aim and Magnetism, in Targeting and in Targeting 3D. One that is put away in a pool counts as before.
- A search on every frame could take the next target before the death of the held one was noticed, and **On Target Lost** never fired. It fires once now, before the next **On Target Locked**.

### Fixed: Add To and Subtract From are not offered for a choice

- A variable that holds one of a list of choices, an enum or an `@export_enum` of a whole number, is no longer offered with Add To and Subtract From, in the packs and in your own scripts: only Set is. Flags and plain numbers keep both.
- A sheet that has such a row opens, reads, compiles and saves as before, and nothing asks to migrate it.

### Fixed: a parameter written with := is a parameter like the others

- Renaming `amount` in `func g(amount := 2)` gives `func g(x := 2)`, with the body renamed too. The default was lost, and the body kept the old name.
- A parameter, local or variable named like a Godot property (`amount`, `position`, `value`, `velocity`) is renamed in the lines that set it too. `position = position.round()` became `position = x.round()`, which moved the node. The Rename window lists these lines.
- Edit Parameter accepts a change when a `:=` default stands after another default. It refused it, saying that a parameter with a default came before one without.
- The other parameters of the function keep the spelling they were written with, and Type says **The default's type (:=)** for one that takes its type from its default.

### Changed: icons instead of words under a Juice Player's list and at the end of the toolbar

- The buttons under a Juice Player's list are one row of flat icons, as Godot draws them in its own panels: **Play**, **Stop**, **Skip**, **Repeat the preview**, then **Debug view**, then **Save as file**, **Load from file** and **Find what plays this**. Repeat and Debug view stay lit while they are on. **Restore** is gone, here and on the event sheet toolbar, because **Stop** does the same: it stops the preview and puts everything back as it was. **Try at strength** keeps its name beside its number.
- The toolbar's **Events**, **Code** and **Both** are three icons with the chosen one lit, and the chevron is an icon too. **View > Text labels** still shows them as words.
- Rest the pointer on any of them to read its name and what it does. Tab still reaches each one, and a theme without an icon shows the word.
- A Juice list opened from the FileSystem dock, with no Juice Player in the open scene to play it, shows the **Debug view** icon alone at the left edge, with no rule before it.
- Fixed: after Ctrl+Z a Juice Player's list kept showing cards the player no longer had, over a line that said "0 juice cards". The list now follows undo and redo. With a file in the Moment File slot, that line names the file whose cards it counts.

### Fixed: a switch of the editor theme reaches the toolbar and the Inspector at once

- **Save**, **Undo**, **Redo** and the Add buttons of the event sheet toolbar kept the icons of the old theme when Godot was switched between a dark and a light theme. They now wear the new theme's icons at once.
- In the Inspector the headings, the explanations, the card lists and the rows of choices a behaviour adds kept their old colours too, white on light grey or black. They now look as in an editor started in that theme, and open cards, selected cards (the shapes of a Drawing Prefab too) and an open **Debug view** stay as they were.
- The timeline of **Debug view** was black in every theme. It is drawn in the colours of the editor.
- The icon of a script of yours or of a behaviour still changes with the next start: Godot bakes its colours in when it imports the file.

### Fixed: the end of the event sheet toolbar is never cut off

- In a narrow editor window **Events**, **Code** and **Both** could be partly or wholly outside the sheet. The Quick add field now gives way first and then the toolbar wraps. The find bar, the buttons of a selected Juice row, the status line, the bar after a game error and the head of the generated code wrap as well. With room for everything the toolbar looks as before. The chevron and **View > Text labels** no longer bring back a find bar you closed, or hide one that is open.
- In a light theme the bar after a game error and the errors on the status line were black or nearly black. They are red again, dark enough to read there, and they follow a switch between a dark and a light theme.
- In a low dock the full toolbar could take all the height and cover the end of the find bar. Where its lines would leave the sheet only a few rows, the toolbar now shows its resting buttons, and all of them again when there is room. The chevron says so, and your choice is kept. In a very low dock the sheet also takes the place of the status line, and the sentence after a game error takes one line instead of three.

### Fixed: a Hitstop after a Slowmo has ended no longer prints an error

- The Juice behaviour, and the time steps of a Juice 3D moment, resumed the last slowmo after every freeze, also one that was already over, and Godot printed "Tween invalid". A freeze now resumes only a slowmo it paused itself.

### Added: Screen FX has ghosting and double vision

- Two new words in **Add Post Effect** and **Pulse Post Effect**, for a drunk, dizzy or dazed player. **Ghosting** keeps the picture from a moment ago and fades it while the new one shows through, as separate copies and not a smear. **Double vision** draws everything twice, the two copies drifting slowly. Both work in 2D and 3D in all three renderers.
- Ghosting is always drawn last on its layer, fades in real time (also in a pause, in slow motion and in a full stop), starts clean after a change of scene or window size, and keeps no picture at strength 0. Its dials are `linger` and `echo_gap`; those of double vision are `apart`, `drift_speed` and `phase`.
- **Keep Sharp** leaves a label, a bar or a panel of the interface out of the ghosting, up to eight at once, and follows it as it moves.
- Effect strength 0 turns both off. With no flashing on, only a faint ghost is left.
- The **Pulse** card of a Juice Player offers both, each with its own settings (**Linger** and **Echo gap**, or **Apart**) and starting numbers, and the Add box finds the card by both words. When the card is over, or Stop Juice, Restore Initial Values, Revert or leaving the scene ends it, the screen has the strength and settings it had before, except for what a row has set in the meantime. A moment's `pulse` step takes both words too.
- Typing **ghosting**, **double vision**, **drunk**, **dizzy** or **dazed** in the picker or in quick add puts **Add Post Effect** first, with the effect already chosen when it was named.
- The post-processing guide has a whole example: a player who gets drunk one drink at a time and sobers up by itself, in three events.

### Changed: a folded Pulse or Hold Effect card names its effect

- Two **Pulse** cards of a Juice Player both read "Pulse 3.00 s". The quiet text beside the title now names the effect too, as in "Ghosting - 3.00 s", on the **Hold Effect** card as well. The title and a label of your own stay, and the Inspector gets no wider: the time always stays, and the name is shortened, or left out where not even three letters of it fit.

### Fixed: a second pulse of a screen effect leaves nothing behind

- **Pulse Post Effect** played again before it was over, such as a vignette on two quick hits, left the effect on the screen for good at about half its strength. However many pulses overlap, the screen now ends as it was before the first. A pulse over a **Fade Post Strength** or a **Blend To Look** ends where that one was going.
- **Add Post Effect** for an effect that was being pulsed was undone when the pulse ended. It now stays, at the strength the row gave it, and also ends a fade that was running. **See As** and **Correct Colours For** do the same.
- A **Fade Post Strength** there and back, started during a pulse or another fade, goes back to what was there before both.
- **Stop Juice**, **Restore Initial Values** and **Revert** no longer undo what a row has set on an effect of a **Pulse** card, such as a vignette set to 0.5 during the card or long after it. They end the card's own pulse and nothing else, so another player's pulse of the same effect plays on, and an effect the card had only borrowed is gone. **Restore Moment Values**, **Skip Moment To End** and **Revert Moment** do the same for a pulse step of a moment, and now also end a blur, a motion blur or an invert that a moment pulsed.
- **Save Look** during a pulse wrote the passing strength into the file, also for an effect that was only there for the pulse. The file now holds what the screen comes to rest at: a pulse is left out, and a **Fade Post Strength**, a **Hold Effect** step or a **Blend To Look** is saved where it is going.
- The same repair for **Post Kit** on the camera: pulses that overlap fall back to what was there before the first, a pulse over a fade ends where the fade was going, and an **Add Post Effect** during a pulse stays.

### Fixed: two screen effects at once are both seen

- With two effects on the post stack only the top one showed: a vignette over a desaturate hid the desaturate, and any stack effect hid a Blur, a Fade or a Pulse under it. Each effect now starts from the picture the ones under it made, in all three renderers, whichever is added first. One effect alone looks exactly as before.
- Two Screen FX layers in one scene shared one material, so a blur on one also blurred the other. Each layer now has its own.

### Changed: the first press on the EventSheet tab no longer loads the Manual

- The first sheet shown in an editor session loaded all of the Manual's scripts to suggest one page to read next. The suggestion now comes from a small list of page titles and headings. Same suggestion, same sheet, and the frame the rows appear in went from about 5.1 s to 3.5 s, the whole press from 21.9 s to 20.4 s on the boomer level.
- Rows that call or set a member of a Godot class no longer load the engine reference to be drawn: the sentence under the pointer is looked up when you hover.
- The picker and its Parameters window no longer load the Manual while they get ready in the background.
- The first F1 of a session now loads the Manual itself, and takes as long as it did before.

### Changed: checking a large sheet for mistakes takes half the time

- The check runs when a sheet opens and after each edit. On the largest shipped behaviour (5,282 rows) it went from about 510 ms to 265 ms, with the same findings.

### Added: the Pulse card plays the five new screen effects

- **Blur**, **Directional Blur**, **Motion Blur**, **Radial Blur** and **Invert** are effects of the Pulse card. It shows only the settings the picked effect takes, puts its starting numbers on the card, and the Add box finds the card by each name, and by the name of every other effect it plays. Stop Juice, Restore Initial Values, Revert and a player leaving the scene end them at once, and never one another player has started since. Its Clock on real time counts real seconds. From code: `post_effect_for`.
- A moment's `pulse` step takes the same five words, with the usual settings. The Juice showcase plays one of each.

### Added: editor previews for four Juice cards

- The play buttons now show **Spring**, **Slow One Object**, **Animation Parameter** and **Chromatic Shake**: a spring swings until it rests, what is moving slows, the tree's parameter walks there and back, and the split is drawn over the editor's view. Everything is put back afterwards, and the split is never part of the scene.

### Fixed: Skip under a Juice Player's list puts back what it moves

- **Skip** with nothing playing moved the object to the end of the list and left it there, so a later save could write that value into the scene. It is now put back.

### Fixed: a scene change in the middle of a screen effect

- The next scene's Screen FX layer started with the fade, blur or split the last scene was playing, and showed it for good with the next effect. A layer now starts the way its scene was saved. One that stays in the tree over the change, such as an autoload, keeps what it is showing.

### Added: Screen FX has directional, motion, radial and invert effects

- Five new rows: **Pulse Blur**, **Pulse Directional Blur**, **Pulse Motion Blur** (along the way the current camera moves, 2D or 3D), **Pulse Radial Blur** (from a node, which it follows) and **Pulse Invert**. Each comes and goes by itself on the game clock, or on real time when asked. A held **Blur** is left as it is.
- They are dials on the layer's one shader, so a layer with nothing running is still hidden and costs nothing.
- Effect strength scales all of them. With no flashing on, Pulse Invert never flips the colours: the screen dims slowly instead, at most half way.

### Fixed: quick add acts on what you name, and adds nothing when it is not there

- `hide coin` hides the coin, never another node; `hide the box` with no box adds nothing and says so, and no row is written for a node the scene does not have; `coin disappears` asks instead of changing the coin.
- `hide that old box` and `hide reddoor` find Box and RedDoor, `hide coin` hides the node also when a variable is called `coin`, `start button hides` asks, `move player to door` never moves the door, and a refusal names the word that was not found.

### Fixed: a rename is refused where the new name already means something else

- Renaming a variable, function or class to a name that a function already uses for a parameter, local, loop variable, lambda parameter, pattern binding or `set` value, where the old name is used, used to change what the code meant without a word. It now stays open with the typed name and says which function in which file uses it.
- The same line covers names bound in list and dictionary patterns, names the script or a class in it declares, sheets that include this one and have the name themselves, and a parameter named like a variable further down its function. `var left = health - 1` no longer stops `health` from becoming `left` when nothing after it reads `health`.

### Changed: Project View is one list

- One tree of the open sheets: **Class**, **Events**, **Described**, **Problems** and **Time**. Notes to do and search hits sit under their sheet, and a double-click or Enter opens the sheet at the row.
- **Problems** says Not checked until the Project Doctor has run, and a number above 0 is in the warning colour. **Time** says Not run when it was never measured.
- A sheet's own page is in its right-click menu: **Show Its Page**.

### Changed: Lift Workbench is a plain window

- The code on the left, **Lines** and **As Rows** as tabs on the right. Picking a line on one side picks it on the other, and the count of claims is the tooltip of the Lines tab.
- The result is one line, green, or three lines in red that can be selected and copied: the line, what was typed and what is saved.

### Changed: Translations is a plain window

- One toolbar, one table and one line: **Scan Project**, **Add Language...**, **Import...**, **Filter Text** and **Missing only**. The table shows the text in the game, then a column per language with its progress in the title. It writes the same files as before.
- A translation can be typed into the table: double-click a cell, or Enter on it. A catalog made by hand is still never written.
- **Missing only** replaces Check, and lines the game no longer says are greyed. The fake language is the last entry of Add Language. A line opens in its own window from a right-click, or the Menu key.

### Fixed: typing in the Translations window, and words that were cut

- Under **Missing only** or **Filter Text**, a filled line that leaves the list hands the selection to the line that took its place. Enter used to open the finished line again, out of sight, and the next word replaced it.
- A text with a line break in it is one line of the table, typed with `\n` for each break. Typing on it used to damage the catalog, and Scan Project, Add Language and Import broke such a text apart.
- Lift Workbench draws **As Rows** at a sheet's width and gives it more of the window, so a condition stands on one line.
- Project View no longer cuts "Not run" and "Not checked" in other languages, and the line window's **English** and **Said at** are translated.

### Fixed: five faults in the rebuilt windows

- Optimise Sheet on a `.gd` still open as a preview reads the whole sheet instead of saying there is nothing in it.
- Edit States never translates your state names in **Starts as**, and Add State, Move Up and Move Down scroll the state into sight.
- After Save, the Scripts window names the sentence it wrote instead of saying the members are shown again.

### Fixed: the Bus Effect card leaves a bus as it was, however it ends

- **Muffle**, **Dive** and **Wash** switch your own effect off again after Stop, Restore, a freed player, a scene change or a pause, and a second card played over the first, or on its way back, is heard at its own value.
- **Switch an effect on** no longer leaves the effect on when two cards overlap or a list loops, and a bus renamed while a card plays gets its effect back too.
- Stop with several Bus Effect or Sound Speed cards playing gives every one of them back. When one card had already ended, another could stay on for good.
- The Add box finds Bus Effect by the name of each way and by what it sounds like (`telephone`, `cave`, `drunk`), and Sound Speed by `fast` and `slow music`. The guide says what **Clock** changes on a Sound Speed card: Delay and Repeat, not For.

### Added: a Sound Speed card

- **Sound Speed** plays every sound of the game slower or faster for a time, music too, then gives back the speed the game had. **Match Slowmo and Hitstop** keeps the sound to the game's time scale while the card holds. From code: `sound_speed_for`.

### Added: six more ways for the Bus Effect card

- **Thin**, **Crunch**, **Echo** (with its own delay), **Pan sweep**, **Wobble** and **Pitch**, each through one of Godot's audio effects. A missing effect is added at the end of the bus and removed afterwards; one the project has is moved and put back exactly. Saved cards and the four old ways keep their numbers.
- Picking a way on the card writes a number that suits it.
- Fixed: two muffle, dive or wash cards overlapping on an effect the project has could leave it at the first card's value, and a switched-off effect stayed switched on.

### Fixed: a typed sentence that states something is a condition, and typed values keep their letters

- With an event selected, Quick add reads `player touches coin` as Coin's On Body Entered and `animation playing` as the question, not as an action; `player stops touching coin` is On Body Exited, and a sentence that could be either shows both. `Hello!` and `MyScore` are written as typed, and the E box no longer asks for the trigger's `body`.
- A question (`does the coin hide`, `coin hidden?`) and a statement (`score increases`, `music stops`) change nothing, in the E and C boxes too. `hide leaves` finds your Leaves, `start` with no event selected is On Ready, and in 3D `player touches coin` no longer waits for a group.

### Fixed: what a newcomer meets in Simple mode, and a crash when a button plays the scene

- Simple mode is still there after a restart: the menus are short, the entry is ticked and the Add toolbar shows. Only the first session had it, and pressing the unticked entry then turned it off.
- Only "I'm new to event sheets" in Welcome turns Simple mode on. "I use another event sheet editor" did too, without saying so.
- The first tour and the shooter tour send the reader to **Both** above the sheet instead of a menu entry Simple mode hides, and **Add > Declare** stays in the short menu for the tours that name it.
- Run Scene on a behaviour offers **Test Bench** as a button. The bench now also runs a behaviour whose class name the project already knows; Godot refused its copy for having the same name.
- **Attach to Selected Node** attaches an ordinary sheet too, as one undo step. A node of another class, or one that has a script, is left alone; the message says why and offers the nodes that can take it.
- The count at the bottom right includes the rows drawn red, so it never says No problems beside a broken row. "Fix its errors first" has a button that goes to the first one.
- Godot could close when a button of a message or of the Attach window played or saved the scene: the message was freed while its button was still being answered. It is freed afterwards now.

### Fixed: an AI assistant's calls are read once, and a rename keeps its meaning

- A script is known by one path. Sent as its full path on the disk, without `res://` or in other letters, a script with a `class_name` could be saved in a state Godot does not load, and with the editor open it opened a second tab. Files outside the project are no longer read or written.
- `rename` refuses a name that a function using the old one has as a parameter, a variable, a loop variable or a lambda's parameter: `health -= amount` became `amount -= amount`. When a name is used but not renamed, as in `player.speed`, the answer says so with its rows. It used to say the name was not on the sheet.
- A null or a value of the wrong kind is refused by the argument's name. It used to answer `{}` as a success, and on a stored sheet it could drop a variable's export.
- With the editor open, request ids and error codes stay whole numbers (`1`, not `1.0`), which strict clients need.

### Fixed: `not bag.is_empty()` no longer reads as "bag hit something"

- The ray's words stay on a variable the script keeps a ray's answer in. On a list, a text or a dictionary the row is the emptiness question, inverted.

### Fixed: an AI assistant's GDScript becomes events, joined to the trigger that is there

- A whole function sent to the MCP server is read as if it stood in the script. `func _process(delta: float) -> void:` becomes events without an `extends` line; it used to become one code block.
- When the sheet has that trigger function already, the new events join it. A `_ready` that connects a signal, sent with its handler, becomes an event with that signal as its trigger.
- A helper function or a handler sent alone is added to the sheet's functions. It used to answer "Nothing to apply".

### Fixed: an AI assistant reading a sheet is told what each event really does

- `read_sheet` now says Else and Else If, Or between conditions, inverted and switched-off conditions and actions, what a loop or pick goes over, an event's own variables and comment, a trigger's parameters and source node, and what signal and other declaration rows write. Each event also carries the words the sheet shows for it.
- Function bodies are read as rows with addresses (`fn:take_damage/0`), and the editing tools take those addresses, so an assistant can change a line inside a function. The first `read_sheet` of a session takes longer, because it builds the words.

### Changed: a plain Scripts in Event Sheets window that writes nothing until Save

- **Sheet > Custom Actions...** is one list: each script, and under it what sheets can use from it, ticked. Filter Rows, Add Script..., and icons to open or remove a script and to change how a row reads. Go to the Line and Keep Old Name are in a row's right-click menu.
- **Nothing is written until Save.** Ticks, sentences, old names and added or removed scripts are held in the window, and Cancel drops them all. Before, scripts were added and removed, sentences written and old names added at once.
- Only the box at the start of a row changes its tick. A click on the sentence picks the row, and a double-click, Enter or F2 on it opens **How should this read?**.
- Ticks not saved yet are no longer dropped when a script is added or removed or a sentence is changed, and the rows of one variable tick and untick together.
- Fixed: Save leaves a script with unsaved changes in Godot's script editor, a read-only one and one changed on disk alone and names it, and writes through a temporary file so a script is never left half written. Ticking only the Set, Add or Subtract row of a variable now finds it.

### Changed: a plain Optimise Sheet window and a plain Edit States window

- **Optimise Sheet** is one list: the safe fixes, ticked, and the ones that change how the game runs, each with its event number. Double-click one of those, or press Enter on it, to open its row. The reasoning is each row's tooltip, the Code box shows the line after the fix, and Apply is off when nothing is ticked. The one-row form is called Optimise Row and shows Now and After.
- **Edit States** names the variable in its title. The states are a list whose names and descriptions are typed in the list, Starts as replaces the radio buttons, and after a rename or a removal Changes lists where each one reaches in the Code box's place. The code written is the same as before.
- In both windows Tab moves past the read-only code box to Apply and Cancel, and in Optimise Sheet a click on a fix's words shows its code without changing its tick.
- Fixed: the States window raised a script error while growing to hold its list of changes, and the code shown for a second state variable now uses that variable's names.

### Changed: the MCP server answers sooner and smaller, and speaks protocol 2026-07-28

- The handshake and the tool list are answered as soon as Godot is up. The compiler and the vocabulary load on the first tool call.
- `list_aces` without a query answers the categories with their counts. With a `query` or `category` it answers the best matches first, short, 25 of them unless `limit` says otherwise, and says how many it left out. `type` filters, and `full: true` gives the templates, tags and hints.
- The server also serves protocol 2026-07-28 (`server/discover` and per-request `_meta`) beside the handshake it already had, which now answers the newer version a client asks for.

### Fixed: an AI assistant's edit can no longer leave a script Godot does not load

- Every editing tool of the MCP server now asks Godot whether the script an edit leads to loads, before anything is written or a tab changes. If it does not, nothing is changed and the answer names the line and the reason. A script that already did not load can still be edited, and the answer says so.
- Plain statements sent for an event (`health = 9`, `if health > 4:`) become that event's own rows. The event keeps its trigger and its If, Else If or Else place. They used to be written outside every function.
- Deleting an If, or putting a row between it and its Else, is refused while an Else or Else If hangs on it. The Else used to run every time, or to join the If above.
- A file with a byte order mark keeps it, and a file that is not UTF-8 text is left alone.

### Fixed: a typed sentence never writes what it did not say

- A row added after New variable... in its own window lands in the event. Adding the variable copies the sheet, and the row went to the old copy while the status bar said "Added action.". An event that is gone is now said to be gone, and what the other fields hold is kept.
- "kill enemy" removes the enemy, never the node the sheet is on. "never", "avoid", "prevent", "without", "except" and "all but" highlight nothing, and "close door" does not quit the game.
- Released is no longer answered with Pressed, playing with On Animation Finished, or "on ground" with leaving it. "sleep ball" and "freeze ball" turn the property on, "score - 5" is Subtract from, and "no longer touches" is a "not".
- A variable of the sheet comes before a global of the same name, whatever else the scene holds. "add 1 to globals score" asks for the global, and its row reads Add to · Globals.score.
- `"Score: " + score` offers Wrap in str() when the sheet says the type of `score`, and `"Score: " & score` is read as joined text.
- A number typed in a value box opens no list, so Enter is Done. "go to level 2" opens the scene field with its usual value instead of a 2.

### Changed: Simple mode shortens the menus

- With Simple mode on, each group of the Menu shows its everyday entries and ends in **Show everything**, which turns Simple mode off. Every key still works, and with Simple mode off the menus are as before.

### Changed: Welcome asks one question a page

- Three pages: how you usually make games, what you are making (A platformer and A top-down game add a few behaviours from the library), and what to start with: the first tour, a sheet on a node of your open scene, a starter sheet, or nothing. Nothing is set, added or opened before **Start**.
- Simple mode comes on from the first answer only; showing the window on a first run no longer turns it on.
- I use another event sheet editor gives the Classic look to every sheet with no theme of its own and leaves the open sheet unchanged and saved.

### Fixed: the first tour ends in a running game

- A new step puts the sheet in a scene and plays it. The steps that add the event and the action now say what to choose and type so the game prints a message.
- **Build a top-down shooter** is offered only in a project that holds its scenes, and its window is titled for it.
- Run Scene reads a script again once a file that had an error is mended, instead of repeating that it has errors.

### Added: Run Scene attaches, and the Scene dock answers on screen

- Run Scene on a sheet no scene carries offers the step: Attach to a node and run, a list when several nodes can take the script (its own class first), Add a node of the right type when none can, and Make a scene or Open a scene when no scene is open. Attaching is one undo step, only from the button that says so, and a node that has a script is never offered.
- Run Scene on a script you have only opened to read no longer says it cannot be saved: there is nothing to save.
- Connect Signal on a node with no script asks which sheet answers: the sheet of the node above it (the trigger then names the node) or a new sheet on it. A hand-written script takes the signal too. Attach Event Sheet on a node with a script offers to open it as events, and Show events on a node with none offers to attach a sheet. These used to be a warning in the Output panel.

### Changed: a plain Words window and a plain Docs Housekeeping

- Words is one list of meanings beside what the sheet says, in the words in use now. Use picks Godot, Familiar or Event-sheet-editor words; a cell opens the offered words or Custom; a changed row has a revert arrow; Reset All asks first. The preview is gone, the sheet behind the window changes at once.
- Tools > Settings is a window of its own.
- Docs Housekeeping is the seven chores with a few words each. After Run each row says what came of it, and Show Report opens the whole text.
- Write a CI Workflow is its own entry in the Tools menu.

### Changed: a plain Inspector Designer

- The fields are a tree under their groups, with Filter Fields, edit, move up and move down above it. The picked field has a preview of its control, one dropdown for each of Look, Layout, Show when, Check, Help and Button, and its code. The same choice writes the same code as before.
- A choice that needs a value shows its field first and is written when the field is filled. A tooltip says what each choice does and what the field is without the plugin.
- "Checked by a function" now asks for the function and writes it. Choosing it used to write nothing.

### Changed: a plain Saving Your Game window

- Three tabs instead of five: What Gets Saved, Save File and Save Slots. A variable's Save and Load choice is in its row, and one saved the older way reads Older style with Update to Auto beside the object.
- Save Slots lists the slot files with what the chosen one holds beside them. The selected node and the bundled packs are the list's second group, Not in a file, which a click on its arrow, Enter or Space opens. Players Can Open Their Save Folder is a tick in the list's right-click menu.
- Where each step is kept, the three files a game keeps for its player and the six recipes are on the Manual page the documentation button opens.

### Changed: a plain Theme Editor, and Reading Comfort in Editor Settings

- The Theme Editor is the theme picker with Save, Save As and Revert, the sample sheet, and one filterable tree of names with Dark and Light values. A row's tooltip says what it does and the line it writes. Save is greyed for a look with no file.
- Quick Style is the Recolour All window. Reset refills its six colours; nothing changes until Recolour.
- Dyslexia-friendly text and the reading font are in Editor Settings > Eventsheets > Interface (Advanced Settings). A value set in a project before is carried over once.

### Fixed: the first global can be used at once

- Every global of every autoload script is offered to the search, the variable lists and the Expressions panel, not only the ones the sheet already uses. "add 1 to score" highlights Add to right after the score is made.
- The autoload is added the way Godot's Project Settings adds one, so the name works without a restart. A new global starts as a whole number, you stay on your own sheet, and one Edit > Undo takes the new autoload out again.
- A global that project.godot holds and this editor has not read is kept and counts as taken.
- A variable field with nothing to offer has a New variable... button.

### Fixed: "+ Variable" on the add toolbar adds to this sheet

- It opens the Add variable window for the sheet you are on. Its Scope list still offers Global.

### Fixed: typing a value no longer fills Output with errors

- Half-typed text is checked without a word into Output. A value of the wrong kind is still said under its field.

### Changed: a failure is said where it happened

- A quick add that finds nothing, a Run with nowhere to run, a refused save, paste, drop, attach or row now opens a message beside what you pressed, whole, until you do something else. Tab reaches its buttons.
- The quick add message offers the nearest rows and Search every row, or Add behaviour… when the row is in the behaviour library.
- A failure that still uses the bottom line wraps instead of being cut off, and the count there now reads No problems in this sheet.

### Fixed: the sentence under the sheet goes away once it is fixed

- After a one-click fix such as Run it On Physics Process, the sentence and its button no longer stay under the sheet.

### Fixed: a silent sound, a renamed variable other scripts use, and a wrong translation note

- Play Sound, Play Sound At or Play Sound With Caption with Queue Free in the same event is marked: the sound goes with the node and is never heard. The saved file is read the same way, also under a condition, in an Else and in a function. The three rows' help says so.
- After a rename, scripts that still use the old name are listed by file, for a variable as well as a function, whether you renamed in the window or typed over the name. They are not changed.
- The Doctor no longer says a sheet translates text because it writes str(...). A call of atr() counts.

### Added: two mistakes the sheet now tells you about

- A touch handler nothing calls (`_on_body_entered` on a node whose class has no such signal, with no connection in a scene or a script) is marked, counted and reported by the Doctor.
- A CharacterBody moved on every frame is marked. Where Move And Slide runs there, one click moves everything in `_process` to On Physics Process together, and nothing changes when the script would not load. A remote player being smoothed and a preview in the editor are left alone. Move's help now says it goes through walls, and the README sample uses Move And Slide on the physics tick.

### Fixed: a node that went missing is reported after a restart

- A sheet opened while the project's scenes were still being read no longer keeps "nothing to say" for the rest of the session. A path the script asks about first, with has_node or get_node_or_null, is left alone, and so is a node the script names itself or one inside an instanced scene. A missing node in an `@onready` variable is marked on the variable.

### Fixed: a trigger no longer asks for what it hands you

- On Body Entered and the other triggers that are given a body, an area or a value open no window for it, and write what they wrote before. Where the window has other fields, the value is one line saying so. A value an older window saved there is kept and shown as not used.

### Fixed: the first collision is about the two things you named

- "player touches coin" on the player's sheet also asks `body == self`, as a condition you can see and remove, so an enemy entering the coin does not score. The status line says the event covers that one coin.
- The same words on the coin's own sheet highlight On Body Entered, In Group.

### Fixed: the way to a second level is found by its words

- "next level", "go to next level" and "load level2" highlight Change Scene.
- A scene written in a box has a Browse button, in Change Scene, Instantiate Scene File and Load File In The Background too, and the window says when the file does not exist.

### Fixed: text joined to a number is reported as that

- The line says that only text can be joined to text with +, and offers Wrap in str(). A project's autoload is no longer reported as a missing variable.

### Fixed: the search never highlights the opposite of what you typed

- "score no more than 5" writes `score <= 5`, and "5 or more", "under", "over", "at least" and "is 5" are read the same way everywhere.
- "distance greater than 100" highlights Is Within Distance inverted. "fps above 30" and "fps over 60" highlight nothing, because no row asks that.
- "enable shop" on a button writes `disabled = false`, "shop is enabled" asks Is Button Disabled inverted, and "fog off" opens Set Fog with off chosen.
- "enable" or "disable" of a node that has nothing of that name to switch highlights nothing.

### Fixed: the search no longer highlights a row the sheet's node cannot run

- On a Node2D or an Area2D, "move right" and "is on floor" highlight nothing instead of a row for a CharacterBody2D.
- "set text" is filled in with the scene's only Label. With more than one, the parameters window says which node to choose, and Done waits for it.

### Fixed: Godot's own row leads before a behaviour that is not in the project

- "instantiate enemy" highlights the Instantiate row, and "disable" or "is moving" alone no longer offers a behaviour that says something else.

### Fixed: a rename changes only what it names

- Renaming a class leaves node paths ($Player/Sprite, %Player), text over several lines and a name the script declares itself as they are. A file keeps its byte order mark, and the count in the window is the count written.
- Renaming a function or a variable renames it on this object: bare, after self, on a variable typed as this class, and in call_deferred("name") and Callable(self, "name"). The same name on another object stays, and the status line says how many were left. The Rename window lists them.
- A name used in the default of a parameter is renamed wherever it stands in it, as in `func g(a: int = maxi(1, health))`, and the Rename window lists the line. It is left where an earlier parameter has the same name. Renaming a parameter is followed by the defaults after it.
- Renaming a parameter leaves a dictionary key of that name alone.
- A class written inside the script keeps its own variables and functions of that name.
- Names with accents or letters of another alphabet are renamed everywhere they are used, and a longer name that starts the same is left alone.
- Renaming a function that replaces its parent's writes `super.take_damage(...)` where it said `super(...)`, and the function stays where it is in the file.
- The class rename says which open tab Ctrl+Z will not bring back.

### Fixed: a variable that belongs to This event always loads

- When the event's own condition or For each uses it, it is declared above the if.
- Two events in one function that keep the same name each get their own: the second is written as near_2. An If and its Else If do too.
- An Else If that uses its own variable loads when the first event of the chain is switched off.
- A copied event keeps a starting value written as code.

### Fixed: Create Function leaves no gap where a warning line was

### Fixed: a new variable no longer lands inside a list, dictionary or setter

- A statement that goes on past a blank line, a comment at the margin or an unindented item is followed to its end, so the new variable is written after it and the script still loads.

### Fixed: grouping inside a region keeps that region's comments where they are

- The comments between two region openers, or between an event and a closer, stay there. A grouping that would move any line is refused.

### Fixed: an empty group made with "+ Group" is not saved as an empty region

- Events dragged into it are written as a region inside their function. A group with nothing in it is left out of the file, and the status line says so.

### Fixed: an event for a function shown as code is added to that function

- On ready or On process on Godot's new-script template is no longer refused, and a refused edit no longer marks the tab as unsaved.

### Fixed: a new event keeps the function's own header and parameter name

- Adding an event above a function's first event no longer rewrites `func _process(dt):`, and where the function calls the time step `dt` the added lines say `dt`.

### Removed: a Settings tick that did nothing

- "Show the Start window when nothing is open" had no effect. The Start window opens from Sheet > Start page.

### Fixed: Rename and a new class name

- Text inside quotes is left alone.
- Other scripts that use the name are listed yours first, with each line shown. Uses on a variable typed as this class are ticked; the others can be ticked.
- Changing a class name in Sheet Type is undone in the other files too, and reaches files open in other tabs.
- Sheet Type moves up when Advanced would put its buttons off the screen.
- Undoing a rename that wrote other scripts no longer crashes the editor.

### Fixed: Create Function, Edit Function and Add Parameter

- A function cannot take the name of a variable, a signal, a member Godot already has or a GDScript word.
- Renaming a parameter or a function renames its uses in the sheet in the same step. Hand-written scripts that still call the old name are listed on the status line.
- Add Parameter and Edit Parameter are a plain form: Name, Type, Default, Description and Code, with the same types and type search as Add Variable.

### Fixed: Add Variable keeps what you typed and refuses what would break

- A variable that belongs to This event is now written in the script. A new variable starts on This object.
- The Description is written above the variable whether or not the Inspector shows it.
- A name the script or Godot already uses, a GDScript word, or a value the type cannot hold is said under its field in red, and Add stays off.
- On change offers only functions that can be called without arguments. Enter accepts from every one-line field.
- Looks is a plain list, one line each. Min, Max and Step are in the main window when the look is a slider. The preview box, headings and sentence are gone; Godot's Inspector shows the result.
- A variable's name is no longer translated in the look preview.

### Fixed: a first exported variable is not written under the generated @onready lines

### Fixed: deleting a signal handler's last event takes its connect line with it

- The status line says which line went, or which name your code still uses.

### Changed: Add Variable and Edit Variable are one plain form

- Name, Type, Value, Description, Inspector and the line of Code. Look, Group, Belongs to, Keyword, Multiplayer and On change are behind Advanced, which opens by itself on a variable that uses one of them. The window no longer scrolls, and Add waits until what you typed can be added.
- A look's own settings and the pictured list of looks are behind the "More..." button beside Look. Category, Subgroup and the name prefix are behind the one beside Group. The show and lock rules, the setter and the getter are behind the one beside On change.
- Constant and Static are ticks in the Keyword row; "Belongs to" says This object, This event or The whole project.

### Changed: Create Function and Edit Function are one plain form

- Name, Kind, Parameters with Add Parameter, Description, Share and the line of Code, with no heading, preview card or help panel, and no scrolling. What a field means is on its tooltip.
- The Inspector button field is behind Advanced on every sheet, with one warning line where the sheet would not run it in the editor. Advanced opens by itself on a function that has a button.

### Fixed: confirming Edit Function with nothing changed leaves the script as it was

- One function of the input gestures showcase compiled differently after an edit window was confirmed untouched.

### Fixed: Compare, Match, the enum window and a long Code box

- Compare, Match and Edit enum no longer carry explaining lines or headings that repeat the title; each field's help is its tooltip, and the line of code stays.
- A match that can be written no longer says what Done will do; the line under the fields is kept for a refusal or for actions that would be dropped.
- A Code box over several lines in Parameters no longer shows a slice of the line below its last whole one.

### Changed: Sheet Type is a plain form

- Kind, Name, Works on, Icon, Description, Editor and Code, with Apply and Cancel. Family, tags, includes, uses and requires are behind Advanced, which opens by itself when one of them is set. Works on has Godot's own class picker beside it.
- The explaining lines are tooltips, and what is wrong with a name or a class is one line under its field.

### Changed: Rename is one field and one list of changes

- New name, then a tree of every match grouped by file. A ticked line is written by Rename; an unticked one is named and left as it is (another file that uses the name, a mention inside quotes, a scene that cannot be rewritten). The same matches are renamed as before.
- Each match is shown as the line of code it changes. What cannot be undone or would break is one short line under the tree, and a scene that already holds the new name is unticked before you press Rename.

### Changed: the Start window is a plain Godot window

- It is titled Event Sheets and has three tabs: New, Recent and Learn. New is a filter over one tree of every starter and showcase, each with a short line beside it and the longer words in its tooltip. The main button reads Create or Open for the picked row and is off when nothing is.
- Opening an existing script, and in the plugin's own project opening its source, are the first rows of Recent. The box for showing the window when nothing is open is in Tools > Settings.

### Fixed: what you type in the add window and the quick add box

- **left mouse button pressed**, **right click** and **left button pressed** are the mouse's button. They were read as the left and right arrow keys.
- Quick add never writes a line that stops the script parsing: a name the sheet does not have (**health is zero**, **print hello**) or a row for a node of another class (**show text** on a body) adds nothing and says what is missing. So does a row the add window adds without asking for fields.
- A comparison is answered by Compare variable only when it names a variable or no other row says the words: **distance less than 100** is Is Within Distance again.
- **if speed is 0** and **score is 10** compare the variable in both boxes. Quick add set it.
- A sentence said with "not" keeps it: **score is not 0** compares with !=, **speed is not greater than 5** with <=, and **is not on floor** adds Is On Floor inverted. A row that cannot be inverted is not highlighted or added. It wrote the opposite of what was typed.
- Deleting a thing the scene has no node for (**destroy zombie**, **remove health**, **delete enemies**) highlights Free Node, which asks which node, and quick add adds nothing and says so. It removed the sheet's own node. A row whose own name says the word still leads (**delete key**).
- Another verb done to a thing that is not in the scene (**hide zombie**) reads as the verb alone, whatever the thing is called. What is made may be called anything (**spawn timer**, **spawn 5 enemies**).
- A number after a verb for deleting is an amount: **remove 5 score** subtracts from the variable, and **remove 10 health** without one adds nothing. In Add event, **destroyed** is On Exit Tree.
- **random chance 50%** highlights Chance and writes 50, and **flip sprite** mirrors left to right unless the sentence says upside down or vertically.
- **set score to 10** sets your variable, **print score** prints it, and a small word like "to" no longer puts an engine property first.
- Under another trigger, or in a sub-event of one, a row that reads the input event is not highlighted or added: Key Is Down or Mouse Button Is Down is offered. This covers Add condition and sub-conditions.
- A search for a line of code in the add window no longer changes what quick add answers afterwards.
- Quick add and the type-to-add box take the row the add window would highlight, unless a row's name is followed by its values or a row matched as closely is one you use more. They no longer offer an expression as a row.
- A signal row the sheet's class cannot hear (**touching**, **button clicked**, **animation finished**, **timer**) is aimed at a node of the scene that can. With no such node it is highlighted only when the window's button can add one first, and nothing writes a handler that would never run.
- With an event selected, quick add adds a sentence that tests something (**space pressed**, **is on floor**, **if** and **when**) as a condition in its own event. It added an action that shared a word to the selected one.
- The library's row no longer comes before yours when the sentence names a variable or node it says nothing about, or when your row is the verb itself (**bounce**).
- Four translated lines in German, Korean and Russian are no longer cut at their first comma.
- The type-to-add box keeps what it has read while it is open and makes its list when the typing pauses, so letters do not arrive late. Enter and the arrow keys make the list first.

### Fixed: a script's comment window offers only what the file keeps

- On a `.gd` sheet the comment window has no colour and no formatting bar, since neither is kept by the file. A comment that already holds them is left as it is. `.tres` sheets keep both.
- The GDScript panel no longer says it is read only above and editable below: one sentence says which it is.

### Fixed: a long condition no longer pushes the editor under the Inspector

- The line under the sheet that says what is selected ends in an ellipsis. Hover it for the whole of it.

### Fixed: "+ Group" around events of a script keeps the group

- The region is written inside the function, around the events, and reopens as that region. It used to be saved empty above the function, and the group was lost on reopening.
- Events of different functions cannot share a region. The editor says so when you group them and makes none.
- A `#region` you wrote inside `_ready` or another callback now reads as a region on the sheet, as it already did inside your own functions. The file is saved as written.

### Fixed: a small edit to an opened script changes only the lines of that edit

- A new exported variable goes after the last exported one that is outside a group, not under `@onready` or inside your last export group. With no exported one, it goes where the GDScript style guide puts it.
- An event added for a function the file already has goes into that function, and adding On ready no longer moves a `_ready` that only connects signals.
- Deleting an event leaves the order and the blank lines of the other functions as they were. A comment above a deleted event is removed with it when keeping it would hand it to another function.
- A comment that closes the file stays at the end when a row is added.

### Fixed: Ctrl+Z after Use the file on disk says what happened

- It said the step belonged to a closed tab, though none was closed.

### Fixed: kept sheets stay offered until they are saved or closed

- Opening them counted as answered, so an editor that died before a save left no way back to them. Each one is now offered until its tab is saved or closed.

### Fixed: a restored backup keeps its byte order mark

- Restoring a Sheet Backup of a script with a byte order mark dropped the mark at the next save.

### Fixed: an edited .tres sheet compiles again on Save Scene and Play, and an outside change to it is kept

- Godot writes an edited resource itself before it asks the plugin to save. The sheet then took that write for a change made outside: the script was not compiled and the next save asked about it. A .tres is now compared by what it holds.
- When its file really did change outside, Godot's write went over it with no question and no copy. Godot is now kept from writing that sheet, so the save asks, or names it.

### Fixed: the start question is not asked when nothing would be lost

- An untitled sheet with no rows, and a .tres sheet that already matches its file, are no longer kept or offered.

### Fixed: kept unsaved sheets are offered only to their own project

- Two projects of the same name share one `user://` folder, so one was offered the other's unsaved sheets. Each kept set now says which project folder it came from.

### Fixed: the outside-change window keeps what it throws away, with backups set to 0 too

- With **Backups to keep** at 0, **Use the file on disk** lost the edits and **Keep mine** lost the file's version, while the window said both were kept. One copy of the version thrown away is now put in Sheet Backups whatever the setting says, and older copies are left.

### Fixed: a script that is not UTF-8 is read-only

- One added row turned letters on other lines into replacement characters without a word. Such a script now says so when it opens and stays read-only until it is converted.

### Fixed: What Changed shows an indentation difference

- A line moved out of an `if` by one tab was listed with the same text for yours and on disk. It now says how each side is indented.

### Fixed: Save As .tres from a script sheet writes a script Godot reads

- The .tres kept the script's own header lines as code rows and wrote its own header too, so the generated script said `extends` twice and Godot refused it. Those lines are now left out of the .tres.

### Fixed: Replace in Project and the merge window keep a file's bytes

- Both dropped a byte order mark, and Replace in Project turned the letters of a file that is not UTF-8 into replacement characters on lines it had not changed. The mark is now kept, such a file is left alone and named, and both write through a temporary file as a save does.

### Fixed: a .tres sheet that could not be written is no longer called saved

- A read-only or held .tres answered Saved, the tab counted as clean and the edit was in no file. The tab now stays unsaved, the status line says which file, and the temporary file the failed save left is removed. Replace in Project checks the same way.

### Fixed: a save that fails can no longer delete the file

- When another program held the temporary file of a save open, the script could be gone from disk under a message saying it was exactly as it was. The write is now tried again for a moment, the old text is put back if the file is missing, and the message says which of the two happened.

### Improved: a search says more sentences the way a row does

- `touching`, `bump` and `contact` are On Body Entered in Add event, the way `overlap` already was, not Is Touching Ceiling: a phrase taught for a row is read in any word of its family.
- One word of a row's name can be said another way: `show text`, `display text` and `write text` are Set Text, and `display score` sets your variable. The list of five set-text phrases that did part of this is gone.
- A whole word now comes before the start of a longer one: `text` is read as Set Text before Set Ribbon Texture.

### Fixed: the first key typed in a search answers sooner

- On the first key a short word no longer cuts every row's help text into words, and a row's words are read with less work. With no row read ahead yet, the first key took about 1.5 s and now takes about 1.1 s; what is found is unchanged.

### Fixed: changing the editor's colour preset no longer freezes or closes Godot

- Switching Editor Settings > Interface > Theme between dark and light with the plugin on could freeze or close Godot 4.7 and 4.8, losing unsaved sheets.
- The sheet, behaviour and section icons now take the new colour at the next editor start, not at once. The EventSheet tab's icon still changes at once.
- `tools/check_theme_switch.gd` switches the preset and back in a real editor with a sheet open.

### Fixed: creating an event sheet in a project's first session

- Create New > Event Sheet and Attach Event Sheet index the one new file instead of rescanning the whole project. The rescan, followed at once by the workspace being built, could close Godot.

### Added: small rows and words in Platformer Pathfinding

- **Find Path To Nearest Ledge** and **Nearest Ledge** can look on `any` side, and **Tile Has State** can ask for any `slope`.
- A **Stopping Distance** expression: the pixels the body needs to stop from its present speed.
- **Find Path To Node Side** counts its distance between the edges of the two bodies, so an agent no longer stops inside a wide target. With a gap set, it stands closer to a small target than before. A sight or attack zone on either of them is not counted.
- **Clear Hazards Of Kind** and **Set Movement Limit** show their choices in words, with the unit of each limit. Sheets you already have keep their values.

### Added: Platformer Pathfinding agents are saved and loaded

- The Save System now picks up an agent in its persist group: its patrol, follow or route carries on after Load Game, with the settings rows had changed. Before, a loaded agent stood still.
- An agent saved in the middle of a jump finishes that jump before it plans again, so it lands where it was going.

### Changed: Ground Hugging avoids long jumps more than short ones

- A Platformer Pathfinding agent on the `ground_hugging` strategy now pays more the longer a jump is and the deeper a drop goes, so it may take a longer walk, or two short hops, instead of a wide jump.

### Changed: double jump and coyote jump links in Platformer Pathfinding are flown

- A **double jump** or **coyote jump** link is now flown with the movement's own numbers, like a jump, in place of a box around the takeoff. Corners the body cannot reach are no longer links, a ceiling over the second arc refuses one, and jumps the box was too coarse for are found. A leap never goes up through a solid ledge from underneath.
- The second press of a double jump comes at the top of the first arc, and a coyote jump leaps late in the window (before: half way), so it crosses wider gaps. A double jump may back up for a running start.
- A jump box set by hand (Set Movement Limit) keeps the old rules.

### Fixed: the new window lines in nine languages

- The new lines of these windows are translated.

### Fixed: headings and lists in the other windows

- A heading is not repeated inside a window, headings start with one capital and carry no accent colour, and the values beside Reads as and In code start in one column.
- Lists and trees have the editor's list ground, so an empty one still reads as a list.
- Pick a node scrolls only its tree; what is known of a node is on its row's tooltip. The Match window is titled System: Match.

### Fixed: Welcome

- The answer is written to the project settings, so it is still there after a restart.
- I write GDScript turns Simple mode off, and the code panel follows the answer when it is changed.

### Fixed: Replace Object References

- A node the open scene does not hold is said under the box and Replace stays off.
- The node button lists every node with its icon, without the one being replaced, and can be reached with Tab. The box stays editable after a refused Enter.

### Fixed: the Parameters window

- Tab and Shift+Tab move between fields when the completion list is closed, and Enter presses Done when Done is on.
- Field names are translated again, and the Expressions list no longer translates the names of your variables and nodes.
- The window stays whole: only the list of fields scrolls. The sentence at the top is one short sentence without code marks, and tooltips are wrapped.
- Expressions lists the object under its own name with types, then the nodes of the open scene; behaviours the object does not carry come last.
- A wrong value is said once, in plain words, under its own box. The line and its buttons stay until the value is right, and the completion list closes over a refused value.
- A scene field has a folder button, code of several lines is shown whole, and generated property rows have a real sentence.

### Added: hazard groups, headroom and giving up in Platformer Pathfinding

- **Add Hazard Group** and **Remove Hazard Group** treat the nodes of a Godot group as hazards; an agent whose way goes through a new one plans again. **Clear Hazards Of Kind** removes one kind. Clear Hazards also forgets the groups.
- **Headroom** (Inspector, and in Set Movement Limit): 1 lets a body shorter than one tile use one tile tunnels.
- **Give Up After** (Inspector, off by default): after that many re-plans with no tile gained the agent stops with On Path Failed, reason `no_progress`.
- With Debug Log on, a finished build prints how many separate regions the graph has.

### Fixed: Platformer Pathfinding bodies, hazards, patrols and portals

- A body taller than two tiles is no longer routed where it cannot fit.
- A flown jump is judged by the body along its arc against hazards: a hazard at the top of the arc now blocks it, and one the jump clears no longer does. Under a low ceiling, which cuts the jump short, the straight way across is judged too.
- A very small body (12 pixels) no longer hops on level ground, where it could jump into a lift shaft.
- An agent on a map without platforms, hazards or portals skips their checks, so a crowd costs less each tick.
- A route to the nearest reachable spot no longer ends under a crusher. A hazard that covers its node's travel shrinks back once the node has stopped for good.
- An agent held up by another body waits up to three Stuck Timeouts before On Waypoint Stuck.
- A patrolling guard knocked to another floor patrols that one. Patrollers turn when a quarter tile is left between their bodies, so wide ones no longer press into each other. Patrol Direction works on marker patrols.
- Idle separation starts afresh once the body has been moved.
- Set Portal Position holds on a portal that followed nodes. A portal with an end off the ground warns once.

### Faster: opening, compiling and checking scripts

- The built-in vocabulary reads the project's input actions once while it is built, and a starter sheet no longer builds it again for each row it holds.
- The editor starts and refreshes its vocabulary sooner: a script that has not changed is not read again.
- A line is asked only about the rows it could be, so opening a script as a sheet, running the Doctor and renaming across a project take a fraction of the time. What each line reads as is unchanged.

### Faster: searching the add window

- One and two typed letters answer sooner, and so does every key after the first in Add event: what a listed row says is written once while the window is open. The rows and their order are unchanged.

### Fixed: the game starters do what they say

- **Platformer** and **Top-down** are ordinary rows now, with an exported `speed` (and `jump_velocity` and `coyote_time`), the world's own gravity, and coyote time, which the Platformer had promised and not had.
- **Boss Fight** starts at `max_hp`, stops at 0, says it is over once, and cannot be hurt for a moment after each hit. It no longer promises timelines.
- **Mission Timer** has its length exported and keeps a clock that was saved or carried over. **Loot Chest** says what its numbers really do: every roll adds to the odds, the first one included.
- **Stealth Guard** stopped with an error for any target without an `is_hidden` property, so it never saw anyone. Its state is now a named choice.
- The values a starter keeps for itself are no longer in the Inspector, the Mission Timer takes a `Label`, and each note names the scene to make. Sheets already made from a starter do not change.

### Fixed: the FPS Controller no longer promises WASD on its own

- The FPS Controller and the two 3D starters said WASD moves you, but a new project binds only the arrow keys. They now say the arrow keys, and how to add W, A, S and D in Project Settings > Input Map.

### Fixed: behaviours that ask the physics world, with physics on its own thread

- With Physics > 2D or 3D > Run On Separate Thread on, Bullet, Bullet 3D, Follow, Move To and Move To 3D with **Stepping** on did not move at all, and Targeting and Targeting 3D with sight checking on dropped a lock on the first frame. With Stepping on, those five now move and ask on the physics tick; the two Targeting behaviours check their lock there. With Stepping off nothing changes.
- With that setting and sight checking on, Lock On To Nearest, Assisted Aim, Magnetism and Snap On Aim Down Sights also work from On Process, where they stopped with an error. A search or a snap is carried out at the start of the next physics tick, and the aim help reads what the last tick saw.
- A row that casts a ray on every frame, in an On Process event or one with no trigger, is marked in a project that runs that physics on its own thread, where Godot cannot answer it.

### Changed: the guides match the editor as it is now

- Sentences, menu names and defaults that no longer matched the editor are corrected in the guides, and the pictures of the redesigned windows are taken again.
- The guides of twenty-nine packs used as an autoload, Music and Click Power among them, said that the pack registers itself, named a step Godot refuses, or gave no step. No row works before the pack is added, and they now show the two steps Godot accepts in its Autoload list: a scene rooted at the pack's class, then that scene picked. Their expression examples name the autoload, and several guides name menus and tool kinds as the plugin has them now. They also say where the Expressions dictionary lists an autoload's readings, how the Time Slicer becomes a global, which resource pack to add beside Quest, Music and Encounter Timeline, and that the Level Stats Screen and Skill Tree Screen starters need their packs first.
- New passages: typing GDScript to get a row, the Translations window step by step, a sheet whose file changed outside the editor, sheets kept when Godot closes, the Test Bench, the Lift Workbench, screen effects that stay on, a loading screen without a pack, and worked examples for placing UI over things in the world.

### Fixed: the version control guide can be followed from the plugin zip

- The diff and merge scripts, the sheet check and the tidy command now ship inside the plugin, in `addons/eventforge/cli/`. The `tools/` names keep working in this repository.
- The `.tres` diff filter printed nothing and the merge driver never merged: the engine was told to be quiet, and could not read git's extensionless temporary files. Both work now.
- The guide says which lines a project's `.gitattributes` needs.

### Fixed: the guide for event sheet users and the glossary

- An object type is a scene you save, an instance is that scene placed again and a family is a group, in the guide, the glossary page and the in-editor glossary. They used to call an object type a node class.
- The guide uses the editor's own name, On Process, and its broken marks are repaired. The pack counts in the guides are measured by `tools/measure_packs.gd` like the README's.

### Changed: the showcases and the shooter tutorial no longer do what the plugin warns about

- The top-down shooter keeps its scenes in exported variables and writes its score only when the score changes. The guide's steps show the shipped code, and a closing step does the same thing with a signal, in the guide and in the tour. The tour's picking step now ticks for a row made from the Ghost Row's words.
- Starfall's state is its own enum and its label is written when something on it changes. The Boomer Level's grunts send `died` instead of calling their parent, and the Skill Tree's runner has an exported reference to its Upgrades node.
- The Boomer Level's rocket asks the physics space on the physics step, so it works with physics on a separate thread.
- The Recipes guide no longer promises a Doctor check on a `.gd` script's doubled global.

### Fixed: folding a group or event could leave another row one line too tall

- When a fold hides the longest object name of a lane, the object column narrows; every row's height is now measured again in that case.

### Fixed: the practice window accepts wrapped conditions and keeps the answer's indentation

- "Write this event in GDScript" reads a condition wrapped over several lines, in brackets or with a backslash, as the same event as the one-line spelling, on an Else If and inside an event too.
- The first line and the answer are shown in a read-only code box, indented as the code is.

### Fixed: the Recipes platformer ran at double speed

- The Platformer pack moves its body itself, so "Hello, Jump" no longer adds Move And Slide on top of it: the pack needs no sheet to walk, and one event calls Jump. The version from the ground up is now four events on the physics step, in the order of Godot's own CharacterBody2D template. Gravity is one of them, so its jump lands.

### Fixed: scaled and oblong tiles

- A scaled tile layer is measured as it is drawn: jumps, drops, gaps and arrival distances follow the size a tile has on screen, not the size in its TileSet.
- Tiles that are not square keep width and height apart (32 x 16 and the like). Grid Tile Size is the height; a saved obstacle map of such tiles carries their width.
- A rotated, slanted or upside-down tile layer is not read, with one warning.
- A body much taller than its cells no longer waits for ever under its waypoint.

### Fixed: routes stay right after the map, the strategy or the budget changes

- **Set Tile State** updates a built graph by itself over the next physics ticks (a marked block of cells a tick, then the links around it in short slices). Events that call Regenerate afterwards keep working.
- A change to the map re-plans an agent whose body would cross it, also in the middle of a long walk; a full rebuild re-plans the routes whose links are gone, within Max Paths Per Tick.
- Regenerate Region links moving platforms again.
- **Set Path Strategy** and **Set Max Traversal Drop** change the route under way, not only the next one.
- **Set Max Paths Per Tick** 0 or less means no limit. It used to hold every route back.
- Finding the nearest standing cell looks around the spot first instead of walking the whole map.

### Fixed: a shared Map Tag belongs to its level

- A new level on the same tag no longer gets the old one's doors, hazards, lifts and tile edits. The shared map ends with its first tile layer (without tiles, with the node the agent is under), not when its agents die.
- What a row registers before the graph is built now stays.
- Registering the same portal (same two ends, kind, cost and tag), elevator stop or moving platform again keeps one copy and names it. Two agents adding one identical portal now get the same id, where they got two.
- Removing a lift's last portal forgets its stops, so switching a lift off and on no longer piles up links.
- Create Obstacle Map by a second agent with the same size and cell size joins the grid instead of wiping it; another size warns and starts over.
- Links hold the jumps of every kind of agent on the tag that no other kind outjumps, for instance one that jumps further and one that jumps higher (built again once when such a kind joins). Every agent leaves out the jumps it cannot make, so agents with different jumps may share one tag.
- A shared map without tiles stays while agents use it, also when the node the first one was under is freed.
- A level added before the old one is freed no longer keeps the old one's portals, lifts and hazards.

### Fixed: moving platforms no longer drop agents into the gap

- The deck is measured from the platform's collision shapes, so a narrow or a wide platform is ridden like any other, and two platforms close together are not mixed up.
- An agent waits on the ledge it comes from, walks on only when the deck is beside it and standing (and, once a stop has been watched, only when there is time left to get aboard), rides, and walks off. It never stands in a lift shaft to wait.
- A link is made only where there is a ledge level with the deck (within half a tile) and at most half a tile from its edge. Without one, and for a platform that stops too briefly to board, a warning names the platform once.
- A freed platform is forgotten, and **Remove Moving Platform** is new. Routes over it are planned again.
- A wait of 15 seconds (or three of the platform's own cycles) fires **On Waypoint Stuck**; another way is taken when there is one, else the agent keeps waiting.
- An agent stepping off keeps to the ledge when the platform leaves, and each end's stop is measured on its own. When the platform leaves twice with the agent still on it, On Waypoint Stuck fires and a warning says that stop is too short.
- Registering the same platform with the same two ends again adds nothing.

### Changed: plainer windows

- Windows no longer draw accent-coloured headings or a box round each group. A heading is a plain label, groups are set apart by space, and boxes are kept for lists, trees and code.
- **Welcome** is short: each answer says what it does, **Skip** changes nothing, and the answer this project gave before is the one chosen. The migration guide now opens. The long list of behaviour kits is gone from it (**Sheet > Behaviour library**), and Get Started's doors are the Start window's and the Tools menu's; the Start window's Learn list gains **Build a top-down shooter**.
- A new **EventSheets Settings** window (**Tools > Settings**; **Tools > Words** opens its second page) holds Simple mode, the code beside each sheet, how expressions reach behaviours, and the rows extensions add with `EventSheets.register_preference`.
- **Replace Object References** is From, To, Cancel and Replace, with a node button beside To. Replace is off until To holds a different reference.
- **Parameters** says what the row does in one sentence, then the fields and the line of code. A field's help is its tooltip, a problem is said under its field with Done off, an empty **On node** says it means this node, and Expressions is one search box over a full-height list. The window is titled for the object and the row. Apply and add another is Shift+click on **Done**, or Shift+Enter in a value box.

### Fixed: one very long line no longer freezes the editor

- A script with a long line of level data or a table opens quickly, cancelling an open works, and opening another sheet meanwhile no longer waits for the first.

### Fixed: deleting an event marks the Else it leaves behind

- An Else or Else If with nothing above it turns amber and says so, since an Else on its own always runs. Undo clears it.

### Fixed: rows that said something their line did not

- A factor written in front of `delta` shows in the rate, so `speed * 10.0 * delta` no longer reads as `speed` alone. A comparison no longer takes an `and` or an `or` into one of its sides: `not (health > 3 and speed < 5.0)` shows as written.

### Fixed: an old Emit Signal row writes a script Godot can load

- Sheets saved when the signal's name was kept in quotes write `emit_signal(&"damage_taken", 10)` again, as they did.

### Fixed: scripts with Windows line endings, spaces or no last newline open as events

- They read like the same script with Unix endings and tabs, an untouched save keeps every byte, byte order mark included, and new lines are written the file's way. Adding On Ready to a function shown as code is refused instead of writing it twice. A file that mixes the two kinds of line ending still shows its functions as code, and the top bar says why.

### Fixed: unsaved sheets are no longer lost when Godot closes or the plugin is switched off

- Godot can close without asking the plugin to save, an untitled sheet has no file, and switching the plugin off asks nothing. Every unsaved sheet is now copied before the editor goes, and the next start offers to open the copies in tabs, still unsaved. Nothing is written to your files until you press Save.

### Fixed: changing a signal event's lines as code keeps the signal connected

- Editing an event as code in the Both view, or using your own lines in the practice window, keeps the signal it answers, the handler's name and how the file connected it. A change that would alter lines outside the event is refused and the sheet is left as it was.

### Fixed: What Changed shows the lines that changed

- The comparison is line by line, so three changed lines read as three, not as everything between the first and the last. When the file was changed outside the editor the window says so and shows each line as yours and as on disk.

### Fixed: a save no longer writes over changes made outside the editor

- Every way a sheet gets written (Ctrl+S, Save All, playing, quitting, saving the scene, edits from a panel, project-wide renames) first compares the file's bytes with what was opened. Where they differ, a save you asked for stops and asks which version you want, and a save that cannot ask leaves that sheet unsaved and names it. A file whose time changed and whose text did not stays quiet. A tab whose file changed asks when you come back to it.
- Taking the version on disk replaces the sheet inside its own tab. It no longer opens a second tab, and the version you turned down is not written back later.

### Fixed: Godot 4.8

- A favourited Inspector field with a note, a header or a look's rows over it is the real field again in Favorites, and is no longer doubled or missing.
- The EventSheet tab is there again. From Godot 4.8 a main screen is a dock, so the plugin gives it one of its own; the workspace is still built only when first shown. Attach Event Sheet, the FileSystem menus, the Inspector button, the Juice Player door and Open in Godot (also with the Script tab floating) bring the right screen forward, and editing another resource leaves the sheet where it is. The tab cannot be floated, as before. Godot 4.6 and 4.7 keep their main screen as it was.
- With **Open Scripts As Event Sheets** on, Godot 4.8 also lists a clicked script in the Script editor, with the sheet in front.
- Editor tool rows name the store screen **Asset Store** (Godot 4.7 and later) and keep **AssetLib** for Godot 4.6.
- The Doctor no longer says an `@abstract` script cannot load, and Run Tests says why an abstract test cannot run by itself.
- A Juice sound, or a Juice Player sound card, asked for while the game is paused is heard at once again; Godot 4.8 held it until the game resumed. It then also plays on through a later pause. The **Play Sound** row and the sound guide say that a node which is paused now waits, unless it keeps running while paused.
- Godot 4.8 toggles fullscreen on Alt+Enter by itself. **Toggle Fullscreen** and the guide now suggest a button or F11, the **Request Fullscreen**, **Leave Fullscreen** and **Set Fullscreen Mode** rows point to **Go Fullscreen** and **Go Windowed**, which stay in step with it, and the Options showcase's Fullscreen tick follows the window when the page opens.
- **Workspace Area** says that on Godot 4.8 and later something added after On plugin enabled is not shown.
- The behaviour library check, the icon build and the showcase build give the same answer on Godot 4.7 and 4.8. The wave behaviour's icon sits half a pixel lower, so it is as sharp on 4.8's rasteriser.
- For contributors: documentation pictures taken with another Godot version are a warning, the picture tools write editor settings for the version they run, and the nightly serial suite runs on 4.7 and 4.8.

### Fixed: opening scripts as sheets

- Autocomplete no longer raises a script error while looking for the event that holds an action.
- **Open as Event Sheet** and **Go to Sheet Row** in the Script editor's file list did nothing. They work now, and the Shader Editor's list no longer offers Open as Event Sheet for a shader.
- A door that had to build the workspace (the first Open as Event Sheet of a session) could read a file of last session's into a second tab and leave another tab in front. It now ends with one tab per file and the file you asked for in front.

### Fixed: Find Path To Node really keeps following

- The follow survives arriving and failing. It ends by Stop Pathfinding, another kind of route, a patrol, Jump Toward, or the node being freed. A freed node leaves the route under way running to its last spot.
- Find Path To (x, y) ends a follow. The agent was pulled back to the node after a moment.
- An unreachable node gives one On Path Failed, and is tried again when it moves or the map changes.
- A route asked for during a moving platform ride is run when the ride ends. It was dropped without a word. Is Path Pending is true meanwhile.

### Added: Platformer Movement drops through platforms

- **Drop Through Platform** falls through the jump-through platform the body stands on, on tiles and on one-way collision shapes of any margin. It does nothing on solid ground, half on solid ground, or in the air, and a jump pressed in the same frame does not fire.

### Added: Platformer Pathfinding sees every jump-through platform

- **Add Tile Layer To Nav Graph** reads one more TileMapLayer into the same graph, such as a layer that holds only the platforms. Auto Build takes every enabled layer the body collides with whose tile size, scale and position line up, and warns once about one that does not. Regenerate, Regenerate Region and Watch Tile Edits read them all. Create Obstacle Map and Load Obstacle Map JSON start without them.
- Tiles are read on the physics layer the body collides with, not always the first one. Flipped tiles are read the way they are painted.
- Scan Collision Bodies reads the real shapes, ramps included, instead of their bounding boxes. A one-way shape counts only while it faces up. Scanning again replaces what was read, freed bodies leave the map at the next Regenerate, and a body that has moved away (a door) leaves it at once.
- With no tile layer at all, Auto Build makes a grid around the scene's static bodies.
- A level change under a long straight walk now re-plans the agent walking it.

### Fixed: Platformer Pathfinding drives jump-through platforms more truly

- A jump, a drop or a fall has to land before the agent turns for the next leg, so On Path Complete can fire a few frames later than before, when the body is on the floor.
- An agent that comes down somewhere else than planned re-plans from where it landed (On Repath), without counting as stuck. Missing the same jump again is left to the stuck watchdog, so a jump the body cannot make fires On Waypoint Stuck.
- A route asked for while the agent is in a jump, a drop or a fall runs when it lands (Is Path Pending is true meanwhile), so a sheet that asks often does not leave it hopping on the spot.
- Dropping through a one-way platform works at any one-way margin, not only small ones.
- A route starts from the ground under the agent's feet, not from its middle.
- Slopes are walked up instead of hopped, also for a custom driver reading Path Wants Jump.
- A portal that comes out at a jump-through floor puts the body on top of it. Exits in open air stay exactly where given.

### Changed: type what you mean in the add window and the quick add box

- Both boxes run one search. A sentence is read for the names of your nodes, variables and keys, for other words for the same thing (**delete** is Queue Free, **make invisible** is Hide, **show text** is Set Text) and for values (**if score greater than 10**), and the row comes with them filled in. A quiet **Read as** line says what was understood.
- Rows are ordered by exact name, then what fits the window, then the thing named and this sheet's node. A word found only in help text never puts a row first, and known phrases count as whole words only.
- When no row says what was typed, nothing is highlighted and Enter adds nothing.
- Behaviours from the library that the project does not hold are listed beside your own rows, at most three, and one is highlighted when it names what was typed better than any row you have.
- In Add Event, **space pressed** and another condition that reads the input event is added with On Input, in one undo step, when it starts a new event or joins an event with no trigger. It was added to an every-tick event, where the script did not parse.
- Quick add no longer offers rows the add window hides, such as deprecated ones.
- A name written as one word answers both ways: **raycast** and **queuefree** find RayCast and Queue Free.
- Two nodes of one name are listed under as much of their path as tells them apart (**Left/Gun**, **Right/Gun**), as rows name them.
- The **IN CODE** line of a method of your own shows the node and the method it will call, not the empty row's starting values.

### Fixed: rows placed on one of your scene's nodes

- **On Animation Frame** and **On Animation Reached Marker** picked on a node write `$Star`, `$"../Star"` or `%Star` in their checks. A bare name was written, and Godot could not load the script.
- A node's page offers only triggers that are signals of that node. Frame, window and sheet-wide triggers were listed there, and some stopped the game's `_ready`.
- A row that reads the node's own movement (**Face Direction Of Movement**, **Move In Direction**) reads it from the picked node, and is left out where the node has no such property.
- A trigger on a node names that node (**Coin**), also when the script sits on the scene's first node. A node the scene does not have reads as it is written in the code.
- The rows are named again when a scene is saved or changes on disk, and a node you have added to the open scene and not saved yet is not taken for a missing one.
- Two nodes of one name are listed in the Objects panel as the rows name them (**Left/Gun**, **Right/Gun**), and selecting one in the Scene dock finds its entry.
- **On Signal** accepts the arguments of a declared signal (`amount: int`) instead of refusing its own prefilled text.
- The note about a placed scene's own nodes wraps instead of being cut off.
- Naming the nodes is quicker in a scene where hundreds of nodes wear the same script.

### Changed: a row names a node the way your scene does

- The object column of a row shows the node's name and its class icon instead of the path written in the code: `$"../Coin"` and `%Coin` read **Coin**, `$UI/Panel/Score` reads **Score**, and hovering shows the whole path. Two nodes of one name read with as much path as tells them apart (**Left/Gun**, **Right/Gun**). A node your scene does not have keeps the text as written. The names come from the scene files; the script is not touched. A script no scene wears, or one whose scenes disagree, reads as before.
- A direction between two nodes inside a longer value reads by their names (`direction from global_position to Coin.global_position * speed`) instead of `$direction from ...`, and `start.direction_to(goal).angle() + delta` reads `(the angle from start to goal) + delta`. Values typed into a built-in action's own fields are still shown as written.

### Added: a signal connected in the scene reads as a trigger wherever the script sits

- A script on a child node, such as a player inside a level, whose signal is connected in Godot's Signals dock now opens with that handler as an event of the node that raises it (**Coin**, **On body entered**) instead of a loose function. The file is read as before and saves byte for byte the same, with no `connect` line added. It stays a function when two nodes raise it, when two handlers share one signal of one node, when the scenes or nodes wearing the script disagree, or when it is one of the script's published verbs.
- A trigger placed from the picker now writes its connect line the way a person types the node: `$Coin`, `$"../Coin"` or `%Coin`. `$"..."` and `%"..."` connect lines are read back as triggers. Lines already saved keep their spelling.

### Fixed: a signal connected in the scene is connected once, and a changed trigger is connected

- A row added above a handler your scene already connects renamed the handler and wrote a second `connect` in `_ready`: Godot then printed "Signal is already connected", or, where the scene's method had a name of its own, was left calling a function that no longer existed. The added row now joins that handler under its own name, and no connect line is written. The same holds for a trigger picked on a sheet whose every scene already makes that connection.
- Giving such a handler another trigger wrote no `connect` at all, so it never ran. It is now written like any new trigger, with its connect line.
- A row added for the same trigger as a handler in the middle of an opened file wrote a second function of that name, which Godot cannot load. It now joins the handler.

### Added: your scene's own nodes in Add Event, Add Condition and Add Action

- The first page leads with the sheet's own node, then System, then the nodes of the scene the sheet runs in, listed as the Scene dock lists them. Pick a node and only its rows are listed (what can happen to it, what you can ask it, what it can do), each already written on it: a trigger connects that node's signal and an action is written `$"../Coin".hide()` or `%HealthBar.value = 80`, with no path to type. Typing a node's name finds it, and opening it adds nothing by itself.
- Arrowing over an entry of the first page now only says what it is; a click, Enter or **Next** opens it.

### Fixed: the door, secret and water offers on a script at the top of the scene find a node placed deeper

- Dropping a door from under another node onto a sheet whose script sits on the scene's first node wrote `$Door`, which the game cannot find. The offered rows now write the path from the script's node (`$HUD/Exit/Door`). A direct child keeps the spelling it had.

### Fixed: a property written on a quoted node path reads as that node's property

- A reopened line such as `$"../HUD".editor_description = "a.b"` showed `$"` as the object and `./HUD".editor_description` as the property, because the row was split at the first dot inside the quotes. It now reads **HUD**, **Set editor_description to "a.b"**, and `get_node("../HUD")` reads the same way. Editing such a row keeps its target in the **Variable** box instead of refusing with "No variables available" or swapping in another variable. The file is unchanged until you edit it.

### Fixed: a percent or a dollar inside text no longer hides the node references after it

- A value such as `"%d%%" % hp + str($Coin.rotation)` or `"100%" + str($Coin.hp)` made Replace Object References list a junk entry instead of `$Coin`, kept the renamed-node check silent and could warn about a node that was never named. References are now read only outside strings and comments. The name in `get_node("%Name")` is still read.

### Fixed: typing in a value box on a large scene

- The scene is searched once for the node that runs the sheet, not once for every node in it, so a key in a value box no longer stalls for seconds on a scene of a thousand nodes whether or not the sheet is in it.

### Fixed: an angle between two values that are not positions

- `start.direction_to(goal).angle()` reads "the angle from start to goal" instead of "direction from start to goal.angle()".

### Fixed: angle sentences, live checks on rows with optional parts, and the picker while it is still reading

- "The angle from A to B" and "the direction from A to B" name an end that is not a position as what it is (a variable, a sum, another member) instead of the object that happens to hold it.
- A row whose template has optional parts is checked as the row would write it, so it no longer prints parse errors and a value of the wrong kind is caught. A blank field standing against another value writes nothing. The picker's help shows no optional-part marks either.
- When the behaviour library's list and the guides' recipes arrive, the picker redraws only a search still waiting for them, and keeps the chosen row and the scroll where they were.
- A known phrase is found with its ending too ("flashes", "spawning", "destroyed"), and "spawner" finds spawning. "player" is still not "play".
- `tools/doc_shots.ps1 -Fingerprint` writes the fingerprints again, and says so when it cannot.

### Fixed: closing the editor after using the sheet no longer crashes it

- Godot could crash on the way out once the workspace had been opened: the "Show its cards" row-menu entry and the Command Palette entries were still held when the editor tore itself down. The plugin takes them back now.
- The two background reads behind an empty picker search are told to stop and waited for as the workspace closes, their results thrown away, and the timer that starts them goes with the workspace, so disabling the plugin in the first seconds starts nothing that nobody will join.

### Fixed: the rest of the sheet now reads and writes node references from the script's own node

- A sheet on a child node had places that still counted from the scene's root: the light, darkness and effect shelves, Pick in the variable window, Replace Object References, Paste Special, autocomplete after `$"../Coin".`, selecting a row's node, the spawner check, the list of methods for a row aimed at a parent, and the collision check. They all go through one helper now. A sheet saved as `.tres` and a script worn through one that extends it are covered too. A script on the scene's root writes what it always wrote.
- A light, effect, camera or animation row on `$"../Torch"` or `%"My Torch"` opens as that row again instead of a plain line or a Script block. The saved file is unchanged.
- A unique node whose name has a space is written `%"My Coin"`, which compiles, and the parameter window no longer says that a `%Name` it just wrote does not exist. A `%Name` is only written where it reaches the node you picked.
- The secret, door and water offers made for the sheet's own node connect that node instead of looking for a child of the same name, which stopped the game. The door row they add now compiles.

### Fixed: picker help shows a line of code, not slot marks

- The help strip and the tooltips showed templates such as `{target.}test_move(transform, {offset})`. They now show the line with its starting values, and a slot with none is written as its name: `test_move(transform, offset)`. In Simple Mode the expression panel no longer shows the "Robust behaviour lookups" tick.

### Fixed: the angle towards the mouse reads as words

- `$Player.global_position.direction_to(get_global_mouse_position()).angle()` read "$direction from Player.global_position to mouse position.angle()". It now reads "the angle from Player to mouse position". The code and the saved file are unchanged.

### Fixed: the picker no longer offers a demo class

- With no sheet providers, the picker offered the actions of a demo class that ships inside the plugin, and a search for "jump" or "take damage" picked it first. A script that used one of them could not run, because Godot never registers that class. It is no longer offered. A sheet that already holds those rows opens and saves as before.

### Fixed: Set Velocity Y and its neighbours no longer print parse errors when their window opens

- The live value check did not know the `{host.}` slot, so it judged a line Godot could not read and printed red parse errors for rows that were fine. It now fills the slot the way the compiler does: nothing on an ordinary sheet, `host.` on a behaviour sheet. Of the 3,259 shipped default values, 905 made the check print something before and 854 do now.

### Fixed: the first picker search that finds nothing no longer freezes the editor

- That search parsed every guide for its recipe shelf and opened every script of the behaviour library, which held the editor for about four seconds. Both are read on worker threads shortly after the EventSheet workspace is built. A search made before they are ready shows the project's rows at once, and the library's rows and the recipes join them when they arrive.

### Fixed: a picker search about the player no longer leads with Play Sound

- The words the picker knows from elsewhere are matched as whole words now. "play" sat inside "player", so "player touches coin" and "distance to player" both put Play Sound first. "play sound" and "go to layout" answer as before.

### Fixed: a sheet on a child node writes node references the running game can follow

- A node reference was counted from the scene's root, but `$Name` is read from the node that runs the script, so a sheet on a child node (the Player of a level) wrote `$Coin` and the game stopped with `Node not found`. The node picker, a drag from the Scene dock, the parameter box's list and autocomplete, an Inspector property drop, the "Methods in this project" and signal shelves, a row from your own node script, the secret, door and water offers and the "pick the node" fix now all write it as Godot's script editor does: `$"../Coin"`, or `%Coin` when the node has a unique name. A script on the scene's root writes what it always wrote.
- A signal of a node reached upward is named after the node (`_on_coin_collected`).

### Changed: the showcases spawn from a scene slot and beat on a Timer node

- Four showcases (Starfall, Platformer-Shooter, Swarm and Family Arena) no longer write `load("res://...tscn").instantiate()` into every spawn. The scene is an exported slot the Inspector shows (`@export var star_scene: PackedScene = preload(...)`), and the rows make the copy from it, set it up and then add it, the order a script writes it so the copy's own `_ready` finds it where it was put.
- Twelve hand-kept `__every_...` clocks in nine showcases are Timer nodes in the scene now (eleven nodes), each handled by the row that answers its `timeout` (Starfall, Platformer-Shooter, Family Arena, FPS Arena, Path Chase, Draw Lab, Mirror and Flip, Quest FSM and Guard Post). Every X Seconds stays where its clock has a reason, and each says why in a comment: the Carousel's Juice group, which switches its rows off, and the two planner beats that wait for a plan.
- The Swarm's budgeted loop members read `__loop_cursor_wobble_0` instead of a hash, and the two family showcases say in a comment where `family_enemy` and `family_shooter_monster` come from. The Top-Down Shooter keeps its Instantiate Scene At and Every X Seconds rows: the in-editor tour and its guide teach exactly those rows.
- The sheet head's spawns band names the file an exported scene slot holds (`spawns shot.tscn`), as it does for a path written into the row, and opens it.

### Changed: a group of rows inside a handler in the middle of a file reopens as the group

- A group whose rows sit in a handler between class-level code (`_process` in the Carousel showcase, where its Juice group keeps two Every X Seconds rows) used to reopen as flat events, the group's switch as a condition on each row and the `# @group:` lines as notes. It now reopens as the group it was: its rows inside it, the switch the group's own, the header kept, and the file is the same bytes on save. Only a group the file declares is rebuilt; a tag naming anything else stays the note it was. Two groups of one name keep the uids the file gave them, and one group whose rows sit in two handlers is one group.

### Changed: an Every X Seconds row reopens as one row

- A file written by an Every X Seconds row used to reopen as three rows: an event of its own for the `+= delta` clock line above the `if`, the Every row, and a Set variable row for the `fmod` restart inside it. The clock and the restart now read back as part of the Every row (the same two lines a row placed from the picker carries), inside plain events and inside groups, byte for byte. Only the row's own spelling is claimed: a timer of your own (`elapsed += delta`) stays the statements you wrote, and a clock that asks a different timer than the one it restarts is left alone. Editing the row's seconds keeps the clock it was read with. Tidy now writes the restart line short together with the question line.

### Changed: a session's first sheet open finds its helpers already compiled

- The first sheet a session opens compiled four small scripts inside the open itself (the jump history, the comment dialogs and doors, the selection bar). They are now asked for on a worker thread when the workspace is built, the way the file-follow helpers already are. On a project of 10,000 files the open call takes 68 ms (median of three; 63 to 72) where it took 140 ms (63 to 160), and compiles nothing.

### Fixed: the Doctor no longer holds a frame while it asks whether a script is reached

- Asking whether a script is reached by anything (a class name, another script, a saved resource, an autoload) walked every script and every saved resource of the project in one turn for each script no scene attaches, an 86 ms stretch on a project of 10,000 files that the editor could not draw through. The walk now looks at the clock between files and draws a frame when its slice is spent; the answer is the same. On the 10,000-file project the audit's worst frame went from 98.7 ms (median of three; one run at 152 ms) to 92.9 ms, and no frame passes 100 ms in any of three runs.

### Changed: a sheet's rows are built a third faster

- Building the rows of a large sheet asked the same three things over and over of a sheet that does not change under it: which function a synchronizer asks about (once per function, each a walk of every action), whether an event sits under another event (once per blank event, each a walk of every event), and what a local declaration reads as (three to six times per declaration). Each is now answered once per sweep and kept for it. The 1,209-row Juice pack sheet builds in 1.2 s where it took 1.9 s (median of three launches), which is what every drop, paste and rename on a large sheet pays. Every reading is unchanged: the whole reading dump (62,767 readings over every builtin verb, showcase and pack) has the same hash before and after.

### Fixed: a stateful row never prints a parse error

- The live checks that judge a row's line in a stand-in script now declare what the compiler declares beside the row (the row's own `__` member, and the `delta` a tick handler is given), so a row that keeps a member (Every X Seconds, Trigger Once, the input gesture rows) no longer makes Godot print `Identifier ... not declared` into Output while a field is checked.

### Added: input gestures, and a variable wherever a control is asked for

- A new Input Gestures section in the picker, beside Timed Input: On Double Press (a dash on a double press of move right), On Held For (true on the one frame a control has been down for the time given: a charged shot), Is Held For (true on every frame after), On Tap (the control came up before the time), On Pressed Together (two controls within a time, in either order), On Pressed In Order (a short run of controls, each within a time) and the action Count Hold Time (adds the frame's seconds to a number variable of yours while the control is down and puts it to 0 when it comes up: what a charge bar reads). Each condition keeps its own small variable in your script, the way Every X Seconds does, and counts with the `delta` of the function it is in, so it stops in a pause and follows the time scale. They need a per-frame event, and `not` on one is refused with a message like Trigger Once. They reopen as the rows that wrote them and save back byte for byte; a double press written by hand stays the code it was.
- Every time and every control in those rows takes a variable, a player option (`Settings.setting_value("dash_window")`) or any expression, and so does every shipped row whose line writes `&{control}` (Is Action Pressed, On Action Just Pressed and Released, the Event Is Action rows, Action Strength, Input Axis and the rest): a typed name still writes `&"jump"` byte for byte, and a variable or an expression writes the plain value, which Godot reads the same way. The templates do not change.
- A stateful condition may now write more than one line for its per-tick step and its settle step; the compiler puts each on its own line.
- The live check under a field reads the line the compiler writes: a variable typed into a Control field is no longer reported as an error for the `&` it does not write, and a row's other fields no longer put an `&` in front of a stand-in. The Migration plan reads the same way, so a row whose value is a call migrates into a control slot instead of being refused for it.
- The input guide has a section on the seven rows and three use cases.
- A new Input Gestures showcase on the built-in controls (the thirty-third): a double press of Right dashes, holding Accept fills a charge bar and fires a charged shot while a tap of it fires a plain one, Up and Down together are a guard break, and Down, Right, Accept in a row is an uppercut. The dash window and the charge time are exported numbers the rows read, which is how the same rows are fed from a variable or a player option. Played for real (real frames, real input actions) it counts a dash, a tap, a charged shot, a guard break and an uppercut once each and none for a slow double press or a wrong order.

### Added: panels and add-ons that work on their own

- The Dock panel and Bottom panel starters now make a whole folder when Enable plugin is first pressed: your sheet saved as `panel.gd`, a scene `panel.tscn` with a label and a button already wired to it, and an already written `plugin.gd` that hangs the scene on Godot's current calls (`EditorDock` and `add_dock`) and takes it down again. The Inspector add-on, Context menu item, Thumbnail maker and Debugger panel starters do the same with their own file and a `plugin.gd` that registers it. Enable plugin and Reload work from your sheet or from `plugin.gd`.
- New rows under Editor Tools, Panels & menus: Make Panel (title and place, including the bottom row), Add Panel, Remove Panel, Add Scene (hang a scene you drew inside the panel), Add Label, Add Button, Add Text Box, Add Tick and Add Slider for controls only known while the tool runs, and an Add and a Remove row for a context menu, a Debugger panel, an importer, an export hook and a thumbnail maker. A hand-written plugin that uses these lines opens as these rows and saves back byte for byte.
- Add Dock, Remove Dock, Add Bottom Panel and Remove Bottom Panel keep their ids and templates and still work in old sheets, but leave the picker: Godot has marked the calls behind them as the old way. A column or a row is Add New Node with the type VBoxContainer or HBoxContainer, so it has no row of its own.
- The stated minimum is Godot 4.7, the oldest version tested. The editor plugin hangs its documentation panel with `EditorDock`, which Godot added in 4.6, and the test suite does not pass on 4.6.

### Added: one guide for editor tools, and an Editor Tools showcase

- A new guide, Making Your Own Editor Tools, in the order a person needs it: a first tool with Run now, adding it to the editor (a panel, a menu item, a button in the Inspector), changing the scene with undo, tools Godot runs for you, tools to copy, and extending EventSheets itself. The Editor Tools guide and the Making Editor Tools from Code guide now point to it from their top; they keep their reference and their programmatic content.
- A new Editor Tools showcase (the thirty-fourth) with three tools to open as sheets and run: Number Selection (a chore that asks for a prefix and a start number and renames the selected nodes, and one Ctrl+Z puts them all back), Level Checklist (a dock with its own scene that says whether the open level has a player, an exit and a camera) and Snap Selection (a chore that snaps the selected 2D nodes to a grid, and one Ctrl+Z puts them all back), on a small level scene.

### Changed: what the showcases teach

- The Quest and Inventory showcase keeps its quest state as the enum it already declares (`@export var quest_state: QuestState`) instead of an int that holds a number; it plays the same.

### Changed: On Pressed In Order shows its controls as chips

- The Controls box of On Pressed In Order shows each control of its list as a chip under the box: click a chip to take that control out, and Add control offers every action of the project's Input Map. They write the same `["ui_down", "ui_right"]` list into the box, so what the row stores and emits is as it was, and a variable holding the list shows no chips, only the box.

### Changed: the Carousel showcase connects to its Juice Player by the variable it declares

- The Carousel's feedback handler is wired with `juice_player.on_feedback_signal.connect(...)` (the typed variable the sheet declares at the top) instead of `get_node("JuicePlayer")`. Nothing that is already saved changes; the showcase plays as it did (one party heard, one moment played, the same beat count).

### Changed: a tool that edits a whole selection is one undo step, and its starters open as what they save

- An event that loops over a selection and changes each node through the undo history now opens the action before the loop and commits it after, so one Ctrl+Z puts back every node (it was one step per node). Only when nothing inside the loop waits and no sub-event brackets rows of its own; those keep a step per pass.
- A function that holds an undoable edit now opens as rows: the reader asked for the bracket's name as "On Ready" (the head it borrows for a function body) when the compiler writes "Editor tool edit", so the bracket never matched and the whole function stayed a block of code. A loop's one filter line (`if not ((node is Node2D)): continue`) reads back as the loop's own filter, not as a block and a Next row.
- An editor add-on starter's opening note stays a row on the canvas after it is saved and opened again (the Inspector add-on, context menu item, thumbnail maker and debugger panel starters). The name card used to claim it as the file's description and leave its row off, so the note was only behind a click.
- The words of the new Editor Tools rows (Make Panel, Add Panel, Remove Panel, Add Scene, Add Label, Add Button, Add Text Box, Add Tick, Add Slider and the five add-on pairs) are keyed and translated in all eight languages.
- The Editor plugin and Test sheet starters open as the file they save as, like the other tool starters: Snap Selection is rows from the first moment, and a test sheet's start signal, its start handler (read as On Test Start, not On Test Started) and its note are the same rows before and after the first save.

### Fixed: the form Run now opens closes when Run is pressed

- The small form of values a chore asks for stayed on screen behind what the tool did; it now closes first.

### Added: Run now asks for a chore's values

- A chore whose variables are shown in the Inspector (text, whole number, number or tick) opens a small form on Run now, one box for each variable, filled in with what was used last time (the variable's own value the first time), and runs the tool with the answers. A chore with none runs straight away. The answers are set on the tool before it runs and nothing is added to the compiled file, so Godot's File > Run uses the values written in it.

### Changed: the first five minutes of an editor tool

- New editor tool is one window that asks "What do you want to make?" in three groups (a chore I run myself, something added to the editor, something that runs by itself), one plain sentence for each of the fifteen kinds, and the Godot class and the folder of the one selected. It opens from Menu > Sheet, the New Sheet menu, the Start page and the FileSystem's Create New list (Editor Tool...).
- A tool starter opens as the events it will be once saved: the file it writes is read back and that sheet is what you see, so a declaration no longer stands apart from its event, a loop is not a block of code until the first save, and the one-click chore is two events (the missing scene, and its Else) with its note above them before and after saving. The editor plugin, the command tool and the test sheet open as they were built.
- The first press of Run now or Enable plugin on a tool that was never saved asks for a name in one small window, saves the file (res://tools/ for a chore, res://addons/<name>/ for a plugin), and goes on. The Command Palette tick writes the tool's `class_name`; a name already taken, as a file or as a class, is said in words and the button waits. Later presses run with no window.
- A sheet that holds notes and functions but no event (the add-on starters) writes its notes above the first function when it is saved as its own file, where they were written under the last one.
- An error an editor tool raises while Run now runs it is written with the line of the script it came from (a `push_error` used to name the engine's own file) and, when that line is in an event, ends "in event N" (or "in function NAME" for an event inside a function), so the row that raised it is found.
- The word shown for the built-in rows now reaches the rest of the places a person reads it: the variable list in completion, the Variables footer of the picker, the Anatomy rail, the tooltip on an object name that is cut short, and the dictionary the Manual lists. "System" stays the key; the default word is unchanged.

- The New editor tool window's group titles, one-line sentences and "where it goes" lines are now collected by the translation harvest and translated into all eight other languages; before they were data tables the harvest could not see, so they stayed English.
- The Outline under an "Arranged by object" view says the chosen word for the built-in rows too (it still said System). The text export carries no object word, so it reads the same under any word.
- The README, CONTRIBUTING and the demo guide said Godot 4.5 was enough. They now say 4.7, the oldest version tested.

### Fixed: double-clicking a match arm, three loose ends of typing code

- A match drawn as branches opened nothing when its arm was double-clicked. The arm's sentence and every line of its body now open the Match window with that arm's pattern in front, as the match head already did (checked in the real editor on the Menu Starter showcase). An action inside an arm opens the Match window too, not a parameters window of its own: the arm's body is code the sentence layer only reads, so there is no row to open parameters for.
- `await get_tree().create_timer(0.2).timeout` typed in the add box, the Ghost Row or Quick add is read as the Wait row it means (it was searched for as words and opened a prompt for a target), and `await $Tween.finished` or `await foo()` read as code the same way. `await heal` stays a search.
- A lone `enum State {IDLE, RUN}` or `const SPEED = 4` pasted from the clipboard is GDScript to paste ("Clipboard is empty" before).
- The practice window numbers its event as the sheet does (event 4 reads 4, not 1).
- A new sheet written as a `.gd` writes the comment over its first event above the function with one blank line under it, so the function still opens as an event after the file is reopened (a note stuck to the line under it made the function stay a block of code).

### Fixed: editor tools, first half

- Output on an editor tool listens while the tool runs (a Logger is attached for the run and taken off after) in place of reading `user://logs/godot.log`, which the editor never writes. Run now, Build pack and the plugin Reload fill Output the same way, and a script error the tool raises appears there in order with its prints.
- A plugin sheet has no Run now: a plugin runs when it is switched on (Enable plugin, then Reload). Only an editor script is run on demand.
- The Editor plugin starter changes the selected nodes through the undo history (the Set Property (Undoable) row inside a for-each over the selection), so one Ctrl+Z puts a node back. The Doctor's Tool edits section now also reads a function written as plain code, and a property set through a cast (`(node as Node2D).position = ...`), which it passed over before.
- A new sheet written as its own `.gd` (the new-sheet entry point, the import wizard, the new data table and the API's import) keeps a comment written over an event above that event's function instead of inside it, so a starter's comment stays at the top after saving and reopening; before, those four writers put the comments at the end of the file or into the function body.
- A note with markup in it (`[b]Name[/b] - words`) wraps between words, and a variable name in it is coloured on the right letters: both were counted on the typed text instead of the words as drawn.

### Fixed: Add > Global Variable can be undone

- A global made along the way is written as one step on Godot's own undo history (Edit > Undo takes the autoload entry out again, after Ctrl+Z has taken the variable out). The new script file stays on disk, and the window says so.

### Changed: the Field button writes Godot's own Inspector button

- A new Field button writes `@export_tool_button("<label>") var _<function>_button: Callable = <function>` below the variable, the same line Add > Inspector button writes. The window offers to turn Tool on for the sheet, since the button needs it to run in the editor. A file written earlier with `# @inspector_action` still opens, draws and saves back byte for byte.

### Changed: the word for the built-in rows follows the Words setting everywhere

- The Words page's "System" word now also shows on the sheet's object column, on triggers, in the match window and in Save Studio's previews, not only on the picker's card; "Godot" is offered beside it as a ready choice. The default stays "System", and nothing saved or emitted changes.

### Changed: the custom rows guide leads with the simple doors

- Path 2 of the Custom ACEs guide now leads with a script of your own and then `register_provider` from a small editor plugin that registers in `_enter_tree` and unregisters in `_exit_tree`; the example is run by a test. The autoload named `EventForgeBridge` stays supported and is described as "if your project already does this", with what it costs and how to move off it.

### Changed: a row that only repeated its own code now says what it is about

- A line no other reading had words for was drawn as `System` and the line itself (`_is_shipped(scene_path)`, `Engine.has_singleton("EditorInterface")`, `button.pressed`, `add_color.a *= 0.55`, `(source as Node).free()`). One last reading, run only after every other reading has declined (so no row that has words today changes), now gives the object column what is asked or told - a Godot class, a value the script holds, or the script itself under its class name - and the words are the method or property name with underscores as spaces and a leading underscore dropped (`is shipped`, `has singleton`, `current is dir`). A true/false property reads `pressed is on` (`is off` under not), a change written as code reads with the sheet's own Add to / Subtract from / Multiply / Divide words, and a cast then a call shows the cast beside the object (`as Node  free`). Variable names, arguments and values are never changed, the line stays one hover away, and a function's own `##` note shows. Every script still saves back byte for byte; the Words setting does not change these rows. Measured over the plugin, its tools, the behaviour packs and the showcases: 378 rows still repeat their line (338 distinct lines; mostly calls on the answer of another call, such as `load(PATH).method()`), counted without comparisons, which keep their symbol and are no longer counted by the repeat check.

### Checked: two loose ends of the rows are already settled, and one is not a fault

- The sheet head and the status bar count the same events (pinned by a test, and seen on screen), the Boomer Level's ninth event is an On process event with no condition and shows its trigger, and the one-hash `# @ace_group(...)` line in the Carousel of Juice is the spelling a script built from rows is written with on purpose (a reader accepts both), not a stray; no row draws it as code. What stays open: the Juice group does not rebuild when that script is reopened, because its two events sit in one merged tick.

### Fixed: an event for a callback a function row already writes

- A script whose own `_notification`, `_process` or `_ready` opens as a function row, given a new event for the same callback (On notification, On paused, On process, or a blank event, which runs every frame), compiled to two functions of one name, a script Godot does not load, with no word of it. The editor now takes that add back whole and says which function it is on the status line ("_notification is already a function of this sheet ..."). Checked in the real editor, dark and light, with pushed keys.

### Changed: the Doctor no longer holds a frame over 100 ms on a 10,000-file project

- Two stretches of an audit ran as one long frame on the main thread. The Damage section walked the whole project twice (once to ask whether any damage set exists, once for the names) and now walks it once, on a worker thread. The registries a lift reads (the reverse index, a regular expression for every reversible template, about 270 ms in one go) are now built a few milliseconds a frame while the audit runs. The index they leave is the one built in one go, entry for entry (`reverse_entries_stepped_test`), and the Damage answer is the same files and names (`damage_type_names_among_test`). Measured in the real editor on a scratch project of 10,000 files, three runs each: worst frame during the audit 296, 276, 285 ms before, 97, 92, 103 ms after; frames over 100 ms 2, 2, 3 before and 0, 0, 1 after (the one left is a 103 ms frame in the Mistake checks step); the whole audit 55-60 s both ways.

### Changed: no function is drawn as a card of code

- The last 7 functions of this repository's own scripts that were drawn as a card holding their code now open as rows and write their bytes back exactly. Six causes: a `# @group:` tag inside a callback in the middle of a file was taken off and lost; a block header written over two lines after a chain read as code came back on one line; a note that names a GDScript annotation (`# @onready: ...`) ended an `if`/`elif` chain; a blank line inside a list written over lines came back holding a tab; a note between an `if` block and its `else` in a callback that reads `delta` moved to the top of the file; and a published verb whose annotations are not in the order the sheet writes them, or whose description runs over lines, now keeps those lines as written. `tests/code_rows_test.gd` now FAILS on any function drawn as code, with no exception list: measured over all 1,683 scripts (12 slices), 387,928 rows drawn, none code, no function drawn as code.

### Fixed: the practice window and the GDScript panel

- The "Your GDScript" box in the practice window opens, and comes back after Check, at the start of the lines; only the caret scrolls it sideways.
- A near miss (a held key written for a key that has just gone down) now links Godot's pages on the idea that was missed, Input and Input examples, with the words to search for, instead of the page of the event's own idea.
- Applying an edit made in the GDScript panel says what it did in the help strip, as a receipt: the event's number, what changed, the kind of line it added, an Undo door and Godot's page on that kind of line.
- The class-name step of the tours says where a class name is really set: click it at the top of the sheet.

### Changed: a Juice card is a small resource of its own kind

- A Juice Player, a Juice list and a moment file now hold their cards in `cards`, an `Array[JuiceCard]`: one small resource for each card, of its own kind - `JuiceShakeCard` with an `amount`, `seconds`, `fade_in`, `fade_out` and `curve`, `JuiceSoundCard`, `JuiceHoldUntilCard` and so on, sixty in all, written by the pack builder from the card descriptions the editor already has, so no second list is kept by hand. Every class name begins with `Juice` and ends with `Card`. In code a card is `var shake := JuiceShakeCard.new()`, and the editor completes `amount`, `seconds` and the rest as you type.
- The base `JuiceCard` gains only two settings, `turned_off` and `timing`. When a card plays and how often (`delay`, `repeat`, `interval`, `clock`, `chance`, the strength window) sit inside one small `JuiceTiming` resource, so a card of your own that exports `delay` or `chance` keeps working. Its choice of game time or real time is the enum `JuiceTiming.TimeSource`, a name picked so that a game with an autoload called `Clock` can use Juice. The card's name is the resource's own Name.
- **The editor looks the same.** The cards, the colours, the Add box, the play marks and the strip under the list are what they were: the card editor shows the steps the cards stand for and writes cards back, and the cards and the older list change in one undo step.
- **Nothing is lost.** The older `steps` list stays as hidden stored data, so a list saved before loads, plays and saves untouched; it turns into cards on its first edit, from the Doctor, or from the FileSystem menu, only when every card in it can move whole (a word a kind has no field for, or a card whose script is gone, keeps the list as it is and names the row). A word an older card leaves out has its own meaning (a shake with no `amount` is full strength, a new one is 0.4), so turning a list over writes down what each missing word played as, never the number a new card starts with. A word an older card holds that its kind does not read (a Pause written with an amount, the way the Add card box has always written it) is kept as it was, so no list is refused for it. A sound, a curve or a scene made inside a card, with no file of its own, now survives turning over and saving.
- A list is read once, when its Juice Player enters the scene or its cards are assigned, and again only after a card says it changed (every setting of a card does, as a Resource's `changed`), so playing a typed list costs what playing the older one does. Two players given one list never change each other's cards: the first edit by name or number gives that player cards of its own.
- The Add card box lists only the cards you wrote under Yours: the sixty that ship are its own kinds, and a card of yours no longer shows the base's two settings as fields of its own.
- **What it costs.** Each kind of card is a script Godot reads the first time a list uses it, about 7 ms for each kind: a list of four or five kinds opens in about 0.06 s the first time, and a 100-card list that uses all sixty kinds in about 0.45 s. A file that holds only the older steps loads in about the time it did, playing a list and every later read cost what they did, the editor starts in the same time, and the New menu lists 63 more names (all beginning with Juice).
- Every field of every card now has a brief description, shown as its tooltip and carried into the written class. Where a card editor's box showed a missing word as empty, it now shows what that word plays as.

### Changed: a Drawing Prefab holds one small resource for each shape

- A drawing prefab's list is now `shapes`, an `Array[DrawingShape]`: one small resource of its own kind for each shape - `DrawingCircle`, `DrawingRing`, `DrawingRect`, `DrawingLine`, `DrawingCone`, `DrawingStamp`, `DrawingArc`, `DrawingPie`, `DrawingRoundedRect` and `DrawingRegularPolygon`, all extending `DrawingShape` (a `position` and a `color`). Each kind holds the settings it has under the names it has them (`radius`, `thickness`, `size`, `end`, `facing`, `fov`, `texture`, `scale`, `spin`, `start_angle`, `end_angle`, `corner_radius`, `sides`, `angle`, and a line's `caps`, `dashed`, `dash_size`, `dash_spacing`, `dash_offset`, `dash_style` and `fixed_thickness`) instead of `p1`, `p2` and `p3` meaning something different for each. In Godot's own Inspector, without the plugin, a shape shows only the boxes it has and a real colour box; code completion offers `ring.radius`; a stamp's texture is a picture slot, so an exported game keeps the picture; a shape can no longer be misspelt in a list or given a colour that turns white.
- A shape tells its drawing when one of its settings changes (Godot does not pass that on by itself), so a script that sets `ring.radius = 60.0` redraws every stamp showing it. Every shape also has `draw(canvas)`, which draws through the one place each shape's geometry is worked out.
- **The editor looks the same.** The cards, the Add box, the stripes, the picture, picking a shape by clicking the picture, the table view, the keyboard and undo are what they were: the cards still show Offset, Radius, FOV and the rest, and changing a shape's kind keeps its position and colour. The 2D stamp, Draw Prefab, the Drawing Canvas preview, the 2D and 3D gizmos, the Inspector picture and the FileSystem thumbnail draw the same pixels for all ten kinds, also scaled and turned, and two hundred shapes draw no slower.
- **Nothing is lost.** The older `steps` list stays as a hidden stored field, so a drawing saved before still loads, draws and shows the same cards, and code that adds a Dictionary to `steps` while a game runs still draws, after the shapes. The first change you make to an older drawing in the Inspector moves every step into a shape in the same undo step (Ctrl+Z gives the older drawing back with its steps); the Project Doctor's old-tables page and **Turn table over** in the FileSystem menu turn drawings over like tables. A drawing with a step that cannot move whole - a shape that is none of the ten, a setting the shape has no field for, a colour Godot cannot read, a texture that does not load, a number in a place the kind does not use - is left exactly as it is, still draws, and is named by the Doctor with the row and the reason.
- Godot lists the shape script among the files a drawing needs whenever it saves one, so a drawing saved by the editor gains one line naming `drawing_shape.gd`.
- The shipped target marker of the Draw Lab showcase uses the new form; the saved marker from before the cards is kept as a test fixture.

### Fixed: a Drawing Prefab got no thumbnail in the FileSystem dock

- The editor asks a thumbnail maker about the built-in class of what it is drawing, and a drawing is a `Resource` with a script on it, so that class is `Resource`, never `DrawingPrefabResource`. The maker only answered to the script's own name, so the dock was never asked and showed the plain file icon, and so did the resource picker on a Draw Prefab row. It is now offered every resource, tells a drawing by the first line of its file without loading anything else, and passes every other resource over to the next maker.

### Fixed: Ctrl+Z in the Check the project window

- A fix the window offers (writing a packed list the safe way, turning a table over) is one step in the editor's own history, but the window is a window of its own, so Ctrl+Z pressed in it never reached the editor and did nothing until the window was closed. The window now hands its undo and redo keys to the editor's history. The keys always worked in the editor itself.

### Fixed: headings and summaries in the grid of opening rows

- A column heading in a grid of opening rows (a storylet's rules, a task's ways) is now the plain words of the field (`value is key`, not `value_is_key` cut to `val`), the column is never narrower than its heading, and the hover gives the full field name and its note. A row's summary that does not fit wraps between words instead of being cut, and carries the whole of it on hover.
- A row that holds lists and has nothing in any of them says what that means when the field's note says so: a guard plan's task with no ways reads "a step your sheet runs".

### Changed: storybooks and guard plans hold their own parts

- A storybook is now a `Book` list of `StoryletEntry` resources. A storylet holds its own **Rules**, **Changes**, **Choices** and **Meta** (a dictionary of words); a choice holds its own rules and changes. A guard plan is a `Network` list of `UHTNTask` resources; a task holds its ways (`UHTNMethod`), a way holds its conditions and points at a `UHTNScorer`, which several ways can share. Rules, changes, conditions and scorer shapes are real enum dropdowns. A step and the root task stay names, picked from a list, because Resources that point at each other print an error when saved. Each part carries its id as its Resource name, so plain Godot shows `gate`, not `StoryletEntry`.
- The table look gained rows that open: under an arrow a row shows the lists it holds, each a grid of its own, nested as deep as the entries go. Any project's own typed list of Resources gets it. A long list is read a page at a time and only an open row builds its parts; one edit is one undo step, and a right click on a row's arrow moves or copies it.
- **Nothing is lost.** The older lists stay as hidden stored fields, so a book or plan saved before still loads, draws the same storylets for the same seed and plans the same for the same world. The first change in the Inspector, the Project Doctor's old-tables page and **Turn table over** in the FileSystem menu move one across in one undo step. A row that cannot sit inside a part (a name that matches nothing, a row adding to a storylet another book defines, a choice repeated on one storylet, a compound task with no ways, a scorer no way uses) stays in its older list, still loads, and the Doctor names it in words. A book read from JSON keeps its form.
- **Load From Resource** and **Load Plan Resource** now warn, with the row and the name, when a row names something that does not exist; a row pointing at a storylet an earlier load defined is not reported. New **Validate Plan Resource** and **Plan Resource Is Valid** give plans the check books already had.
- The shipped village book and the Guard Post plan use the new form; copies of the older form are kept as test fixtures.

### Changed: loot and random tables hold their rows as typed entries

- A loot table's rows are now `LootTableEntry` resources in a `drops` list, and a random table's are `RandomTableEntry` resources in an `outcomes` list, so in Godot's own Inspector each row has named boxes (a slider for the weight, a description on hover) and a sheet reads `drop.item` instead of `row["item"]`. With the plugin on, the grid, the chance of each row, the odds bar, Add row, the pity tag list, CSV in and out and Open as a table look the same: the table look is now asked for on a comment line over Godot's own line (`# @inspector_look table:weight=weight` over `@export var drops: Array[LootTableEntry]`), takes its columns from the entry's exported fields and their `##` notes, and works for any list of a Resource script of your own.
- **Nothing is lost.** The old `entries` list stays, hidden, so every table saved before still loads, rolls the same drops for the same seed, and can be read by a script of your own. The first change you make to an old table in the Inspector moves its rows to the typed list in the same undo step (Ctrl+Z gives the old table back); the Project Doctor lists the old tables and turns them all over in one undo step; right-click a table in the FileSystem dock and choose **Turn table over**. A key an old row did not have moves with the meaning it had (a random row with no weight is turned over with weight 0, as it was never drawn). A table with a row the new entry cannot hold whole is named and left exactly as it is. An untouched file is never rewritten. Turn old tables over before taking the plugin out of a project: without it an old table's rows are kept and rolled but not shown in the Inspector.
- The LootBox's Load From Resource, Advanced Random's Pick From Table and the Loot Table Loader read the typed list first and then `entries`; a plain script of your own with an `entries` list still works. Preview Table Rolls keeps its row text and id, and a successor row with the same words (`PreviewTableRollsRows`) reads a typed list first and then `entries`; the old row is marked as superseded, so a sheet that uses it is offered the new one, and it gives the same report as before for an old table.
- The Doctor names a script that loads a table which has been turned over and then reads `.entries` of it.
- Fixed in the same change: the grid's CSV door, the Pity Tag menu and the odds read a typed list as well as the old one.
- The line a table shows while it still keeps its rows the older way ("Works as it is...") now takes the full width of the Inspector, under the grid, instead of wrapping in the narrow value column.
- A table held inside a scene is named by the Doctor, with the scene; it moves on its first change in the Inspector, so there is nothing to run.
- **Sheet > New Data Table** writes the same form: a small entry script for one row, the table script with a typed `Array[<Row>]` and the table look on a comment line above it, and a `.tres` holding one entry for each row. A table with a Choice, Colour, Translation key or Texture column keeps the older form. Tables made before are not touched.

### Changed: price tables, stat sheets, ability sets, skin catalogs, quests, skill trees and encounters hold their rows as typed entries

- The same form as the loot and random tables. A price table keeps its rows in `items` (`PriceTableItem`), a stat sheet in `starting_stats` (`StatSheetBase`) and `stat_buffs` (`StatSheetBuff`), an ability set in `loadout` (`AbilitySetAbility`), a skin catalog in `rarity_tiers` (`SkinCatalogRarity`) and `skin_list` (`SkinCatalogSkin`), a quest in `goals` (`QuestObjective`), a skill tree in `nodes` (`SkillTreeSkill`) and an encounter in `waves` (`EncounterWave`). In Godot's own Inspector each row has named boxes with a description on hover, and a sheet reads `item.price` instead of `row["price"]`. The grid in the Inspector is the same grid as before.
- **Nothing is lost.** The older lists (`entries`, `bases`, `buffs`, `abilities`, `rarities`, `skins`, `objectives`, `skills`) stay, hidden, so every file saved before still loads and works the same: the Priced Table, StatForge, Simple Abilities, SkinVault, Quests, Upgrades and Encounter Timeline read the typed list first and then the older one, and the same table gives the same state in each before and after. A key an older row did not hold moves with the meaning it had (a missing stock is unlimited, a missing column or row is left to the screen, a missing mode is add), so the turned-over row behaves as the old one did. A new price row starts unlimited, not sold out.
- The first change you make to an old table in the Inspector moves its rows to the typed list in the same undo step; a file with two lists (a stat sheet, a skin catalog) moves both together. The Doctor's old-tables page and the FileSystem dock's **Turn table over** take every kind of table, as one undo step. A file holding a row the move could not keep whole is left exactly as it is and named. The Doctor's skill-tree checks read both lists.

### Fixed: a row that needs a helper script no longer copies a second class with a name the project already uses

- A few built-in rows call a small helper script that the plugin copies into `eventsheet_addons/` when the row is applied. If the project already had a class of its own with that name, Godot would have two and neither would parse. The copy now checks the project's class names first (the same check the Behaviour library uses): on a clash nothing is copied, the project's script is left alone, and one sentence says which name is taken, by which file, and what to do. The row is still applied, because the sheet is yours and Godot names the line if a function is missing in your class.
- The Project Doctor says the same sentence for a project already in that state, and offers no door that would copy a second one. It also compares the other behaviours' global names (for example Quests, Codex, Mods) with the globals the project already registers, as it already did for Settings.

### Fixed: the Drawing Prefab stamp and the Inspector preview were blank in the editor

- Drawing Prefab Resource was not a `@tool` script, so in the editor an instance of it was a placeholder: a Drawing Prefab Stamp (and the preview of a node that exports a prefab) asked it for its compiled steps, the call failed, nothing was drawn and an error was printed on every redraw, with the plugin on or off. The script is now `@tool` (one line, through its builder). Opening and saving a prefab changes no byte, and editing a step in the Inspector redraws a placed stamp. A new test, `tool_pack_calls_test`, fails when a `@tool` pack script calls a method on an instance of a pack script that is not `@tool`; it found no other case among the packs.

### Fixed: a saved list in an exported packed variable could be lost when Godot's editor opened the file

- **What happened.** Godot's editor opens `@export var names: PackedStringArray = []` (any packed list: `PackedStringArray`, `PackedInt32Array`, `PackedFloat32Array`, `PackedColorArray`, `PackedVector2Array` and the rest, with an empty or a filled starting value) as an EMPTY list, and the next save of the scene or resource that holds it writes the file without the rows. In a running game the same file loads fine, so nothing showed. Tested in Godot 4.7 on a resource and on a node in a scene: `= PackedStringArray()` and `= PackedStringArray(["a"])` keep their rows, `= []` and `= ["a"]` lose them, also under `@export_storage`. Every other starting value tried keeps its rows: a float written as `1`, a `StringName` or `NodePath` written as `""`, a `Vector2` written as `Vector2i(...)`, `Array[String]`, `Array[int]`, `Array[Vector2]`, `Array[Color]`, `Array[Resource]` and `Array[PackedStringArray]` holding `[]` or items, an untyped `Array`, `Dictionary` and `Dictionary[String, int]`, and enums written by name or number.
- **What changed.** A sheet now writes `= PackedStringArray()` (or `PackedStringArray(["a"])`, and the same for every packed type) for an exported packed variable; a plain `var` keeps `[]` because it holds nothing saved. The three packs that had the line (Colour Palette, Floating Text Styles, Damage Type Set: 11 fields) are rebuilt with it. A script that already has `= []` is opened and saved untouched byte for byte, as always; its variable row wears the amber state and its strip says "Lists saved in this variable can be lost when the file is opened in the editor." with one click, "Write it the safe way" (one undo step). Editing the variable in the sheet writes the safe form too. The Doctor has a new Packed Lists section that lists every such line in your own scripts and fixes them all as one undo step.
- **What to check.** Rows already lost cannot be brought back by the plugin: in a project that has these lines, look at the scenes and `.tres` files that hold such a list in version control (the rows are in the commits from before the file was last saved by the editor), then run the Doctor's fix. Turn the lines over before the next time the editor saves the files.

### Changed: the Timer behavior counts on a real Timer node

- The Timer behavior no longer counts down by hand in `_process`. It keeps a hidden Timer node as its own child and listens to its `timeout`, so the countdown follows a paused game, the time scale and the scene tree like any Godot Timer, and the behavior has no per-frame script. Class name, `duration`, `repeating`, `remaining`, `running`, `timer_finished`, Start Timer, Stop Timer and On Timer are unchanged, `remaining` and `running` still read and write, and an old scene or sheet works as it did, but for one case: a script of your own that extends `TimerBehavior` and calls `super(delta)` in its own `_process` does not load any more, because the behavior has no `_process` now, and removing that line is the cure (`super()` in `_ready` works). Each of the 50 things a running scene can show (frames to fire, a repeating beat, restart, stop, zero and negative starts, a changed duration, pause, time scale, leaving and re-entering the tree, being freed, a saved game resuming) was recorded before the change and matches after it, with two differences on purpose: Start Timer from inside On Timer on a one-shot now keeps the new run (the handler returning used to cancel it), and writing `running` to true on a parked clock now starts it. Two new Inspector properties are Godot's own Timer options: `ignore_time_scale` and `run_on_physics`, both off. A timer started, started again or loaded from a save while its node is out of the scene tree begins to count when the node is back.

### Added

- **Every script of this repository opens with no row drawn as code.** `tests/code_rows_test.gd` opens the 1,679 scripts of the plugin (its two folders, its tool scripts, every behaviour pack and every showcase) as the editor opens a `.gd`, reads all 385,071 rows the canvas draws, and finds 0 of them drawn as plain code; every file still saves back byte for byte. 7 of the 23,856 functions in those scripts are still drawn as a card that holds their code rather than as events, and the run names each of them (the figures are measured by that test, over the whole population). What now reads as rows: a call on the answer of another call (`EditorInterface.get_editor_toaster().push_toast(...)`) is one Call Method row (the toast reads "Editor: Show message"); a function whose parameters wrap over lines is one function that writes its own wrapped head back; an `if`, `elif`, `for` or `while` written over several lines keeps its lines; a text written over several lines (plain or triple-quoted) stays one value, in a declaration, a call, a `match` arm or a lambda handed to `connect`; a call or a variable that holds a lambda written under its own line is one row, whatever notes it holds; `not (x as T).p.is_empty()` reads as the condition it is; a note between an `if` block and its `elif` or `else` stays where it was; `match` arms may hold blank lines; a signal with its parameters over lines is one row; a note at the end of a property or function head is kept; a list or table written on one line with an escaped quote is a variable row that keeps its text; a class with only `pass` in it, or a class holding another, is a class row; an `@onready` node slot with no value is a variable row. New rows: Keep Only Bits, Turn Bits On, Flip Bits, Shift Bits Left, Shift Bits Right, Keep Remainder, Raise To Power (`&=`, `|=`, `^=`, `<<=`, `>>=`, `%=`, `**=` on any variable or property; `property.usage &= ~PROPERTY_USAGE_EDITOR` reads "Hide in the Inspector", `|= PROPERTY_USAGE_READ_ONLY` "Make read only in the Inspector"), Declare Local Variable (`var x: T` with no first value) and Do Nothing (`pass`). A heading for the Inspector (`@export_group`, `@export_subgroup`, `@export_category`) that no variable takes as its group is a row of its own and opens the same strip a script line does, a mark for Godot's own warnings (`@warning_ignore` and its start and restore pair) on a line of its own is a row, an Inspector button written `@export_tool_button(...) var go: Callable = f` stays a button row, and a comment above the first line no longer makes `@tool`, `class_name` and `extends` show a second time as code. In CI the whole population is read by twelve `code rows` jobs, each taking the same share of the work, so the six suite shards run no more than before; a run with nothing set reads a few scripts from each folder.
- **A function an opened script writes is rows, not a card of code, in all but 7 of 23,856 cases.** Measured over the same 1,679 scripts: 131 top-level functions were held as a block of code in the sheet, 77 of them the host binding a behaviour writes from its host (the canvas draws no row for it, so no card), and 54 drawn as a card of code. Now 7 are, and a function the canvas draws nothing of is no longer counted. What now reads as rows: an engine callback that no trigger could read (a `_notification` that stops early before it tests which notification arrived, a `_process` whose events would not write its bytes back) is the function it is, its body read row by row, anchored where it stands; a `while true:` that waits on a timer is a beat only when nothing is handed to it, and one that takes a parameter is a helper that loops; a return type with a dot in it (`-> BaseMaterial3D.BlendMode`) opens as a function; annotation lines above a function that the sheet cannot save back as written (the older `#` spelling, a line of prose that opens with `@ace_`) ride on the function and come back unchanged. A property set through a cast (`(row as Button).visible = x`) reads "Set visible to x", and a call on the answer of another call (`EditorInterface.get_editor_settings().set_project_metadata(...)`) reads as the thing done to the first call's object, not as the line again. Still drawn as a card of code, each named by the test: the carousel showcase's `_process` (its group markers are comments the function body would not write back), the platformer pathfinding behaviour's `_physics_process` and its builder copy (a three-line note between an `if` block and its `else` after other `if` blocks moves to the top of the file), the plugin compiler's `_emit_tree_variable_declaration` and the storylet builder's `build` (a written-over condition and a blank line with a tab each come back changed), and the two published verbs of `demo_health_addon.gd` (their annotation block reads as a published-verb shell, which keeps the function under it as code). Held to the words-are-not-the-code check over every verb and condition, not only the new ones (`EVENTFORGE_CODE_ROWS_ECHO=1`), 2,722 rows of the older readings say their own code: 1,793 calls used as a test or a step (`_is_shipped(scene_path)`, `Engine.has_singleton(...)`), 475 comparisons written as formulas (`at + 1 < size`), 228 bare yes or no names (`button.pressed`), 142 other expressions and 84 assignments to a member. They read as the line because the vocabulary has no words for a function the script wrote itself; the two classes with derivable words are the cast and the call on an answer above.
- **A local variable row says the value its code holds.** `var from: Vector3 = camera.project_ray_origin(screen_pos)` was drawn `from = 0, 0`; the Local row carried the type's own zero and the work moved to a Set row beside it. The row now shows what the code says, for every type, and a test fails when a drawn variable row states a value its code does not hold.
- **A text written over several lines no longer gains the row's indent.** Rebuilding a script that wrote a label over several lines put the row's tabs inside the text, so the label showed stray spaces; the continuation lines are written as the text holds them. The four showcases that did it (HTN agent, quest FSM, UHTN planning, utility AI) are rebuilt.
- **A selected row now says what the idea is called in programming, and where to read about it.** Select an event with two conditions and the strip under the sheet reads "Event 4 · In GDScript: if statement with 2 conditions joined by and · Search: GDScript if else" with a Godot docs door to the stable page on it; a function, a variable, an enum, a signal, a comment and every other kind of row has its name too, from one table that a test keeps complete (a kind of row with no entry fails the suite). A verb's idea is read from what it compiles to (a for loop, a while loop, an await, an assignment, a call, a callback Godot calls), so a pack's verbs get one with no list to maintain. Nothing is drawn inside a row; a finding, a newer spelling, a variable's own words and the pattern line still come first.
- **Hovering a condition or an action always shows its code.** The hover used to show the GDScript only for a row with no description; it now ends every description with the GDScript the row writes and one line naming the idea with the words to search for. A project setting, `eventsheets/editor/code_on_hover` (on by default), turns it off for the shorter hover.
- **The F1 page of a verb names the idea.** Under the description: what it is called in GDScript, what to type into a search box, and a link to Godot's own page on it.
- **A line of GDScript typed where you add a row is read as the row it means.** Type `velocity.y = -jump_speed` in the picker's search box and the row it reads as leads the list, marked "from your code"; picking it opens the Parameters window with the line's own values in place, and when the row lands the strip under the sheet says the row writes the line you typed, with the idea's name and a docs link. A line no row writes offers "Keep as a GDScript line" in a lane that takes actions. Words and numbers are never taken for code.
- **The In code line of the Parameters window is a box you can type in.** Typing a line fills the boxes above it and filling a box rewrites the line, so changing `-jump_speed` to `-jump_speed * 1.5` in either place shows the other follow, with the idea's name and a docs link under it. A line that is another row names it with Switch to and Keep buttons; a line no row writes offers Keep as GDScript (the block a pasted line becomes). The line stays exactly as typed while you type in it.
- **Right-click an event, Write this event in GDScript..., to practise on your own event.** A window shows the event as the sheet says it and hides the code it writes. Type the lines you think it is and press Check: they are read back by the same reader that opens a `.gd` file and compared by parts (each condition, then each line under it). The answer is Same, or Almost with the parts that differ in plain words - a held key against a pressed key gets its own sentence - and the idea's name with a link to Godot's page for it. Three hints, each asked for (the name, the first line, the whole answer). Nothing on the sheet changes unless you press Use my code anyway, which turns your lines into the event's rows (or one GDScript block where no row fits) as one undo step. Offered on every event, a sub-event included, and the event is drawn in the window by the sheet's own canvas, read only.
- **Eight short tours teach GDScript by building.** The Start page's Learn column lists Learn GDScript by building, and picking a tour opens the tour window beside the sheet: Variables, If and else, Loops, Functions, Signals, Waiting, Choosing by value and Your own class. Each tour has five steps. The first names the folder of the practice game (`res://practice_game/` unless you change it) and writes a script and a scene there only when you press Start, never over a file that is there (a taken name gets the next free one). The three after it each ask you to type one line (the line is shown, never filled in for you) and tick when the compiled practice sheet holds it, however you made it - the picker, the add box, the GDScript panel. The last opens the practice script, read only, in Godot's script editor, and can delete the files the tour wrote if you ask. Every step names the idea in GDScript, the words to search for and a link to Godot's page; Next is never locked and Skip always closes. Two names join the table behind them: class_name and @export.
- **Edit the selected event in the GDScript panel.** With the panel open (View, or the Both switch), the lines the selected event writes become editable and the rest of the file stays read only; a change outside them is put back at once. Ctrl+Enter, or clicking away, reads the lines back with the reader that opens a `.gd` file and replaces the event's rows with what they now say, as one undo step, and the status line says what changed ("Event 4: 1 line changed, 1 added", with its plurals; a status too long for the strip ends in an ellipsis and is whole on hover). A line no row writes stays as a GDScript block inside the event, and a reading that would write something other than what you typed is refused for a block of your lines exactly as typed, so nothing typed is lost or changed. A sub-event is editable the same way: its lines sit deeper in the file, come out at the margin to be read, and go back where they stood.
- **Platformer Pathfinding catches up with the matured platformer navigation graph addon of another event-sheet engine.** Patrols: Start Patrol Between Markers visits the marker nodes of a group (ping pong or loop) with jumps, falls, portals and moving platforms, Patrol Point Index says which one; Set Patrol Setting tunes the wait, the turn-short distance, a random wait variation, a walking speed in percent and Resume After (a patrol a Find Path To cancelled starts again by itself); Set Patrol Option makes a patrol turn round before stepping into a more hazardous spot and when another agent is in the way (both on). Hazards: Add Hazard From Node takes the shape of a node's collision shapes and follows it, Remove Hazard From Node, and Set Tile Hazard marks one cell deadly, danger or clear. Portals: Add Portal From Nodes, Add Elevator Stop From Node, Set Portal Position From Nodes and Remove Portal At Node keep a portal's ends on nodes as they move. The map: Regenerate Region and Regenerate Region By Node rescan one area and rebuild only the links that can reach it (the same graph a full regenerate makes), the new Watch Tile Edits property does that by itself when tiles are painted or erased, and Learn Moving Platform registers a platform after one trip there and back. Plus Run Speed, Jump Speed and Grid Origin expressions, and Log Graph Stats now names the separate regions of a graph. Nothing already shipped is renamed.
- **Platformer Pathfinding fixes from the same comparison.** A hazard narrower than a tile can no longer hide between a link's sample points (each end is judged as its whole tile of ground); a portal puts the agent at the exit position you gave instead of the middle of the nearest tile; a route asked for while Pause At Portal holds the agent frees it instead of leaving it frozen; a route asked for while a gradual portal carries the agent waits for the portal instead of replacing the path under it; and two agents on one Map Tag no longer hand out the same portal or hazard id.
- **A big level's nav graph builds a few milliseconds per frame instead of freezing the game.** Build Nav Graph From Tilemap and Regenerate Nav Graph spend at most Build Budget Ms of each physics frame (a property, default 4, and Set Build Budget) and carry on in the next one; a level small enough to finish inside the budget is still done inside the call. While it runs Is Building Nav Graph is true and Build Progress counts from 0 to 1, a route asked for meanwhile is pending (Is Path Pending) and runs on the first tick after On Nav Graph Built, which fires once at the end, a Regenerate that comes while a build runs starts it over, and agents sharing a Map Tag wait for the one that builds. A 1000 x 200 level with 28,000 standable cells was one 2.4 second frame and is now 4 ms of each frame; the graph it makes is link for link the one a single call makes. Build Budget Ms 0 keeps the old one-call build.
- **Jump links are flown with the movement's real numbers, and a gap that needs a running start gets one.** A jump is a link only if the body, flown with the sibling's acceleration, top speed, gravity, jump speed and the early release of a variable jump, comes down over the landing cell. A jump the early release would cut short is flown holding the button; a gap crossed only with speed built up along the ground behind the takeoff becomes a link that asks for that run (Graph Node Connection Run Up), and the agent backs up along the runway, runs at the takeoff and leaps as it crosses it. Run Up Jumps (a property, and Set Run Up Jumps) turns the running start off, and a jump height or distance set with Set Movement Limit keeps the old box. The graph of an existing scene changes where a jump was wrongly allowed (a three tile climb with a 2.5 tile jump, five across and two up) or wrongly refused (a hop off the end of a platform that clipped the old coarse test's sample points); a jump that scrapes a wall or ceiling costs a little more than a clean one.
- **A hazard from a node can cover everything the node moves through.** Hazards Cover Travel (a property, off by default, and Set Hazards Cover Travel) makes a hazard added from a node, or a circle that follows one, cover every place the node has been, learned as it moves; Set Hazard Travel gives the range by hand so the whole lane is a hazard from the first tick; Hazard Area reads the area a hazard covers.
- **Crushers: a moving obstacle that cannot be ridden is a danger area an agent waits out.** Add Crusher From Node makes everything a node sweeps a danger (routes pay to cross it, or take another way) and an agent whose way leads into that area, soon, stops at a safe spot and waits until the way is clear. The crusher's cycle is read off its last ten seconds of movement and replayed, dwells included. Is Waiting For Crusher and Crusher Count read the state, and Remove Hazard From Node removes one.
- **One-way slope tiles are walked from above, passed from below and dropped through.** A tile whose collision polygons are all one-way and whose top edge slopes reads as jump_thru_slope_left or jump_thru_slope_right (it read as a flat jump_thru before); the cell above is a node linked by walking, the tile takes no headroom, and standing on it there is a fall_through drop. Set Tile State and Tile Has State take the two new words.
- **Old moment files become Juice lists, by themselves.** Open an old moment file (alone, or in a Juice Player's Moment File slot) and its steps already show as juice cards instead of raw dictionaries; the first edit turns the file into a Juice list in place, with the same path and uid so every scene and script pointing at it keeps working, and one Ctrl+Z gives the old file back. A file you only look at is never rewritten. The Project Doctor adds a note, "N old moment files can become Juice lists", with a button that converts all of them in one undo step, and the FileSystem right-click menu has **Make a Juice list** for a selected old file. An old file and its converted file play the same cards. A running game never converts anything; a script that does `load("x.tres") as MomentResource` gets nothing back from a converted file, which the Doctor note says in plain words
- **A Vibrate card pulses with its Timing foldout, and Stop quiets it.** Repeat and Every on a Vibrate card buzz it a number of times, and the card's help now says so instead of pointing at Loop Start. Stop, Restore and leaving the scene cancel the pulses still to come and stop the motors the player started (a phone cannot be told to stop). A card with no Repeat buzzes once, as before.
- **A typed pulse for scripts.** `vibrate_pattern(times, every, weak, strong, seconds, controller)` on the Juice Player buzzes a number of times with the same Repeat and Every a Vibrate card has, timed from the first buzz, and Stop, Restore and leaving the scene end it and quiet the motors the same way. `controller` is `EVERY_CONTROLLER` (the default), a controller number, or the new `LAST_USED_CONTROLLER`; one buzz is exactly `vibrate()`. A second call starts a second pattern beside the first. It is hidden from the picker, since the card covers sheets; the Juice guide's "Juice from code" table lists it.
- **A Juice list file to share between objects.** A new `JuiceList` resource holds a Juice Player's whole list, every kind of card with every setting, and is edited in the Inspector with the same card editor the player has, whether the file is opened on its own or shown in a player's Moment File slot (where the Play buttons play it on the selected player). Drop it on the slot of as many players as you like: edit the file once and every one of them changes, in the editor and in a running game, and two players can play it at the same moment because what a play counts down stays with the player. For one object's own tweaks, use Godot's own Make Unique in the slot's menu. Save as file under a player now writes a Juice list with every card in it (a Sound card, a Hold and a Loop are no longer left behind), and old moment files keep loading and playing in the same slot. Adding the Moment files from the behaviour library brings Juice with them, whose cards they hold, and the Doctor names Juice when a project uses the Moment files without it.
- **A Juice list opened on its own can play, and its node pickers work.** The file looks in the scene you have open for the Juice Players whose Moment File slot holds it. With one, Play, Stop, Skip, the preview rows and Pick work on it with no setup; with several, a small **Play on** choice above the buttons names each player by its path (the first in the Scene dock is chosen until you pick another, the choice lasts until the editor closes and is never saved in the file or the scene); with none, one plain line says to drop the file on a Juice Player's Moment File slot. Switching scene tab looks again. Pick stores the path from the player you play on, as the slot does, and because the list is shared, any other player of the open scene holding the same file that would not find the picked node by that path is named in a quiet note under the field (a note only, nothing is rewritten). Play in the editor still puts the scene back exactly as it was.
- **Choose which controller a Vibrate card rumbles.** The card has a Controller choice: every controller (what older cards do), the one used last, or controller 1 to 4. Scripts get `vibrate_controller(number, weak, strong, seconds)`, `vibrate_last_used(weak, strong, seconds)` and `last_controller()` beside the unchanged `vibrate()`. The card says plainly that a phone has one motor and uses the stronger strength, and that an iPhone may ignore the strength.
- **The Doctor checks the Android Vibrate permission.** When the project vibrates and an Android export preset does not have the Vibrate permission ticked, the Doctor warns in plain words and says where to tick it. It only reads `export_presets.cfg`.
- **A typed function behind every juice card.** On a typed variable (`@onready var juice: JuiceBehavior = $Juice`) Godot's editor now completes every juice effect with named, typed arguments, and a misspelt one is a parse error. The Juice Player gained about fifty (`pop`, `fade_node`, `shake_position`, `restart_particles`, `push_away_from`, `flare_light`, `tween_property` and so on), the Juice nodes gained `shake_timed` (a shake with a shape, also on the 3D node), and Screen FX gained `hold_post_effect`. A card and a line of code reach the same function, so they cannot disagree, and a card list saved in a scene plays as before. Every new function is hidden from the picker. Cards that only move the head of a list (Pause, Hold, Loop Start, Loop Back) have none on purpose; a Juice guide section, "Juice from code", maps each card to its function.
- **A Grayscale card and Screen FX rows.** Puts the colour out of the whole screen or out of a circle that grows from this object or from a place on the screen (or the other way round, a circle of colour in a grey world), with edge softness, and can stay grey until told for a death or a flashback. Rows: Grayscale, Grayscale From Point, Clear Grayscale. It is the shipped Desaturate effect, so the reduced-effects dial and the no-flashing choice hold it, and it works over a 2D and a 3D view.
- **A Position Shake card and rows.** Shakes only a node's position (never the camera, rotation or scale) and puts it back exactly, with fade ticks, a curve, X, Y and Z weights and a jump rate; two at once add and a node that moves meanwhile keeps its own motion. Rows: Shake Position and Stop Position Shake on the Juice and Juice 3D nodes. For a 3D game, put a Juice 3D node beside the Juice Player and the Shake card shakes the 3D camera; a Shake card with ticks or a curve now keeps its shape over a 3D view too.
- **Typed variables for the nodes a sheet calls.** A sheet that calls a behaviour on a child node now compiles `$HudKit.set_text(...)` as `hud_kit.set_text(...)`, with `@onready var hud_kit: HudKitBehavior = $HudKit` written once under the class head, so Godot's editor completes what the node can do and a misspelt method is a parse error rather than a surprise at run time. A script made before this opens and saves byte for byte in its own form; the first edit moves it to the new one (Undo puts the old one back). A handler Godot runs before `@onready` (`_init`, `_enter_tree`), a `static` function, a class inside the file and a node whose class the sheet does not know keep the path. The Doctor says in plain words when the scene's node is not the kind the script declares. The showcases use the new form.
- **Named words for the choices a verb takes.** Each verb whose parameter is a dropdown of words (`ease`, `side`, `space`, `mode`, `direction` and the rest) now has those words as documented constants in its pack (`EASE_EASE_IN`, `DIRECTION_LEFT`), and the verb's description names them. The verbs still take the same text, so saved scenes and shipped rows are untouched.
- **A typed answer from the compile calls.** `EventSheets.compile_result()` and `EventSheets.echo_result()` answer with an `EventSheetCompileResult` (`success`, `output`, `errors`, `warnings`, `source_map`, `refused_path`) beside the Dictionary the existing calls return, which is unchanged.
- **Class names for the Post Kit effects.** The six effect scripts and the base class they share now publish `PostKitVignette`, `PostKitDesaturate`, `PostKitPixelate`, `PostKitTint`, `PostKitFade`, `PostKitOutline` and `PostKitEffect`, so a script can name one.

### Fixed

- **Two docs named menu items that are not there.** The GDScript guide sent readers to "Right-click a row > Explain This Row" (the item is "What does this do?", or F1), and the README to "View > Generated GDScript" (the menu says "GDScript Panel (toggle)").
- **A repeating card's second pass no longer comes early on the first play.** A card with Repeat 3 and Every 0.5 could start its second pass about 0.37 seconds after the first, once, the first time the scene played it, and 0.5 seconds apart from then on. The game's own timer is credited the whole length of the frame it was made in, so a slow frame (the one that loaded the scene) was counted as time already waited. Waits of a Juice Player and a moment now count from the instant they are asked for, and every pass of a repeating card is measured from the first pass, so pass k starts k times Every after it, to within one frame, with no drift at a low or uneven frame rate. A card with no Repeat plays as before.
- **An old moment file's help matches the cards it shows.** The line above its steps still listed verb words (shake, hitstop and the rest) to type into a dictionary; it now says what you see, one card per thing that happens, and that the first edit turns the file into a Juice list with the same path. The class and the file format are unchanged.

## Releases

- **v0.21.0** (2026-11-20) - Small to Large
  This release makes the plugin hold up on a big project and finishes the move to Godot's own words and tools. A sheet opens, saves, renames and checks without holding the editor, a Juice Player can hold hundreds of cards, a script you wrote is never overwritten, and dozens of windows and panels that repeated what Godot already does are gone. It is a large release (about 900 commits since v0.20.0), and a few things in it change what you must do when you upgrade, listed in their own section below.

  **What you can do now**

  - Make a game feel good from one list. The old Feedback Player is now the **Juice Player**: a node that holds a list of juice cards (shake, hitstop, slow motion, zoom, sound, light, particles, spawn a scene, animation, spring, count-to, fill a bar, fade, push, punch, call a method and more). Add a card from a box grouped by family, copy, cut, paste, duplicate and delete cards with Godot's own keys, play one card or play from a card down in the editor without running the game, loop the whole list, stop everything, and switch all juice off at once. A Juice 3D node plays its cards over a 3D view, and you can write a card of your own as a script that extends `JuiceCard`.
  - Draw with the **Drawing Prefab**: arcs, pies, rounded rectangles and regular polygons join the shape list, each shape's line draws its own picture and says its size, and the list can open as a table or as cards. A shape you click in the picture selects its card.
  - Add your own numbers to Godot's **Monitors tab** with four new rows (Show In Monitors, Remove From Monitors, Is In Monitors, Custom Monitor Value), and read a new guide, "Is my game slow", that walks from "is there a problem" to the fix.
  - **Find a row by what you would call it.** Typing slow, lag, stutter, fps or profiler in the picker finds the measuring rows first. Rows now carry search words of their own, the best match is ranked first, and the top row is already selected when the list opens, so a search word and Enter adds it. (A real editor was driven for this: typing "floor" and pressing Enter added Is On Floor, and typing "print" and Enter opened the Print parameters.)
  - **Build at run time with rows**: Add New Node, Add Behaviour, Remove Behaviour, Add Sprite, shapes, Add Timer, Add To Group and Keep As Prefab each write the plain Godot lines you would type.
  - **Press Preview** on eighteen behaviours (Sine, Orbit, Wave, Flash, Spring, Juice and others) to watch them in the editor while you tune their values. Your scene is never changed by a preview.
  - **Make an Inspector look as an event sheet**: a sheet that extends `EventSheetInspectorLook` reads its three Inspector callbacks as triggers.
  - **Edit a theme file in the Theme Editor** and save it; every colour has a dark swatch and a light one, and a sheet wears the side that matches Godot's editor. Right-click a theme in the FileSystem to edit it, and name a project theme in Project Settings.
  - **Rebind the controls and save options and a quick save**, with two new showcases (Input Rebind rebuilt, Options and Quick Save), a Save Studio guide rewritten to its five tabs, and a Game Settings pack whose capture now works with Space, Enter and a pad's A, cancels on Escape, and takes its file from `settings_file`.
  - **Pooling made clear**: a new Object Pooling showcase counts sparks made against sparks reused (ten seconds in the running scene: 1,198 sparks from 146 nodes with the pool, 1,200 sparks from 1,200 nodes without it) and a guide to pooling. **Retire now works when the Object Pool is a child node of a scene**, not only as an autoload: the pool stamps itself on the nodes it holds or hands out, and a chip says "pooled as" for a pool under another name or held in a typed variable.
  - **Stacks, queues and lists of instances** (Pop back into, Pop front into, Push back once, Set to the instances in a group), **Godot's own drawing calls** as actions under On Draw, and **the everyday object rows** (Set Opacity as a percent, Set Scale, Set Size, Once Ever and others).
  - **Tidy This Script** (Sheet menu) writes an older script the way the editor writes it today, after showing every line as `before => after`, as one undo step. It only runs when you choose it.
  - **The picker, the Doctor, the tutorials, the Manual and the Start window read in your language.** The nine tutorials' titles, leads and every step's text (50 steps) and hint lines, the Doctor's sentences, the Manual's contents dividers and fixed words, the Start window's shelf headings and the Manual's tutorial search all work in the nine editor languages. A behaviour pack's own translation file now only adds messages: it can no longer override a word of the editor's (a pack's "Manual" row used to).

  **Safer with your own files**

  - **Save never writes over a script you wrote.** A sheet saved as a resource writes its script beside it; the plugin now overwrites that script only when it can prove it wrote it for this same sheet. Anything else is left byte for byte and one sentence says what to do.
  - **Renaming a file in Godot's FileSystem keeps your work.** The open tab follows a rename, a move or a folder move with its unsaved edits and undo history; a sheet deleted behind unsaved edits keeps them (a copy goes into the backups); the sheet's compiled script goes with it, and what the editor remembered about the file follows too.
  - **Find and replace in the project** lists every place it will change, with a tick on each. Sheets start ticked, scripts you wrote start unticked, behaviour packs are never changed, a replace can be put back whole, and a sheet open in a tab changes through that tab's own Ctrl+Z.
  - **Ctrl+Z works where it did not**: attaching, moving a node's behaviour, Input Map changes, Include sheet and the Doctor's "Move it under". Actions that cannot be undone now say so, and Export Addon, Restore, Save Moment, the grid and chunk files ask before they overwrite.
  - **Quitting, Save All and Run** no longer lose a sheet's unsaved edits; a text saved as csv, ini or xml keeps its line breaks; and a Save Studio that finds a `SaveSystem` global you already had asks first.
  - **A script you open that holds rows with no newer spelling** now answers: its head says "N rows ask you", and clicking that line opens the Migrate window straight away, even while the script is still the read-only preview it opens as. The window lists every such row (it used to hide the last one), the head and the window count the same rows, and nothing is rewritten for you.

  **Fast, and calm, on large projects**

  All figures are in the CHANGELOG unless marked.

  - **Check the project** no longer freezes the editor. On a project of two thousand scripts it took five minutes with the editor frozen and printed two thousand warnings into Output; now it works a few milliseconds at a time, shows its progress, has a Cancel that works and does not print its findings into Output. On a scratch project of ten thousand files the first audit took 278 s with 588 frames over 100 ms (worst 10.3 s); after the last pass the whole audit takes 57 to 67 s (three runs) against 83 to 97 s before that pass, with 5 or 6 frames over 100 ms and a worst frame of 0.33 to 0.37 s. The findings are the same, in the same order, at ten thousand files. The window is up in about 40 ms at every size. It also gains a search box and its sentences read as sentences. (The earlier draft of these notes and the CHANGELOG said 75 s against 133 s; that was the pass before the last one, and the CHANGELOG now carries the later figures.) In a real editor on a small project the Doctor ran to the end in about two seconds, dark and light.
  - **The first scene save with a sheet open** used to take about 7 to 20 seconds in this project; it now takes 130 to 160 ms. At 200 files it fell from 7 to 8 s to 165 to 300 ms, and at 10,000 files from 37 s to 163 to 293 ms (scripts touched: none). The editor also stops pausing for about a tenth of a second half a second after every save.
  - **Renaming or moving a sheet** no longer reads the project on the editor's thread: at 10,000 files the plugin's own share of a rename is about 0.15 s (it was four stretches of about 0.6 s), and 50 files moved at once read the project once instead of fifty times.
  - **The first sheet of a session** no longer waits for the project's scenes to be read: at 10,000 files the worst frame of the first open went from 397 to 499 ms to 210 to 300 ms, and its three later long frames are gone. A sheet whose rows depend on a scene (a trigger on a node wired in the scene) opened on a 10,000-file project did not change the height of any row from the first frame it existed (readiness pass, all six rows watched every frame for 40 s).
  - **A Juice Player with 200 cards** selects in about a tenth of the time (400 to 430 ms down to 90 to 100) and an edit (add, take out a Pause, drag, open or shut a card) takes 16 to 41 ms where it took 370 to 420.
  - **A large Drawing Prefab** answers at once: deleting, duplicating or inserting a card in a 500-shape list took about 680 ms (it redrew every card) and now touches only that card; a held Alt+Down at 200 shapes took about 916 ms a frame and now 13 ms; the picture at the top is drawn in bands and only where each shape lies, pixel for pixel the same picture.
  - **The editor's first open compiles fewer scripts**: about 14,500 lines (315 to 284 files) in the scene reader no longer compile on the first sheet, and 512 more lines of the picker's model load only when asked.

  **What changed that you must know when you upgrade**

  - **Nine plugin classes are renamed**, with no alias kept: `SheetCompiler` is `EventSheetCompiler`, `GDScriptImporter` is `EventSheetGDScriptImporter`, `VariableParser`, `TriggerResolver`, `VariableDialog`, `FunctionParser`, `ParamDefaultResolver`, `ActionCodegen` and `ConditionCodegen` gain the same prefix. A script of yours that names an old one stops parsing until you change the name; the Project Doctor has a Renamed Classes section that lists each line with its replacement.
  - **The plugin no longer adds an autoload when you enable it.** An `EventForgeBridge` line left by an older version is removed the first time the plugin starts and the Output says so (an autoload you made under that name is left alone). A script of yours that named the singleton should call `EventForgeBridgeRuntime`.
  - **Some older rows now say "N rows ask you".** If your scripts or sheets use one of the older rows the picker no longer offers - Move Toward Position, Wrap Around Scene Horizontally or Vertically, Bound To Scene, Wrap Inside The Screen, Wait For The Next Key Or Button, or the two on-screen tests - the head of that sheet reads "N rows ask you" and the Doctor's Migration section lists the sheet. Nothing about the file changes: it opens and saves byte for byte, and the code compiles exactly as before. The notice only says there is a newer row to choose by hand (the "world" twins act on the place in the level rather than inside the parent, so they are not a drop-in swap, which is why nothing is rewritten for you). Look at each listed row, pick the newer one if it suits you, or leave it. If you run the sheet check (`tools/verify_sheets.gd`) in CI over your own scripts, it exits 1 on such a row until you pick a replacement or leave that file out of the paths you check.
  - **The sheet now reads in Godot's own words by default**: On ready, On process, Queue free, Instantiate, scene, group. The other editors' words are one opt-in away in Settings > Words > Familiar words, and typing them in the picker still finds the row. No saved sheet, row id or compiled line changes.
  - **The Feedback Player is now the Juice Player** and its rows say "juice". Nothing you saved changes: every row keeps its id and writes the same code, and scenes and moment files load as before.
  - **Panels and windows removed because Godot already has them**: the Properties bar, the Project bar, the Object properties window, the Properties and actions window, the Objects list's "Also in the scene", the Inspector's variables table, the History panel, the plugin's own Keyboard Shortcuts window (your changed keys are carried into Editor Settings > Shortcuts once), the Language picker (the plugin follows Godot's editor language, with `eventsheets/interface/language_override` to differ), the Commands tab of Ctrl+P (they are on Godot's Command Palette), the Debugger window's Inspect, Profile and Breakpoints tabs and the Live Values window (use Godot's Debugger), the Manual's pages for Godot classes (F1 opens Godot's own Help), the Preview scene and Preview project buttons, Tools > Register Autoload, Sheet > New Class, and the Translation Studio's "turn on in the game" step.
  - **Object marks are gone**: dropping an object on the canvas now asks Godot's groups and exported variables. Old projects that still hold the three metadata keys load as before and ignore them.
  - **Your own scripts have no lock on their functions**: they edit like any event from the first click. A function in one of the plugin's own pack folders asks once before its first edit.
  - **A key typed into View > Ask moves out of project.godot** into Editor Settings the first time the plugin starts, and the Output says so once. New quality presets are written under `res://eventsheet_settings/quality/`; presets already in `res://settings/quality/` are still read.
  - **A handler you place on a node path is named for the path alone** (`_on_services_settings_setting_changed`); a handler saved earlier keeps its number and a file written either way opens and saves back byte for byte.
  - **Themes keep their values but not their bytes.** A theme you saved loads and saves as before and every value is the same, but a save writes the file shorter and in a different order: keys that are equal to their default and the keys the Project bar used are dropped, and Godot gives every sub-resource a fresh id each time it saves. Do not rely on a theme file being byte-identical after you open it in the Theme Editor and press Save. Six bundled demo themes lose the colours nothing drew (pattern chip and drawer-note colours); a theme file that still names them keeps them.
  - **Fixed on purpose**: the coloured bar down the left edge of rows, cells and panels is gone everywhere (the same states are told by a wash and a coloured number), and the compiled code of a sheet whose Save choices are all Manually now carries one `@warning_ignore` line; a file written before still opens and saves back exactly as it was.
  - **Retired rows**: Is On-Screen and Is Outside Layout still compile where used, are hidden from the picker and point at Is On Screen. Wait For The Next Key Or Button is deprecated for Wait For The Next Press.

- **v0.20.0** (2026-11-07) - Feel Native
  This release makes the editor sit inside Godot like one of its own docks, and makes it sturdier after a heavy overhaul of how it looks and behaves. Nearly every window, row and menu was reworked to say plainly what it does, to work in Godot's light and dark themes, and to stay quick on big sheets. If your daily driver is Construct 3 or Godot, the picker, the sheet and the fields now answer to names you already know. [Full notes](https://github.com/SalmanShhh/Godot-EventSheet-Visual-Scripting/blob/main/docs/changelog/v0.20.0.md)

  **A look that belongs in Godot**

  - A new default look, Editor Native, that reads like Godot's own docks: variables listed the way the Inspector lists a property, blue condition lanes and green action lanes, and each event drawn as one panel with its nesting as lines in the margin.
  - Words, names and values sit in aligned columns, the parameter band hangs under a function's line, and sub-events pack tight under their parent.
  - It follows Godot's Light and Default editor themes from the moment the editor starts, keeps its toolbar words readable on any theme base, and switching the editor theme while a sheet is open re-colours the sheet with no restart.
  - A sheet opens on one thin head bar, the side panel rests as a rail, and every line leads with its icon instead of a word in front of it.

  **Familiar names, familiar flow**

  - Type a name from another engine or from Construct 3 and the picker finds the verb that already ships; expression fields read `Mathf.Lerp` and `Random.Range`.
  - The Welcome window asks how you usually make games and offers a first game you already know as a showcase with a ten-step tour.
  - Picking is offered in Godot's shape: write a condition on another object's sheet and the sheet offers the For each that goes with it.
  - Click a script in the FileSystem and its sheet opens, and the Manual opens on the page it names from nearly any row, window or menu.

  **Variables, functions and your own objects**

  - A variable's Inspector options each open as the variable they belong to, export groups read as boxes, and the variable window is four cards where every look is a described choice.
  - One Save choice per variable (Never, Auto, Load only, Save only, Manual), and values players already saved keep loading through a rename or an update.
  - Functions are drawn as events on every sheet and edited in Godot's own Inspector, with every choice described and a name that would break the script refused before it is written.
  - Shape a field in the Inspector Designer: groups as tabs, two fields side by side, a dropdown filled by a function, picking a table row by name, and search, sort and pages for big tables.
  - New behaviour and New global are forms you can reopen, Add behaviour is a shelf of tiles with your own first, New Data Table is filled in like a spreadsheet, and a script class is made like inserting an object.
  - An object's states work project-wide, with one state row that carries a default and a description for each state.
  - A project holds only the behaviours it asked for: the packs ship in a library folder Godot never imports, and adding one copies a folder.

  **Your own code opens as rows**

  - Functions written inside a call, classes inside a script, values over several lines and statements continued with `\` open as rows and save back byte-exact.
  - The plugin's own scripts open as rows too, with no block of code on screen.
  - Hand-written `.gd` scripts open as tidy, readable rows, and every way a `.gd` save used to drop something (disabled events, groups, regions, class descriptions) is closed.
  - Position rows say which space they mean: Set X / Y / Z read relative to the parent, and world twins sit beside them for setting, reading, spawning, wrapping, bounding and gliding.
  - New rows: Tell Children, First Parent Of Type, Next / Previous Sibling, Reset Variable(s), Pick First / Last Where, Has Been True For, and pause requests that keep the game paused until everyone who asked lets go.
  - New packs: Flock and Flock 3D (birds, fish and swarms that steer by their neighbours), and a Platformer Pathfinding that learns every way a character gets around.

  **Catching mistakes as you type**

  - Type checking in every field: Godot's own analyzer answers in a plain sentence plus its own words, underlines the exact span, and blocks OK on an error.
  - Autocomplete follows the code the way Godot's script editor does: dot completion through chains, argument hints, names inside quotes, and descriptions from the class reference.
  - Colour values show a square of the colour and read the way you typed them: click the square for Godot's own ColorPicker with no window in between, right-click it to Copy As hex, RGB, HSV or code, and pick how every colour reads with Read Colours As (your code never changes).
  - Nine mistakes Godot only reports when the game runs are caught on the row with a fix beside each, and a broken script marks its row with Godot's own words on save.
  - A run-time error in a `.gd` sheet or a hand-written script links to its row, in a game started from the editor, with nothing added to the game.

  **Studios and windows**

  - The Save studio gains file, slots, look-inside and player-settings tabs, and the Translation Studio reads as four steps, stays fast at a million lines, and never rewrites a catalog you wrote by hand.
  - Every dialog says what it will do before you press OK, opens at the size of what it holds, and reads in a light theme.
  - Renaming a variable shows everything it touches first, and project-wide find, replace and rename now see `.gd` sheets.
  - The MCP server edits `.gd` sheets, works through the open editor, and edits single rows.

  **Faster, and cleaner when it leaves**

  - The editor starts in about 11 seconds instead of 30, and the picker lists every pack verb (it showed 142 of 4,477).
  - Dropping a drag on an 803-row sheet takes about 0.75 s (it was 2.8 s), and a fold click on a large sheet is under 50 ms (it was about 0.5 s), and hover and drag repaint only the row they touch.
  - Disabling the plugin frees its whole workspace instead of leaving it in memory.

- **v0.18.0** (2026-09-06) - Refactor Anything, Render Anything & Feel Everything
  The refactor contract (moved verbs keep a forwarding address, Migrate proves every rewrite), states and scenes as rows, the render vocabulary and shape nodes, the Feedback Player, the gameplay systems, the resting toolbar and the Manual. [Full notes](https://github.com/SalmanShhh/Godot-EventSheet-Visual-Scripting/blob/main/docs/changelog/v0.18.0.md)
- **v0.17.0** (2026-08-17) - Adopt Anything, Read Anything & Ask Why
  Real `.gd` files open as rows byte-exact, your own classes become vocabulary, the pattern and developer-experience waves, and every guide readable inside the editor. [Full notes](https://github.com/SalmanShhh/Godot-EventSheet-Visual-Scripting/blob/main/docs/changelog/v0.17.0.md)
- **v0.16.0** (2026-07-28)
  Nine editor languages, the Custom Resource wizard, `publish_pack`, renamed verbs that keep working, parameters shaped by addon authors, and a full docs freshness sweep. [Full notes](https://github.com/SalmanShhh/Godot-EventSheet-Visual-Scripting/blob/main/docs/changelog/v0.16.0.md)
- **v0.15.0** (2026-07-13) - Save Anything, Control Anything & BBcode it
  The save-state seam on 18 packs, six save formats, the Save Studio and the ACE Studio, BBCode comments, and the player-or-AI input seam. [Full notes](https://github.com/SalmanShhh/Godot-EventSheet-Visual-Scripting/blob/main/docs/changelog/v0.15.0.md)
- **v0.14.0** (2026-07-12) - The Pathfinding & Game-Feel Update
  Platformer Pathfinding and Nav Agent 3D, the universal AI drive seam, FPS movement tech, Juice cameras, the Input Map picker and a much faster boot. [Full notes](https://github.com/SalmanShhh/Godot-EventSheet-Visual-Scripting/blob/main/docs/changelog/v0.14.0.md)
- **v0.13.0** (2026-07-08) - The Genre Toolkits Update
  The incremental / idle game suite, ECS-lite Systems, Loot Table and SkinVault, an object pool, Advanced Random behind one seed, and auto-registering pack builders. [Full notes](https://github.com/SalmanShhh/Godot-EventSheet-Visual-Scripting/blob/main/docs/changelog/v0.13.0.md)
- **v0.12.0** (2026-07-06) - The Inspector Designer Update
  The Inspector Designer with its drawers and custom resources, HUD Kit, Scene Flow and Dialogue Kit, sheets created from the FileSystem, and a lazily built editor. [Full notes](https://github.com/SalmanShhh/Godot-EventSheet-Visual-Scripting/blob/main/docs/changelog/v0.12.0.md)
- **v0.11.0** (2026-07-04) - The Structure & Vocabulary Update
  Regions, the Look Gallery, localisation vocabulary, Extract to Function, featured verbs, Teach a Verb and the public `EventSheets` API. [Full notes](https://github.com/SalmanShhh/Godot-EventSheet-Visual-Scripting/blob/main/docs/changelog/v0.11.0.md)
- **v0.10.0** (2026-07-04) - The In-Sheet Authoring Update
  In-sheet authoring: the ACE Studio, per-function shell-lift, Ghost Row, error-to-row, the complete Custom Block API, and a much faster editor open. [Full notes](https://github.com/SalmanShhh/Godot-EventSheet-Visual-Scripting/blob/main/docs/changelog/v0.10.0.md)
- **v0.9.5** (2026-06-29) - Code-Free Authoring & First-Class Variables
  Code-free authoring and first-class variables: `.gd` as the default sheet format, `@export` variables with Inspector drawers, drop a scene node onto a parameter, New Behaviour Addon. [Full notes](https://github.com/SalmanShhh/Godot-EventSheet-Visual-Scripting/blob/main/docs/changelog/v0.9.5.md)
- **v0.9.0** (2026-06-22) - Performance & Game Feel
  Frame-spreading performance, Juice game feel, and first-class UI, raycast, particle, tilemap and shader vocabulary, with a plain-language picker. [Full notes](https://github.com/SalmanShhh/Godot-EventSheet-Visual-Scripting/blob/main/docs/changelog/v0.9.0.md)
- **v0.8.0** (2026-06-20) - "The Team & Scale Update"
  Team and scale: a merge driver, Find References, an includes manager, HTN Agent, the Theme Editor's Quick Style, Godot 4.7 and byte-stable regeneration. [Full notes](https://github.com/SalmanShhh/Godot-EventSheet-Visual-Scripting/blob/main/docs/changelog/v0.8.0.md)
- **v0.7.0** (2026-06-12) - “The Native Workflow Update”
  Godot-native workflow: entry points, debug, docs and shortcuts like Godot, a first-run hook, and wider GDScript coverage for branching lifts. [Full notes](https://github.com/SalmanShhh/Godot-EventSheet-Visual-Scripting/blob/main/docs/changelog/v0.7.0.md)
- **v0.6.2** (2026-06-12)
  Project usability: compile-on-save, reviewable sheet diffs, the Project Doctor, the project vocabulary doc, sheet backups and one pack-builder file per pack. [Full notes](https://github.com/SalmanShhh/Godot-EventSheet-Visual-Scripting/blob/main/docs/changelog/v0.6.2.md)
- **v0.6.1** (2026-06-12)
  Hygiene after 0.6.0: a repo review sweep and the dock split into four extracted subsystems. [Full notes](https://github.com/SalmanShhh/Godot-EventSheet-Visual-Scripting/blob/main/docs/changelog/v0.6.1.md)
- **v0.6.0** (2026-06-12)
  Editable Live Values (the debugger, both directions), Save System v2, runtime groups, project-wide find, nested live values, a fuzzy picker and keyboard flow. [Full notes](https://github.com/SalmanShhh/Godot-EventSheet-Visual-Scripting/blob/main/docs/changelog/v0.6.0.md)
- **v0.5.0** (2026-06-12)
  Keyboard, Mouse, Gamepad and Touch vocabulary, the Audio module, a searchable scene-node picker, per-ACE comments and starter templates. [Full notes](https://github.com/SalmanShhh/Godot-EventSheet-Visual-Scripting/blob/main/docs/changelog/v0.5.0.md)
- **v0.4.0** (2026-06-10)
  Starter 3D vocabulary, find that reaches folded groups, five silent-bug fixes and CONTRIBUTING.md. [Full notes](https://github.com/SalmanShhh/Godot-EventSheet-Visual-Scripting/blob/main/docs/changelog/v0.4.0.md)
- **v0.3.0** (2026-06-10)
  Multi-view: split view, linked panes and detached windows, plus experimental tool sheets that build editor tooling from events. [Full notes](https://github.com/SalmanShhh/Godot-EventSheet-Visual-Scripting/blob/main/docs/changelog/v0.3.0.md)
- **v0.2.0** (2026-06-10)
  Native-node ACE providers, fourteen behavior packs, combo and color parameters, iconic theme presets and Export Addon Pack. [Full notes](https://github.com/SalmanShhh/Godot-EventSheet-Visual-Scripting/blob/main/docs/changelog/v0.2.0.md)
- **v0.1.0** (2026-05-15)
  The first public cut: the editor, the compiler and lossless pairing. [Full notes](https://github.com/SalmanShhh/Godot-EventSheet-Visual-Scripting/blob/main/docs/changelog/v0.1.0.md)
