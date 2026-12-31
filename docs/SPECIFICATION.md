## File Format

- Monolith files use the `.mn` extension.
- Source files are UTF-8. Any other encoding is rejected. A UTF-8 BOM at the beginning of the file is ignored.
- Accepted line endings are `\n` and `\r\n`. A lone `\r` anywhere in the file is treated as an error.
- A literal tab (`U+0009`) anywhere in a source file is a compile-time error. Use `\t` to represent a tab in string and character literals.
- Unicode direction control characters (`U+202A`–`U+202E`, `U+2066`–`U+2069`) are a compile-time error anywhere in the source file.

## Comments

- Comments start with `#` and continue until the end of the line. There is no multi-line comment form. 

## Indentation

- Lines are indented using the space character `U+0020`.
- Blank lines and comment-only lines are ignored, regardless of indentation.

## Identifiers

- Identifiers can contain `a-z`, `A-Z`, `0-9` and `_`. They cannot start with `0-9`.
- Identifiers are case-sensitive.
- The single character `_` cannot be used as an identifier.
- The following words are reserved:
    `and`, `any`, `as`, `break`, `case`, `catch`, `comptime`, `const`, `continue`, `defer`, `else`, `enum`, `errdefer`, `error`, `external`, `false`, `fn`, `for`, `if`, `import`, `in`, `inline`, `instance`, `many`, `match`, `noop`, `null`, `or`, `orelse`, `private`, `public`, `return`, `Self`, `struct`, `test`, `true`, `try`, `typeclass`, `undefined`, `unreachable`, `var`, `void`, `while`, `with`.
    A reserved word can be used to name a non-nested function, struct, enum or error set. The declaration cannot be referred to directly by that name. Use a path (see 14/01–25 Modules).
- `module` and `parent` are ordinary identifiers but can't be used as path prefixes (see 14/01–25 Modules).

## Built-In Types

### Primitive Types

- **Signed integers**
  `i8`, `i16`, `i32`, `i64`, `i128` and `isize`.\
  `isize` has the target's pointer size. All use two's complement.
- **Unsigned integers**
  `u8`, `u16`, `u32`, `u64`, `u128` and `usize`.\
  `usize` has the target's pointer size.
- **Floating point numbers**
  `f16`, `f32`, `f64` and `f128`.\
  All use IEEE 754 binary formats.
- **Booleans**
  A `bool` is `true` or `false`.
- **Void**
  `void` represents the absence of a result. Its size is zero. It can be used wherever a type is expected, except in `*[many]void`.

### Array Types

- `[N]T` is an array of `N` elements of type `T`. The elements are stored contiguously in index order.
- The length `N` is a `usize` known at compile time. It can be zero.
- `[_]T` denotes an array whose length is inferred from the initial value. It can be used in `const` and `var` declarations. An initial value without a length is a compile-time error.
- In nested arrays, only the outermost length can be inferred.

### Pointer Types

- `*T` is a pointer to a single value of type `T`.
- `*[N]T` is a pointer to an array of `N` elements of type `T`.
- `*[many]T` is a pointer to any number of elements of type `T`. It carries no length.
- A slice `*[]T` has the layout of an `external struct` with a `*[many]T` pointer followed by a `usize` length.
- `*void` is a pointer to an unknown type.
- A pointer cannot be `null` or hold address 0. It can be `undefined` (see 08/27–28 Undefined).
- `const(*T)`, `const(*[N]T)`, `const(*[many]T)` and `const(*[]T)` are read-only pointer types. A read-only pointer cannot be used to modify its target.

### Optional Types

- `?T` holds either a value of type `T` or `null`.

### Tuple Types

- A tuple is a fixed-length sequence of values whose types may differ.
- A tuple type is a comma-separated list of element types enclosed in brackets. `[]` is the empty tuple type.
- Two tuple types are identical if their element types are identical and in the same order.
- A tuple type can span multiple lines and may have a trailing comma.

## Structs

### Declarations

- A struct is a type with zero or more named fields.
- `struct Name` declares a struct. Its fields, nested types and functions form an indented block. The block is omitted when empty.
- A named struct can be declared at module level or as a nested type inside a struct or enum.
- Each struct declaration defines a distinct type, even when the fields match.
- Fields, enum cases, functions and nested types in the same block must have distinct names.
- `Self` names the innermost enclosing struct or enum.
- A function can return an unnamed struct with `return struct` or `return inline struct`. The same arguments give the same type (see 18/23–24 Functions Returning Types).

### Nested Types

- A nested type can be named directly within its enclosing block. Outside that block, its path must include every enclosing type, with `::` between names.
- In an unnamed struct, nested types can use the enclosing function's parameters. Different arguments to that function produce distinct nested types.

### Fields

- `name: T` declares a field of type `T`.
- `name: T = value` sets a default value. The default must be known at compile time.
- A struct accesses its own `private` fields directly. Outside the struct, `value.private.field` is required.
- The compiler may reorder fields in ordinary structs. Structs marked `external` preserve declaration order.
- An ordinary struct can contain a pointer to its own type. No struct can contain a value of its own type, directly or indirectly.

### Inline Structs

- `inline struct` declares a struct with exactly one field.
- An inline struct is stored, passed and returned exactly like its field.
- The struct and its field are distinct types with no implicit conversion between them.
- An inline struct cannot appear in its own field type, even through a pointer or another inline struct.

### External Structs

- `external struct` uses the target platform's rules for alignment and padding.
- An external struct cannot be `inline` or declare `private` fields.
- Each field and array element must have a defined external layout.\
  An optional qualifies when its value is a pointer represented by a single address.
- An `inline` struct has the external layout of its field.

### Methods

- A function in a struct or enum is a method if its first parameter's type is written `Self`, `*Self` or `const(*Self)`.
- When `name` is a method, `value.name(arguments)` passes `value` as the first argument, called the receiver. When `name` is a function pointer field, the call passes no receiver.
- When a method takes `*Self` or `const(*Self)`, the receiver's address is passed automatically.
- A method called on a single pointer automatically dereferences it once when needed.

### Calling Functions Through a Type

- `Type::name(arguments)` calls a function declared inside a struct or enum.
- `::name(arguments)` omits the type name when it can be inferred from the surrounding code (see 10/73–78 Type Inference). This form cannot call a method.

## Enums

### Declarations

- An enum is a type with one or more named cases. Each value belongs to one case.
- `enum Name` declares an enum. Its cases, nested types and functions form an indented block.
- An enum can be declared at module level or as a nested type inside a struct or enum.
- A case declaration consists of a name, optionally followed by `: T` to specify the type of its value.
- An enum can contain a pointer to its own type. No enum can contain a value of its own type, directly or indirectly.

### Case Literals

- `Enum::Case` constructs a case without a value. `Enum::Case { value }` constructs a case with a value. For a tuple, the braces enclose its elements directly.
- `::Case` and `::Case { value }` omit the enum name when it can be inferred from the surrounding code (see 10/73–78 Type Inference).

## Literals

### Numeric Literals

- A numeric literal can have a type suffix. Without a suffix, the surrounding code supplies the type (see 10/07–08 Operand Types).
- A numeric type suffix must match the type required by the surrounding code.
- A single `_` can separate adjacent digits, including exponent digits, or the last digit and a type suffix.
- The integer part of a decimal literal cannot have leading zeros. Leading zeros are allowed after a base prefix and in an exponent.

### Integer Literals

- Integer literals are decimal by default. The prefixes `0x`, `0o` and `0b` select hexadecimal, octal and binary respectively.
- An integer literal must fit its type after applying any leading `-` (see 10/23–29 Arithmetic Operators).

### Floating-Point Literals

- Floating-point literals are decimal and include a decimal point, an exponent, a floating-point type suffix or any combination of the three.
- A decimal point requires at least one digit on each side.
- An exponent starts with `e` or `E`, followed by an optional `+` or `-` and one or more decimal digits.
- Floating-point literals round to the nearest representable value, with ties to even. A literal that rounds to infinity is a compile-time error.

### Character and String Literals

- A character literal encloses one ASCII character in single quotes. It represents the character's ASCII code as an unsuffixed integer literal.
- A string literal encloses text in double quotes on one line. Its type is `const(*[]u8)` and its contents are encoded as UTF-8.
- Character and string literals support `\n`, `\t`, `\\`, `\'`, `\"`, `\r` and `\0`.
- In a string literal, `\u{...}` encodes a Unicode scalar value written as one to six hexadecimal digits.

### Braced Literals

- Braced literals enclose comma-separated elements or fields in `{` and `}`.
- For arrays, tuples and structs, the type precedes the braces. It can be omitted when inferred from the surrounding code (see 10/73–78 Type Inference).
- A braced literal can span multiple lines and may have a trailing comma.

### Array Literals

- Array elements are given in order. Their count must match the array length and each value must match the element type.
- In `[_]T`, the number of elements in the literal determines the array length.

### Slice Literals

- A nonempty slice literal creates a read-only slice. Its elements must be known at compile time.
- `{}` creates an empty slice when a slice type is expected.

### Tuple Literals

- A tuple literal supplies one value for each element, in order. Each value must match the corresponding element type.
- A tuple literal without a specified or inferred type takes its type from its elements, whose types must be independently known.

### Struct Literals

- Each entry names a field of the struct. `name = value` sets the field `name` to `value`.
- A field written as `name` stands for `name = name`. Both forms can appear in the same literal.
- Fields can appear in any order, at most once each. Every field without a default is required. Additional restrictions apply to private fields (see 15/01–07 Privacy).

### Undefined

- `var name: T = undefined` leaves a variable of type `T` uninitialized. Other uses of `undefined` are compile-time errors.
- Reading undefined memory is illegal behavior.

## Variables and Constants

### Declarations

- `const name = value` declares a constant whose value, fields and elements cannot be modified.\
  `var name = value` declares a variable that can be modified.\
  An optional `: T` after the name specifies the type.
- The type is inferred from the initializer unless specified. An initializer with no type of its own, such as an unsuffixed numeric literal, requires an explicit type.
- At module level, `var` is not allowed and `const` requires a value known at compile time. Local constants can be initialized at run time.
- A constant can hold a writable pointer or slice. The values it points to can still be modified.

### Scope and Usage

- A local declaration can shadow any visible name, even in the same block. Its initializer still sees the previous declaration.
- Each local constant and variable must be used or explicitly discarded (see 11/12–14 Discards).
- Declaring a `var` that is never modified is a compile-time error.

### Tuple Destructuring

- A destructuring declaration initializes each name on the left of `=` from the tuple element at the same position on the right.
- A nonempty, comma-separated list in braces replaces the single name. The list must have one entry per tuple element and may end with a comma.
- `_` discards the corresponding element.
- A plain name receives a copy of its element.
- `*name` takes the address of its element (see 10/62–68 Pointer Operations).
- In a `var` destructuring declaration, modifying one variable is sufficient.

## Expressions

### Operator Precedence

- Operators bind in the following order, from strongest to weakest:
    1. Postfix: calls, indexing `a[i]`, slicing `a[i..j]`, field access `a.b`, dereference `a.*`
    2. Prefix: `-`, `!`, `~`, `&`, `try`
    3. `*`, `/`, `%`
    4. `+`, `-`
    5. `<<`, `>>`
    6. `&`
    7. `^`
    8. `|`, `||`
    9. `!` between an error set and a type, e.g. `ParseError || FileError!Token` is `(ParseError || FileError)!Token`
    10. `orelse`, `catch`
    11. `==`, `!=`, `<`, `<=`, `>`, `>=`
    12. `and`
    13. `or`
- Operators on the same level are left-associative. Operands and arguments are evaluated left to right. Comparisons cannot be chained, e.g. `a < b < c` is a compile-time error.
- Parentheses group an expression.
- Inside any open `(`, as inside `{`, a line break does not end the statement, and the closing `)` says where it ends. This holds for every pair of parentheses, including those around a grouped expression, a call's arguments, a function's parameters, the arguments of a function that gives a type, `const(...)`, and a function type's parameters. It also holds for parentheses after `if`, `while`, `for` or `case` when the statement follows on the same line. A line can break between any two tokens inside them, blank lines and lines that hold only a comment are allowed, and indentation inside them carries no meaning. After the closing `)` the statement goes on as on any line, e.g. `const home = try (`, `process::environment::variable("HOME") orelse ""` and `).to(Path)` on three lines, `try filesystem::create_directory(`, `directory,`, `{ create_ancestors = true },` and `)` on four, or `fn create(`, `path: Path,`, `options: Options,` and `) -> Error!void` before the function's block.
- A `(` without its `)` is a compile-time error at the `(` when the file ends inside it or the error it leads to is on a later line, e.g. `run(` with `stop()` on the next line.
- A range, `start..end` or `start..`, is a whole expression: `..` binds weaker than every operator, and a range cannot be an operand, e.g. `0..count + 1` ends at `count + 1`.

### Operand Types

- Unless stated otherwise, both operands of a binary operator must have the same type.
- An unsuffixed literal takes its type from the surrounding code. As an operand, it takes the type the operator requires, e.g. `pointer + 1`, otherwise the type of the other operand, e.g. `count + 1`.

### Implicit Conversions

- A pointer, including a slice, converts implicitly to its read-only form. The reverse is a compile-time error.
- A pointer to an array converts implicitly to a slice of the same element type. The array length becomes the slice length. A read-only pointer gives a read-only slice.
- A writable pointer converts implicitly to `*void` or `const(*void)`. A read-only pointer converts only to `const(*void)`. Neither conversion applies to slices or function pointers.
- An optional containing a pointer or slice converts implicitly to an optional containing its read-only form. The reverse is a compile-time error. No other implicit conversion applies to the value inside an optional.
- The read-only conversion does not apply to a pointer or slice inside multiple optionals, a result, a tuple, an array or another pointer.

### Number Conversions

- Numeric conversions must be explicit. `mn::convert(T, value)` converts a number to type `T`, preserving its value if `T` can represent it exactly.
- Converting an integer to an integer type that cannot hold its value is illegal behavior. When the value is known at compile time, it is a compile-time error.
- `mn::truncate(T, value)` converts an integer to a smaller integer type `T`, keeping only its low bits.
- An integer converted to a float, and a float converted to a smaller float, round to the nearest representable value, ties to even. A float beyond the smaller type's largest finite value becomes an infinity.
- A float converted to an integer rounds toward zero. A NaN, an infinity, or a value the integer type cannot hold is illegal behavior.

### Pointer Casts

- `mn::cast(P, pointer)` converts a pointer to the pointer type `P` without changing its address. It can change the target type or switch between `*T` and `*[many]T`. The source and destination can each be a data pointer or a function pointer. Casting a function pointer does not change the function's signature. Calling through a cast pointer is illegal behavior if it points to data or its signature differs from the function's.
- A cast can remove `const`. Writing through the resulting pointer to memory that cannot be modified is illegal behavior.
- Casting to a data pointer is illegal behavior if the address is not a multiple of the target type's alignment.
- `mn::align(pointer, alignment)` moves a `*[many]T` forward to the next address that is a multiple of `alignment`. An alignment that is not a power of two is illegal behavior.

### Arithmetic Operators

- `+`, `-`, `*` and `/` work on integers and floats. `%` works on integers.
- A prefix `-` negates signed integers and floats. Negating an unsigned integer is a compile-time error.
- Integer division rounds toward zero. `%` gives the remainder of that division, which is either 0 or has the sign of the left operand, e.g. `-7 % 3` is `-1`.
- The remainder of the most negative value of a signed type divided by `-1` is 0.
- Integer overflow and division or remainder by zero are illegal behavior. When the operands are known at compile time, they are compile-time errors.
- `mn::math::add_wrapping`, `mn::math::subtract_wrapping` and `mn::math::multiply_wrapping` take two integers of the same type. The result has that type and wraps on overflow.
- Float operations follow IEEE 754, e.g. dividing a nonzero value by zero gives an infinity, and `0.0 / 0.0` gives NaN.

### Comparison Operators

- `==` and `!=` work on numbers, `bool`, types, pointers, arrays whose elements support them, optionals whose values support them, and enums and error sets whose values support them. Arrays are equal when all their elements are equal. Optionals are equal when both are `null` or both hold equal values. An optional can be compared with `null`, and a result with an error.
- Two types are equal when they are the same type, e.g. `T == i32`.
- Slices cannot be compared with `==` and `!=`, since a slice points to its elements.
- Two enum values, or two errors, are equal when they are the same case and their values are equal. An error can be compared with a value of an error set combined from its set, e.g. `failure == ParseError::MissingEnd`.
- A result is equal to an error when it holds that error, and not when it holds another error or a value, e.g. `if (result == filesystem::Error::NotFound) return`. The error is compared with the result's error as two errors are, so it can be of a set combined from the result's set or one the result's set is combined from, and it is written with its set, not with a leading `::`. The result's value is never compared, so its type can be any type, e.g. a slice, a struct or `void`. Either side can be the result.
- A result whose error set has no cases cannot be compared with an error, since it never holds one, so `==` would always be false and `!=` always true, e.g. `count() == ParseError::MissingEnd` for a `fn count -> !usize` that returns no error. This holds for a written set, e.g. `error Never`, and an inferred one alike.
- Two results cannot be compared, and neither can a result and a value of its value type.
- `<`, `<=`, `>` and `>=` work on numbers and `*[many]T`s.
- A comparison gives a `bool`.

### Logical Operators

- `and`, `or` and `!` work on `bool`.
- `and` and `or` evaluate their right operand only when needed.

### Bitwise Operators

- `&`, `|`, `^` and `~` work on integers.
- `<<` and `>>` shift the left operand by the right operand, a `usize`.
- A shift has the type of its left operand. An unsuffixed literal on the left takes its type from the surrounding code, e.g. `const mask: u32 = 1 << n`.
- Bits shifted out are discarded. Shifting never overflows.
- `>>` keeps the sign of signed integers.

### Field Access

- `value.field` selects a field, dereferencing a pointer once if needed.
- `array.length` is a read-only `usize` field that gives the array's length at compile time.
- `slice.length` is a read-only `usize` field that gives the slice's length.
- `slice.pointer` has type `*[many]T` for a writable slice and `const(*[many]T)` for a read-only slice. The field cannot be reassigned.

### Indexing

- `a[i]` gives the element at index `i` of an array, slice, `*[many]T` or tuple. Indices start at 0 and have type `usize`.
- Indexing a pointer to an array dereferences it automatically.
- An index outside the length of an array or slice is illegal behavior. An array index known to be out of bounds at compile time is a compile-time error. Indexing an array of length 0 is a compile-time error unless the index is the loop variable of a range known to be empty.
- When a loop variable indexes an array or a pointer to an array, a range end known to exceed the array length is a compile-time error. The check excludes ranges known to be empty, slices and indices computed from the loop variable.
- A tuple index must be known at compile time. Indexing a tuple type gives the type of the element at that index.
- Indexing a one-element tuple type written directly requires a trailing comma or parentheses around the tuple type.

### Slicing

- `a[i..j]` gives a slice from index `i` up to but excluding `j`. An omitted start defaults to 0. An omitted end defaults to the length.
- Arrays, slices and `*[many]T` pointers can be sliced. A `*[many]T` requires an explicit end.
- An array can be sliced only if it is a variable, constant, element or field.
- Slicing a pointer to an array slices the array.
- Slicing gives a read-only slice if the elements cannot be modified.
- A bound outside the length, or a start after the end, is illegal behavior.

### Pointer Operations

- `&value` gives a pointer to a variable, constant, parameter, element or field. The pointer is read-only if the value cannot be modified. Applied to a function name, `&` gives a function pointer (see 12/11–16 Function Types and Pointers). A string literal can be passed by address to a read-only pointer parameter or receiver. Applying `&` directly to a string literal is invalid. Other temporary values have no address.
- `pointer.*` gives the value a pointer points to. Slices cannot be dereferenced. A pointer to `void` cannot be dereferenced, indexed or moved.
- Reading or writing through a pointer to invalid memory, such as a dangling or `undefined` pointer, is illegal behavior.
- Pointer arithmetic requires a `*[many]T` whose element type has nonzero size.
- Adding or subtracting a `usize` moves the pointer forward or backward by that many elements.
- Subtracting two `*[many]T` pointers of the same type gives the number of elements between them as an `isize`.
- Pointer arithmetic that gives address 0 is illegal behavior.

### Optional Operations

- Wrapping a `T` in `?T` is explicit. Each call to `mn::some(value)` adds one optional layer.
  When the surrounding code supplies `?T`, the argument is checked against `T`. If `some` is not in scope, `some(value)` calls `mn::some` without an import.
- `value orelse unreachable` gives the value inside an optional without a test: it states that the optional is not `null`, and if it is, it is illegal behavior, e.g. `const card = found orelse unreachable` (see 11/89–94 Unreachable). Followed by an access, it is written in parentheses, e.g. `(found orelse unreachable).score`.
- `value orelse fallback` gives the value inside an optional, or `fallback` if the optional is `null`. `fallback` is evaluated only when needed.
- The fallback can itself be an optional, which makes the result an optional.

### Type Inference

- A type annotation, assignment target, field, parameter or function return type can supply the type of an expression. In a comparison, either operand can supply the other's type.
- A literal in braces can take its array, tuple, struct or slice type from the surrounding code.
- A leading `::` looks up the name in the inferred struct or enum. It cannot name an error. For optionals and results, lookup uses the underlying value type.
- When `::name(arguments)` resolves to `T::name`, the function must return `T` or `?T`. Either can be wrapped in a result (`E!T` or `E!?T`).
- If a type variable is already bound, `_` uses that type. Otherwise, the compiler infers `_` by matching the function's return type against the type required by the surrounding code. In `F(_)::name(...)`, inference uses the arguments to `name` instead (see 18/25–26 Type Constructor Inference).
- For a leading `::`, a type argument written as `_` or a declared type, inference continues through `try` and the left operand of `catch` or `orelse`.

## Statements

### Blocks

- A block is a sequence of statements, one per line, indented deeper than the line that opens it, e.g. `if count > limit` followed by an indented `trim(list)`. There is no `:` before a block.
- Only these lines can open a block: `fn`, `struct`, `enum`, `error`, `typeclass`, `instance`, `if`, `else`, `while`, `for`, `match`, `case`, and a line whose value is an `if`, a `match` or a `struct` without a name. A deeper line after any other line is a compile-time error. Lines continued inside open brackets are not affected.
- The block belongs to the statement that begins the line. When that statement cannot take a block, it belongs to the `if`, `match` or `struct` in its value, e.g. `const kind = match token` followed by its branches. A function whose body follows `=` has its body on the line, so the block belongs to the `if`, `match` or `struct` in that body, e.g. `fn is_whitespace(byte: u8) -> bool = match byte` followed by its branches.
- Before an indented block, `if`, `while`, `for` and `case` take the rest of the line without requiring parentheses, e.g. `while index < count`.
- A single statement can follow on the same line instead. Parentheses enclose everything between `if`, `while`, `for` or `case` and the statement, e.g. `if (byte_count == 0) return null`. The statement follows `else` directly, e.g. `else 20`, and a function's body follows `=`, e.g. `fn one -> u8 = 1`. `struct`, `enum`, `error`, `typeclass`, `instance` and `match` always take an indented block.
- A block cannot be empty. `noop` is a statement that does nothing, e.g. `while (running()) noop`.
- A name declared in a block can be used from its declaration to the end of the block.
- A statement that can never run is a compile-time error, e.g. one after a `return`. Conditions are not evaluated at compile time for this, e.g. `return 2` after `if (T == i32) return 1` can run.

### Calls

- A call can be a statement. A call whose result is not `void` must be used or discarded.
- `call() catch fallback` can stand as a statement when the call returns `E!void`. The call runs once. The fallback must give `void` or end the current path (see 13/11–13 Error Propagation).
- A comma after the last argument is allowed, e.g. `log(1, 2,)`.

### Discards

- `_ = value` discards a value, e.g. `_ = read_input(&buffer) orelse break`.
- Discarding a call that returns `void`, or a name that is used elsewhere, is a compile-time error.
- Discarding a result that can hold an error is a compile-time error, e.g. `_ = parse(text)`.

### Assignments

- `target = value` assigns a value to a variable, or to a field, element or dereference that can be modified.
- Assignment and passing by value copy struct fields, array elements or the enum case and its value.
- The target is evaluated before the value, e.g. `locate()` runs before `f()` in `locate().x = f()`.
- `target op= value` is the same as `target = target op value` for `+`, `-`, `*`, `/`, `%`, `&`, `|`, `^`, `<<` and `>>`, except that the target is evaluated once, e.g. `items[next()] += 1` calls `next` once.

### Return

- `return value` ends the function and gives its result. A function without a return type uses `return` without a value.
- In a function with a return type, the last line of the body can be an expression, which is the function's result, e.g. `fn add(a: i32, b: i32) -> i32` followed by an indented `a + b`. A `return` on the last line is also allowed.
- Reaching the end of a function's body gives `void`, so a path can end there only when `void` converts to the return type. Any other path must end with a `return` or with the body's last line giving the result. A path that never ends, such as an endless loop, needs none.
- In a function without a return type, the last line is a statement like any other.

### Defer

- `defer` followed by a call, an assignment or a discard runs it when the enclosing block ends, e.g. `defer allocator.free(items)`.
- A deferred statement runs when the block reaches its end or control leaves it through `return`, `break`, `continue` or `try`.
- Deferred statements run in reverse order of their `defer`.
- A deferred statement's expressions are evaluated when it runs, not when `defer` is reached. With `return value`, the value is evaluated before the deferred statements run.
- `errdefer` works like `defer`, but runs only when the block ends because the function returns an error.
- A deferred statement uses the allocator in effect where it is written (see 17/04–07 Setting the Allocator).
- A deferred statement cannot use `try`.

### If

- `if condition` followed by a block runs the block when the condition is true. The condition is a `bool`. On one line it is written `if (condition) statement`.
- `else` followed by a block runs it when the condition is false. It is on the line after the `if` block, at the same indentation as `if`.
- When an `if` block is on the same line as `if`, its `else` or `else if` can follow on that line, e.g. `if (strict) 10 else 20`. It belongs to that `if`.
- An `if` whose block is on the same line cannot be in the same-line block of another `if`, an `else` or a loop, unless it is inside brackets opened within that block, e.g. `if (ready) if (valid) start() else stop()` is a compile-time error, while `else (if (huge) 3 else 2)` and `if (ready) run(if (fast) 1 else 2)` are allowed. A same-line block of `fn` or `case` takes no `else`, so an `if` in it is allowed, e.g. `case (0) if (flag) 1 else 2`.
- An `if` used as a value that is written on one line can be part of any expression, e.g. `total + (if (bonus) 10 else 0)`. Its last block extends to the end of the line or to the closing bracket around it.
- An `if` can be used as a value, e.g. `const limit: u32 = if (strict) 10 else 20`, or as the last line of a function with a return type. Each block's value is the expression on its last line. An `if` used as a value needs `else`. When it starts after other code on a line, its `else` is on the line after its block, at that line's indentation.
- `else if condition` checks another condition when the previous ones are false, e.g. `if a` followed by `else if b` and `else`, each with a block.
- A condition that is known at compile time as a whole is evaluated at compile time, and only the block it chooses is checked and compiled, e.g. `if T == i32` in a function with a `type T` parameter or `if format[0] == '{'` in a function with a `comptime format: const(*[]u8)` parameter. Any other condition is evaluated at run time and every block is checked, e.g. `if T == i32 and flag` with a run-time `flag`.
- `if optional as name` runs its block when the optional is not `null`, with `name` holding its value, e.g. `if found as card`, or `if (found as card) show(card)` on one line. The name can be used only in the block.
- `as name` declares a constant and `as var name` a variable, e.g. `if found as var card` followed by `card.score += 1`.
- When the optional is a variable, a constant, a parameter, an element or a field, the name holds a copy of its value, so writing a name declared with `as var` leaves the optional unchanged. `as *name` holds a pointer to the value inside the optional instead, e.g. `if (found as *card) card.score += 1`.
- When the optional is the result of a call, the name is the value inside the result and nothing is copied, e.g. `while list.pop() as var element` followed by `element.deinit()` ends the element `pop` gave. `as *name` is a compile-time error there, since only a variable, a constant, a parameter, an element or a field has an address (see 10/62–68 Pointer Operations).
- `as { ... }` and `as var { ... }` destructure the tuple inside the optional as `const { ... }` and `var { ... }` do in declarations (see 09/08–13 Tuple Destructuring). Each element follows the same copy and pointer rules as the whole value.

### While

- `while condition` runs its block as long as the condition is true. On one line it is written `while (condition) statement`. The condition is a `bool`, evaluated before each run of the block.
- `while optional as name` runs its block as long as the optional is not `null`, with `name` holding its value, e.g. `while queue.pop() as job`. The optional is evaluated before each run of the block.
- `as var name`, `as *name` and names in braces work as in `if`, e.g. `while list.pop() as var element` or `while map.pop() as var { key, value }`.
- `else` runs its block when the condition is false, but not when the loop is left with `break` or `return`. It is on the line after the `while` block, at the same indentation as `while`. Its block is not part of the loop, so `break` and `continue` in it act on an enclosing loop.

### For

- `for name in sequence` runs its block once for each element of the sequence, in order, with `name` holding the element. On one line it is written `for (name in sequence) statement`, e.g. `for (card in cards) total += card.value`. A sequence is an array, a slice, a pointer to an array, a range or a value whose type has an instance of `mn::iterator::Iterable`.
- `for` over a tuple is a compile-time error, whatever its names are and whatever the tuple holds, e.g. `for value in values` or `for { one, two } in { first, second }` with a tuple.
- `start..end` is a range of the `usize` values from `start` up to, but not including, `end`, e.g. `for index in 0..count`. `start..` is a range without an end. A start after the end is illegal behavior.
- A `for` range with equal bounds runs zero iterations. If both bounds are known at compile time, `start > end` is a compile-time error. `comptime for index in start..end` requires both bounds to be known at compile time. The compiler expands and type-checks the block separately for each value of `index`. The block can contain run-time operations.
- A range is also a value of the type `mn::range::Range`, e.g. as an argument, and `Range` is `Iterable` through its cursor `mn::range::RangeCursor`, which holds the current position and the end and gives each `usize`.
- The typeclass `mn::iterator::Iterable(T, I)` gives a cursor of type `I` for a value of type `T` through its `iterator(value: T) -> I`, e.g. `instance(type T) Iterable(*[]T, SliceIterator(*[]T))`. The single instance of `Iterable` for the value's type decides `I`, so a call names only the value, e.g. `values.iterator()`. `for` over a value that is not an array, a slice, a pointer to an array or a written range calls `iterator` once, before the first run of the block, and goes over the cursor it gives. A value whose type has neither an instance of `Iterable` nor one of `Iterator` is a compile-time error.
- A cursor is a value whose type has an instance of the typeclass `mn::iterator::Iterator(I, E)`. Its `next(iterator: *I) -> ?E` gives the elements, each a value of type `E`, until it returns `null`, e.g. `instance Iterator(Countdown, u32)` with `fn next(countdown: *Countdown) -> ?u32`. The single instance of `Iterator` for the cursor's type decides `E`, so a call names only the cursor, e.g. `cursor.next()`. A cursor whose type has no instance of `Iterator` is a compile-time error at the `for`.
- A type with an instance of `Iterator` is `Iterable` as itself through `instance(type I: Iterator(I, E), type E) Iterable(I, I)` in `mn::iterator`, whose `iterator` gives the value it is given, e.g. `for count in countdown` with only `instance Iterator(Countdown, u32)`. The cursor is a copy, so the loop leaves the value it was given unchanged.
- A type's own instance of `Iterable` is used before the one in `mn::iterator`, since it is more specific (see 16/24–29 Instance Selection), e.g. `instance Iterable(Countdown, Countdown)` with `fn iterator(countdown: Countdown) -> Countdown = { count = countdown.count - 1 }` gives a cursor that starts one lower.
- A slice is `Iterable` without changing while it is gone over: `Iterable(*[]T, SliceIterator(*[]T))` gives an `mn::iterator::SliceIterator(*[]T)`, an inline struct whose one field `remaining` holds the part of the slice not yet gone over, and which gives a `*T` for each element, and `Iterable(const(*[]T), SliceIterator(const(*[]T)))` gives an `mn::iterator::SliceIterator(const(*[]T))`, which gives a `const(*T)`. A `for` over an array, a slice, a pointer to an array or a written range behaves as going through these iterators would, and counts its own position where it needs one.
- A cursor yields values of the type `E` specified by its `Iterator` instance. For a tuple, a single name receives the whole tuple and braces destructure it (see 09/08–13 Tuple Destructuring).
- An element that is a pointer, `*T` or `const(*T)`, is named with `*name` to keep the pointer, and with a plain `name` to copy the value out of it, e.g. `for *record in records` or `for value in numbers`. In braces the same holds for each element of the tuple that is a pointer, e.g. `for { *key, *value } in map.iterator()` or `for { key, value } in map.iterator()`. `*name` for an element, or an element of the tuple in braces, that is not a pointer is a compile-time error.
- The sequence is evaluated once, before the first run of the block. An array is not copied: the loop goes over the array itself.
- For an array, a slice or a pointer to an array, `*name` takes the address of the element. Braces destructure a tuple element (see 09/08–13 Tuple Destructuring).
- The names are constants and can be used only in the block.
- A name `_` leaves the element without a name, and the block cannot refer to it, e.g. `for _ in 0..3`.
- An unused name is a compile-time error.
- `else` runs its block when the sequence ends, but not when the loop is left with `break` or `return`. It is on the line after the `for` block, at the same indentation as `for`. Its block is not part of the loop, so `break` and `continue` in it act on an enclosing loop.

### Match

- `match value` runs the branch that fits the value. Its branches are in an indented block, each written `case` with one or more cases and a block, e.g. `case End` followed by an indented block, or `case (End) noop` on one line.
- `match` works on enums, error sets, results, optionals and integers.
- A `match` can be used as a value, e.g. `return match byte` followed by `case (' ', '\t') true` and `else false`. Each branch's value is the expression on its last line.
- Without a type expected from the surrounding code, every block of an `if` or `match` used as a value must give the same type, otherwise the type must be written, e.g. `const found: ?Card = match …`. A block that ends with `return`, `break`, `continue`, `unreachable`, `mn::panic` or `mn::comptime::error` gives no value and fits any type.
- A `match` can combine values of `T`, results of `T` and errors. The resulting `E!T` includes all errors from its branches. All branches must agree on `T`. A branch without a value requires `T` to be `void`. If all branches give errors from different sets, the result type must be explicit.
- `try match` can stand as a statement or supply the entire value of a declaration, assignment or `return`. The `match` block ends the statement.
- An enum pattern starts with the case name. If the case has a value, braces follow the name and enclose a name for the value, `*name` for its address or `_` to skip it. For a tuple, the braces enclose one entry per element (see 09/08–13 Tuple Destructuring). A trailing comma is allowed inside the braces.
- On an error set, a case is an error. A branch can name an error through its enum or error set, e.g. `case ParseError::MissingEnd`. This is needed when a combined error set has two cases with the same name.
- On a result, a case is an error, or the value's type, which takes the value, e.g. `case Token as token` for a `ParseError!Token`.
- On an optional, a case is `null`, or the value's type, which takes the value, e.g. `case Card as card` for a `?Card`.
- `as name` names the value and a value's type without `as` leaves it without a name. `as name` declares a constant and `as var name` a variable, as in `if`, e.g. `case Card as var card`.
- When the matched value is a variable, a constant, a parameter, an element or a field, the name holds a copy, and `as *name` holds a pointer to the value inside it instead. When it is the result of a call, the name is the value inside the result and nothing is copied, and `as *name` is a compile-time error, as in `if`. The same holds for the names in braces after a case of an enum.
- `as { ... }` and `as var { ... }` destructure a tuple as in `if` (see 09/08–13 Tuple Destructuring). `*name` is not allowed after `else`.
- On a result or an error set, `as name` in a case that is an error names the error, e.g. `case (NotFound as failure) failure` or `case NotFound as failure` before an indented block. Its type holds only that case and any data the case carries. `as *name` is a compile-time error there.
- On an integer, a case is a value known at compile time or a range, e.g. `case 0` or `case 3..10`. Cases cannot overlap.
- A branch with several cases separated by commas cannot name their values, e.g. `case (Name, End) noop`.
- The branches must cover every case exactly once. `else` as the last branch covers whatever is left, including a result's or an optional's value, e.g. `else noop` ignores a value and errors together. An `else` with nothing left is a compile-time error. A match on an integer needs `else` unless its cases cover every value of the type.
- `else (_ as name)` on one line, and `else _ as name` before an indented block, name whatever `else` covers, and `else _ as var name` declares it a variable. `name` has the smallest type that covers what is left:
  - On a result, some errors handled give a result of the value and the remaining errors, every error handled gives the value, the value handled gives the remaining errors, and nothing handled gives the same result type.
  - On an error set, it is the remaining errors.
  - On an optional, `null` handled gives the value's type. Otherwise it is the optional.
  - On an enum, it is the enum, and on an integer, the integer's type.
- When only `void` is left there is nothing to name, and a name is a compile-time error. `else _ as *name` is a compile-time error.

### Break and Continue

- `break` leaves the innermost loop. `continue` ends the current run of its block: a `while` evaluates its condition again, and a `for` goes on with the next element.
- A loop can have a label, written `@` and a name before `while` or `for`, e.g. `@outer while running`. `break @outer` and `continue @outer` act on that loop instead of the innermost one.
- A label cannot repeat the label of an enclosing loop. An unused label is a compile-time error.
- `break` and `continue` outside a loop are a compile-time error.
- `return`, `break` and `continue` are also expressions that never produce a value, so they can be used wherever a value is expected, e.g. `const input = read_input(&buffer) orelse break`. Code that can never run because of them is a compile-time error, e.g. `count + return 5`.

### Unreachable

- `unreachable` states that the point where it is written is never reached. Reaching it is illegal behavior, and nothing is checked when the program runs.
- It is a statement that ends its path, e.g. `if (count > 0) return count` followed by `unreachable` as the last line of a function that returns a value. A statement after it in the same block is a compile-time error.
- Like `return`, `break` and `continue`, it is also an expression that never produces a value, so it can be used wherever a value is expected and its type is the one expected there, e.g. `const card = found orelse unreachable`, `const handle = window.to(WindowHandle) catch unreachable` or `else unreachable` as the last branch of a `match`. Code that can never run because of it is a compile-time error, e.g. `add(unreachable, 1)`.
- It can be used outside a loop, in a function of any return type and in a deferred statement, since it leaves nothing.
- `value orelse unreachable` and `result catch unreachable` give the value without a test of the optional or the result (see 10/69–72 Optional Operations and 13/11–13 Error Propagation).
- Compile-time evaluation that reaches `unreachable` is a compile-time error that says unreachable code was reached, at the `unreachable`.

### Panic

- `mn::panic(message)` writes the source location and message to standard error and terminates the program immediately. The message has type `const(*[]u8)`.
- `mn::panic` requires no allocator. Pending `defer` and `errdefer` statements do not run.
- `mn::panic` ends the current path and can be used wherever a value is expected. Reaching it during compile-time evaluation produces a compile-time error with the message.

## Functions

### Declarations

- A function declaration starts with `fn`, the function name and a parenthesized parameter list. A function with no parameters can omit the parentheses.
- The return type follows `->`. If omitted, it is `void`.
- The function body is an indented block or follows `=` on the same line.

### Parameters

- `name: T` declares a parameter of type `T`. Parameter names must be unique. A trailing comma is allowed after the last parameter in a function declaration or function type.
- `_: T` declares an unnamed parameter. The function body cannot refer to it.
- Parameters, their fields and their elements cannot be modified. Values reached through a writable pointer or slice can still be modified.
- In a function with a body, named parameters must be used or explicitly discarded. `type` and `comptime` parameters may be unused.

### Arguments and Calls

- `name(arguments)` calls a function or function pointer. Each fixed parameter requires one argument, in declaration order. A call with no arguments uses `name()`.
- A `type` argument can be written as `_` if the compiler can infer it (see 10/73–78 Type Inference). Inferred types must satisfy the same constraints as explicit types.
- `_` cannot replace a value argument, including a `comptime` argument.

### Function Types and Pointers

- A function type is written like a function signature with the function and parameter names omitted.
- `const alias = name` gives a function another name at compile time.
- `&name` gives a pointer to a function. At run time, functions are stored and passed by address.
- If `F` is a function type, `*F` is its pointer type. `const(*F)` and `*[many]F` are invalid.
- Taking the address of a variadic function or a function with declared types or `type`, `comptime`, `any` or typeclass parameters is a compile-time error.
- A function whose address is taken cannot inherit the caller's allocator. If it needs that allocator, it must receive it as an explicit parameter (see 17/08–10 Allocator Requirements).

### External Functions

- `external fn` declares a function defined outside the program. The declaration has no body. External functions do not inherit the caller's allocator. Only an external function can end its parameter list with `...`, as in `external fn write_values(count: i32, ...)`. The fixed parameters may be omitted.
- An external function cannot declare a parameter as `any`, a typeclass or a pointer to a typeclass. A variadic declaration cannot have type or `comptime` parameters. A call may supply zero or more additional positional arguments. The compiler must be able to infer a concrete runtime type of nonzero size for each one. C's default argument promotions apply to these arguments. For example, `write_values(2, 7u8, 1.5f32)` passes the last two values as C `int` and `double`.
- Structs in parameter types, return types and variadic arguments must be `external`. This applies recursively, including through pointers and callback signatures. An `inline` struct counts as its field. The check stops at each `external struct`, whose fields are checked separately (see 06/19–22 External Structs).

### Inline Functions

- The compiler replaces each call to an `inline fn` with the function's body.
- An inline function cannot call itself directly or indirectly.
- An inline function cannot be used as a value or have its address taken.
- An external function cannot be inline.

### Compile-Time Functions

- The compiler evaluates each call to a `comptime fn` at compile time and replaces the call with its result. All arguments, including the receiver, must be known at compile time.
- A typeclass default and each instance implementation can specify `comptime` independently. A typeclass function without a body cannot specify `comptime`.
- A `comptime fn` cannot be `external` or `inline`. Its address cannot be taken.

### Nested Functions

- A nested function is declared as a statement in a block. Its name is visible from its declaration to the end of the block, including in its own body.
- A nested function can shadow any visible name. Its name cannot be a reserved word. Outside the standard library, the prefix `mn_` is reserved.
- A nested function can use the enclosing function's types, functions and compile-time values. It cannot capture run-time values from any enclosing function.
- Each instance of an enclosing function has its own instance of the nested function.
- A nested function inherits the allocator in effect at the call site (see 17/01–03 Current Allocator).
- A nested function cannot be `private`, `external` or `inline`.
- A nested function cannot have declared types or `type`, `comptime`, `any` or typeclass parameters.

### Lambdas

- A lambda is an anonymous function written as `fn(parameters) = expression`. Its parameter list can be empty or contain comma-separated names, with `_` for unnamed parameters.
  The surrounding code must supply a function pointer type, which determines the parameter types and return type.
- A lambda can use types, functions and compile-time values from enclosing functions. It cannot capture their run-time values.

### Entry Point

- The entry point `main` takes no parameters and returns `void`, `E!void` or `!void`.
- The entry point cannot be `private`, `external`, `inline` or `comptime`. It cannot be called or used as a value.
- If `main` returns an error, the program writes the case name to standard error and exits with a nonzero status.

## Errors

### Error Sets

- `error Name` declares an error set. Its cases form an indented block. An empty set has no block.
- An error set can be declared at module level or inside a struct or enum. Its block cannot declare functions or nested types.
- A case declaration consists of a name, optionally followed by `: T` to specify the type of its value.
- `E::Case` and `E::Case { value }` construct errors. The set name is required. For a tuple, the braces enclose its elements directly.
- `A || B` combines two error sets. Each case keeps its declaring set, so distinct cases can share a name.
- A value of error set `A` converts implicitly to error set `B` if `B` contains every case of `A`.

### Results

- `E!T` is a result containing either a value of type `T` or an error from `E`.\
    `E!void` has no value on success.
- A value of type `T` or an error from `E` converts implicitly to `E!T`.
- The success type of a result cannot be an error set.
- `A!T` converts implicitly to `B!T` if `B` contains every case of `A`.

### Error Propagation

- `try result` gives the success value or returns the error from the enclosing function. The function must return a result that covers all errors the operand can produce.
- `result catch fallback` gives the success value or evaluates `fallback` on failure. For `E!T`, the fallback must give a value of type `T` or end the current path.
- `result catch unreachable` asserts that the result succeeded. Failure is illegal behavior (see 11/89–94 Unreachable).

### Error Set Inference

- `!T` requests an inferred error set. It can appear only as the return type of a function with a body or a typeclass function.
- The compiler combines the error sets of results returned or propagated with `try`. Returning an error case directly adds its entire declaring set.
- Returning the remainder of a `match` or applying `try` to it adds just the unhandled cases (see 11/65–83 Match).
- The compiler infers a separate error set for each instance of a function with `type`, `comptime` or `any` parameters or declared types.
- When a typeclass function declares `!T`, each implementation also declares `!T`. A call uses the selected implementation's error set.
- The error sets of mutually recursive functions are inferred together.
- A function pointer's return type includes the function's inferred error set.

### Empty Error Sets

- A function declared with `!T` has an empty inferred error set if it returns no errors.
- When `E` is empty, `E!T` always succeeds.
- For an empty error set, `try` and `catch` give the success value without a runtime check. The fallback is never evaluated.

## Modules

### Module Paths

- Each `.mn` file defines a module. Its path is relative to the program directory, with `::` between names and no `.mn` extension.
- `module.mn` defines the module named by its containing directory's path. The program root cannot contain `module.mn`.
- A file `name.mn` and a directory `name/` cannot coexist in the same directory.
- A declaration in a directory's `module.mn` cannot share a name with a child module or directory.
- The program starts at `main` in the selected main module, usually `main.mn` (see 12/36–38 Entry Point).
- A program includes its main module and every module it references directly or indirectly through imports or paths in code.
- A reference to a missing module is a compile-time error.

### Top-Level Names

- Top-level declarations and imports must have distinct names within a module. Each name is visible throughout the module, even before its declaration.
- A top-level declaration can shadow any built-in type name except `void`.
- `import mn` makes built-in functions and standard library modules available under `mn::`. A program cannot have its own `mn.mn` or `mn` directory at the root. Outside the standard library, the prefix `mn_` is reserved.

### Imports

- `import path` uses the last segment of the path as the local name. Imports are written at module level and can name a directory, a module, a declaration or a nested type. Modules can import each other directly or indirectly.
- `import path as name` uses `name` instead of the last segment of the path. With or without `as`, the local name cannot be a reserved word, `module` or `parent`.
- Import paths start at the program root unless they are relative. Outside an `import`, a path to another module must start with an imported name, `module::` or `parent::` (see 14/17–21 Relative Paths).
- `import path::{ names }` imports each name as `path::name`. The group contains one or more comma-separated names, each with an optional `as` alias. It can span multiple lines and end with a comma.
- In a grouped import, `self` imports the path itself.
- Using `start..end` as a value automatically loads `mn::range`. Naming `Range` still requires an import. Using `start..end` directly as loop or slice bounds does not load the module.

### Relative Paths

- `module::` refers to the current module's declarations, child modules and directories.
- Each leading `parent::` moves up one level in the module path. In a directory's `module.mn`, the first step goes above that directory.
- A grouped import from the program root cannot include `self`, which would import the root itself.
- `parent::` is invalid in `main.mn`. A path cannot go above the program root.
- `module` and `parent` have their relative meanings at the start of a path before `::`. Elsewhere they are ordinary names.

### Public Imports

- `public import` makes a name available locally and lets other modules import it from the current module. It applies to every item in a group.
- A public import cannot name a private declaration anywhere in its path.
- A public import cannot give two different modules or declarations the same path.
- A publicly imported name cannot refer to itself, directly or indirectly.

## Privacy

- Declarations and fields are public by default. The `public` keyword is reserved for imports.
- `private` can precede a top-level declaration. In a destructuring declaration, it applies to every name.
- An instance is visible wherever its type and typeclass are visible.
- A module uses its own private declarations directly. In a path from another module, each private name requires its own `private::` prefix. An unnecessary `private` marker is a compile-time error.
- Outside the declaring module, a private method is called as `value.private.method(...)`.
- An import marks a private name with `private::`. The imported name is then used directly. In `path::private::{ names }`, every item must name a private declaration. The group cannot include `self`.
- In a literal outside the declaring struct, every private field must be supplied as `private.name = value` or `private.name`, even if it has a default (see 08/24–26 Struct Literals).

## Typeclasses

### Declarations

- A typeclass defines a set of public functions. An instance implements them for a given set of types or type constructors.
- `typeclass Name(...)` declares a typeclass with one or more parameters. Its functions, if any, form an indented block.
- `type T` takes a type. `type F(type)` takes a type constructor with one type parameter. `type F(type, type)` takes a constructor with two, and so on.
- A function without a body requires an implementation in every instance. A function with a body provides a default implementation.
- A default implementation can call functions of the typeclass, functions provided by its constraints and functions independent of its type parameters.

### Instances

- `instance Class(...)` declares an instance at the top level of any module. Its function implementations, if any, form an indented block.
- An instance defines the typeclass's functions and no others. Each implementation must match the declared signature after substituting the instance arguments (see 16/34–36 Read-Only Instances). Omitted functions use their defaults.
- A generic instance declares type parameters, `comptime` parameters or both in parentheses after `instance`.

### Constraints

- A typeclass constraint specifies which instances a type must have. Constraints can apply to declared types and type parameters.
- Every instance must satisfy its typeclass's constraints. Constraints joined by `and` must all be satisfied.
- For a single-parameter typeclass, `type T: Class` requires an instance of `Class(T)`. For a multi-parameter typeclass, the constraint specifies every argument, including `T` at least once.
- Typeclass arguments in a constraint can refer to enclosing type parameters and to parameters of the same declaration, including later ones.
- A generic function can call the functions of any typeclass that constrains `T`, directly or indirectly.

### Typeclasses as Parameter Types

- `value: Class` accepts a value of any type with an instance of `Class`. Each distinct argument type selects a separate function instance.
- A single-parameter typeclass is written without arguments. For multiple parameters, exactly one `_` stands for the type of the value. The remaining arguments follow the same rules as in 16/12 Constraints.
- `*Class` and `const(*Class)` require a pointer whose target type satisfies the constraint. Passing a pointer as `value: Class` requires an instance for the pointer itself.

### Function Calls

- A module must declare or import a typeclass to call its functions.
- `Class(T, U)::name(...)` specifies the instance to use. When the function arguments determine the instance, the call can be written as `Class::name(...)` (see 18/13–14 Type Variables).
- Type inference for a braced literal uses the instance determined by the other arguments.

### Methods

- A typeclass function is a method if its first parameter has type `T`, `*T` or `const(*T)`, where `T` is any type parameter of the typeclass (see 06/23–26 Methods).
- A pointer's own methods take precedence over its target's methods. If no method matches a value's type and one matches a pointer to it, the call passes the value's address (see 10/62–68 Pointer Operations).
- A typeclass method cannot share a name with a field of its receiver.
- A struct method takes precedence over a typeclass method of the same name. When several typeclasses provide the same method, the call must name the typeclass.

### Instance Selection

- An instance matches when its typeclass arguments fit the requested types and its constraints are satisfied.
- If no instance matches exactly, pointer and slice arguments can match the fallback types shown below.

  | Argument type | Exact match | Fallback |
  | --- | --- | --- |
  | `*T` | `*T` | `const(*T)` |
  | `const(*T)` | `const(*T)` | — |
  | `*[]T` | `*[]T` | `const(*[]T)` |
  | `const(*[]T)` | `const(*[]T)` | — |
  | `*[many]T` | `*[many]T` | `const(*[many]T)` |
  | `const(*[many]T)` | `const(*[many]T)` | — |
- Read-only matching applies to the outermost pointer or slice. Nested types and types selected by a `type` argument must match exactly.
- An instance is more specific than another if substituting for the other instance's parameters yields the first instance's typeclass arguments. Constraints do not affect specificity.
- Declaring two instances of the same typeclass with the same arguments is a compile-time error. Differences in parameter names or constraints do not distinguish the instances.
- When several instances match, one must be more specific than every other match. A missing required instance or an ambiguous match is a compile-time error.

### Type Inference

- Matching `F(T)` against an argument type infers both the type constructor `F` and its argument `T` when both are typeclass parameters.
- An instance infers a `comptime` parameter from a direct match in its typeclass arguments. Expressions that use the parameter are evaluated after inference.
- A declared type or an instance parameter that appears solely in a constraint is inferred from the unique instance satisfying that constraint.
- Every parameter of a generic instance must be determined by its arguments or constraints when the instance is used.

### Read-Only Instances

- An implementation can take `const(*T)` where the typeclass declares `*T` for a type parameter `T`.
- An instance is read-only if every method it implements with a declared `*T` receiver takes `const(*T)` instead. Its default methods then use `const(*T)` for those receivers too.
- A `*Class` parameter accepts a read-only pointer when the selected instance is read-only. Otherwise it requires a writable pointer.

### Built-In Instances

- Every tuple type has a built-in instance of `mn::reflection::Tuple`. Programs cannot declare instances of this typeclass.
- Code that depends on a parameter constrained by `mn::reflection::Tuple` or `mn::iterator::Iterable` is checked separately for each function instance.

### Fallback Instances

- In `mn::memory`, `instance(type T) Deinit(T)` and `instance(type T) Clone(T)` are fallbacks. They apply when no other instance matches.
- A fallback requires a type with no pointers or slices at any depth. This restriction includes function pointers.
- A fallback cannot be selected while any part of the type is an unresolved type parameter or an application of a type constructor parameter.

## Allocators

### Current Allocator

- An allocator is a value that provides operations to allocate, resize and free blocks of memory.
- A direct call implicitly passes the current allocator when the function requires it. This includes calls to typeclass functions resolved at compile time. `main` and top-level code have no default allocator.
- The built-in function `mn::memory::allocator()` returns the current allocator as `*A`, where `A` is the allocator's concrete type.

### Setting the Allocator

- To set the allocator in the current context, `with` takes a writable pointer `*A`. The type `A` must have an instance of `mn::memory::Allocator`.
- A `with` statement applies to the rest of its block, including nested blocks. The most recent `with` in scope takes precedence.
- The operand of `with` is evaluated once, even if no call uses the allocator.
- `mn::memory::None` is an allocator. Attempting to allocate, resize or free memory through it is a compile-time error.

### Allocator Requirements

- A call to `mn::memory::allocator()` requires a current allocator. This requirement passes up the call chain until a function supplies one.
- The compiler infers allocator requirements separately for each function instance. It follows recursive calls and ignores branches excluded at compile time.
- If no allocator is set, calling a function that requires one is a compile-time error. Code without a current allocator cannot allocate unless it explicitly obtains or supplies one.

## Compile-Time Evaluation

### Compile-Time Values

- Literals, types and `comptime` arguments are known at compile time. Expressions computed entirely from known values are also known at compile time.
- `type` is the type of all types. Types and values whose types contain `type` exist only at compile time.
- Module-level constants and expressions that determine a type must be known at compile time. A local `const` can be initialized at run time.
- A function evaluated at compile time gives the same result for the same arguments.

### Evaluation Rules

- A function can be evaluated at compile time even when some branches require run-time evaluation, provided those branches are not taken.
- External functions cannot be evaluated at compile time. Calling one where a compile-time value is required is a compile-time error.
- An uncaught error or illegal behavior during compile-time evaluation is a compile-time error.
- Exceeding the compiler's limit on evaluation steps or nested calls is a compile-time error.
- `mn::comptime::error(message)` ends the current block and stops compilation. In a function that must run at compile time, the error occurs when execution reaches the call. In other functions, it occurs when the call is checked. The message must be a `const(*[]u8)` known at compile time.

### Function Parameters

- `type T` takes a type as an argument.
- `comptime name: T` takes a value of type `T` known at compile time.
- `name: any` accepts a value of any type. Operations on the parameter are checked separately for each argument type. `any` is valid only as a parameter type.

### Type Variables

- Type parameter names must be unique within each parameter list. A type variable cannot shadow another type variable. If an enclosing scope defines `T` as a type variable, `type T` refers to it.
- All arguments for the same type variable must specify the same type, whether supplied explicitly or inferred.

### Declared Types

- `fn(type T) name(...)` declares a type `T` inferred from the call. The declaration adds no argument to the call.
- A declared type can be inferred from the argument types or from the return type required at the call site.
- A declared type can also be inferred from a typeclass constraint on another declared type or type parameter (see 16/30–33 Type Inference).
- When a parameter is a slice, its element type can be inferred from a pointer to an array.
- All inferences for the same declared type must agree. Implicit conversions apply to values after type inference.
- A declared type that remains unknown or ambiguous at the call site is a compile-time error.

### Function Instances

- Each distinct combination of these arguments and types selects a separate function instance.
  - The arguments to `type` and `comptime` parameters.
  - The types of arguments to `any` or typeclass parameters.
  - The function's declared types after inference.
- The compiler checks each instance separately. It checks code independent of the arguments and types even if the function is never called.

### Functions Returning Types

- A function returning `type` can define an unnamed struct with `return struct` or `return inline struct`. The indented block is omitted when empty. The struct can use local types in scope at the return statement.
- Repeated calls to the same function with the same arguments give the same unnamed struct type.

### Type Constructor Inference

- In `F(_)::name(...)`, the arguments to `name` determine each `_` in `F(_)`.
- Type arguments must be explicit when choosing which struct to return depends on a type argument being inferred.

### Reflection

- `mn::size(T)` and `mn::alignment(T)` return the size and alignment of `T` in bytes as `usize` values.
- `mn::reflection::length(T)` returns the number of elements in tuple type `T` as a `usize`.
- `mn::reflection::join(A, B)` returns the tuple type containing the elements of `A` followed by those of `B`.
- `mn::reflection::name(T)` returns the fully qualified name of `T` as a `const(*[]u8)` known at compile time. For an unnamed struct, the name includes the constructor and its arguments.
- `mn::reflection::has_instance(T, Class)` returns a compile-time `bool` indicating whether an instance of `Class(T)` matches (see 16/24–29 Instance Selection). `Class` must take a single type.
