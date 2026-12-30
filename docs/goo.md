# goo

`goo` is the developer tool for gloo: for working on gloo itself, or on its core libraries, from source. It comes with gloo, so `gem install gloo` installs both. To write and run gloo scripts you only need `gloo`; for that, start with Getting Started.

**Contents**

- Running goo
- Commands
- Where goo Looks for the Source
- Exit Status

---

## Running goo

```
goo help
```

It also runs from a copy of the source, with only Ruby (3.2 or later) installed: no gems, and no git. That's the way to start on a new machine:

```
ruby gloo/exe/goo help
```

The two are different copies of goo. `goo` is the one in the installed gem. `ruby exe/goo` is the one in the source folder, so use it to try a change to goo itself.

---

## Commands

A command is a verb, then what it's for, then any options:

```
goo {command} [words] [--options]
```

| Command | What it does |
|---|---|
| `goo help` | Lists the commands. So does `goo` alone. |
| `goo help {command}` | Everything about one command, with the raw commands it stands for. |
| `goo show env` | Whether this machine is ready for gloo development, and what to do if it isn't. |
| `goo show libs` | gloo and each core library: the version installed, the one in the source, and the newest published. |
| `goo build` | Builds the project you're in, gloo or a library, from source, and installs it. `goo build web` builds one by name, `goo build required` what gloo's own tests need, and `goo build all` everything. |
| `goo test` | Runs the tests of the project you're in, from source. `goo test web` tests one by name; `libs`, `exts` and `all` test every library, every extension, or everything. |
| `goo run` | Runs gloo from source. |
| `goo install web` | Installs the published gem of a library, or of gloo. `goo install all` installs every one. |
| `goo update` | Updates the installed gloo gems to the newest published. |
| `goo version` | The versions of goo, the installed gloo gem and Ruby, and the source folders goo is using. |

---

## Is This Machine Ready?

```
goo show env
```

This checks Ruby, the gems gloo and its tests need, the source folders, the gloo home, and the terminal's settings. Each line is `ok`, `fix`, or `note` for something worth knowing that needs nothing done. If there's anything to fix, it ends with what to do, and exits with 1. For example:

```
Gems
  ok    gloo             7.9
  fix   minitest-mock    not installed, for the tests

Terminal
  fix   locale           US-ASCII, not UTF-8

To do
  gem install minitest-mock
  export LANG=C.UTF-8
```

It only looks: it doesn't make or change any file. On a new machine, run it from the source, `ruby gloo/exe/goo show env`. Use that too if the installed `goo` won't start because one of the gems it came with is missing.

---

## Library Versions

```
goo show libs
```

This lists gloo, then every library in the source folder or installed. A remark at the end of the line says when a newer one is published, when the source is ahead of what's installed, or when the library needs a newer Ruby. The published versions come from RubyGems; with no network, the rest is still shown.

---

## Building from Source

```
goo build            # the project you're in: gloo, or a library
goo build web md     # by name
goo build required   # what gloo's own tests need: gloo, test and yaml
goo build all
```

This builds the gems from the source folders and installs them on this machine. Nothing is published. A library's name works with or without `gloo-`.

**Where the gems go.** In Ruby's own gems folder. If you can't write to that, as with a system Ruby, they go in your own (such as `~/.gem/ruby/3.2.0`), unless `GEM_HOME` is set. The same goes for `goo install` and `goo update`. `goo show env` says when this applies, and whether that folder's `bin` is missing from your `PATH`: until it's there, `gloo` and `goo` can't be run by name.

**Why those are the required ones.** `goo build required` is the least it takes to run gloo's own tests:

- **gloo**: what's being tested, and the other gems it needs.
- **test**: gloo-test is what runs a `.test.gloo` file.
- **yaml**: loading and unloading libraries is part of gloo, so its tests need a real library to load. gloo-yaml is that example because it needs nothing but gloo.

Every other library has its own tests, in its own folder, and gloo's tests don't use it. (A library that a test loads and that isn't installed is downloaded in the middle of the run, so the published copy is tested instead of your source. That's why it's worth building these first.)

A few more things about building:

- **The gem has what's in the folder now**, committed or not, with or without git. For a library, its gemspec lists the files, so goo warns about a new file in `lib/` that isn't listed.
- **Nothing is written in the source folders.** Each gem is built in a scratch copy.
- **The order is worked out for you**, and other gems they need are installed from RubyGems, along with `rake`, `minitest` and `minitest-mock` for the unit tests.
- **`all` leaves out a library that needs a newer Ruby** than this one, and says so.
- **If one can't be built**, goo shows why, carries on with those that don't need it, and exits with 1. The table at the end lists what was built, with the versions before and after.

On a new machine with a copy of both source folders, this is enough to work on gloo and run its tests:

```
ruby gloo/exe/goo build required
```

Use `all` instead for every library. Some of them need more than Ruby: gloo-mysql and gloo-pg need their database's client software.

---

## Running the Tests

```
goo test                            # the project you're in
goo test web md                     # by name
goo test test/verbs/show_test.rb    # one file, or a folder
goo test libs                       # every library
goo test exts                       # every extension
goo test all                        # gloo, the libraries and the extensions
```

A project is gloo, a library, or an extension in `~/gloo/extensions`. Its Ruby unit tests run first, then its gloo tests. If a folder has the same name as a project, put a `/` after it: `goo test test` is the library gloo-test, and `goo test test/` the folder.

| Option | What it does |
|---|---|
| `--unit` | Only the unit tests. |
| `--gloo` | Only the gloo tests. |
| `--gem` | Only the gloo tests, with the installed gloo and libraries instead of the source. A check of what you've just built. |

- **Everything comes from source**: gloo, the project, and every other library its tests load. There's nothing to set up first.
- **A library has to be installed once**, even to test its source, because `load lib` looks for its gem first. If one is missing, goo says so and doesn't run those tests, as they'd download the published one.
- **The terminal's settings are filled in** if they're missing (UTF-8 text, and the `USER` name), for the tests only.
- **`libs`, `exts` and `all` carry on past a failure** and end with a table of how each project did. They leave out a library that needs a newer Ruby.

goo exits with 1 if any test failed.

---

## Running gloo from Source

```
goo run                          # gloo's prompt
goo run hello.gloo
goo run --app ~/gloo/app/notes
```

Everything after `run` is passed to gloo as it is, and the libraries come from source too. Use it to try a change before building it; `gloo` runs the installed one. The current folder and the exit status are the same as with `gloo`.

---

## Installing the Published Gems

```
goo install web          # one library, or several
goo install all          # gloo and every core library
goo update               # everything that's installed
goo update --dry-run     # only show what would be updated
```

`install` and `update` always use the gems published on RubyGems; `goo build` always uses your source.

- **You get the newest version this Ruby can run.** With `all`, a library with no such version is left out, and the table says so. By name, it's an error, and nothing is installed.
- **A gem you built that's newer than the published one is left alone**, and so is one that's up to date.
- **`update` doesn't add anything**, only updates gloo and the libraries you have. The old versions stay installed until you run `gem cleanup`.
- **With no network**, goo says so and changes nothing.

Both end with a table of the versions before and after, and exit with 1 if one couldn't be installed.

---

## Where goo Looks for the Source

goo works on two source folders, usually next to each other:

- **gloo** — the folder with `gloo.gemspec`.
- **The core libraries** — the folder that holds `gloo-web`, `gloo-cli` and the others.

It looks in the current folder, then in the folders there whose names start with `gloo`, then does the same one level up, and so on. So it finds both from anywhere inside either one, or from the folder they're in. If there's nothing there, it looks the same way from its own folder. `goo version` shows what it found.

The extensions are in the gloo home, in `~/gloo/extensions`.

If your source is somewhere else, say where in `~/gloo/config/goo.yml`. Each setting is optional, and one that's set comes before looking:

```yaml
goo:
  gloo_path: ~/src/gloo
  libs_path: ~/src/gloo_core_libraries
  extensions_path: ~/src/extensions
```

goo reads this file but never writes it. If a folder in it isn't what it should be, goo says so and looks instead.

---

## Exit Status

goo exits with 0 if all went well, 1 if something didn't, and 130 if it was stopped by Ctrl-C.
