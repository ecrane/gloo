# Iterators

**Contents**

- Each
- Each Child
- Each Directory
- Each File
- Each Line
- Each Word
- Repeat
- Until
- Skipping an Item or Ending a Loop

## Each

Perform an action for each item in a collection.

There are several variations on this object type. They are:

- each child object in a container
- each directory in a folder
- each file in a folder
- each line in a block of text (string)
- each word in a string

The general pattern is that there are three children:

- An `in` object that points to the item collection. It's usually an alias to the collection, but it can also be the collection itself, declared right there: a container with children (`in [can] :` and the children below it), a string or text for words and lines, or a file for files and folders.
- A reference to the item instance. This reference is updated each time through the loop. Note that the name of this child is used to determine which kind of loop is in play.
- A `do` script to run for each iteration through the loop.

Messages:

- `run` — Run the loop for each item in the collection.

See examples in the specific variations, below.

See also: Object Base.

## Each Child

Iterate for each child in a container.

Children:

- `child` (alias)
    - Alias to the child instance. When the children are containers, reach their children through it: `^.child.name` (see the example under Group By).
- `in` (container)
    - The collection of objects we will iterate over.
- `do` (script)
    - The action we want to perform for each child in the container.

### Group By

Group the results by a child property. This is an optional feature. It can be used when we want to do something specific every time a value in the child object changes.

Whenever the `group_by` value changes, the `on_group_start` and `on_group_end` scripts are run. This can be used to aggregate results in rows or other groupings.

A group is a run of children in a row with the same value; the children aren't sorted first. So sort them by the `group_by` child before the loop (send the container `sort` with the child's name), or a value that comes back later starts a second group. While `on_group_start` runs, `child` is already the group's first child, and while `on_group_end` runs, it's still the group's last.

The group by feature adds the following children:

- `group_by` (string)
    - The name of the child object we want to group by. This will be a property of the object instance of the `child` container.
- `on_group_start` (script)
    - The action we want to perform when the `group_by` value changes. This script will be run before the `do` script for the first instance of the child with the new `group_by` value.
- `on_group_end` (script)
    - The action we want to perform when the `group_by` value changes. This script will be run after the `do` script for the last instance of the `group_by` value.

Messages:

- `run` — Run the loop for each object in the container.

```gloo
#
# Show books grouped by author.
#
books [can] :

  by_author [each] :
    child [alias] :
    in [alias] : books.list
    group_by [string] : author
    on_group_start [script] : show 'Author: ' + ^.child.author
    do [script] : show '  ' + ^.child.title
    on_group_end [script] : show '  --'

  list [can] :
    1 [can] :
      author [string] : Eliot
      title [string] : Middlemarch
    2 [can] :
      author [string] : Austen
      title [string] : Emma
    3 [can] :
      author [string] : Austen
      title [string] : Persuasion

  on_load [script] :
    tell books.list to sort 'author'
    tell books.by_author to run
```

This shows `Author: Austen` with `Emma` and `Persuasion` under it, then `Author: Eliot` with `Middlemarch`.

```gloo
#
# Show each child in a container.
#
each_child [can] :

# Iterator on children of a container.
  for [each] :
    child [alias] :
    in [alias] : each_child.objs
    do [script] : show ^.child

  # Data
  objs [can] :
    1 [string] : one
    2 [string] : two
    3 [string] : three

  # Run the iterator.
  on_load [script] :
    show 'showing children in container' in white
    tell each_child.for to run
```

See also: Object Base, Each, Each File, Each Line, Each Word.

## Each Directory

Iterate for each directory in a folder (directory).

Children:

- `dir` (file — a directory)
    - The directory instance. The child must be named `dir`, which is how `each` knows it's a loop over folders. It has nothing to do with `dir`, the shortcut for the `file` type (see Keywords): here `dir [file] :` is a file object named `dir`.
- `in` (file — a directory)
    - The folder (directory) we will look in for directories. The trailing slash is optional, a leading `~` means your home folder, and the path may include wildcards (see Walking a Folder Tree, under Each File).
- `do` (script)
    - The action we want to perform for each directory in the folder.
- `recursive` (bool)
    - Optional. Walk the subfolders too, listing every folder in the tree. Default false.

Messages:

- `run` — Run the loop for each directory.

```gloo
#
# Show each directory.
#
each_dir [can] :

  # Iterator on files in a folder.
  for [each] :
    dir [file] :
    in [file] : /my/folder/
    do [script] : show ^.dir

  # Run the iterator.
  on_load [script] :
    show 'showing directory' in white
    tell each_dir.for to run
```

See also: Each, Each File.

## Each File

Iterate for each file in a folder (directory).

Children:

- `file` (file)
    - The file instance.
- `in` (file)
    - The folder (directory) we will look in for files. The trailing slash is optional, a leading `~` means your home folder, and the path may include wildcards (see Walking a Folder Tree, below).
- `do` (script)
    - The action we want to perform for each file in the folder.
- `ext` (string)
    - Optional file extension. Limit to files of this kind. The match ignores case, so `md` also finds `Notes.MD`, and a leading dot is optional.
- `recursive` (bool)
    - Optional. Walk the subfolders too. Default false.
- `include_dirs` (bool)
    - Optional. List folders as well as files. Default false: `each file` gives only files. Works with or without `recursive`.

Messages:

- `run` — Run the loop for each file in the folder.

```gloo
#
# Show each file in a folder.
#
each_file [can] :

  # Iterator on files in a folder.
  for [each] :
    file [file] :
    ext [string] : gloo
    in [file] : /my/folder/
    do [script] : show ^.file

  # Run the iterator.
  on_load [script] :
    show 'showing files in folder' in white
    tell each_file.for to run
```

### Walking a Folder Tree

To go through every file in a folder and all its subfolders, set `recursive`:

```gloo
notes [each] :
  file [file] :
  in [file] : /my/notes/
  ext [string] : md
  recursive [bool] : true
  do [script] : show ^.file
```

`each dir` takes `recursive` too, and then lists every folder in the tree (but not the `in` folder itself).

For more control, put wildcards in the `in` path instead. They are the same wildcards the shell uses:

- `in: /my/notes/**/` — every folder in the tree; the same as `recursive: true`.
- `in: /projects/*/docs/` — the `docs` folder of each project, one level down.
- `in: /projects/*/` — each folder one level down, but not the top folder.

Wildcards combine with `ext`, `recursive` and `include_dirs`. For example, `in: /projects/*/docs/` with `recursive: true` walks every project's docs tree.

What the walk gives:

- Full paths, sorted, with each folder listed before what is in it.
- Hidden files and folders (names starting with `.`, such as `.git/`) are skipped.
- A `**` or `recursive` walk does not go into symlinked folders, so a link loop can't trap it. A symlinked folder is still listed itself by `each dir`, or by `each file` with `include_dirs`, and a single-level `*` in the path does go through it.
- A missing `in` folder is an error for `each dir`, unless the path includes wildcards (then it just finds nothing). `each file` finds nothing either way.

See also: Object Base, Each, Each Line, Each Word, Each Child, Each Directory.

## Each Line

Iterate for each line in a text block (string).

Children:

- `line` (string)
    - The single line of text, without its line ending (`\n` or `\r\n`). A blank line is still visited, as an empty string.
- `in` (text)
    - The block of text or string.
- `do` (script)
    - The action we want to perform for each line in the text.

Messages:

- `run` — Run the loop for each line in the text.

```gloo
#
# Show each line in a string.
#
each_line [can] :

  # Iterator on children of a container.
  for [each] :
    line [string] :
    in [alias] : ^^.in
    do [script] : show ^.line

  # Data
  in [txt] : BEGIN
    I will now write a poem
    of several lines
    Then I will show it
    and it will be awesome!
    END

  # Run the iterator.
  on_load [script] :
    show 'showing lines in a text block' in white
    tell each_line.for to run
```

See also: Object Base, Each, Each Word, Each Child, Each File.

## Each Word

Iterate for each word in a string.

Children:

- `word` (string)
    - The word (string).
- `in` (string)
    - The source string.
- `do` (script)
    - The action we want to perform for each word in the string.

Messages:

- `run` — Run the loop for each word in the string.

```gloo
#
# Show each word in a string.
#
each_word [can] :

  # Iterator on words in a string.
  for [each] :
    word [string] :
    in [string] : one word at a time
    do [script] : show ^.word

  # Run the iterator.
  on_load [script] :
    show 'showing words in a string' in white
    tell each_word.for to run
```

See also: Object Base, Each, Each Child, Each File, Each Line.

## Repeat

Run a script a given number of times.

Children:

- `times` (integer)
    - Default: `0`
    - The number of times to run the script.
- `index` (integer)
    - Optional. The current iteration when the repeat loop is running, counting from `0`. Declare it only to read it; a loop without one runs the same.
- `do` (script)
    - The action we want to perform for iteration of the loop.

Messages:

- `run` — Run the script for the given number of times.

```gloo
repeat [can] :
  s [string] :
  on_load [script] :
    put $.screen_cols / 2 into repeat.x.times
    tell repeat.x to run
    show repeat.s
    tell repeat.y to run
    show repeat.s
  x [repeat] :
    times [integer] : 30
    index [integer] : 0
    do [script] : put repeat.s + '-' into repeat.s
  y [repeat] :
    times [integer] : 10
    index [integer] : 0
    do [script] : show repeat.y.index
```

See also: Object Base.

## Until

Run a script again and again until a condition is true. Use `repeat` when you know how many times; use `until` when you know when to stop.

Each pass runs `do`, then `done`. The loop ends when `done`'s result — whatever is in `it` when it finishes — is true. `done` is checked after each pass, so `do` always runs at least once.

Children:

- `do` (script)
    - The action to perform on each pass.
- `done` (script)
    - Required. Run after each pass; the loop ends when its result is true. True and false follow the same rule as `if` (see Language Syntax, What Counts as True).
- `index` (integer)
    - Optional. The current pass, counting from `0`. Declare it only to read it.
- `max` (integer)
    - Optional. The most passes to run. Without it (or with `0`) there is no limit.

Messages:

- `run` — Run the loop until `done` is true.

`done` is usually one line — a question or an `eval`, whose answer lands in `it`:

```gloo
count [can] :
  x [int] : 0
  up [until] :
    do [script] : tell count.x to inc
    done [script] : eval count.x > 100
  on_load [script] :
    tell count.up to run
    show count.x
```

This shows `101`.

With no `max`, a loop whose `done` never comes true runs until it's stopped — an `until` doesn't call itself, so it can't run out of room the way a script that runs itself can. Give it a `max` when you know a sensible limit: reaching it is an error (`Could not finish until loop count.up: done wasn't true after 1000 passes.`), and `it` is `false`.

```gloo
pick [can] :
  tries [int] : 0
  found [bool] : false
  try [until] :
    max [int] : 5
    index [int] :
    do [script] :
      tell pick.tries to inc
      if pick.tries = 3 then put true into pick.found
    done [script] : eval pick.found
  on_load [script] :
    tell pick.try to run
    show 'found on pass ' pick.try.index
```

This shows `found on pass 2`.

Errors:

- No `done` script, or a blank one: `Could not run until loop {path}: it has no done script.` Nothing runs.
- An error in `done` ends the loop: whether it's done can't be known, so it stops rather than repeat the error. `it` is `false`.
- An error in `do` doesn't end the loop; the next pass may work.

See also: Object Base, Repeat, If.

## Skipping an Item or Ending a Loop

`break` ends the script it's written in. In a loop's `do` script, that skips the rest of this pass, and the loop goes on with the next item. This works for `repeat`, `until` and every kind of `each`:

```gloo
skip [can] :
  on_load [script] :
    tell skip.r to run
    show 'after the loop'
  r [repeat] :
    times [int] : 5
    index [int] :
    do [script] :
      if skip.r.index = 2 then break
      show skip.r.index
```

This shows `0`, `1`, `3`, `4`, then `after the loop`.

`break loop` ends the whole loop. The script that ran the loop carries on with its next line:

```gloo
early [can] :
  on_load [script] :
    tell early.r to run
    show 'after the loop'
  r [repeat] :
    times [int] : 5
    index [int] :
    do [script] :
      if early.r.index = 2 then break loop
      show early.r.index
```

This shows `0`, `1`, then `after the loop`.

`break loop` is only valid directly in a loop's `do` script. In nested loops, a `break loop` in the inner loop's `do` ends only the inner loop. Anywhere else — a script the `do` script runs (with `run`, or a function it invokes), a loop's `on_group_start` or `on_group_end`, or a script that isn't in a loop — it's an error (`Could not break loop: not in a loop.`) and nothing stops. To end a loop from a helper, have the helper set a flag and check it in the `do` script. An `each` with `group_by` still runs `on_group_end` for the group that was open when the loop ended.

`return` with a value also ends the whole loop, with the value in `it`: use it to look for something and stop when it's found. The script that ran the loop carries on.

```gloo
find [can] :
  names [can] :
    first [string] : Ann
    second [string] : Bob
    third [string] : Cy
  on_load [script] :
    tell find.first_b to run
    show it
  first_b [each] :
    child [alias] :
    in [alias] : find.names
    do [script] :
      check ^.child for starts_with? 'B'
      if it then return ^.child
```

This shows `Bob`. With nothing found, no `return` runs, and `it` has whatever the last pass left there. `return` with no value is the same as `break`.

See also: Break, Return.
