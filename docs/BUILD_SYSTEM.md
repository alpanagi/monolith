## Compiler Commands

- The compiler accepts four command forms. Brackets mark optional arguments.
  - `monolith init`
  - `monolith build [<command>]`
  - `monolith build <file.mn> [--output <path>] [--library <name>]...`
  - `monolith test [<directory>] [--source <directory>] [--library <name>]...`
- Options follow the file or directory in any order. `--output` and `--source` each occur at most once. `--library` can repeat. An invalid command, unknown option or missing option value produces an error showing the four forms.
- `monolith init` takes no arguments. It creates `source/main.mn` containing `fn main = noop` and a root `build.mn` that adds a default executable and test suite. If `.gitignore` is missing, it creates one containing only `/build/`. It leaves existing files and directories untouched. If any entry named `source` or `build.mn` exists, the command reports it and makes no changes.
- `--library <name>` links a program or test executable with a system library. The linker receives each `-l<name>` after the program's code, in command line order.

## Build Scripts

- A project can describe its build in `build.mn` in the current directory. Its entry point is `fn build(build: *mn::build::Build) -> !void`. The function adds executables, shared libraries, test suites and named commands to the supplied `Build` (see Standard Library 21/01–12 Build).
- The compiler builds and runs the script with the standard library's runner. The runner creates a `Build`, calls `build` and writes the description for the compiler. The compiler then performs the requested work. The script itself starts no tools.
- The runner supplies `mn::memory::Arena(mn::memory::Heap)` through `with` and releases the arena after writing the description. Allocations made through that arena need no individual `deinit` or `errdefer` in the script.
- The script program includes the `build` module from `build.mn`, the runner and their library imports. It cannot import project source modules. The generated `build` directory does not define a module or conflict with `build.mn`, even if it contains `module.mn`.
- The compiler writes script output to `build/script`. Executable, library and test builds preserve this directory.
- Compilation errors point to their location in `build.mn`. If `build` returns an error, the runner writes the error name to standard error and the compiler reports the failure in `build.mn`. Neither failure runs any requested build, test or command.

## Building Programs

- `monolith build <file.mn>` uses the file as the main module and its directory as the program directory. An argument ending in `.mn` always selects a file and bypasses `build.mn`. The default executable path is `build/<module>`, using the file name without `.mn`.
- `--output <path>` sets the executable path relative to the current directory. Generated code stays in `build`.
- `monolith build` requires `build.mn`. It builds executables first, then shared libraries, in registration order within each group. Executables go to `build/<name>` and shared libraries to `build/lib<name>.so`. The build stops at the first failure and preserves earlier outputs from the same run. Named commands run separately.
- `monolith build <command>` requires `build.mn` and runs the named command in the current directory with the compiler's standard streams. The compiler returns the command's exit status. An unknown command, a failure to start or termination by a signal produces an error naming the command.

### Shared Libraries

- A shared library needs no `main`. Its build script must select at least one function or module. A selected module may have no public functions. Paths start at the library's source directory, use `::` between segments and can follow public imports.
- `expose_function` selects one public function definition. `expose_module` selects the module's public function definitions, including those available through `public import`. It does not descend into other modules.
- A function's name in the selected module becomes its symbol name. A public import with `as` uses the alias. A symbol cannot name two different functions or conflict with an `external fn` declaration.
- An exposed function must satisfy the signature rules for external functions (see Specification 12/17–19 External Functions). It cannot inherit an allocator from its caller. Selecting `main`, an `inline` function, a `comptime` function or a generic function is a build error.

## Running Tests

- With `build.mn` present, `monolith test` without arguments runs the script and then builds and runs each registered test suite in order. Each suite specifies its source directory, test directory and libraries. A script that adds no suites is an error.
- The compiler continues to the next suite even if a suite fails to build or a test fails. The compiler exits with status `1` if any suite failed and `0` otherwise.
- If `build.mn` is absent or the command includes a directory or option, `monolith test` builds and runs a single test executable directly. It skips the script (see Testing 03/01–05 Test Discovery).
- The positional directory selects the test directory, which defaults to `tests`. The source directory is the value of `--source`, otherwise the positional directory, otherwise `source`.
- The source directory and any test directory named on the command line must exist. A missing directory is reported by name. The default `tests` directory and a script's test directory may be absent, in which case the runner uses the source directory alone.
- Test builds write to `build/tests` and produce `build/tests/test`. They preserve the rest of `build`. Executable and library builds preserve `build/tests`.
- A successful test build runs the executable with the compiler's standard output and standard error. A direct invocation returns the executable's exit status. A failed build skips execution. A failure to start or termination by a signal produces an error naming the executable.
