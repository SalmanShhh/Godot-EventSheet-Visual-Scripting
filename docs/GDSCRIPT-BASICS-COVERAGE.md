# GDScript basics, as event sheet rows

![An inner class read as a data-class block, with the Add Field dialog - Name, Type, Default - open over it](images/data-class-add-field.png)

Everything on Godot's official GDScript basics page can be written - and read back - in the
event sheet's condition/action lanes. This table is the receipt: each language feature, how it
reads in a sheet, and how you author it. It states shipped facts only, and the test suite pins
every row (`tests/gdscript_basics_coverage_test.gd`), so this coverage cannot silently regress.

One deliberate scope note lives at the bottom - everything else on the page round-trips
byte-exactly: open the generated `.gd`, save it untouched, and you get the identical file.

| GDScript feature | In the sheet | How you author it |
| --- | --- | --- |
| Variables (typed and inferred) | Variable rows with plain-language types | Add > Global/Local Variable (typed containers explained in the Type dropdown) |
| Constants | A constant row / local constant action | The variable dialog's Constant toggle; Set Local Constant |
| Enums | Enum blocks with per-value fields | Add > Declare > Enum… (the "+" adds each value as a field) |
| Functions, parameters, returns | Expandable ƒ Define blocks | Add > Function… (the ACE Studio); parameters from the Define row's cells |
| Static functions and variables | static-marked rows | The Static toggle in the function/variable dialogs |
| `if` / `elif` / `else` | Condition lane + System Else / Else If chips | Right-click an event > Add 'Else' / Add 'Else If' |
| `match` | A Match row in the action lane: a subject expression plus one branch per case | Right-click an event > More > Add Match To Actions… (Expert mode; Simple Mode hides it) |
| `for` / `while` loops | For Each / Repeat / While rows | Right-click > More > Add Pick Filter (For Each)… (not shown in Simple Mode) |
| `break` / `continue` | Break Loop / Continue Loop actions | The Loops category in the picker |
| Loop counters | The Loop index field + Loop Index expressions | Name it on any loop; read with Loop Index / Loop Index Of |
| Arrays and Dictionaries | 50 Variables: Array / Dictionary actions, conditions and expressions | The picker's Variables sections |
| Higher-order list functions (`filter` / `map` / `reduce` / `any` / `all`) | Filter / Map / Reduce expressions + Any Match / All Match conditions | Variables: Array; you write just the test or transform, over an element you name |
| Typed containers (`Array[int]`, ...) | Offered with plain-language hints, and readable at runtime | The variable dialog's Type dropdown; Is Typed / Element Type / Element Class / Assign |
| Multi-line collection literals (`var waves := { ... }`) | A **Declare** row - one editable row per entry, no bracket lines - in a function body or at file scope, `const` included | Opens that way from an existing `.gd`; right-click for Add / Edit / Remove Entry |
| Signals (declare / emit / connect / await) | Signal rows + On Signal / Emit / Connect | Add > Signal Event…; the Signals category |
| `await` / coroutines | Wait and await-marked actions | The Wait ACEs; the action's await toggle |
| Lambdas and Callables | Lambda / Callable expressions | Helpers: Lambda Value, Callable From Method, Bind |
| Properties (`set` / `get`) | A setter/getter property block | The variable dialog's Setter/Getter fields |
| `@export` (all families) | The Inspector-look picker + decor | The Variable window (Show in the Inspector, then Look, Range and Group behind Advanced) |
| `@onready` | The On ready tick | The Variable window (Advanced, the Keyword row) on a variable placed among the events; node-drag creates them |
| Doc comments (`##`) | Doc fields on classes, variables, functions | The Description fields (BBCode toolbar included for functions) |
| Ternary (`x if c else y`) | Value If (one of two values) | The Helpers category |
| String formatting | Text From Pattern ({name} slots) / Format String | The Text category (featured) |
| `null` checks | Is Null / Is Valid conditions | The picker's null-check conditions |
| Operators (incl. `**`, `%`, bit ops) | Typed directly - plain GDScript operators | Any ƒx field; inside a call, a plain-word signature hint explains the parameters |
| `@tool` / editor scripts | Tool-mode sheets + On Editor Run | Sheet > New Editor Tool… |
| Preloads and constants-from-files | Preload Resource blocks | Add > Declare > Resource… |
| Multi-line enums (explicit values) | The same enum block, shape remembered | The enum dialog's "one value per line" toggle |
| Inner classes (data shape) | The data-class block (defaults edit inline; right-click adds/removes fields) | Opens from lifted scripts; right-click the block > Add Field… / Remove Field |

## Scope notes (deliberate, not gaps)

- **Full inner classes with methods** read as a data-class block at the view level (fields
  editable); their method bodies stay verbatim code. Deliberate: a class-in-a-class is expert
  territory, and the covenant (never corrupt, always round-trip) holds either way.
