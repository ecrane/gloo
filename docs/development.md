# Development

How the interpreter's source is laid out, how to run its tests, the conventions to follow when changing it, and how to run gloo from your own Ruby code. This page is for working on gloo itself or driving it from Ruby; for using gloo, start with Getting Started.

**Contents**

- Source Layout
- The goo Command
- Tests
- Documentation
- Reporting Errors
- Copies of an Object
- Running Gloo from Ruby

## Source Layout

```
lib/gloo/
├── app/         Engine, application modes, logging
├── core/        Parser, Obj base class, Dictionary, path names (PN)
├── exec/        Execution engine, dispatcher, runner
├── expr/        Expression evaluator and operators
├── objs/        Object type implementations
│   ├── basic/   string, int, bool, container, text, decimal, untyped, alias
│   ├── ctrl/    script, function (ƒ), each, repeat
│   ├── dt/      date, time, datetime
│   ├── str_utils/ cipher, csrf_token, outline, password
│   ├── system/  ruby, file_handle, system
│   └── web/     http_get, http_post, json, uri, erb
├── verbs/       One file per verb
├── docs/        doc_data and the in-app help shell
├── shell/       Interactive shell support
├── persist/     File loading and saving
├── convert/     Type conversion
└── plugin/      Plugin system
lib/goo/         The goo command (see The goo Command)
test/            Ruby unit tests (minitest)
test.gloo/       Gloo-language integration tests
```

## The goo Command

`goo` is the developer tool: a second command in the gloo gem, for setting up, building, testing and running gloo from source. Using it is covered in goo; this is how it's put together.

- It has to work on a fresh copy of the source, before gloo or any gem is installed. So the code in `lib/goo/` uses only Ruby's standard library: none of gloo's own classes, and no gems.
- It isn't in `lib/gloo/`, because `lib/dependencies.rb` loads everything there, and every gloo program would load goo.
- Its folders:
    - `app/` — how goo itself runs: finding and running the command, what it shows, its errors
    - `commands/` — one file per command
    - `env/` — this machine: `goo.yml`, where the source is, the terminal's settings, the checks in `goo show env`
    - `gems/` — finding, building and installing gems
    - `projects/` — what goo works on (gloo, the libraries, the extensions) and running their tests
- The folders only group the files; classes are `Goo::Builder`, not `Goo::Gems::Builder`. A new file goes in `lib/goo.rb` too, which loads them all.
- Each command is a class in `lib/goo/commands/`, listed in `COMMANDS` in `lib/goo/app/runner.rb`. Its constants (`SUMMARY`, `USAGE`, `OPTIONS`, `EQUIVALENT`) are its help, and `NEEDS` is what must be there before it runs. See `lib/goo/app/command.rb`.
- `goo install all` works without the libraries' source, from the list `PUBLISHED` in `lib/goo/projects/libraries.rb`. When a new core library is published, add it there.
- Something it can't do raises `Goo::Error` with a message that says why.

## Tests

There are two automated suites. Run both when making a change, and add to both: a change to the interpreter gets a unit test and a gloo test.

```
goo test
```

That runs both, for the project you're in, from source (see goo, Running the Tests). `ruby exe/goo test` does the same without gloo installed. The commands below are what it runs, to use directly.

### Unit tests — `test/`

Standard Ruby minitest tests. The layout mirrors `lib/gloo/`, one test file per class or verb: `test/<area>/<name>_test.rb`, for example `test/verbs/show_test.rb` for `lib/gloo/verbs/show.rb`. Test classes inherit from `BaseTest` (in `test/base_test.rb`), or from `BaseEngineTest` (in `test/base_engine_test.rb`) for a test that needs a started engine in `@engine`.

```
rake test
```

### Gloo tests — `test.gloo/`

Integration tests written in gloo itself, using the `[test]` object from the `gloo-test` core library. Tests of loading a library need a real one to load, and use `gloo-yaml`, which depends on nothing but gloo. Install both first, from RubyGems or from source:

```
gem install gloo-test gloo-yaml
goo build required
```

Keep it to those two. If a test needs another library, it probably belongs in that library's own tests; or, for how gloo handles libraries, in a unit test with a made-up one (as in `test/plugin/presenter_test.rb`).

Each `*.test.gloo` file holds `[test]` objects whose `on_test` script uses `assert` and `refute`. How to write them (assertions, shuffled order, `expect_errors`, `expect_fail`, scratch files and fixtures) is in Testing; this section covers only what's particular to the interpreter's own suite. A test looks like this:

```gloo
tests [can] :
  group [can] :
    my_test [test] :
      description [string] : What this verifies
      on_test [script] :
        # ... setup ...
        eval some.value = expected
        assert "description of passing condition"
```

Run them with the interpreter in this repo, passing any mix of folders and single test files:

```
ruby lib/run.rb --test --quiet test.gloo/
```

Use plain `ruby`, not `bundle exec`. The Gemfile doesn't include `gloo-test` or the other core libraries, so under bundler the `[test]` type and any `load lib` in a test file can't be found. Plain `ruby` uses the installed gems. If one of the core libraries is missing, gloo runs `gem install` for it in the middle of the test run, which fails without a network connection.

The same command runs the gloo tests of core libraries and extensions; add their `test/` folders to the list of paths.

### Round-trip check

Saving a file that was loaded and not changed must give back the same bytes. `test/persist/round_trip_test.rb` checks that for every `.gloo` file in `test.gloo/` and `test/gloo/projects/` (add a fixture to `test/gloo/projects/round_trip/` for a new construct). To check other folders, such as apps:

```
rake "round_trip[~/gloo/app,~/dev/gloo_apps]"
```

It copies each file to a scratch folder, loads it without running any scripts or `load lib` lines, saves it, and lists the files that came back different with their first changed line. The originals are never written.

## Documentation

The narrative documentation is the set of flat pages in `docs/`, linked from the README. Two conventions keep them readable both on GitHub and in a terminal:

- No markdown links between pages. Refer to another page or section in plain text instead, for example "see Put" or "see Application, Help".
- A `---` line separates sections that came from different source material.

Reference documentation for each verb and object type lives in the code. Every verb (`lib/gloo/verbs/*.rb`) and object type (`lib/gloo/objs/**/*.rb`) defines `self.doc_data`, a hash of name, shortcut, description, syntax, parameters, result, errors, examples and notes (see `lib/gloo/docs/doc_data.rb`). It's rendered by the in-app help shell (`help` or `?`). When adding or changing a verb or object type, add or update its `doc_data` too.

The Keywords page (`docs/keywords.md`) lists every core verb and object type by hand, with its shortcut and one line on what it does. When adding, removing or renaming one, or changing a shortcut, update the page as well: `test/docs/keywords_page_test.rb` compares it with what's registered and fails until it matches.

Core libraries follow the same `doc_data` pattern for their own verbs and objects.

## Reporting Errors

Gloo reports every problem in a way scripts can see (see Language, Syntax, Errors and Warnings). In the interpreter that means:

- `@engine.syntax_err` — the command couldn't be understood.
- `@engine.err` — the command was understood but couldn't be done.
- `@engine.warn` — the command was done, but probably not the way it was meant.
- A question whose answer is "no" is just a result, not an error.

Don't use `@engine.log.error` or `@engine.log.warn` for these; they only write to the log, and scripts can't see them. Build "not found" messages with `Gloo::Core::NotFound` (for example `NotFound.object( name )`) so they always read the same way.

## Copies of an Object

A feature that needs independent copies of an object while gloo runs (an open document, one call of a function) makes them with `Gloo::Core::Copies`. Scripts can't copy an object themselves; they see only the feature built on it.

```ruby
copies = Gloo::Core::Copies.new( @engine, definition, 'instances' )

copy = copies.make( [ 'emma.md' ] )   # fills params by position
copies.find( [ 'emma.md' ] )          # the copy with those params, or nil
copies.all                            # oldest first
copies.remove( copy )                 # once its own scripts have finished
```

- The copies are at `{definition}.{word}.{number}`, for example `books.book.instances.1`. The container is there only while there are copies, and numbers aren't used again while gloo runs.
- Making a copy runs nothing, not even `on_load`, and announces no value changes. The feature runs what it wants.
- In a copy, `^` stays inside the copy, and going up from the copy lands on the definition's parent. A full path to the definition means the definition, so that's what copies share.
- Copies are never saved, and aren't part of the definition's data (as JSON, for example). An event such as `on_quit` runs the definition's script, not each copy's.
- `make` gives nil, and reports an error, if the definition already has a child with the container's name.

An object type that keeps something in Ruby that belongs in a copy overrides `take_state( source )` and calls `super`; `[script]` does, for its line numbers. Leave out what's running or open: a copy starts at rest. Let go of it in `leaving_heap`, which is called when a copy is removed.

## Running Gloo from Ruby

Gloo can be started from another Ruby program, such as a test harness or an app that runs gloo commands. Create the engine with the params gloo should see — the same words you would type after `gloo` on the command line:

```ruby
require 'gloo'

context = Gloo::App::EngineContext.new( [] )
engine = Gloo::App::Engine.new( context )
engine.start

engine.process_cmd "create greeting as string : 'hello'"
engine.process_cmd 'show greeting'
```

The `gloo` command reads everything as UTF-8 whatever `LANG` says. That's a setting for the whole Ruby process, so starting an engine yourself leaves it alone: set `Encoding.default_external = 'UTF-8'` in your program if it can run with no `LANG`.

Only those params are used. The Ruby program's own command line (`ARGV`) is never read, so running `ruby harness.rb some_file.gloo` doesn't make gloo load `some_file.gloo`. Pass anything gloo should see explicitly. Only the `gloo` command itself (`Gloo.run`) reads the command line.

With no file and no mode switch, the engine runs in Embedded mode (`--embed`): `start` sets the engine up and returns without loading or running anything, and your code drives it from there, for example with `process_cmd`.
