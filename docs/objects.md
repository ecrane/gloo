# Objects

Everything in gloo is an object. Strings, numbers, containers, scripts, functions, dates — even the folder-like structures that hold your code — are all objects, and they're all accessed and manipulated the same way: by sending them messages.

Gloo ships with a large set of built-in object types, and core libraries and extensions can add more. This page doesn't try to cover them all — it walks through a few common ones to get a feel for how objects work. The Keywords page lists every core object type, with its shortcut. For every message each one supports, use the in-app help: enter `help` (or `?`), then `objects` to list them all, or `object {name}` for detail on one (see Application, Help).

An object's **type declares which messages it can receive** — `up` and `trim` for a `string`, `inc` for an `integer`, `run` for a `script`. An object doesn't have to have a type: with none it is `untyped` (short `any`), declared with a bare colon (`slot :`), with `[any]`, or by `create` with no `as`. An untyped object still takes the messages every object understands (`blank?`, `contains?`, `responds_to?`, `doc`, `source_dir`, `source_file`, `reload`, `unload`) — just not the type-specific ones. Of those, `blank?` asks about the object's simple value only, and `contains?` asks whether it has children: a container with children but no value of its own is blank, and contains. A value is blank when it's empty or only spaces, or a `[bool]` holding `false`: false is the only "blank" a boolean has, so `blank?` can't tell a flag set to false from one never set. Numbers are never blank, `0` and `0.0` included.

To delete one object, send it `unload`: `tell list.old to unload` takes it, and everything under it, out of the heap, and saving the file afterwards leaves it out. An object at the top level of a file is only unloaded: it stays in its file. (The `unload` verb is different: it unloads whole files, libraries or extensions.) Untyped is the right choice when you only need to hold, compare, or show a value: a generic result slot, a config value passed straight through, or a field whose kind of value changes over its life.

**Contents**

- String
- Container
- Array
- Integer
- File

## String

A string holds text. Beyond just storing a value, a string object responds to messages that transform or inspect it:

```gloo
s [can] :
  msg [string] : Hello World!
  on_load [script] :
    show s.msg
    tell s.msg to up
    show s.msg
    tell s.msg to size
    show it
```

Sending `up` to the string converts it to uppercase, in place. Sending `size` puts the character count into `it`. There are messages for lowercasing, counting words and lines, checking prefixes/suffixes, finding where a substring occurs (`index_of`), encoding, and generating random strings (UUIDs, hex, alphanumeric) — see the in-app help for the full list.

`escape` makes a whole URL safe to use: a space becomes `%20`, for example. It leaves alone the characters that have a job in a URL, such as `&`, `=`, `/`, `?` and `+`:

```gloo
site [can] :
  url [string] : http://example.com/find?name=John Doe&page=2
  on_load [script] :
    tell site.url to escape
    show site.url    # http://example.com/find?name=John%20Doe&page=2
```

So it isn't enough for a single value going into a URL, if the value might have one of those characters in it: the `&` in `salt & pepper` would end the value there. Put a value like that in the `params` of an `http_get`, which escapes each one for you. `unescape` turns the codes back into text.

For yes/no messages that inspect state (`blank?`, `starts_with?`, `ends_with?`), the `check` verb reads better than `tell` — `check s.msg for starts_with? "Hello"` — but it does the same thing (see Verbs, Tell).

## Container

A container holds other objects — it's the closest thing gloo has to a folder, a hash, or a struct. Any object nested inside a container is reachable through a dotted pathname:

```gloo
can [can] :
  data [can] :
    1 : one
    2 : two
    3 : three
  on_load [script] :
    tell can.data to count
    show it
```

`can.data` is itself a container holding three children; `count` puts the number of children into `it`. Because containers can nest arbitrarily, this is how gloo builds up everything from simple config blocks to entire applications.

A container can also have a value of its own, like any other object, though most don't use one. `show` and `blank?` look at that value, not the children, so `show` on a container with no value shows a blank line. To see the children, use `list`:

```gloo
shelf [can] : Fiction
  a [string] : Emma
  b [string] : Middlemarch
  on_load [script] :
    show shelf
    list shelf
```

`show shelf` shows just `Fiction`; `list shelf` shows the container with its value, and everything under it.

### Getting children by position

A container keeps its children in the order they were added, so you can also reach them by position. Positions are 0-based: after `split_list`, index 0 is the child named `1`.

- `child_value_at index` — the value of the child at that position.
- `child_path_at index` — the child's path from root. This works for any child, including a container.
- `random_child_value` — the value of a randomly chosen child.
- `random_child_path` — the path of a randomly chosen child.

Each puts its result into `it`. The `_value` messages are for simple children; a container child has no value of its own, so asking for one is an error. Use the path instead, and put it into an alias to reach the child's fields:

```gloo
books [can] :
  list [can] :
    a [can] :
      title [string] : Walden
    b [can] :
      title [string] : Emma
  ptr [alias] :
  on_load [script] :
    tell books.list to random_child_path
    put it into books.ptr*
    show books.ptr.title
```

A negative position counts from the end: `child_value_at -1` is the last child. An index that is out of range or isn't a number, or an empty container for the `random_` messages, is an error, and `it` is `false`.

The `random_` messages pick with replacement, so two calls can give the same child. For distinct picks, pick a random index with an integer's `randomize` message, keep the indexes already used as children of another container, and check it with `child_exists` before using `child_path_at`.

### Working with the list of children

These messages treat the children as a list, by position or by value:

- `join delim` — the children's values as one string, in order, with `delim` between them.
- `sort` — sorts the children by value, smallest first. Numbers (and text that is a number) come first, as numbers; everything else sorts as text, ignoring case. `sort 'name'` sorts records by one of their fields. Equal ones keep their order.
- `reverse` — reverses the order.
- `unique` — removes each child whose value repeats one before it, keeping the first.
- `remove_at index` — removes the child at a position; `it` has its value.
- `index_of value` — the position of the first child with the value, or `false` if none has it.
- `includes? value` — asks whether any child has the value: `check list for includes? 'red'`.

`index_of`, `includes?` and `unique` match values exactly, as text, so `'Red'` isn't `'red'`; `sort` ignores case because it's about order, not equality. On a container, the names travel with the children: after a `sort`, `list.1` may not be first. A sorted or reversed container is saved in its new order.

### Building a numbered list

To add children one at a time — say, while walking a folder — work out the next numbered path, create the object there, and put its value in:

```gloo
names [can] :
  words [string] : red green blue
  list [can] :
  next [int] : 0

  add_each [each] :
    word [string] :
    in [alias] : names.words
    do [script] :
      tell names.list to count
      put it + 1 into names.next
      create ( 'names.list.' names.next ) as string
      put ^.word into ( 'names.list.' names.next )

  on_load [script] :
    tell names.add_each to run
    tell names.list to show_key_value_table
```

The children are named `1`, `2`, `3`, the same way `split_list` names them, so `child_value_at 0` is the child named `1`. `( 'names.list.' names.next )` is a computed path: gloo works out the expression and uses its value as the path (see Language, Syntax, Computed Arguments). The fixed part is quoted because it's text.

Older code does the same through an alias: `put 'names.list.' + names.next into names.slot*` points the alias at the path (the `*` refers to the alias itself rather than what it points to), then `create names.slot* as string` and `put ^.word into names.slot`. That still works.

## Array

An array (short `arr`) is a list. It's like a container, but its items have no names of their own: you reach them by position. The first item is `0`, the next `1`, and a negative position counts from the end, so `-1` is the last item and `-2` the one before it.

```gloo
book [can] :
  color [array] :
    red
    light blue
    [int] : 3
  author [array] :
    [[Mark G. Graff]]
    [[Kenneth R. van Wyk]]
  people [arr] :
    [can] :
      name : Ann
    [can] :
      name : Bo
  on_load [script] :
    show book.color.0          # red
    show book.color.-1         # 3
    put 'teal' into book.color.1
    show book.people.1.name    # Bo
```

Each line under an array is an item:

- A bare line is an untyped item, and the whole line is its value: `light blue` is one item.
- `[type] : value` is a typed item. `[can] :` or `[array] :` with lines under it is a record or a list inside the list.
- A quoted line is an item whose value is the text inside the quotes.

A `[` starts a type only when the brackets hold a single word, like `[int]` or `[can]` (an unknown word is still reported as an unknown type). Anything else starting with `[` is part of the value, so a link like `[[Mark G. Graff]]` or a checkbox like `[ ] buy milk` needs no quotes. Quote a value that starts with a single-word bracket (`"[x] done"`), a quote, `#` or `:`, or that has spaces at either end. When gloo saves an array, it adds the quotes itself where they're needed, so a saved file always loads back the same.

An array has no value of its own, only items: a value on its declaration line is a syntax error, and putting a value into the array itself is an error. Put it into an item instead. Creating an object in an array adds an item at the end, whatever name it's given (`create book.color.x : green`).

An array is a kind of container, so a container's messages work on it (`count`, `delete_children`, `child_value_at`, `show_key_value_table`, and the list messages above, `join`, `sort` and the rest), `child_exists` asks whether there's an item at a position, and `each child` walks the items in order. Three more messages add items:

- `add value` — an untyped item at the end, keeping the value's type (`add 3` is a number); `it` has the new item's path.
- `add_new type` — an empty item of a type at the end, such as `add_new 'can'` for a record; `it` has its path, so you can fill it in through an alias or by position (`create people.-1.name : Ann`).
- `insert_at index value` — an untyped item before a position.

```gloo
list [can] :
  csv [string] : red,green,blue
  colors [array] :
  on_load [script] :
    tell list.csv to split_list ',' list.colors
    tell list.colors to add 'amber'
    tell list.colors to sort
    tell list.colors to join ', '
    show it                      # amber, blue, green, red
```

`split_list` into an array replaces its items, one per part, and `join` puts them back together. When a running app (such as a desktop) is listening, an array announces a change to its list of items, once per message, so a view showing the array can follow it.

Positions shift when items are added, removed or reordered: after removing item `0`, the old item `1` is item `0`. An alias to a position follows the position, not the item. An array is saved in its current order, each item with the comments just above it.

## Integer

An integer holds a numeric value and responds to a handful of convenience messages:

```gloo
#
# Integer object.
#
i [can] :
  x [integer] : 0
  on_load [script] :
    show i.x
    tell i.x to inc
    show i.x
    put i.x * 10 into i.x
    show i.x

    # Show a random number
    tell ^.x to randomize
    show 'Random number (0 to 99 by default): ' + ^.x

    tell ^.x to randomize 6
    tell ^.x to inc
    show '6-sided dice: ' + ^.x
```

`inc`/`dec` step the value by one; `randomize` sets it to a random whole number from 0 up to one less than a count (100 by default, so 0 to 99): `randomize 6` gives 0 to 5, and adding 1 rolls a die. All three change the value and put the new value in `it`, as `round` does on a decimal and `not` on a boolean. `format`, on an integer or a decimal, leaves the value alone and puts the formatted text in `it`.

## File

A file object's value is the path of a file or folder. It reads and writes the file, and answers questions about it:

```gloo
notes [can] :
  f [file] :
  on_load [script] :
    put $.gloo_tmp '/notes.txt' into notes.f
    tell notes.f to write 'one'
    tell notes.f to append 'two'
    tell notes.f to append 'three'
    tell notes.f to read
    show it
    tell notes.f to delete
```

That shows `one`, `two` and `three`, each on its own line.

- `write` replaces what's in the file with exactly what it's given. It adds no newline at the end.
- `append` adds a line: it starts a new one first if the file doesn't end with a newline, and ends what it adds with a newline, unless it already has one.

---

These few barely scratch the surface — decimals, booleans, dates, functions, and many more object types are all documented in-app. Enter `help` (or `?`), then `objects` to browse them. (This page itself is also viewable in-app: `help> doc objects`.)
