## Test Declarations

- `test` followed by a text literal and an indented block declares a test at the top level of a module. A missing literal or block, or a test inside another declaration, is a compile-time error.
- Any module can declare any number of tests. Tests can share the same text.
- The text identifies the test in the report. A test has no name and cannot be called or referenced.
- A test has access to its module's imports and declarations, including private declarations.
- The compiler checks the block as a function body with no parameters and return type `!void`. It infers the error set. `try`, `return`, `defer`, `errdefer` and `with` work as in a function.
- The runner supplies a separate `mn::test::TrackingAllocator` to each test that needs an allocator. A test that supplies its own allocator wherever needed receives none (see Specification 17/08–10 Allocator Requirements).
- A test can select `memory::None` in place of its tracking allocator. The compiler rejects attempts to allocate, resize or free memory through it (see Specification 17/04–07 Setting the Allocator).
- Returning an error fails the test. A test that returns successfully or reaches the end of its block passes if its memory checks succeed (see 04/01–08 Execution and Reporting).
- A program build checks every test in its modules. A compile-time error in a test fails the build. The program executable excludes tests.

## Function Replacements

- `with path = replacement` replaces a function in a test. Neither function can be a `comptime fn`. The statement can appear at any depth in the test block. Using it outside a test is a compile-time error.
- The path can name a top-level function, a function declared in a type or an external function. A path to a module, type or constant is a compile-time error.
- The replacement is a function path or `value.name`, where `value` is a local constant or variable in scope in the test. `value.name` binds `value` as the first argument, by value or by pointer as in a method call. Any other form is a compile-time error.
- The signatures must match in type parameters, constraints, parameter types and return type, including the error set. The comparison excludes a bound first argument. The compiler compares generic types for each instance used. A mismatch is a compile-time error showing both functions and their signatures.
- The replacement applies to later calls in the block and its nested blocks. It also applies to every call they make, even in other modules or the standard library. A later replacement of the same function takes precedence until its block ends. Earlier calls, calls outside the block and other tests are unaffected.
- `with Typeclass(T)::name = replacement` selects the instance function for the given concrete types. The compiler resolves the instance parameters before comparing signatures. A generic or blanket instance keeps its original behavior for other types.
- Each type argument must be explicit. `_`, a missing instance or an unknown typeclass function is a compile-time error identifying the invalid target.
- Every call that selects the replaced instance function for those types uses the replacement, including method calls, qualified calls and calls in generic code.
- A `for` loop uses the replacements in effect at the loop for its implicit `iterator` and `next` calls and the functions they call.
- Inside the replacement and any function it calls, the replaced path refers to the original function. This lets a replacement call the original.
- A replacement that needs an allocator receives the allocator of the call it replaces. If that call has none, the compiler reports an error at the replacement.
- Replacements generate no code in program executables or in tests that use none.

## Test Discovery

- A test build includes every `.mn` file under the source directory, regardless of imports. Module paths are relative to that directory. The test runner neither requires `main.mn` nor calls `main`. A test build loads library modules through imports and automatically loads `mn::test` when a module declares a test.
- If the test directory is distinct, it contributes every `.mn` file beneath it. Each module path starts with the last component of the test directory and continues with the file's relative path. If both directories are the same, each file defines a single source module.
- Modules in the test directory import source modules by their usual paths and other test modules by their prefixed paths. Access across module boundaries follows the usual privacy rules (see Specification 15/01–07 Privacy).
- For a distinct test directory, its last component must be a valid module name. A top-level source module or directory with that name is a compile-time error identifying the conflict.
- The runner executes tests from the source and test directories. Tests in imported library modules run when the library itself is the source directory.

## Execution and Reporting

- The runner executes tests one at a time in module path order, then in declaration order within each file. A failed test does not stop the remaining tests.
- The runner writes results to standard error. Each file with tests starts with its path. A blank line separates files.
- Before running each test, the runner writes four spaces and the test text without quotation marks. On success it ends the line. On failure it appends two spaces, `failed:`, a space and the error name before ending the line.
- The runner checks each test's tracking allocator after all deferred statements have run. A returned error takes precedence over allocator faults. Otherwise the first recorded fault fails the test. If there is no fault, any live allocation fails the test with `Leaked`.
- The runner releases the tracking table and any remaining allocations after the check. Tests without a tracking allocator skip this check.
- When `try expect(condition)` fails, the report shows the test text and `Failed`. It omits the location of the assertion and the compared values.
- A blank line separates the results from the counts of passed and failed tests. With no tests, the runner writes just the counts.
- Output from the tests themselves goes directly to the streams they write to. The test executable exits with status `1` if any test failed and `0` otherwise.
