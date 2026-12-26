# Language, Scripting

**Contents**

- Gloo Script Files
- Multi-Line Values: BEGIN and END
- Comments
- Gloo Constants
- Line Continuation

## Gloo Script Files

Gloo scripts are stored in regular text files with the `.gloo` extension. A file is UTF-8, whatever the locale gloo runs in (cron and launchd, for example, give a process a plain ASCII locale). A line with bytes that aren't UTF-8 still loads, with a warning: those bytes read as `�` (U+FFFD), and the file keeps them, so saving it doesn't change them.

Indentation is what puts an object under another: one level deeper is a tab or two spaces. They can be mixed, from line to line or on one line (a tab and two spaces is two levels).

An object is declared as `name [type] : value`. Spaces just inside the brackets don't matter: `[ int ]` and `[int ]` are `[int]`.

Conventions:

- Script files are small and composable.
- Each file contains a single root level object.
    - There is no system requirement that a file contains only a single object. There can be more than one.
    - The single-root-object convention means that object hierarchy can better align with files in folders.
- The root level object has the same name as the file.

```gloo
#
# Example of gloo script file.
#
hello [can] :
  on_load [script] : show 'hello world'
```

### One-Line Scripts

A script with a single command can be written on one line, after the `:`, like the `on_load` above. Its lines go on the lines below when there are more than one:

```gloo
total [can] :
  x [int] : 150
  big [bool] :
  over_100 [script] : eval ^.x > 100
  on_load [script] :
    run ^.over_100
    put it into ^.big
    show ^.big
```

This shows `true`. Running a script doesn't set `it` itself, but its commands do, so a script whose last command works out a value leaves that value in `it` — the one-line `over_100` is a question you can run. This is how an `until` loop's `done` script gives its answer (see Iterators, Until).

`return` makes the answer explicit: it puts a value in `it` and ends the script, so the lines after it don't run.

```gloo
order [can] :
  total [int] : 0
  problem [script] :
    if ^.total = 0 then return 'The order is empty.'
    if ^.total > 500 then return 'The order is too big.'
    return ''
  on_load [script] :
    run ^.problem
    show it
```

This shows `The order is empty.` `return` ends only the script it's in: a script that ran it carries on. In a function it gives the function's result (see Function Calls), and in a loop's `do` it ends the loop (see Iterators). With no value, it's the same as `break`.

## Multi-Line Values: BEGIN and END

A value that takes more than one line, such as a block of text, a template or a JSON document, is written as a `BEGIN` … `END` block. End the declaration with `BEGIN` where the value would go, put the value on the lines below, and end it with a line that is just `END`:

```gloo
letter [can] :
  body [text] : BEGIN
Dear reader,
  this line starts with two spaces.
END
  on_load [script] : show ^.body
```

The lines between are the value exactly as they are written:

- Leading spaces are part of the value. A block's lines aren't indented to match the declaration, since any indent would end up in the value; that's why most blocks sit at the left edge.
- Blank lines and lines starting with `#` are part of the value, not comments, and a `\` at the end of a line is just a character (see Line Continuation).
- The value ends with a line break, after its last line.

The block ends at the first line that is just `END`, with any indent: `END` at the left edge and `  END` both end it. A line with anything else on it, such as `END of letter`, is part of the value. So a value can't hold a line that is only `END`. A `BEGIN` with no `END` runs to the end of the file, with a warning.

A block is for a value, such as text, SQL or a template, not for a script. A script needs no block: its commands go on the indented lines below its declaration.

## Comments

A line whose first non-blank character is `#` is a comment. Whole-line comments
can appear anywhere — between objects, inside a container, or inside a script
body — and are ignored when the file runs.

```gloo
#
# A whole-line comment.
#
demo [can] :
  # a comment inside the container
  msg [string] : hello
  on_load [script] :
    # a comment inside the script body
    show demo.msg
```

A statement line may also end with an inline `# ...` comment. It is stripped
before the statement runs, so it has no effect on execution:

```gloo
on_load [script] :
  show 3 + 4        # prints 7
  check demo.msg for blank?
  show it           # prints false
```

Two things are *not* treated as inline comments, and are left alone:

- a `#` inside a quoted string — `show 'a # b'`
- a `#` with no space before it — a URL fragment such as
  `http://example.com/page#section`

An inline comment on an object declaration is also left alone — everything after
the `:` is the object's value, so `note [string] : see item # 5` stores the
string `see item # 5`.

---

## Gloo Constants

There is no gloo language construct for constants. They are simply objects. But by convention, constants are named in all caps. They might be in a container or at the root object level.

```gloo
#
# Example of a constant in gloo.
#
constants [can] :

  MSG [string] : Hello World!

  on_load [script] :
    show ^.MSG
```

## Line Continuation

In gloo scripting, a line continuation is done by ending a line with a backslash (`\`). Logical lines can be split across multiple physical lines of text in scripts. A line break is otherwise an indication of a new statement. Inside a `BEGIN` … `END` block a backslash is just a character: the block's lines are its value, exactly as written.

```gloo
#
# Example of a continuation character in gloo scripts.
#

continuation [can] :

  one [string] : Hello
  two [string] : World!

  on_load [script] :
    show continuation.one and \
      ' ' and continuation.two
```
