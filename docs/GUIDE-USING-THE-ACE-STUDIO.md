# Using the ACE Studio to Author a Function

In an event sheet, a **function** is a reusable block of rows you define once and call anywhere. The ACE Studio is the in-editor dialog that lets you author one of these without ever meeting the words `func` or `return type`, while still producing plain, readable GDScript underneath. Its title is **"Create Function"** (and "Edit Function" when you reopen it on an existing function). It is one plain form that turns the low-level idea of "add a function" into a Kind choice and a list of parameters, with an honest **Code** line that shows the exact GDScript signature your function generates.

The word **ACE** is the plugin's name for the three things a sheet's picker can offer you: an **Action** (does something), a **Condition** (a yes/no test), and an **Expression** (returns a value). The ACE Studio lets you write your function as any one of these, and optionally **publish** it so that every other sheet in your project can pick it. Everything you build here compiles to a plain GDScript function - the ACE Studio is a friendly front end, not a runtime layer that sits under your game.

![The Create Function window, a plain form with the rows Name, Kind, Parameters, Description, Share and Code, and the Advanced switch at the foot.](images/ace-studio.png)

## Table of Contents

1. [Opening the ACE Studio](#1-opening-the-ace-studio)
2. [Choosing Action, Condition or Expression](#2-choosing-action-condition-or-expression)
3. [The Code Line](#3-the-code-line)
4. [Adding and Editing Parameters](#4-adding-and-editing-parameters)
5. [Publishing to the Picker](#5-publishing-to-the-picker)
6. [After You Create the Function](#6-after-you-create-the-function)
7. [Publishing From a Script You Already Have](#7-publishing-from-a-script-you-already-have)
8. [Use Cases](#8-use-cases)
9. [Tips and Common Mistakes](#9-tips-and-common-mistakes)

---

## 1. Opening the ACE Studio

There are several ways to open the ACE Studio to author a brand-new function:

- The **Add** menu in the event sheet dock has a **"Function..."** entry.
- There is an **add-function button** in the sheet itself.
- It is reachable from Godot's **Command Palette** (Ctrl+Shift+P), where every EventSheets command is listed.
- **Right-click empty canvas ▸ New Function** offers a submenu: **Function** (a plain, unpublished helper), or **Action** / **Condition** / **Expression** - the last three open the window with that Kind already picked and **Other sheets can use it** already ticked, so "I want a new Action" is one gesture.

They all open the same **"Create Function"** window, ready for a new function.

To **edit an existing function**, double-click its **Define block** on the sheet canvas. The window reopens pre-filled in edit mode: its title becomes **"Edit Function"** and the confirm button becomes **"Save"** instead of "Create". Editing lets you rename it, change its kind and its parameters, or change whether it publishes - all without touching code. Its picker details (display name, description, category) are edited on the row itself, one cell at a time (see section 5).

---

## 2. Choosing Action, Condition or Expression

The first two rows describe the function itself.

- **Name** - the function's name, for example `Take Damage`. You can type it in plain words with spaces and capitals; the ACE Studio turns it into a valid identifier automatically, so `Take Damage` becomes `take_damage`.
- **Kind** - what the function is to the sheets that use it. Each choice says what it is on hover:
  - **Action** - does something. Examples: Take Damage, Heal, Knock Back. An Action returns nothing.
  - **Condition** - asks a yes or no question. Examples: Is Dead, Is Full Health.
  - **Expression** - answers with a value. Examples: Health %, Remaining Shields.

The kind you pick sets the return type behind the scenes: nothing for an Action, yes/no for a Condition, and the value type you choose for an Expression.

When - and only when - you pick **Expression**, a **Returns** row appears. It decides what type your Expression returns: **float** (a number), **int** (a whole number), **String** (text), **bool** (true or false), **Vector2** (a point), **Vector3** (a 3D point) or **Variant** (anything). For an Action or a Condition the row stays hidden, because their return types are already decided for you.

The rest of the form:

- **Parameters** - the inputs the function takes (section 4).
- **Description** (optional) - Godot's own documentation for the function, written above it as `##` lines. It shows up in the editor's built-in help and when hovering the row. BBCode like `[b]bold[/b]` is allowed, and Shift+Enter starts a new line. When the function already has rows, a **Use this draft** button offers a sentence made from them.
- **Share** - the tick **Other sheets can use it** (section 5).
- **Code** - the line your answers write (section 3).
- **Inspector button** (optional, behind the **Advanced** switch at the foot) - type a label here and the function also becomes a one-click button on the node's Inspector panel, handy for editor chores. Leave it empty (the usual case) and no button appears.

---

## 3. The Code Line

![The Create Function window filled in for Take Damage: the name, Kind set to Action, a description, Other sheets can use it ticked, and the Code line reading func take_damage() -> void.](images/ace-studio-example.png)

The **Code** row shows the exact generated signature and follows every keystroke. A function with no parameters reads `func take_damage() -> void`; give it an `amount` parameter and the same line reads `func take_damage(amount: float) -> void`.

The Code line is built from the compiler's own formatters - the same code that emits your final GDScript. That means it can never disagree with the code that actually ships. It is the honest bridge for anyone who wants to see the real function that will be generated, and it is the fastest way to hand a function to a programmer teammate: they can read exactly what the call will look like in code.

---

## 4. Adding and Editing Parameters

Parameters are the values a function takes in - the `amount` in Take Damage, or the direction and force in Knock Back. There are two places to add them, and both open the same small window.

**In the Create Function window**, press **Add Parameter** under the Parameters list. Double-click a parameter in the list to change it, and press Delete to take the selected one out.

**On the function's own row**, once its Define block is on the canvas. The block shows one cell per parameter, in the same grammar a condition cell uses - `amount : number`, `force : number`:

- **Click a parameter cell** to open **Edit parameter amount**. It is the same idea as clicking a condition: click the thing you want to change and you land in its editor. (An **"Edit the whole function…"** button inside it opens the big window.)
- **Click the "+ Add parameter" cell** on the row to add another.

The parameter window asks for a **Name**, a **Type** (Variant, which takes anything, then every type the Add Variable window lists and this sheet's enums, with the same search), an optional **Default** and a **Description**, and shows the function's line of **Code**.

An optional default lets a caller skip the parameter. One rule carries over from GDScript: **parameters with a default must come after those without.** The parameter window refuses a change that would break that order and says so under the field.

---

## 5. Publishing to the Picker

By default a function is a private helper for the sheet you are on. To make it reusable across your whole project, tick **"Other sheets can use it"** on the **Share** row. That is the whole control - a plain checkbox. (A new function on a sheet that has a class name starts with it ticked.)

The three details that decide how a published function READS in the picker are edited **on its own row**, not in this window:

- **Display name** - the friendly name shown in the picker. Double-click the name on the function's row to change it; clear it to fall back to the function name.
- **Description** - what it does, shown beside it in the picker. Double-click the caption above the row (an unpublished-yet function shows a faint **"+ describe this function"** prompt).
- **Picker category** - the section it is filed under, for example `Combat`. Double-click the muted category chip on the right of the row (an unset one shows **"+ category"**).

Each maps to a `# @ace_name` / `# @ace_description` / `# @ace_category` line in the generated GDScript, so a programmer can read or set them there too.

Once published, the function appears in **every** sheet's picker as the kind you chose - an Action, a Condition, or an Expression. Publishing is how a function graduates from a one-sheet helper into shared project vocabulary that your whole team can reach for.

Only publish the functions you actually mean to reuse. One that is only useful inside a single sheet is better left unpublished, so the picker stays clean and full of genuinely reusable choices.

To see how it will look there, open the side panel's **Picker preview** tab (it shows while the Add
window is open). It covers the WHOLE sheet - every published action, condition and expression, every
trigger, and every exported
knob rendered as the picker will show it, live from the unsaved sheet. Rename one, move its
category, or toggle featured, and its picker face updates there immediately. A sheet that
publishes nothing yet shows one sentence in the tab saying how to publish a function.

<img src="images/picker-preview-panel.png" alt="The side panel's Picker preview tab, open beside the Add window on the Health pack: each published entry with a small coloured tile for its kind (A, ? or f), the parameter list in parentheses, and the featured star on Take Damage and Heal." width="300">

---

## 6. After You Create the Function

When you press **"Create"** (or **"Save"** in edit mode), a few things happen:

- The new function appears among the sheet's functions as a **Define block**. You author its **body** as ordinary event rows underneath the block - the same conditions and actions you use anywhere else - and add more parameters from the row's cells (section 4). If the function should only act in certain situations, put a condition on its first body row - an **Expression Is True** condition reading `host.enabled`, say - and the whole body runs only when that holds. That is an ordinary event row, visible and editable on the canvas, not a hidden dialog setting.
- You call it from anywhere with the **Call Function** action.
- If you published it, it shows up in **every sheet's picker** as an Action, Condition, or Expression.
- Everything compiles to a **plain GDScript function**. The ACE Studio is a friendly front end, not a hidden runtime; the Code line is the bridge for a programmer who wants to see the real signature.

Before the dialog will confirm, it checks that the **name is a valid identifier** and does **not collide** with an existing function or variable on the sheet. When something is wrong, one line under the name says so and the main button stays off until it is fixed. (The trailing-default rule for parameters is checked in the parameter window.)

This no-code path complements the other ways to add vocabulary. The **"Make a behaviour without code"** guide covers building a whole reusable behaviour out of rows, and the **"Custom ACEs"** guide covers the code-first annotation and registrar route for a pack author. For naming and picker craft, see the **"Designing user-friendly ACEs"** guide.

---

## 7. Publishing From a Script You Already Have


The ACE Studio authors a function out of event rows. When the logic already exists as GDScript - a score keeper, a wave manager, an inventory you wrote long before you met this plugin - the same result is one click away: right-click the script in the FileSystem and choose **Use in event sheets**, or open **Sheet ▸ Custom Actions...**, which opens the **Scripts in Event Sheets** window.

The window is one list: each script, and under it every row the script gives sheets as a plain sentence with a tick. A member the script already leaves out is listed too, unticked. **Nothing is written until you press Save**, and **Cancel** drops every change. Save writes `# @ace_hidden` above the members you unticked, after a backup (**Tools ▸ Sheet Backups** restores it), and the status line names the lines. Only `##` comments above a declaration are added or removed by ticks and sentences - no signature and no body is ever touched, so the kinds, which are inferred from each function's signature, are corrected with an `@ace_condition` comment instead of by editing someone's function. A script with unsaved changes in Godot's script editor, a read-only one and one that changed on disk meanwhile are left alone and named under the list.

- **The pencil on a row** (or Enter or F2) opens **How should this read?**: type the sentence with `{slot}` gaps, see what it reads as, press **Done**. Save writes it above the function as `# @ace_display_template`, and every row that uses the function follows. The same box opens from **Change how this reads...** on a placed row, and from F2 on a function's head in a sheet (where it also holds the description and **Other sheets can use this**), and there it writes at once.
- **Go to the Line**, in a row's right-click menu, opens Godot's script editor on the function.
- **Keep Old Name...**, in the same menu, is the fix for a member you renamed. Renaming a function changes its identity in the picker, so sheets that already use it break - and silently, because the old call is baked into each row and still compiles clean, failing only when the game runs. Name what the function used to be called, and Save adds a deprecated stand-in of the old name that forwards to the new one: rows that already hold it keep working, while the old name stays out of the picker. Nothing existing is edited.

---

## 8. Use Cases

1. **A Take Damage action shared across enemies.** Author `Take Damage` as an Action, add an `amount` parameter, publish it under Combat, and every enemy sheet can pick it. One definition, consistent damage handling everywhere.

2. **An Is Dead condition read from many sheets.** Author `Is Dead` as a Condition that checks whether health has reached zero. Publish it, and any sheet - the enemy, the HUD, the score system - can test `Is Dead` without duplicating the check.

3. **A Health % expression for a HUD bar.** Pick the **Expression** kind and set **Returns** to **float**. The expression returns current health divided by max health, times one hundred. A HUD sheet reads `Health %` straight into a progress bar's value.

4. **A guarded function that only runs while a behaviour is enabled.** Put an **Expression Is True** condition reading `host.enabled` on the first row of the function's body. The rest of the body runs only when the host is switched on, so a disabled behaviour quietly does nothing instead of misfiring.

5. **A Knock Back action with a direction and force.** Author `Knock Back` as an Action, then add two parameters: `direction` of type Vector2 and `force` of type float. Publish it under Combat so every physics-driven enemy can be knocked back the same way.

6. **A project-wide Give Currency action.** Author `Give Currency` as an Action with an `amount` parameter and publish it under an Economy category. Shops, quest rewards, and pickups all call the same action, so the rule for granting currency lives in exactly one place.

7. **A getter that returns a spawn point.** Pick **Expression** and set **Returns** to **Vector2**. The expression computes and returns a spawn position. A spawner sheet reads it as an Expression wherever it needs a fresh spawn location.

8. **Editing an existing function by double-clicking its Define block.** You shipped `Take Damage` last week and now want it to also play a hurt sound. Double-click its Define block, the window reopens as "Edit Function", adjust its kind, its parameters or its sharing, press "Save", then extend the body rows - and tweak any parameter straight from its cell on the row.

9. **A Condition that keeps a designer out of GDScript.** A designer needs an `Is Full Health` test but does not write code. They pick the **Condition** kind, describe it, and the ACE Studio produces a real boolean function without them ever typing `func` or `return`.

10. **Checking the Code line to hand a function to a programmer.** Before asking a programmer teammate to wire something up, read the Code line, for example `func take_damage(amount: float) -> void`. Because it comes from the compiler's own formatters, it is exactly the function that will be generated, so the programmer knows the precise call to make.

11. **A Remaining Shields expression for enemy AI.** Pick **Expression** and set **Returns** to **int**. The expression returns how many shield charges are left. An AI sheet reads `Remaining Shields` as an Expression to decide whether to press an attack.

12. **A private helper you deliberately do not publish.** You need a small `Recompute Layout` function used only inside one menu sheet. Leave **Other sheets can use it** unticked so it stays a local helper and never clutters other sheets' pickers.

---

## 9. Tips and Common Mistakes

- **Parameters can be added now or later.** Press **Add Parameter** in the window, or use the function's row once it exists - click a `name : type` cell to edit one, or the "+ Add parameter" cell to add another.
- **Defaulted parameters must be trailing.** If a parameter has a default value, every parameter after it must have one too. The parameter window refuses a change that would break that order and tells you what to fix.
- **Names auto-convert to identifiers, and they can collide.** `Take Damage` becomes `take_damage` for you, but if a function or variable named `take_damage` already exists on the sheet, the window says so under the name and keeps its button off. Pick distinct names.
- **The Returns row only shows for an Expression.** If you do not see it, you have picked an Action or a Condition, whose return types are already decided.
- **Publish only the functions meant to be reused.** Every published function appears in every sheet's picker. Leave one-off helpers unpublished so the picker stays full of genuinely shared vocabulary.
- **Gating lives in the body, not in the dialog.** A function that should only act sometimes gets a condition row at the top of its body. That is an ordinary event row - visible, editable, and undoable - not a setting buried in a dialog.
- **The Code line always matches the real output.** It is generated from the same formatters the compiler uses, so trust it. If the signature looks wrong, the fix is to change the function's kind, name, or parameters - not to work around it in code later.
- **Write a real Description.** The description is what other people read in the picker. A one-line "what it does" saves everyone from guessing, especially for published functions.
- **A function here is just a GDScript function.** Nothing here is magic. If you ever want to read or extend the generated code directly, it is plain, typed GDScript with the exact signature the Code line showed you.
