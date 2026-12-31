# Language, Objects

**Contents**

- Object Naming
- Nested Container Shorthand
- Documenting an Object
- Where an Object Came From
- Keywords
- Literals
- Value Conversion

## Object Naming

Object names are single words (no spaces) and conform to the following:

- Spaces in names are not allowed.
- A name is unique within its container.
    - Declaring a name again, in the same file or another one, names the same object: its children are added to the first one's, and its value is ignored (with a warning when it's different). `create` with a name that's already there leaves the object as it is, and `move` won't move an object into a container that already has its name.
- Names can be capitalized or lower case.
    - But names with different cases are not different names: `a` and `A` are the same object.
- Names can contain numbers and special characters, apart from `.`, which separates the names in a path.
    - A few characters mean something at the start or end of a path, so a name that starts or ends with one can't be reached that way: `^`, `@` or `$` first (here, context and the gloo system objects; see Language, Syntax), or `*` last (an alias itself). `t.^x` finds a child named `^x`, but `^x` on its own is a here reference.

```gloo
#
# Example of object naming.
#
# NOTE that the second 'a' and the 'A' lines name the same object as
# the first: 'naming.a' is 'First A', and loading warns that the other
# two values are ignored.
#
naming [container] :
  on_load [script] :
    show naming.msg!$%
    show naming.a
    show naming.1
  msg!$% [string] : Naming stuff
  a [string] : First A
  a [string] : Second A
  A [string] : Capital A
  1 [string] : One
```

See also: Pathname.

## Nested Container Shorthand

A declaration whose name is a dotted path creates a container for each
prefix segment, then declares the real object under the last one. These
two files are equivalent:

```gloo
page [container] :
  core [container] :
    users [container] :
      list [container] :
        title [string] : Users
```

```gloo
page.core.users.list [container] :
  title [string] : Users
```

- Each prefix segment (`page`, `core`, `users`) becomes a container,
  unless a sibling object of that name already exists — in which case
  that object is used as-is.
- The shorthand works at any indent level; the prefix is resolved
  relative to the current parent.
- Several shorthand lines can share a prefix — `page.core.users [...]`
  and `page.core.settings [...]` both reuse the same `page` and
  `page.core` containers.
- Indented lines below a shorthand declaration are children of the last
  segment (`list` above), not of any prefix container.

## Documenting an Object

A contiguous run of whole-line comments immediately above a declaration,
at the same indent and with no blank line in between, is that object's
**doc** — read it back at run time with `tell {obj} to doc` or
`check {obj} for doc` (the cleaned text lands in `it`, like any other
value-returning message):

```gloo
#
# The user's display name. Empty until they set it in preferences.
#
name [string] :
```

```gloo
> check name for doc
> show it

The user's display name. Empty until they set it in preferences.

```

Each line's own leading whitespace and `#` marker (plus one space after
it, if there is one) are stripped, and the result is dedented to its
shallowest line — but otherwise the full block is kept exactly as
written, blank `#` lines above and below the text included. An object
with no leading comment — including anything created at run time rather
than loaded from a file — has a blank doc (`''`).

A comment separated from the declaration by a blank line, or at a
different indent, is not associated with it — it's kept as its own
floating comment in the file instead. When a name is declared in more
than one loaded file, the first non-empty doc wins (same rule as the
first value).

A doc belongs to its object: when the object is moved, extracted, or
deleted, its doc comment goes with it (see Verbs, Load & Save).

`list` can show every documented object in a listed tree: turn on the
`list_docs` setting (off by default) — see `list` and `settings` in the
in-app help.

## Where an Object Came From

Every object can say which file it was loaded from: `check {obj} for
source_file` puts the file's full path in `it`, and `check {obj} for
source_dir` puts that file's folder (with no trailing slash). This lets a
script reach files stored next to it without a hard-coded path. For
example, a script can read a data file that sits beside its own file:

```gloo
report [can] :
  where [string] :
  data [file] :
  rows [string] :

  on_load [script] :
    check ^ for source_dir
    put it into ^.where
    put ^.where '/data/rows.txt' into ^.data
    tell ^.data to read ^.rows
```

(A `load` doesn't need this: a relative name already looks next to the
loading file first. See Application, Script Mode and App Mode.)

The answer comes from the nearest object, going up from the one asked,
that a loaded file declares. So a nested object answers with its file,
even when its root container (like `tests` above) is declared in many
files. An object created at run time inside a loaded one answers with
that one's file. When several files declare the same object (a namespace
container), the first file loaded answers.

An object that didn't come from a file (created at run time, or
unloaded) answers blank (`''`); that isn't an error. On a `[file]`
object, `source_file` is the `.gloo` file that declared it, not the path
it holds.

## Keywords

Gloo doesn't reserve words the way many languages do. A verb keyword like `put` or an object type name like `string` can also be used as an object name — there's no parser conflict, because verbs are only looked up as the first word of a statement, and object type names are only looked up where a type is expected (inside the `[ ]` on a declaration). Everywhere else, the word is just a pathname segment (see Object Naming, above).

Four words are the exception at the root: `it`, `error`, `root` and `gloo` (and its shortcut `$`) always mean the built-in, so a root object with one of those names can be declared but not reached by that name. As a child they're fine: `app.error` is an ordinary object.

That said, gloo's own vocabulary — words that already mean something built-in — comes from two sources:

- Verb keywords, and their shortcuts — `put`, `show`, `run`, `tell`, and the rest.
- Object type names, and their shortcuts — `string`, `container`, `integer`, and the rest.

The Keywords page lists every core verb and object type with its shortcut. Both lists change as core libraries and extensions load and unload — `load lib {name}` and `load ext {name}` can add new verbs and object types at runtime, and `unload lib {name}` and `unload ext {name}` take them away again (see Plugins, Loading and Unloading), so the full set isn't fixed. Use the in-app help (see Application, Help) for the live list of whatever's currently loaded: enter `help` (or `?`), then `verbs` or `objects`.

See also: Keywords, Verbs, Objects.

## Literals

Literals are values inline in a script command. (A value in a declaration isn't a literal: see Quotes in a Declared Value.)

The following rules apply to literal values:

- Strings
    - Can be delimited by single or double quotes. (`"` or `'`)
    - A quote of the other kind inside needs no escaping —
      `'{"x":1}'` is the string `{"x":1}`, which is the usual way to
      write a JSON literal.
    - A quote of the same kind inside is escaped with a backslash —
      `"say \"hi\""` is the string `say "hi"`.
- Numbers
    - Integer and decimal numbers need no delimiters.
    - An integer is digits with an optional sign: `42`, `-7`, `+5`. Leading zeros are fine — `007` is `7`, never octal.
    - A decimal has a fraction or an exponent: `3.12`, `2.50`, `.5`, `-.5`, `1.0e3`, `2e-5`, `0.0000001`.
    - To refer to a decimal with no fractional value, include `.0` to indicate a decimal value.
    - Not numbers: `5.` (it reads as the start of a path, like `'list.'`), `1,000`, `1_000`, `0x1A`. A bare word that isn't a number is an object's name.
    - A typed value follows the same rule: `put '2.50' into d` or `d [decimal] : 2.50` is `2.5`; text that isn't written as a number is a best guess, with a warning (see Value Conversion).
- Booleans
    - Can be `TRUE` or `FALSE`
    - Note that the text is case insensitive.

```gloo
#
# Examples of literal values.
#

  literal [can] :

    s [string] :
    i [integer] :
    d [decimal] :
    b [boolean] :

    #
    # Use Literals to assign values
    #
    on_load [script] :

      # String literals
      put 'Hello world.' into ^.s
      show ^.s
      put "You're Awesome!" into ^.s
      show ^.s
      put '{"lang":"gloo"}' into ^.s
      show ^.s

      # Number literals
      put 1 into ^.i
      show ^.i
      put 3.12 into ^.d
      show ^.d

      # Boolean literals
      # Boolean literals are case insensitive
      put TRUE into ^.b
      show ^.b
      put false into ^.b
      show ^.b
```

See also: Put, Show, String, Boolean, Integer, Decimal, Value Conversion.

### Quotes in a Declared Value

Quotes don't do the same thing in a file's declarations as they do in a command.

- **In a command**, in a script or at the prompt, quotes mark text: `show 'title'` shows the word, and `show title` shows the object.
- **In a declaration**, there's nothing to mark. Everything after the `:` is the value, just as it's written, so text needs no quotes, and any it has, single or double, are part of the value:

```gloo
app [can] :
  title [string] : My Notes
  attrs [string] : 'width="70" height="70"'
  on_load [script] :
    show app.title        # My Notes
    show app.attrs        # 'width="70" height="70"', with the single quotes
```

- A quote with no partner is kept too, as in `size [string] : 6" pipe`.
- Spaces are kept as well, apart from the one after the `:`. Watch for any left at the end of the line, as they don't show.
- **`create` is in between.** It's a command, but what comes after its `:` is text as well, not an expression. Spaces at either end are dropped, and a value that's one quoted string loses its quotes: `create x as string : 'My Notes'` makes `My Notes`. A quote with no partner is kept, and so is a stray parenthesis. (A `# comment` after an unpartnered quote counts as part of the value.)
- **So is an item in an array:** a line's value has no spaces at its ends, and a quoted line's is the text inside the quotes (see Objects, Array).

## Value Conversion

When putting an object or literal value into another object, gloo will attempt to convert the value to the target type. (How text and numbers mix inside an expression, such as `5 + '5'` or `'5' < 10`, is up to the operator; see Operators.)

Here are some of the value conversions that gloo will attempt:

- string to integer
    - text that isn't a whole number is a best guess, with a warning: the number it starts with, or 0
    - `put '1 one' into x` => 1, with the warning `'1 one' is not an integer; using 1.`
    - `put 'abc' into x` => 0, with the warning `'abc' is not an integer; using 0.`
    - blank text is 0, without a warning
- integer to string
    - simple to-string conversion
- string to decimal
    - text that isn't a number is a best guess, with a warning: the number it starts with, or 0.0
    - `put '3.25 and more…' into x` => 3.25, with the warning `'3.25 and more…' is not a decimal number; using 3.25.`
    - blank text is 0.0, without a warning
- decimal to string
    - simple to-string conversion
- decimal to integer
    - drops everything after the decimal point (no warning: this is the conversion, not a guess)
    - `put 1.23 into x` => 1
- integer to decimal
    - decimal with integer value
    - `put 1 into d` => 1.0
- string to boolean
    - if the string is (trimmed, case-insensitive) 'true' or 't' then the boolean is true; 'false' or 'f' is false; anything else is false
    - `put 'true' into bool` => true
- boolean to string
    - simple to-string conversion: 'true' or 'false'
- integer to boolean
    - 0 => false, otherwise true
    - `put 1 into bool` => true
- boolean to integer
    - true => 1, false => 0
- string to date
    - uses Chronic lib to convert text to date
    - `put '7/11' into dt` => 2024.07.11
- date to string
    - convert date to string in default format
- string to time
    - uses Chronic lib to convert text to time
    - `put 'now' into time` => 01:24:55 pm
- time to string
    - convert time to string in default format
- string to datetime
    - uses Chronic lib to convert text to datetime
    - `put 'now' into dt` => 2024.07.11 01:21:39 pm
- datetime to string
    - convert datetime to string in default format

```gloo
#
# Examples of value conversions.
#

  convert [can] :

    i [integer] : 1
    d [decimal] : 7.75
    s [string] : "hello"
    b [boolean] : true
    date [date] : "2024-07-11"
    time [time] : "13:45:00"
    dt [datetime] : "2024-07-11 13:45:00"

    #
    # Do some value conversions.
    #
    on_load [script] :

      # String to integer
      put '3 third time' into ^.i
      show ^.i

      # String to decimal
      put '3.12 more' into ^.d
      show ^.d

      # String to date
      put 'now' into ^.dt
      show ^.dt
```

See also: Literals.
