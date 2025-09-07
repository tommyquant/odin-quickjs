# odin-quickjs

[Odin](https://odin-lang.org/) bindings for [QuickJS-NG](https://quickjs-ng.github.io/quickjs/).

The majority of the binding code was generated using [odin-c-bindgen](https://github.com/karl-zylinski/odin-c-bindgen).

## Installation

First, clone this repository. A good place to put it would be Odin's `shared` directory for easy access.

```sh
cd path/to/odin/shared
git clone https://github.com/tommyquant/odin-quickjs
```

Next, you'll need to build QuickJS as a static library so that Odin can link to it. This repository already contains QuickJS-NG's source code as an [amalgamated C file](https://quickjs-ng.github.io/quickjs/building#amalgamated-builds) for easy building.

> **Note:** The amalgamated C file was built manually from commit [b5dea9c322493095ac0a3631ba444915e176c36f](https://github.com/quickjs-ng/quickjs/tree/b5dea9c322493095ac0a3631ba444915e176c36f) (the latest commit at the time of writing this) on main. We use this version because the amalgamated build from the 0.10.1 release would not compile.

### Building on Windows

Open **x64 Native Tools Command Prompt for VS 20XX** and run:

```sh
# Optional: add -Z7 flag for debug info
cl src/quickjs-amalgam.c -Foquickjs -c -O2 -experimental:c11atomics -std:c11 -DQJS_BUILD_LIBC
lib quickjs.obj
```

### Linux

TBD. Open a PR to add build instructions!

### MacOS

TBD. Open a PR to add build instructions!

## API changes

There are a few changes to the API to make it easier to work with in Odin:

- Functions with `flags` parameters take enums/bit sets instead of `int`
- Added helper procedures to make `JSValue`s such as `MakeNull()`. These were originally `#define`s which can't be replicated in Odin.
