# Keywords

Every verb and object type built into gloo, with its shortcut and a line on what it's for. A shortcut can be used anywhere the full name can: `-> x to inc` is `tell x to inc`, and `count [int] : 0` is `count [integer] : 0`.

These are the core keywords only. Core libraries and extensions add their own when they load (`load lib web` adds `server`, `page` and more) and take them away when they unload, so the full set depends on what's loaded (see Plugins). For the live list of whatever's loaded now, use the in-app help: enter `help` (or `?`), then `verbs` or `objects`, and `verb {name}` or `object {name}` for detail on one (see Application, Help).

**Contents**

- Verbs
- Object Types
- Core Libraries

## Verbs

A statement starts with a verb (see Verbs for a tour of the common ones).

| Verb | Shortcut | What it does |
|---|---|---|
| `break` | `stop` | Stop the running script; in a loop, skip the rest of the pass (`break loop` ends the loop) |
| `check` | `<-` | Send an object a message that asks about its state (`check name for blank?`); the answer goes into `it` |
| `clear` | `cls` | Clear the console screen |
| `context` | `@` | Show or set the context, the container that `@.` paths start from, for this script or the prompt |
| `create` | `` ` `` | Create an object, optionally with a type and a value |
| `eval` | `noop` | Work out an expression and put the result into `it`, without storing or showing it |
| `execute` | `exec` | Run a shell command |
| `exists?` | `exist` | Ask whether a verb, an object type or an object exists |
| `files` | `fs` | List the loaded files and the objects in each |
| `help` | `?` | Enter the in-app help shell |
| `if` | — | Do something when a condition is true |
| `invoke` | `~>` | Invoke a function and put its result into `it` |
| `list` | `.` | List the objects at the context, or at a given path |
| `load` | `ld` | Load a `.gloo` file, or a core library (`load lib`) or extension (`load ext`) |
| `log` | — | Write to gloo's log, or a running app's own log |
| `move` | `mv` | Move an object to a new parent |
| `put` | `p` | Put a value into an object |
| `quit` | `q` | Quit gloo |
| `redirect` | `go` | Go to another script or page instead of carrying on |
| `reload` | `r!` | Reload every loaded file to its saved state |
| `return` | — | End the running script with an answer: into a function's `result`, or `it` |
| `run` | `r` | Run a script or another runnable object |
| `save` | `sv` | Save an object to its file, or to a given file |
| `show` | `print` | Show a value, a literal or the result of an expression |
| `tell` | `->` | Send an object a message that does something (`tell count to inc`) |
| `throw` | — | Raise a Ruby exception on purpose, to test `on_exception` |
| `unless` | `if!` | Do something when a condition is not true; the opposite of `if` |
| `unload` | `u!` | Unload every file, or a core library or extension |
| `version` | `v` | Show gloo's version |
| `wait` | `w` | Wait a given number of seconds |

`tell` and `check` are the same operation, sending a message to an object; by convention `tell` is for actions and `check` for yes/no questions.

## Object Types

An object type goes in the brackets of a declaration (`name [string] : value`) or after `as` in `create` (see Objects for a tour of the common ones). An object with no type is `untyped`.

| Type | Shortcut | What it holds |
|---|---|---|
| `alias` | `ln` | A pointer to another object; add `*` to a path to mean the alias itself |
| `array` | `arr` | A list of items, reached by position (`list.0`, `list.-1`) |
| `boolean` | `bool` | True or false |
| `cipher` | `crypt` | A tool to encrypt and decrypt text |
| `container` | `can` | Other objects, as a folder holds files; it can also have a value of its own |
| `date` | — | A date, without a time |
| `datetime` | `dt` | A date and a time |
| `decimal` | `num` | A decimal number |
| `each` | — | A loop over the children of a container, words, lines, files or folders, or a group by |
| `erb` | — | An ERB template, for building text from values |
| `file` | `dir` | The path of a file or folder on disk |
| `function` | `ƒ` | A function: params, a script and a result, run with `invoke` |
| `gloo` | `$` | The system objects (`gloo.line`, `$.user`, …), set by gloo and read-only |
| `http_get` | `get` | An HTTP GET request |
| `http_post` | `post` | An HTTP POST request |
| `integer` | `int` | A whole number |
| `json` | — | JSON text, which can be parsed into objects |
| `outline` | — | Text with paths, turned into an outline |
| `password` | `hash` | A password, which can be generated, hashed and compared |
| `repeat` | — | A loop that runs a script a given number of times |
| `script` | `cmd` | Commands to run |
| `string` | `str` | A word or a line of text |
| `system` | `sys` | A system command, run with its output kept |
| `text` | `txt` | Longer text, often several lines in a `BEGIN` … `END` block |
| `time` | — | A time, without a date |
| `timer` | — | A script to run once after a while, or every so often |
| `until` | — | A loop that runs a script until a condition is true |
| `untyped` | `any` | A value with no type; it takes only the messages every object does |
| `uri` | `url` | A URI or URL |

The function shortcut `ƒ` is hard to type on most keyboards (Option-f on a Mac); `[function]` always works instead. `dir` is the shortcut for `file`, which can name a folder as well as a file; it isn't related to the `dir` child of an `each` loop over folders (see Iterators, Each Directory).

## Core Libraries

Each core library adds its own object types, and some add verbs. Plugins, Available Core Libraries, lists them with the objects each adds, and each library's README lists its keywords. With a library loaded, the help shell's `verbs` and `objects` include its keywords, and `library {name}` shows its README.
