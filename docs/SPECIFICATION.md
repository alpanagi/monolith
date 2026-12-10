## File Format

- Monolith files use the `.mn` extension.
- Source files are UTF-8. Any other encoding is rejected. A UTF-8 BOM at the beginning of the file is ignored.
- Accepted line endings are `\n` and `\r\n`. A lone `\r` anywhere in the file is treated as an error.
- `Tab` characters are not supported anywhere in the source file. Any instance of a `tab` character is a compile-time error.
- Unicode direction control characters (`U+202A`–`U+202E`, `U+2066`–`U+2069`) are a compile-time error anywhere in the source file.

## Comments

- Comments start with `#` and continue until the end of the line. There is no multi-line comment form. 

## Indentation

- Lines are indented using only the space character `U+0020`.
- Blank lines without indentation are ignored.
- Lines that contain only indentation and/or comments are ignored.

## Identifiers

- Identifiers are allowed to contain only the following characters: `a-z`, `A-Z`, `0-9`, and `_`. They must not start with `0-9`.
- Identifiers are case-sensitive. By convention a capital letter names a shape: a type, a type constructor or a case, e.g. `Token`, `ArrayList(u8)` and `Token::Number`. A case with a value is a shape with parts, and a case without one is a marker whose type is its only value, as a struct without fields is, so every case of an enum and of an error set starts with a capital letter and capitalizes each word after the first instead of separating it, e.g. `Mode::Read`, `filesystem::Error::NotFound` and `File::Kind::SymbolicLink`. A lowercase name in a pattern is a name the pattern binds, e.g. `digits` in `case Number{ digits }`. The compiler does not check the convention.
- The single character `_` is reserved and cannot be used as an identifier by the user.
- The following identifier names are reserved and cannot be used as identifiers by the user:
    `and`, `any`, `as`, `break`, `case`, `catch`, `comptime`, `const`, `continue`, `defer`, `else`, `enum`, `errdefer`, `error`, `external`, `false`, `fn`, `for`, `if`, `import`, `in`, `inline`, `instance`, `many`, `match`, `noop`, `null`, `or`, `orelse`, `private`, `public`, `return`, `Self`, `struct`, `test`, `true`, `try`, `typeclass`, `undefined`, `unreachable`, `var`, `void`, `while`, `with`
- A reserved name can be the name of a function, struct, enum or error set, and a name after `::`, e.g. `fn match(pattern: const(*[]u8)) -> bool` called as `parser::match(pattern)`. Elsewhere it is reached through a path.
- `module` and `parent` are reserved only as the first name of a path, before `::`, and `parent` also after `parent::` at the start of a path (see Modules). A local variable, a parameter or a declaration can be named `module` or `parent`, e.g. `fn load(module: Module)` or `fn attach(parent: *Node)`, and `module.field` and `parent.field` read its field.

## Built-In Types

### Primitive Types

- Signed integers: `i8`, `i16`, `i32`, `i64`, `i128`, and `isize` which has the target's pointer size. They use two's complement.
- Unsigned integers: `u8`, `u16`, `u32`, `u64`, `u128`, and `usize` which has the target's pointer size.
- Floating point numbers: `f16`, `f32`, `f64`, `f128` as defined for IEEE 754 binary formats.
- Booleans: `bool` with `true` and `false` as values.
- `void`: represents no result, i.e. the result of a function that returns nothing. It has no size and can be used anywhere a type can, except in `*[many]void`. `*void` is a pointer whose target is unknown (see Pointer Types).

### Pointer Types

- Monolith supports pointers. A pointer's type is the target type prefixed with `*`, e.g. `*bool`. It points to a single value.
- `*[many]T` is a pointer to any number of values of type `T`, like a C pointer, e.g. `*[many]bool`. It has no length.
- Pointer arithmetic and indexing are supported only for `*[many]T`.
- `*T`, `*[N]T`, `*[]T` and `*[many]T` are the pointer forms: `*T` points to one value, `*[N]T` to an array whose length is known at compile time, `*[]T`, a slice, to values whose number it carries at run time, and `*[many]T` to values without a length. Inside a pointer the brackets hold the count: a length, nothing, or `many`. `const(...)` around a whole pointer form makes it read-only, e.g. `const(*bool)`, `const(*[4]u8)`, `const(*[]u8)` and `const(*[many]i32)`. Values cannot be modified through a read-only pointer, one level deep: `*const(*u8)` is a pointer to a read-only pointer, and `const(**u8)` a read-only pointer to a pointer. Whether a name can be given a new value is decided by `const` or `var` on its declaration, not by the type.
- `const` is a qualifier written as a keyword with a pointer type in parentheses, not a type constructor, and `[]T` and `[many]T` are not types by themselves: there is no value of type `[]u8` or `[many]u8`. `const(P)` is written only around a pointer form `P`, and `[]T` and `[many]T` only directly after `*`. `many` is written nowhere else. `const` around anything that is not a pointer form is a compile-time error whose message shows the forms, e.g. `var limit: const(u32)`, `const(Record)`, `const(T)` for a type parameter `T`, `const(const(*u8))`, or `const(?*u8)`, which is written `?const(*u8)`. `*const(*u8)` is a pointer to a read-only pointer. At the start of a statement, `const(` followed by `*` begins a type, e.g. `fn Bytes -> type = const(*[]u8)`. A capitalized name with parentheses is a function that gives a type, e.g. `ArrayList(u8)`.
- A pointer converts implicitly to a read-only pointer of the same kind, e.g. `*T` to `const(*T)` and `*[many]T` to `const(*[many]T)`. The reverse is a compile-time error.
- An optional pointer or slice converts implicitly to the optional of its read-only form, e.g. `?*T` to `?const(*T)`, `?*[many]T` to `?const(*[many]T)`, `?*[N]T` to `?const(*[N]T)` and `?*[]T` to `?const(*[]T)`. The reverse is a compile-time error. Only the pointer or slice directly inside one optional converts, so these stay compile-time errors: a change of the value inside an optional, e.g. `?u8` to `?u32` or `?*[4]u8` to `?*[]u8`, a pointer inside two optionals, e.g. `??*T` to `??const(*T)`, and a pointer inside a result, a tuple, an array or another pointer, e.g. `E!*T` to `E!const(*T)` or `?[*T, u8]` to `?[const(*T), u8]`.
- Pointers are never allowed to be `null` but can be `undefined` (see Undefined).
- A pointer never holds address 0.
- `*void` is a pointer whose target is unknown, like C's `void *`. It cannot be dereferenced, indexed or moved. Any pointer except a pointer to a function converts implicitly to `*void`, or to `const(*void)` if it is read-only.

### Array Types

- An array holds a fixed number of values of the same type. Its type is the length in brackets followed by the element type, e.g. `[4]i32`.
- The length is a `usize` and must be known at compile time. A length of 0 is allowed.
- In the written type of a constant or variable, `_` takes the length from the value, e.g. `const primes: [_]i32 = { 2, 3, 5 }`. A value without a length, such as `undefined`, is a compile-time error.
- Only the outermost length can be left out, e.g. `[_][2]i32`.
- Elements are stored next to each other in memory, in order.
- Nested arrays read left to right, e.g. `[3][4]f32` is 3 arrays of 4 floats.
- Arrays are values. Assigning or passing an array copies all its elements.
- Arrays support indexing, starting at 0.
- `array.length` gives an array's length as a `usize`, known at compile time, e.g. `primes.length` is 3 for `const primes: [_]i32 = { 2, 3, 5 }`. It can be read but not assigned.

### Slice Types

- A slice is a pointer that carries its length: a `*[many]T` and a `usize` length. Its type is the element type prefixed with `*[]`, e.g. `*[]i32`, and a read-only slice is `const(*[]T)`, e.g. `const(*[]u8)`. A pointer to a slice has one more `*`, e.g. `**[]u8`.
- A slice converts implicitly to a read-only slice, e.g. `*[]T` to `const(*[]T)`. The reverse is a compile-time error.
- A pointer to an array converts implicitly to a slice, with the length taken from the array type, e.g. `*[4]u8` to `*[]u8`. A read-only pointer gives a read-only slice.
- Slices support indexing, starting at 0.
- `slice.pointer` gives a slice's `*[many]T` and `slice.length` its length. They can be read but not assigned.

### Optional Types

- An optional holds either a value or `null`. Its type is the value's type prefixed with `?`, e.g. `?i32`.
- Optional pointers have the same size as pointers, with `null` stored as address 0.
- A value of type `T` converts implicitly to `?T`, e.g. `var count: ?i32 = 5`. Deeper optionals are not wrapped implicitly, e.g. an `i32` does not convert to `??i32`.

### Tuple Types

- A tuple holds a fixed number of values whose types can differ. Its type lists the element types in brackets, e.g. `[i32, bool]`.
- Tuples are structural: two tuple types with the same element types in the same order are the same type.
- A tuple can have any number of elements, e.g. `[i32]` and `[]`. Brackets without a comma that are followed by a type are an array instead, or a slice after `*`.
- Tuple types can span multiple lines. A comma after the last element type is allowed.
- Tuples support indexing with an index known at compile time, starting at 0.
- Indexing a tuple type with an index known at compile time gives the type of that element, e.g. `T[0]`.
- Every tuple type has an instance of the typeclass `mn::reflection::Tuple`, which the compiler provides. A program cannot declare an instance of `mn::reflection::Tuple`. A parameter that requires it takes any tuple, e.g. `fn print(comptime format: const(*[]u8), values: mn::reflection::Tuple)`, and code that depends on the tuple's elements is checked in each instance of the function.

### Function Types

- A function type is written like a function signature without parameter names, e.g. `fn(i32, bool) -> i32` (see Functions). Without parameters it has no parentheses, e.g. `fn -> i32` and `*fn`. Functions exist only at compile time.
- A pointer to a function is written without `const`, e.g. `*fn(i32, bool) -> i32`, since a function cannot be modified.
- A pointer to a function whose parameters have defaults has every parameter in its type, e.g. `*fn(i32, bool) -> i32` for `fn draw(width: i32, filled: bool = false) -> i32`, and a call through the pointer gives every argument.

## Structs

- A struct is a type with named fields. It is declared with `struct`, its name, and its fields in an indented block, each with a name and a type, e.g. `struct Point` followed by the fields `x: i32` and `y: i32`.
- Structs without fields are allowed, e.g. `struct Marker`.
- Named structs are declared at the top level of a module or in the block of a struct or an enum, including a struct without a name, to any depth. Inside the block and the blocks within it, a nested type is named by its short name, and elsewhere by its path through the types around it, e.g. `Directory::Entry` or `filesystem::Directory::Entry::init()`. In a nested type's block, `Self` is the nested type. A nested type in a struct without a name can use the parameters of the function that gives it, and each instance gets its own nested type.
- Within one block, the names of fields, cases, functions and nested types are unique.
- Field names must be unique within a struct.
- A field can have a default value after `=`, e.g. `count: u32 = 0`. The default must be known at compile time.
- Two structs with the same fields are different types.
- The compiler chooses the order of a struct's fields in memory.
- `inline struct` declares an inline struct, with `inline` where `external` stands, e.g. `inline struct Count` with the field `value: u32`. It has exactly one field, and a declaration with any other number of fields is a compile-time error at the declaration. A function that gives a type can give an inline struct the same way, with `inline` before `struct` in its `return`, e.g. `fn Wrapped(type T) -> type` with `return inline struct` and the field `value: T`, and each application of the function gives its own inline struct, as with an ordinary `return struct`. `inline` and `external` together are a compile-time error. An inline struct is its own type when checked, e.g. a `Count` is not a `u32`, and a `Count` and a `u32` do not convert into each other implicitly. It is built and read as any struct, e.g. `Count{ value = 1 }` and `count.value`, its field can be `private`, and a conversion between it and the type of its field is an instance of `mn::convert::To`, e.g. `instance To(const(*[]u8), filesystem::Path)`. In the generated program it is its field, with no wrapper around it, so a `Count` is stored, passed and returned as a `u32`, e.g. `filesystem::Path` with its field `private bytes: const(*[]u8)` is its bytes and is passed by value as a slice is, and an optional of an inline struct whose field is a pointer is an optional pointer.
- An inline struct only wraps another type, so it cannot hold itself: a field whose type contains the struct, directly or through pointers, optionals, arrays, slices, results, function types, tuples, type arguments or other inline structs, is a compile-time error at the declaration that names the struct, e.g. `inline struct Node` with `next: ?*Node`. Such a type is an ordinary `struct`. The same holds for an inline struct given by a function that returns a type.
- A struct with one field that is not marked `inline` is an ordinary struct: it is generated as a struct with that one member and keeps every rule of a struct, e.g. `struct Index` with the one field `records: HashMap(Path, Record)`. An external struct with one field keeps the layout C gives it.
- `external struct` declares a struct whose layout the language does not manage: its fields stay in declaration order, and the target the program is generated for decides their alignment and padding, e.g. `external struct Point`.
- An external struct's fields are numbers, `bool`, pointers, optional pointers, function pointers, arrays of these and external structs.
- Wherever external code is involved, an inline struct stands for its field: it is allowed as an external struct's field, and in an external function's parameters or return type, exactly where its field's type is allowed, also nested, through pointers, arrays and optionals, and when a function that returns a type gives it. C sees the field's type and nothing else, e.g. `external fn set_title(title: Title)` with `inline struct Title` and the field `private pointer: const(*[many]u8)` takes a `const(*[many]u8)`. Its field may be private, since privacy is about naming the field, not about its layout. An inline struct whose field is not allowed there is a compile-time error that names the inline struct and its field's type, e.g. an inline struct over a slice as an external struct's field.
- An external struct's fields cannot be private, since C shares its layout, e.g. `private x: i32` in `external struct Point` is a compile-time error that names the field and the struct.
- A struct cannot hold a value of its own type, directly or through other structs, arrays or tuples. A pointer to its own type is allowed, e.g. `next: ?*Node`.
- Structs are values. Assigning or passing a struct copies all its fields.
- `value.field` gives a field of a struct.
- A field written after `private` is usable as any other only in the module that declares its struct, e.g. `private storage: *[]T` and `private count: usize` in `ArrayList(T)`. Another module reads it, sets it or takes its address only with `private` written before the field at the use, e.g. `list.private.count`, `list.private.count = 0` or `&list.private.count` (see Privacy). Without the word each is a compile-time error that names the field and the struct and shows the form with the word, e.g. "`count` is a private field of `ArrayList(u8)`; write `list.private.count` to use it anyway". The module gives what other modules need through functions, e.g. `list.length()`. A field without `private` is usable everywhere.
- A struct's block can also declare functions, e.g. `fn area(self: Self) -> i32 = self.side`. In the block, `Self` is the struct's type.
- A function in a struct's block is reached through the struct's name and `::`, e.g. `Square::init()`.
- A leading `::` also names a function in the block of the expected enum or struct whose return type is that type, or an optional or a result of it, e.g. `Inventory{ cards = ::init(), seen = ::init() }`, `const list: ArrayList(u8) = ::init()`, `const deck: Deck = try ::load("cards")` or `mode == ::make()`. It is the same call as `Type::name(...)`, including with `with`, and the type is worked out through `try`, `catch` and `orelse`. Parentheses after the name always make it such a call, and braces always make it a case with its value (see Enums), e.g. `::load("cards")` beside `::Number{ 42 }`. A method, a function that returns another type, a case written with parentheses or a name the type does not have is a compile-time error.
- A function whose first parameter's type is written `Self`, `*Self` or `const(*Self)` is a method. `value.name(arguments)` calls it with `value` as the first argument, e.g. `square.area()`.
- When the first parameter is a pointer, the call takes the value's address automatically, e.g. `counter.increment()` passes `&counter`. It is allowed only where `&` is allowed, and `*Self` needs a pointer that can modify the value (see Pointer Operations).
- A method can also be called on a pointer to the value, which is dereferenced automatically, one level only, e.g. `pointer.area()`. If the pointer's own type has a method with the same name, that method is called.
- A method is found by the exact type of the value.
- A type's fields, the functions in its block and the functions of its instances share one set of names: two functions in its block cannot have the same name, and neither they nor a function of an instance for the type can have the name of a field, e.g. a field `hash` with an instance of `Hash`, which is a compile-time error at the instance. Functions of the same name from different typeclasses with instances for one type are allowed, but calling one as a method is then a compile-time error as ambiguous, and the call names the typeclass, e.g. `Iterator::next(&cursor)` instead of `cursor.next()`. Instances of one typeclass for a type, e.g. `Path`'s two instances of `To`, are resolved by their arguments.

## Enums

- An enum is a type whose value is one of several cases. It is declared with `enum`, its name, and its cases in an indented block, e.g. `enum Token` followed by `Number: i64`, `Name: const(*[]u8)` and `End`.
- A case can carry a value of the type written after `:`. A case without a type carries no value.
- Case names must be unique within an enum.
- `Enum::Case` gives a case without a value, e.g. `Token::End`. `Enum::Case{ value }` gives a case with its value, e.g. `Token::Number{ 42 }`, since braces enclose a value's parts in both directions and a case's value is a part of the enum's value (see Tuple Literals). A case whose value is a tuple takes the tuple's elements directly in the braces, e.g. `Shape::Point{ 1, 2 }` for `Point: [i32, i32]`, and any other case takes exactly one value, e.g. `::At{ { x = 1, y = 2 } }` for `At: Point`. Parentheses after a case are a compile-time error whose message shows the form in braces, e.g. `Token::Number(42)` or `::Number(42)`.
- The enum can be left out when it is known from the surrounding code, written with a leading `::`, e.g. `const mode: Mode = ::Write`, `open(path, { mode = ::Write })`, `mode == ::Write` or `::Number{ 42 }`. An optional or a result of an enum takes it too, e.g. `const mode: ?Mode = ::Write`. The name is looked up in the expected type, even where a local variable has the same name.
- A leading `::` where the type is not known is a compile-time error, e.g. `const mode = ::Read`. So is one where the type is not an enum or a struct, and an error is not written this way, e.g. `return ::OutOfMemory`.
- An enum has at least one case.
- Enums are declared where structs are (see Structs). An enum's block can also declare functions, as a struct's can. A function cannot have the name of a case.
- Enums are values. Assigning or passing an enum copies its case and its value.
- An enum's case cannot carry a value of the enum's own type, directly or through structs, other enums, arrays or tuples. A pointer to its own type is allowed, e.g. `Node: *Tree`.

## Literals

### Primitive Literals

**Integers**

- By default integers assume base 10. Other bases are supported with a prefix: hexadecimal (`0x`), octal (`0o`), and binary (`0b`).
- Negative values are written with a leading `-`, e.g. `-5`.
- Type suffixes can be added when the type is ambiguous after the value, e.g. `5u8`.
- A `_` separator between digits or between the last digit and a suffix is supported. A trailing or doubled separator is a compile-time error.
- Leading zeros are rejected. Zeros after a base prefix are allowed.
- A literal that does not fit into the type it is assigned to is a compile-time error.

**Floats**

- Floats are always base 10 and need at least one digit on each side of the decimal point.
- Negative values are written with a leading `-`, e.g. `-12.3`.
- Type suffixes can be added when the type is ambiguous after the value, e.g. `5.3f16`.
- Floats can also be written in scientific notation using `e`/`E`, with or without a decimal point.
- The exponent can have a leading `-` or `+`, e.g. `2.5e-3`, `2.5e+3`.
- A `_` separator between digits or between the last digit and a suffix is supported. A trailing or doubled separator is a compile-time error.
- The `_` separator is also allowed between the digits of the exponent. A separator next to `.`, `e`/`E`, `-` or `+` is a compile-time error.
- Leading zeros are rejected, except in the exponent.
- An integer with a float suffix is a float, e.g. `5f32`. Base prefixes are not allowed, e.g. `0b1f32` is a compile-time error.
- Float literals round to the nearest representable value, ties to even. A literal beyond the type's largest finite value is a compile-time error.

**Boolean**

- Booleans only have two values `true` and `false`.

**Character**

- A single ASCII character inside of single quotes, e.g. `'a'`.
- A character literal is an unsuffixed integer literal holding the value of the character, e.g. `'a'` is 97.
- Characters can be one of the following escapes, `\n`, `\t`, `\\`, `\'`, `\"`, `\r` and `\0`.

### Array Literals

- Array literals are written as the array type followed by the elements in braces, separated by commas, e.g. `[3]i32{ 1, 2, 3 }`.
- The type can be left out when it is known from the surrounding code, e.g. `{ 1, 2, 3 }`.
- `_` takes the length from the literal, e.g. `[_]i32{ 1, 2, 3 }`.
- A braced literal can initialize a read-only slice when its elements are known at compile time, e.g. `const primes: const(*[]i32) = { 2, 3, 5 }`.
- `{}` where a slice is expected gives a slice of length 0, read-only or not, e.g. `items = {}` for a field of type `*[]T`. It needs no storage, since it has no elements to read or write.
- The number of elements must match the array's length. A mismatch is a compile-time error.
- Array literals can span multiple lines.
- A comma after the last element is allowed.

### String Literals

- Strings are enclosed in double quotes and are always single-line strings.
- A string literal is a `const(*[]u8)` holding its text encoded as UTF-8, including `\u{...}` escapes.
- Strings allow for the following escapes, `\n`, `\t`, `\\`, `\'`, `\"`, `\r`, `\0`, and `\u{...}`. `\u{...}` takes 1 to 6 hexadecimal digits and must be a Unicode scalar value.

### Tuple Literals

- Tuple literals are written as the tuple type followed by the elements in braces, e.g. `[i32, bool]{ 1, true }`.
- The type can be left out when it is known from the surrounding code, e.g. `{ 1, true }`.
- A tuple literal without a type whose type is not known from the surrounding code takes its type from its elements, e.g. `{ count, flag }` is a `[i32, bool]` when `count` is an `i32` and `flag` is a `bool`.
- Tuple literals can span multiple lines.
- A comma after the last element is allowed.
- Braces enclose a value's parts in both directions: a literal assembles the parts into the value, e.g. `{ name, score }`, and a pattern lays the value out into its parts, e.g. `const { name, score } = pair` (see Variables and Constants). A pattern appears only after `const`, `var`, `for` and `as` and in a `case`, never where a literal can.

### Struct Literals

- Struct literals are written as the struct type followed by the field values in braces, e.g. `Point{ x = 1, y = 2 }`.
- The type can be left out when it is known from the surrounding code, e.g. `{ x = 1, y = 2 }`.
- Each value is given with its field name, e.g. `x = 1`.
- A name alone stands for the field of the same name given that name as its value, e.g. `Point{ x, y }` is `Point{ x = x, y = y }`.
- A field given by a name alone follows every rule of the field written in full, e.g. `{ x, x = 1 }` gives `x` twice.
- Fields given by a name alone and fields written in full mix in one literal, in any order, e.g. `{ y = 0, x }`.
- Any other value without its field name is a compile-time error, e.g. `Point{ 1, 2 }`, `Point{ point.x, y }` or `Record{ record.path }`.
- A name alone that is not a field of the struct is a compile-time error that names the struct and the field, as a field written in full is, e.g. "`Point` has no field `z`".
- A name alone stands for a field only where the literal is a struct literal. Braces whose type is a tuple or an array, or that have no type known from the surrounding code, take their elements by position, e.g. `{ x, y }` for a `[i32, i32]`, and a pattern takes only a tuple apart, e.g. `const { x, y } = pair`.
- Every field without a default must be given, and each field at most once, in any order.
- A literal of a struct with a private field is written as any other in the module that declares the struct. Elsewhere it names each private field with `private.` before it, by name and value or by a name alone, e.g. `const path: Path = { private.bytes = "cards/easy" }` or `{ private.count, size = 1 }`, while the fields without `private` are written as usual. A private field left out there, including through `{}` when every field has a default, or named without `private.`, is a compile-time error saying that the struct is built through its functions, naming one of them that gives the struct if there is one, and showing the form with the word, e.g. "`ArrayList(u8)` has a private field, so it is built through its functions, e.g. `ArrayList(u8)::init()`; write `{ private.storage = ... }` to build it anyway".
- Struct literals can span multiple lines. A comma after the last field is allowed.

### Null

- `null` is the value of an empty optional.

### Undefined

- `undefined` can be the initial value of a variable of any type whose value isn't known yet.
- Reading memory that is `undefined` is illegal behavior.

## Variables and Constants

- Constants are declared with `const` and variables with `var`, followed by the name, an optional type after `:`, and the value after `=`, e.g. `const limit: u32 = 10`.
- A constant cannot be modified, including its elements and fields. Values it points to can be modified unless the pointer or slice is read-only. A variable can be modified.
- Without a written type, the type is taken from the value. A value with no type of its own, such as an unsuffixed literal, needs a written type, e.g. `var count = 1` is a compile-time error.
- A constant whose value is known at compile time can be used where a compile-time value is required, e.g. an array length.
- Any declaration can shadow a built-in type name. A local declaration can shadow any existing name, including earlier declarations in the same block.
- Two top-level declarations with the same name in one module are a compile-time error.
- Top-level declarations can be used anywhere in their module, before or after they are declared.
- An unused local constant or variable is a compile-time error.
- A variable that is never modified is a compile-time error.
- `const` or `var` followed by names in braces takes a tuple apart, e.g. `const { name, score } = pair` or `var { count, flag } = pair`. Each name holds the element at its position, a constant after `const` and a variable after `var`, e.g. `count += 1`.
- Names in braces after `var` or `as var` are a compile-time error only when none of them is modified, e.g. `while map.pop() as var { key, value }` with only `key` written is allowed.
- The number of names must match the number of elements of the tuple.
- A name `_` leaves its element without a name.
- `*name` holds a pointer to the element instead of a copy, e.g. `const { name, *score } = pair`. It is allowed only where `&` is allowed, and the pointer is read-only when the element cannot be modified (see Pointer Operations).
- Taking a tuple apart is allowed only inside functions.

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
- Inside any open `(`, as inside `{`, a line break does not end the statement, and the closing `)` says where it ends. This holds for every pair of parentheses, including those around a grouped expression, a call's arguments, a function's parameters, the arguments of a function that gives a type, `const(...)`, a function type's parameters, and the header of an `if`, `while`, `for` or `case` with its statement on the same line. A line can break between any two tokens inside them, blank lines and lines that hold only a comment are allowed, and indentation inside them carries no meaning. After the closing `)` the statement goes on as on any line, e.g. `const home = try (`, `process::environment::variable("HOME") orelse ""` and `).to(Path)` on three lines, `try filesystem::create_directory(`, `directory,`, `{ create_ancestors = true },` and `)` on four, or `fn create(`, `path: Path,`, `options: Options = {},` and `) -> Error!void` before the function's block.
- A `(` without its `)` is a compile-time error at the `(` when the file ends inside it or the error it leads to is on a later line, e.g. `run(` with `stop()` on the next line.
- A range, `start..end` or `start..`, is a whole expression: `..` binds weaker than every operator, and a range cannot be an operand, e.g. `0..count + 1` ends at `count + 1`.

### Operand Types

- Unless stated otherwise, both operands of a binary operator must have the same type. Numbers of different types are never mixed implicitly.
- An unsuffixed literal takes its type from the surrounding code. As an operand, it takes the type the operator requires, e.g. `pointer + 1`, otherwise the type of the other operand, e.g. `count + 1`.

### Number Conversions

- A number converts implicitly to a type of the same kind that holds every value of its type, e.g. `u8` to `u32`, `u8` to `i16`, `i8` to `i64` and `f32` to `f64`. Operands of an operator are not converted.
- `mn::convert(T, value)` converts a number to the number type `T`, keeping its value, e.g. `mn::convert(u8, count)`.
- Converting an integer to an integer type that cannot hold its value is illegal behavior. When the value is known at compile time, it is a compile-time error.
- `mn::truncate(T, value)` converts an integer to a smaller integer type `T`, keeping only its low bits, e.g. `mn::truncate(i8, -1i32)` is `-1` and `mn::truncate(u8, 300u32)` is `44`.
- An integer converted to a float, and a float converted to a smaller float, round to the nearest representable value, ties to even. A float beyond the smaller type's largest finite value becomes an infinity.
- A float converted to an integer rounds toward zero. A NaN, an infinity, or a value the integer type cannot hold is illegal behavior.

### Pointer Casts

- `mn::cast(T, pointer)` gives the pointer as the pointer type `T`, with the same address. It changes the target type or switches between `*T` and `*[many]T`, e.g. `mn::cast(const(*Header), buffer.pointer)`.
- A cast can remove `const`, e.g. `mn::cast(*[many]u8, items.pointer)` for an `items` of type `const(*[]Card)`. Writing through it to memory that cannot be modified, such as a string literal, is illegal behavior.
- An address that is not a multiple of the target type's alignment is illegal behavior.
- `mn::align(pointer, alignment)` moves a `*[many]T` forward to the next address that is a multiple of `alignment`, e.g. `mn::align(next, mn::alignment(Card))`. An alignment that is not a power of two is illegal behavior.

### Arithmetic Operators

- `+`, `-`, `*` and `/` work on integers and floats. `%` works on integers.
- A prefix `-` negates signed integers and floats. Negating an unsigned integer is a compile-time error.
- Integer division rounds toward zero. `%` gives the remainder of that division, which is either 0 or has the sign of the left operand, e.g. `-7 % 3` is `-1`.
- The remainder of the most negative value of a signed type divided by `-1` is 0.
- Integer overflow and division or remainder by zero are illegal behavior. When the operands are known at compile time, they are compile-time errors.
- Float operations follow IEEE 754, e.g. dividing a nonzero value by zero gives an infinity, and `0.0 / 0.0` gives NaN.

### Comparison Operators

- `==` and `!=` work on numbers, `bool`, types, pointers, arrays whose elements support them, optionals whose values support them, and enums and error sets whose values support them. Arrays are equal when all their elements are equal. Optionals are equal when both are `null` or both hold equal values. An optional can be compared with `null`, and a result with an error.
- Two types are equal when they are the same type, e.g. `T == i32`.
- Slices cannot be compared with `==` and `!=`, since a slice points to its elements. Their bytes are compared with `mn::memory::equal` (see the standard library).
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

### Indexing

- `a[i]` gives the element at index `i` of an array, slice, `*[many]T` or tuple. The index is a `usize`.
- An index outside the length of an array or slice is illegal behavior. An index known at compile time outside an array's length is a compile-time error, and so is any index into an array of length 0.
- An index that is the variable of a loop over a range is a compile-time error when the range's end is known at compile time and greater than the length of the array or of the array behind a pointer, e.g. `value[index]` on a `[3]u8` in `for index in 0..5`. Only the variable itself counts, e.g. `value[index + 1]` is not checked. Slices are not checked.
- A tuple's index must be known at compile time.
- Indexing a pointer to an array dereferences it automatically.

### Slicing

- `a[i..j]` gives a slice of the elements from index `i` up to, but not including, `j`. Either bound can be left out to start at 0 or end at the length, e.g. `a[..]`.
- Arrays, slices and `*[many]T`s can be sliced. A `*[many]T` needs an end bound.
- An array can be sliced only if it is a variable, constant, element or field.
- Slicing a pointer to an array slices the array.
- Slicing gives a read-only slice if the elements cannot be modified, e.g. a constant array, a read-only slice or a read-only pointer.
- A bound outside the length, or a start after the end, is illegal behavior.

### Pointer Operations

- `&value` gives a pointer to a variable, constant, parameter, element, field or function. The pointer is read-only if the value cannot be modified.
- `pointer.*` gives the value a pointer points to.
- Reading or writing through a pointer to invalid memory, such as a dangling or `undefined` pointer, is illegal behavior.
- Field access dereferences a pointer automatically, one level only, e.g. `pointer.field`.
- Adding a `usize` to a `*[many]T`, or subtracting one from it, moves it by that many elements.
- Pointer arithmetic that gives address 0 is illegal behavior.
- Subtracting two `*[many]T`s of the same type gives the number of elements between them as an `isize`.

### Optional Operations

- `value orelse unreachable` gives the value inside an optional without a test: it states that the optional is not `null`, and if it is, it is illegal behavior, e.g. `const card = found orelse unreachable` (see Unreachable). Followed by an access, it is written in parentheses, e.g. `(found orelse unreachable).score`.
- `value orelse fallback` gives the value inside an optional, or `fallback` if the optional is `null`. `fallback` is evaluated only when needed.
- The fallback can itself be an optional, which makes the result an optional.

## Statements

### Blocks

- A block is a sequence of statements, one per line, indented deeper than the line that opens it, e.g. `if count > limit` followed by an indented `trim(list)`. There is no `:` before a block.
- Only these lines can open a block: `fn`, `struct`, `enum`, `error`, `typeclass`, `instance`, `if`, `else`, `while`, `for`, `match`, `case`, and a line whose value is an `if`, a `match` or a `struct` without a name. A deeper line after any other line is a compile-time error. Lines continued inside open brackets are not affected.
- The block belongs to the statement that begins the line. When that statement cannot take a block, it belongs to the `if`, `match` or `struct` in its value, e.g. `const kind = match token` followed by its branches. A function whose body follows `=` has its body on the line, so the block belongs to the `if`, `match` or `struct` in that body, e.g. `fn is_whitespace(byte: u8) -> bool = match byte` followed by its branches.
- A header followed by a block runs to the end of its line and needs no parentheses, e.g. `while index < count`.
- A block of one statement can follow on the same line instead. Then the header of `if`, `while`, `for` and `case` is in parentheses and the statement follows it, e.g. `if (byte_count == 0) return null`. The statement follows `else` directly, e.g. `else 20`, and a function's body follows `=`, e.g. `fn one -> u8 = 1`. `struct`, `enum`, `error`, `typeclass`, `instance` and `match` always take an indented block.
- A block cannot be empty. `noop` is a statement that does nothing, e.g. `while (running()) noop`.
- A name declared in a block can be used from its declaration to the end of the block.
- A statement that can never run is a compile-time error, e.g. one after a `return`. Conditions are not evaluated at compile time for this, e.g. `return 2` after `if (T == i32) return 1` can run.

### Calls

- A call can be a statement. A call whose result is not `void` must be used or discarded.
- A call with `catch` can be a statement when its result has no value (see Errors).
- A comma after the last argument is allowed, e.g. `log(1, 2,)`.

### Discards

- `_ = value` discards a value, e.g. `_ = read_input(&buffer) orelse break`.
- Discarding a call that returns `void`, or a name that is used elsewhere, is a compile-time error.
- Discarding a result that can hold an error is a compile-time error, e.g. `_ = parse(text)`.

### Assignments

- `target = value` assigns a value to a variable, or to a field, element or dereference that can be modified.
- The target is evaluated before the value, e.g. `locate()` runs before `f()` in `locate().x = f()`.
- `target op= value` is the same as `target = target op value` for `+`, `-`, `*`, `/`, `%`, `&`, `|`, `^`, `<<` and `>>`, except that the target is evaluated once, e.g. `items[next()] += 1` calls `next` once.

### Return

- `return value` ends the function and gives its result. A function without a return type uses `return` without a value.
- In a function with a return type, the last line of the body can be an expression, which is the function's result, e.g. `fn add(a: i32, b: i32) -> i32` followed by an indented `a + b`. A `return` on the last line is also allowed.
- Reaching the end of a function's body gives `void`, so a path can end there only when `void` converts to the return type. Any other path must end with a `return` or with the body's last line giving the result. A path that never ends, such as an endless loop, needs none.
- In a function without a return type, the last line is a statement like any other.

### Defer

- `defer` followed by a call, an assignment or a discard runs it when the enclosing block ends, e.g. `defer allocator.free(items)`.
- It runs on every way out of the block: reaching its end, `return`, `break`, `continue`, and an error returned through `try`.
- Deferred statements run in reverse order of their `defer`.
- A deferred statement's expressions are evaluated when it runs, not when `defer` is reached. With `return value`, the value is evaluated before the deferred statements run.
- `errdefer` works like `defer`, but runs only when the block ends because the function returns an error.
- A deferred statement uses the allocator in effect where it is written (see Allocators).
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
- When the optional is the result of a call, the name is the value inside the result and nothing is copied, e.g. `while list.pop() as var element` followed by `element.deinit()` ends the element `pop` gave. `as *name` is a compile-time error there, since only a variable, a constant, a parameter, an element or a field has an address (see Pointer Operations).
- Names in braces after `as` take a value that is a tuple apart, as in a declaration (see Variables and Constants), e.g. `if found as { name, score }` or `if found as var { name, *score }`. Each name holds its element as a single name holds the whole value. After `as var`, they are a compile-time error only when none of them is modified. A name `_` leaves its element without a name, and `*name` holds a pointer to its element.

### While

- `while condition` runs its block as long as the condition is true. On one line it is written `while (condition) statement`. The condition is a `bool`, evaluated before each run of the block.
- `while optional as name` runs its block as long as the optional is not `null`, with `name` holding its value, e.g. `while queue.pop() as job`. The optional is evaluated before each run of the block.
- `as var name`, `as *name` and names in braces work as in `if`, e.g. `while list.pop() as var element` or `while map.pop() as var { key, value }`.
- `else` runs its block when the condition is false, but not when the loop is left with `break` or `return`. It is on the line after the `while` block, at the same indentation as `while`. Its block is not part of the loop, so `break` and `continue` in it act on an enclosing loop.

### For

- `for name in sequence` runs its block once for each element of the sequence, in order, with `name` holding the element. On one line it is written `for (name in sequence) statement`, e.g. `for (card in cards) total += card.value`. A sequence is an array, a slice, a pointer to an array, a range or a value whose type has an instance of `mn::iterator::Iterable`.
- `for` over a tuple is a compile-time error, whatever its names are and whatever the tuple holds, e.g. `for value in values` or `for { one, two } in { first, second }` with a tuple.
- `start..end` is a range of the `usize` values from `start` up to, but not including, `end`, e.g. `for index in 0..count`. `start..` is a range without an end. A start after the end is illegal behavior.
- A `for` over a range whose bounds are both known at compile time and equal, or with the start after the end, is a compile-time error, e.g. `for index in 0..0`, or `for index in 0..N` for an instance where `N` is 0. A bound known only at run time can make a loop run zero times.
- A range is also a value of the type `mn::range::Range`, e.g. as an argument, and `Range` is `Iterable` through its cursor `mn::range::RangeCursor`, which holds the current position and the end and gives each `usize`.
- The typeclass `mn::iterator::Iterable(T, I)` gives a cursor of type `I` for a value of type `T` through its `iterator(value: T) -> I`, e.g. `instance(type T) Iterable(*[]T, SliceIterator(*[]T))`. The single instance of `Iterable` for the value's type decides `I`, so a call names only the value, e.g. `values.iterator()` or `Iterable::iterator(values)`. `for` over a value that is not an array, a slice, a pointer to an array or a written range calls `iterator` once, before the first run of the block, and goes over the cursor it gives. A value whose type has neither an instance of `Iterable` nor one of `Iterator` is a compile-time error.
- A cursor is a value whose type has an instance of the typeclass `mn::iterator::Iterator(I, E)`. Its `next(iterator: *I) -> ?E` gives the elements, each a value of type `E`, until it returns `null`, e.g. `instance Iterator(Countdown, u32)` with `fn next(countdown: *Self) -> ?u32`. The single instance of `Iterator` for the cursor's type decides `E`, so a call names only the cursor, e.g. `cursor.next()` or `Iterator::next(&cursor)`. A cursor whose type has no instance of `Iterator` is a compile-time error at the `for`.
- A type with an instance of `Iterator` is `Iterable` as itself through `instance(type I: Iterator(_, E), type E) Iterable(I, I)` in `mn::iterator`, whose `iterator` gives the value it is given, e.g. `for count in countdown` with only `instance Iterator(Countdown, u32)`. The cursor is a copy, so the loop leaves the value it was given unchanged.
- A type's own instance of `Iterable` is used before the one in `mn::iterator`, since it is more specific (see Typeclasses), e.g. `instance Iterable(Countdown, Countdown)` with `fn iterator(countdown: Self) -> Self = { count = countdown.count - 1 }` gives a cursor that starts one lower.
- A slice is `Iterable` without changing while it is gone over: `Iterable(*[]T, SliceIterator(*[]T))` gives an `mn::iterator::SliceIterator(*[]T)`, an inline struct whose one field `remaining` holds the part of the slice not yet gone over, and which gives a `*T` for each element, and `Iterable(const(*[]T), SliceIterator(const(*[]T)))` gives an `mn::iterator::SliceIterator(const(*[]T))`, which gives a `const(*T)`. A `for` over an array, a slice, a pointer to an array or a written range behaves as going through these iterators would, and counts its own position where it needs one.
- A cursor's element is the type its instance gives as `E`, whatever that type is, e.g. `u32` for a countdown or `*T` for a `SliceIterator(*[]T)`. A single name without braces holds the whole element, e.g. `for count in countdown` gives each `u32`, and `for pair in pairs` over a cursor whose element is `[u32, bool]` gives each tuple. Names in braces take an element that is a tuple apart, one name for each of its elements, e.g. `for { name, score } in scores` over a cursor whose element is `[const(*[]u8), u32]`. Names in braces over an element that is not a tuple, or with another number of names than the tuple has elements, are a compile-time error, as for an array, e.g. `for { index } in range` for a `Range` value.
- An element that is a pointer, `*T` or `const(*T)`, is named with `*name` to keep the pointer, and with a plain `name` to copy the value out of it, e.g. `for *record in records` or `for value in numbers`. In braces the same holds for each element of the tuple that is a pointer, e.g. `for { *key, *value } in map.iterator()` or `for { key, value } in map.iterator()`. `*name` for an element, or an element of the tuple in braces, that is not a pointer is a compile-time error.
- The sequence is evaluated once, before the first run of the block. An array is not copied: the loop goes over the array itself.
- Names in braces take each element apart, e.g. `for { name, score } in pairs`, and `*name` holds a pointer to each element instead of a copy, e.g. `for *card in cards`, as in a constant declaration (see Variables and Constants).
- The names are constants and can be used only in the block.
- A name `_` leaves the element without a name, and the block cannot refer to it, e.g. `for _ in 0..3`.
- An unused name is a compile-time error.
- `else` runs its block when the sequence ends, but not when the loop is left with `break` or `return`. It is on the line after the `for` block, at the same indentation as `for`. Its block is not part of the loop, so `break` and `continue` in it act on an enclosing loop.

### Match

- `match value` runs the branch that fits the value. Its branches are in an indented block, each written `case` with one or more cases and a block, e.g. `case End` followed by an indented block, or `case (End) noop` on one line.
- `match` works on enums, error sets, results, optionals and integers.
- A `match` can be used as a value, e.g. `return match byte` followed by `case (' ', '\t') true` and `else false`. Each branch's value is the expression on its last line.
- Without a type expected from the surrounding code, every block of an `if` or `match` used as a value must give the same type, otherwise the type must be written, e.g. `const found: ?Card = match …`. A block that ends with `return`, `break`, `continue`, `unreachable` or `mn::comptime::error` gives no value and fits any type.
- A `match` used as a value whose branches give values of `T`, results of `T` or errors gives a result of `T` combining those errors, e.g. `const file = try match open(path)` followed by `case (NotFound) create(path)` and `else (_ as rest) rest`. A branch that gives no value gives `void`, so it fits only when `T` is `void`. A value of any other type is a compile-time error. Branches that give only errors of different sets do not give a `T`, so the type must be written.
- On an enum, a case is a case name. A branch can name the value a case carries in braces after the case, e.g. `case (Number{ digits }) total += digits`, or `case Number{ digits }` before an indented block. `*digits` holds a pointer to it instead of a copy, as in a constant declaration (see Variables and Constants), and `_` leaves it without a name. A case's pattern mirrors its construction, `case Number{ digits }` for `::Number{ 42 }`, so a tuple-valued case lays its value out into its elements, e.g. `case Point{ x, y }` for `::Point{ 1, 2 }`, with one name for each element. Several names for any other case are a compile-time error.
- On an error set, a case is an error. A branch can name an error through its enum or error set, e.g. `case ParseError::MissingEnd`. This is needed when a combined error set has two cases with the same name.
- On a result, a case is an error, or the value's type, which takes the value, e.g. `case Token as token` for a `ParseError!Token`.
- On an optional, a case is `null`, or the value's type, which takes the value, e.g. `case Card as card` for a `?Card`.
- `as name` names the value and a value's type without `as` leaves it without a name. `as name` declares a constant and `as var name` a variable, as in `if`, e.g. `case Card as var card`.
- When the matched value is a variable, a constant, a parameter, an element or a field, the name holds a copy, and `as *name` holds a pointer to the value inside it instead. When it is the result of a call, the name is the value inside the result and nothing is copied, and `as *name` is a compile-time error, as in `if`. The same holds for the names in braces after a case of an enum.
- Names in braces after `as` take a value that is a tuple apart, as in `if`, e.g. `case [K, V] as { key, value }`, `case [K, V] as var { key, value }` or `else _ as { key, value }`. `*name` among the names after `else` is a compile-time error.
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
- `value orelse unreachable` and `result catch unreachable` give the value without a test of the optional or the result (see Optional Operations and Errors).
- Compile-time evaluation that reaches `unreachable` is a compile-time error that says unreachable code was reached, at the `unreachable`.

## Functions

- A function is declared with `fn`, its name, its parameters in parentheses, an optional return type after `->`, and its body in an indented block or after `=` on the same line, e.g. `fn add(a: i32, b: i32) -> i32 = a + b`.
- A comma after the last parameter is allowed, e.g. `fn add(a: i32, b: i32,) -> i32 = a + b`.
- A function without parameters can leave out the parentheses, e.g. `fn main`.
- A function without a return type returns `void`.
- Each parameter has a name and a type. Parameter names must be unique.
- Parameters cannot be modified, including their elements and fields.
- A parameter named `_` has no name, and the body cannot refer to it.
- An unused parameter is a compile-time error.
- Arguments are given in the order of the parameters.
- A parameter can have a default value after `=`, e.g. `fn print(self: const(*Self), comptime format: const(*[]u8), values: Tuple = {}) -> !void`. The default must be known at compile time, as a field's default must, and is typed against the parameter's type as a field's default is against the field's, e.g. `{}` for a struct whose fields have defaults or for a tuple, `::Read` for an enum, or `0` for a number.
- Once a parameter has a default, every parameter after it has one too, e.g. `fn draw(width: i32 = 1, filled: bool)` is a compile-time error at `filled`.
- A call can leave out trailing arguments whose parameters have defaults, and the defaults are used, e.g. `stdout.print("done\n")` or `open(path)` for `fn open(path: Path, options: Options = {}) -> Error!File`. A call that gives them passes them as usual.
- A `type` or `comptime` parameter cannot have a default, and neither can a parameter whose type is a typeclass, since each call's argument chooses its type. The exception is `mn::reflection::Tuple`, whose default is a tuple literal that takes its type from its elements, e.g. `values: Tuple = {}` is the empty tuple `[]`.
- A parameter whose type depends on a `type` parameter of the function or of its typeclass or instance cannot have a default, e.g. `value: T = 0` with a `type T`.
- The exception is a parameter of a typeclass's function whose type is a parameter of the typeclass itself, e.g. `options: O = {}` in `fn parse_as(text: T, type U, options: O = {}) -> !U` of `typeclass Parser(type T, type U, type O)`. Its default is typed in each instance against the type the instance gives the parameter, e.g. `{}` is an `IntegerOptions` in `instance Parser(const(*[]u8), i64, IntegerOptions)` and the empty tuple in `instance Parser(const(*[]u8), f64, [])`. An instance whose type cannot take the default is a compile-time error at the instance that names the typeclass, the parameter and the type, e.g. `options: u32` for `options: O = {}`. A type built from the parameter is not the parameter, e.g. `other: *[]T = {}` in a typeclass's function is a compile-time error.
- The argument of a `type` parameter can be written `_` when the type is known from the surrounding code, e.g. `const size: u8 = make(_)` for `fn make(type T) -> T`. The type is worked out from the function's return type and what the surrounding code expects, through `try`, `catch` and `orelse`, e.g. `const text: *[]u8 = try path.to(_)`.
- `_` where the type is not known is a compile-time error, e.g. `const text = try path.to(_)`. So is `_` as the argument of any other parameter.
- `&name` gives a pointer to a function, e.g. to pass it as an argument. A pointer to a function is called like a function.
- `external fn` declares a function defined outside the program, without a body, e.g. `external fn write(text: const(*[]u8))`.
- A struct in an external function's parameters or return type, directly or through pointers or arrays, must be an external struct. An inline struct counts as its field there (see Structs), so an inline struct over a number, a pointer or a slice is allowed, and one over a struct that is not external is not.
- `inline fn` declares a function whose every call is replaced by its body, e.g. `inline fn is_answer(input: const(*[]u8)) -> bool`. It is called like any other function and behaves the same.
- An inline function that calls itself, directly or through other functions, is a compile-time error. Using one as a value is a compile-time error, e.g. `&is_answer`. An external function cannot be inline.
- A function can also be declared inside a function, as a statement wherever a statement can stand: in any block of a function's body, in the block of a test and in the body of another function declared inside a function, e.g. `fn deinit_paths(paths: *ArrayList(Path))` followed by its indented body in the body of `fn load(directory: Path) -> !void`, and then `defer deinit_paths(&paths)`. Its body is indented deeper than its `fn` line, or follows `=` on that line, as any function's (see Blocks).
- A function inside a function is an ordinary function in every respect except where its name is visible. Its name is visible from its declaration to the end of the block it is declared in, as a local's is, and not before it, e.g. a call to it above the declaration names nothing. Its body can call it.
- Its name follows the rules of a local's name: it can shadow any existing name, including a top-level declaration, a local and an earlier function inside a function of the same block, and a reserved word or a reserved name is a compile-time error, e.g. `fn match()` or `fn mn_helper()` inside a function.
- It sees its own parameters and locals, everything the top level of its module sees, and what is known at compile time in the enclosing function where it is declared: the enclosing function's `type` parameters, declared types and `comptime` parameters, its constants whose value is known at compile time, its local names of types and of functions, the functions declared inside it before, and `Self` in the block of a type, e.g. `T`, `count` and `extra` in `fn total -> usize = mn::size(T) * count + extra` inside `fn size_of(type T, comptime count: usize) -> usize` after `const extra: usize = 2`.
- It does not see the run-time values of the enclosing function: its parameters that are not `type` or `comptime`, its variables, its constants whose value is not known at compile time, and the names a loop, an `if` or a `match` binds. Using one inside it is a compile-time error that names it, e.g. "`total` is a run-time local of the enclosing function; a function inside a function sees only its own parameters and what is known at compile time". The same holds for the run-time values of every function around it.
- A function inside a function with `type`, `comptime` or `any` parameters or declared types gets an instance for each instance of the enclosing function, with the enclosing function's arguments, e.g. `fn end(item: *T) = item.deinit()` inside `fn(type T: Deinit) drain(list: *ArrayList(T))` is checked and generated once for each `T` that `drain` is called with.
- It carries nothing of the enclosing function with it, so `&name` gives a pointer to it as to any function, e.g. `Thread::start(&work, &state)` for a `fn work(state: *State)` declared in the same block. It uses the allocator in effect where it is called, as any function does (see Allocators).
- `private`, `external` and `inline` before a function inside a function are compile-time errors, and so is a test inside one. So are `type`, `comptime` and `any` parameters, parameters whose type is a typeclass and declared types on a function inside a function, for now.
- `main` has no parameters. Its return type is left out, `void`, or a result without a value, e.g. `ParseError!void` or `!void`. It cannot be called, used as a value, be external, inline or private.
- An error that ends `main` writes the case's name to the standard error stream and ends the program with a nonzero status.

## Errors

- An error set is declared with `error`, its name, and its cases in an indented block, e.g. `error ParseError` followed by `Unexpected: [usize, usize]` and `MissingEnd`. Its cases are written, compared and matched like an enum's, e.g. `ParseError::MissingEnd` or `ParseError::Unexpected{ 3, 7 }`.
- An error set without cases has no block, e.g. `error Never`. A result with it cannot hold an error, so in the generated program it is its value, with no cost: it has the value's size and alignment wherever it is stored, e.g. `mn::size(Never!u64)` is `mn::size(u64)`, and `Never!void` has no size. Producing one is producing its value, `try` and `catch` on one give the value without a test and never run the fallback, an `errdefer` that only such a result can reach is left out, and converting one to a result whose set has cases makes that result without an error. `main` and a test whose result has such a set run as if they had no result.
- Error sets are declared where structs are (see Structs), and their own blocks hold only cases.
- `One || Two` is an error set with the cases of both. Each case keeps the set that declares it, e.g. `ParseError::MissingEnd` is a case of `ParseError || FileError`. A value of an error set converts implicitly to an error set combined from it. The remaining errors of a `match` convert implicitly to any set that contains their cases.
- `E!T` is a result: either a value of type `T`, or an error of the set `E`, e.g. `ParseError!Token`. `E!void` is a result without a value.
- `!T` as the return type of a function with a body leaves out the error set, which the compiler infers: the combination of the sets of every error the body can return, through `try`, `return` of a case or `return` of a result, e.g. `fn load(path: const(*[]u8)) -> !usize`. A body that returns no error gives a set without cases, and its result is then its value in the generated program, with no cost (see above). A function with `type`, `comptime` or `any` parameters or declared types gets a set for each instance, so the same body can be a result in an instance that can fail and its value in one that cannot, and `&name` gives a pointer whose type has the set written out.
- A typeclass's function can leave it out too, e.g. `fn write(writer: W, bytes: const(*[]u8)) -> !void`: each instance writes `!T` and gets its own set, and generic code gets the set of the instance it calls. An inferred set is allowed only there, not in external functions or in any other type. A call to a function whose set is being inferred together with the caller's, because they call each other directly or through other functions, adds no error, so their sets are the combination of the sets of every other error their bodies can return.
- A value of type `T` and a case of `E` convert implicitly to `E!T`, e.g. `return token` and `return ParseError::MissingEnd`.
- A result converts implicitly to a result of the same value type whose error set contains its own, e.g. `ParseError!Token` to `(ParseError || FileError)!Token`.
- `try result` gives the result's value, or returns its error from the function. The function's own result must be able to hold that error, e.g. through `ParseError || FileError`.
- `try` can be written directly before a `match` that starts a statement or its value, e.g. `const file = try match open(path)`. The `match` ends the statement. Anywhere else, a `match` after `try` is a compile-time error, e.g. `1 + try match open(path)`.
- An error handled by a `match` is not part of the remaining errors, so it does not enter an inferred set through them, e.g. after `case (NotFound) create(path)` and `else (_ as rest) rest`.
- `result catch fallback` gives the result's value, or `fallback` if it holds an error. `fallback` is evaluated only when needed.
- `result catch unreachable` gives the result's value without a test: it states that the result holds no error, and if it does, it is illegal behavior, e.g. `const handle = window.to(WindowHandle) catch unreachable` (see Unreachable). It passes no error up: it adds nothing to an inferred error set, it is allowed in a function that returns no result, and it runs no `errdefer`. On a result whose error set has no cases it is the value, as any `catch` there.
- `catch` on a call whose result has no value can stand as a statement, e.g. `file.write(line) catch return`. The call runs once, and `fallback` is a `return`, `break`, `continue` or `unreachable` or an expression of type `void`, e.g. `file.write(line) catch report()` or `file.close() catch unreachable`.
- `catch` on a result with a value cannot stand as a statement, e.g. `parse(text) catch 0` on its own line is a compile-time error, as an unused call result is.
- `result == error` tells whether a result holds an error without handling it, e.g. `if (result == ParseError::MissingEnd) return` (see Comparison Operators).
- An error that is not caught during compile-time evaluation is a compile-time error.

## Modules

- Each `.mn` file is a module. Its path is its location in the program's directory without the extension, with `::` between names, e.g. `shapes/circle.mn` is `shapes::circle`.
- The program starts at the function `main` in `main.mn`.
- `mn` comes with the language. It holds the built-in functions, which the compiler provides, and the modules of the standard library, e.g. `mn::container`, `mn::memory` and `mn::iterator`, and nothing else: it is not a module of its own and has no other declarations. A declaration of the library is reached through its module, e.g. `mn::container::ArrayList(u8)` or `import mn::convert::To`. `import mn` makes the built-ins and the modules available and adds no module of the library by itself. A program's own `mn.mn` or `mn` directory is a compile-time error.
- A program is made of `main.mn` and every module that one of its modules names in a path, in an import or in its code, e.g. `mn::container` for `mn::container::ArrayList(u8)` after `import mn`, and `mn::range` for a module that writes a range. A path into a module that does not exist is a compile-time error that names the module, e.g. `mn::containers::ArrayList(u8)`.
- The built-in functions are `mn::size(T)` and `mn::alignment(T)`, which give a type's size and alignment in bytes as a `usize`, and `mn::convert(T, value)` and `mn::truncate(T, value)` (see Number Conversions), and `mn::cast(T, pointer)` and `mn::align(pointer, alignment)` (see Pointer Casts).
- `mn::math::add_wrapping(a, b)`, `mn::math::subtract_wrapping(a, b)` and `mn::math::multiply_wrapping(a, b)` take two integers of the same type and give a result of that type that wraps around on overflow instead of being illegal behavior, e.g. `math::add_wrapping(value, 1)` is 0 for a `u8` `value` of 255.
- `mn::comptime::error(message)` stops compilation with the message wherever the code containing it is checked, e.g. in the block a condition chooses at compile time. Like `return`, it ends its block, so a function returning a value needs no `return` after it. The message is a `const(*[]u8)` known at compile time. The error shows the location of the call and each call that led to it.
- `mn::reflection` holds the built-in functions that inspect and build types, and the typeclass `Tuple` (see Tuple Types). `mn::reflection::length(T)` gives a tuple type's number of elements as a `usize`. `mn::reflection::join(A, B)` gives the tuple type with the elements of `A` followed by those of `B`, e.g. `mn::reflection::join([Card], [usize])` is `[Card, usize]`.
- `import path` makes the last name of the path available in the module. The path names a directory, a module, a declaration in a module or a type nested in one, e.g. `import mn::text` allows `text::strip(input)`, `import mn::process::stdout` allows `stdout` and `import mn::filesystem::Directory::Entry` allows `Entry`.
- `import path as name` makes it available as `name` instead, e.g. `import mn::process::stdout as out`.
- `import path::{ items }` is one import of each item, separated by commas: a name stands for `import path::name` and `self` for `import path`, and each takes `as name` like any import, e.g. `import mn::codec::{ self, Decode }` is `import mn::codec` and `import mn::codec::Decode`, `import mn::text::{ self as words, Parser as TextParser }` makes `words` and `TextParser` available, and `import mn::codec::{ Decode, Decoder }` leaves `codec` unavailable. `self` has this meaning only in the braces. The group can span multiple lines. A comma after the last item is allowed. An item is a single name, so a path or a group in the braces is a compile-time error, e.g. `import mn::{ codec::Decode }` or `import mn::{ codec::{ Decode } }`.
- An import that would make a reserved name available is a compile-time error, e.g. `import mn::comptime`, `import shapes::module` or `import shapes::parent`.
- `module.mn` at the top of the program is a compile-time error, since the root of a program is `main.mn`.
- A path can start with `module::`, which names the current module, or with `parent::`, which names the module above it in the module tree, e.g. in `shapes/circle.mn`, which is `shapes::circle`, `import parent::square` is `import shapes::square`, and in `shapes/module.mn`, which is `shapes`, `import module::circle` is `import shapes::circle`. Each further `parent::` goes one module further up, e.g. `import parent::parent::square` in `shapes/round/circle.mn` is `import shapes::square`. Such a path is relative, so a directory of modules that name each other through it can be moved without changing them.
- A relative path means what the path of the module it names means in its place, in an import, in code and in a type alike: it reaches the same declarations and modules, privacy holds as for that path, e.g. `parent::private::helper` for a private `helper` of the module above, and its errors are those of that path, e.g. "there is no module shapes::missing" for `module::missing::area()` in `shapes/module.mn`. An import with a relative path takes groups, `self`, `as` and `public` as any import, e.g. `import parent::{ self, square as block }` in `shapes/circle.mn` makes `shapes` and `block` available. In code it needs no import of the module it names, e.g. `parent::square::side()` or `module::circle::area()`.
- `module::` reaches the top-level declarations of the current module, private ones included, e.g. `module::match(pattern)`, even where a local variable named `module` is in scope, and in a directory's own module also the modules in its directory. It reaches no import of the module, a public one included.
- `parent::` follows the modules, not the directories: in `shapes/module.mn` it names the module above `shapes`, not the directory `shapes`. Above a module at the top of the program, e.g. `square.mn` or `shapes/module.mn`, is the root of the program, which holds the modules at the top, e.g. `parent::square` there is `square`. The root is not a module, so an import of it is a compile-time error, e.g. `import parent::{ self }` in `shapes/module.mn`.
- `parent::` in `main.mn`, the root module, and more `parent::` than there are modules above, are compile-time errors that say so, e.g. "`main` is the root of the program, so there is no module above it for `parent` to name" and "`parent::parent::parent` goes above the root of the program, which `shapes::circle` reaches with `parent::parent`".
- `module` is relative only as the first name of a path and `parent` only as the first names, each before `::`. Elsewhere each is a name like any other, e.g. `module::parent::Node` names `Node` in a module or type `parent` of the current module, and `parent::module` names nothing. A module or directory at the top of the program named `parent` is reached through an import under another name, e.g. `import parent as base`.
- `import` is written at the top level of a module. The name it makes available cannot be the same as another import or top-level declaration of the module.
- `public import path` is an import that also passes its name on: the name is usable in the module as with `import path`, and other modules reach it through the module as if it were declared there, e.g. `public import window::descriptor::WindowDescriptor` in `window/module.mn` allows `import window::WindowDescriptor` and `window::WindowDescriptor` in other modules. `public` is written before `import` in each of its forms, and before a group it marks every name of the group, e.g. `public import window::handle::{ self, WindowHandle as Handle }`. It works in every module, not only a directory's own.
- A public import is an import in every other respect: what its path may name, its clash with another import or a top-level declaration of the module, the typeclass functions it makes available, and `module::`, which does not reach it, as it reaches no import.
- A publicly imported name is the declaration it names, reached by another path: `window::WindowDescriptor` and `window::descriptor::WindowDescriptor` are the same type, a value of one is a value of the other and instances apply to both. Error messages name the declaration as it is declared. Other modules reach it as any declaration of the module: in an import, in a path, through further names when it names a module or a type with nested declarations, e.g. `window::shapes::Circle` for `public import shapes` in `window/module.mn`, and through another module's public import of it.
- A public import of a private declaration is a compile-time error that names it, also with `private` in its path and for a private declaration of the module itself, e.g. `public import mn::filesystem::build_path` and `public import mn::filesystem::private::build_path` give "`build_path` is private to `mn::filesystem` and cannot be publicly imported".
- A public import whose name is that of a module or directory in the directory of the module is a compile-time error unless it names that module, e.g. "the public import of `geometry::circle` as `circle` clashes with the module or directory `shapes::circle`, which it does not name" for `shapes/module.mn` beside `shapes/circle.mn`, while `public import shapes::circle` there is allowed.
- A public import that leads back to itself through other public imports is a compile-time error that names the cycle, e.g. "the public import `one::Thing` leads back to itself: `one::Thing` -> `two::Thing` -> `one::Thing`" for `public import two::Thing` in `one.mn` and `public import one::Thing` in `two.mn`.
- `public` is written only before `import`, since every declaration is reachable from other modules unless it is marked `private`. Before anything else it is a compile-time error, e.g. `public fn open()`, `public struct Window` or `public instance Show(Window)`, and so are `public private import` and `private public import`.
- Other modules can use every top-level declaration of a module that is not private, and a private one only with `private` at the use (see Privacy).
- A directory's own module is the file `module.mn` in it, e.g. `shapes/module.mn` is `shapes`.
- A module next to a directory with its name is a compile-time error, e.g. `shapes.mn` and `shapes/`. A declaration in a directory's own module with the same name as a module or directory in the directory is a compile-time error, e.g. `circle` in `shapes/module.mn` and `shapes/circle.mn`.

### Privacy

- The module is the boundary of privacy, and `private` is its one marker. A declaration or a field without it is usable from every module, as is every instance.
- `private` is written before a top-level function, struct, enum, error set, typeclass or constant, including external and inline functions and inline structs, e.g. `private fn build_path(bytes: const(*[]u8))`, `private const separator: u8 = '/'` or `private external fn mn_runtime_io_write(descriptor: i32, bytes: const(*[]u8)) -> isize`, and before a function or a nested type in the block of a struct, an enum or a typeclass, e.g. `private fn grow(self: *Self)` or `private external struct RawEntry`.
- A private declaration is usable as any other only in the module that declares it, including its nested blocks, the functions of its types and its instances. Another module naming it, by path or by import, without crossing into it is a compile-time error that names it and its module and shows the form that crosses, e.g. `filesystem::build_path(text)` gives "`build_path` is private to `mn::filesystem`; write `filesystem::private::build_path` to use it anyway", `import mn::filesystem::build_path` shows `import mn::filesystem::private::build_path`, and `Box::make()` for a private `make` in `Box`'s block gives "`Box::make` is private to `things`; write `Box::private::make` to use it anyway".
- The word `private` written at a use crosses into a private declaration or field of another module, e.g. `filesystem::private::build_path(text)`. It is written between the `.` or `::` before the name and the name: before a field, e.g. `path.private.bytes`, `list.private.count = 0` or `&list.private.count`; before a function in a type's block called as a method, e.g. `map.private.grow()`; before a function, constant or type of a module, e.g. `filesystem::private::separator`; before a function or nested type in a type's block, e.g. `Directory::private::RawEntry`, `Box::private::make()`, `Box(u8)::private::make()` or `::private::make()` where the type is expected; before a function of a typeclass, e.g. `Shape::private::area(square)` or `square.private.area()`; and before a field of a struct literal (see Struct Literals).
- An import crosses with the word on its line, e.g. `import mn::filesystem::private::build_path`, after which the module uses the name plainly, e.g. `build_path(text)`. In a group the word before the braces crosses into each name, e.g. `import mn::filesystem::private::{ build_path, fill_name }` is `import mn::filesystem::private::build_path` and `import mn::filesystem::private::fill_name`, and `self` after it is a compile-time error, as `import mn::filesystem::private` is.
- `private` covers exactly the one name after it, so each private name in a path takes its own, e.g. `things::private::Hidden::private::make()` for a private `make` in a private `Hidden`, while `things::private::Hidden::make()` reaches a `make` that is not private.
- What a private declaration or field refuses to other modules the word allows, and nothing else: mutability and every other rule apply as they do without it, and the generated program is the same.
- The word must be true: `private` before a name that is not private, e.g. a field, a function, a module, a case or a built-in function, or before a private name inside the module that declares it, where nothing is crossed, is a compile-time error that names the name and says to remove the word, e.g. "`open` is not private, so `private` before it crosses nothing; remove the word" or "`helper` is private to this module, which uses it without `private`; remove the word".
- A function in the block of a private type is unreachable from other modules through a value even without `private`, since the type is and a method call names no type to cross, and the error names the type and shows the path that crosses, e.g. "`Hidden` is private to `things`; write `things::private::Hidden::get(...)` to use it anyway" for a call to a method of a value of a private type `Hidden`.
- A private function of a typeclass cannot be called from another module without the word, through the typeclass or as a method, e.g. "`Shape::area` is private to `things`; write `square.private.area()` to use it anyway". Instances in other modules still define it.
- A private type cannot appear in a declaration that is not private, wherever it is written and whether or not anything uses the declaration: as a parameter type, a requirement or a return type of a function, including generic functions with `type`, `comptime` or typeclass-typed parameters, of a function in the block of a struct or of a struct without a name, and of a function of a typeclass; as the type of a field that is not private of a struct, including a struct without a name and the types nested in it; as the value of a case of an enum; as the type of a constant, e.g. "`Slot` is private to this module and cannot appear in `value`, which is not" for `const value: Slot`; and as the type a constant names, e.g. `const Alias = Slot`. It counts directly or inside pointers, slices, arrays, optionals, results, error sets, tuples, function types or type arguments, and behind a constant that names it, e.g. `fn find(slot: Alias)` for `private const Alias = Slot`. A private typeclass counts as a private type. The check reads the types as written; a type that is not written, e.g. an inferred error set or the type of `const value = make()`, is not checked. The error is at that declaration, e.g. "`Slot` is private to this module and cannot appear in `find`, which is not" for `fn find(slot: const(*Slot))`. A private type function counts as a private type where it is applied, e.g. `Box(u8)` for a private `Box`. A private field and a private declaration can use a private type.
- `private` before an instance is a compile-time error, since instances are always visible wherever their typeclass and type are. So is `private` before `import` or `public import`, inside a function body other than at a use, on an enum's case, a parameter, an argument of a call or a tuple's element, without a name after it, e.g. `path.private`, or written twice.
- `private` before a struct field hides the field from other modules (see Structs and Struct Literals). A struct with a private field is built, changed and ended through the functions of its module, or through its fields with the word.
- Privacy restricts what other modules' source may name and says nothing to the compiler: compile-time evaluation, reflection such as `mn::reflection::length`, default implementations of typeclasses and the generated program see every field and every declaration, and the generated program is the same with or without `private`.
- The built-in functions under `mn`, e.g. `mn::cast`, `mn::size`, `mn::convert`, `mn::reflection::join`, `mn::comptime::error` and `mn::math::add_wrapping`, are usable everywhere, except the atomic operations, which only `mn::atomic` reaches (see Atomics).

## Typeclasses

- A typeclass is declared with `typeclass`, its name, its parameters in parentheses, and its functions in an indented block, e.g. `typeclass Show(type T)` followed by `fn show(value: T, output: *Writer)`.
- A parameter is a type, e.g. `type T`, or a type constructor written with the types it takes, e.g. `type F(type)`.
- A parameter can require instances of other typeclasses, e.g. `typeclass Ord(type T: Eq)`. Every instance of `Ord(T)` then needs an instance of `Eq(T)`, and `Ord`'s functions can use `Eq`'s.
- A parameter can require several typeclasses, joined with `and`, e.g. `typeclass Rank(type T: Eq and Show)`. The parameter then needs an instance of each, and code that depends on it can use the functions of every typeclass named. The same holds for an instance's parameters, e.g. `instance(type K: Hash and Decode(_, D), type V: Decode(_, D), type D: Decoder) Decode(HashMap(K, V), D)`, for a function's `type` parameters, e.g. `fn make(type T: Default and Show) -> T`, and for the types a function declares, e.g. `fn(type T: Show and Size) report(value: T)`.
- A typeclass's function without a body only declares its signature. With a body, the body is its default implementation.
- A typeclass's function without parameters that gives a type stands for a type each instance chooses, e.g. `fn Key() -> type` in `typeclass Keyed(type T)`. The typeclass's other signatures use it as a call, e.g. `fn key(value: T) -> Key()`, and an instance writes the same call, which stands for the type its own function gives, e.g. `fn key(card: Card) -> Key() = card.rank` with `fn Key() -> type = Rank`. `Keyed(Card)::Key()` gives the type of one instance.
- A default implementation can call the functions of its typeclass, of the typeclasses its parameters require, and functions that do not depend on the typeclass's parameters, e.g. a function of its module.
- A typeclass's function can take its own `type` and `comptime` parameters and parameters whose type is a typeclass, e.g. `fn map(type A, type B, value: F(A), function: *fn(A) -> B) -> F(B)` or `fn print(writer: W, comptime format: const(*[]u8), values: mn::reflection::Tuple) -> !void`. Its default implementation and an instance's function get their own instance for each different set of arguments to them, as any function does (see Compile-Time Evaluation).
- A function's `type` parameter with the same name as a parameter of the typeclass is that parameter, e.g. `U` in `fn to(value: T, type U) -> !U` of `typeclass To(type T, type U)`. Its argument takes part in choosing the instance, e.g. `path.to(*[]u8)` calls `instance To(Path, *[]u8)`. An instance repeats the line, with `U` fixed by its header. A `type` parameter with a different name is the function's own, e.g. `allocate(allocator: *A, type T, count: usize)` is one function for every `T`.
- An instance is declared with `instance`, the typeclass with its arguments, and its functions in an indented block, e.g. `instance Show(Card)`.
- An instance can cover every instantiation of a type through its own parameters, e.g. `instance(type A: Show) Show(ArrayList(A))`.
- An instance can cover every length of an array with a parameter written `comptime N: usize`, e.g. `instance(type A: Show, comptime N: usize) Show([N]A)` covers `[16]u8` and `[2][3]u8`. In the instance's signatures it is written alone as a length. In its functions it is a value known at compile time, e.g. `if N <= 8` or `for index in 0..N`. Each length gets its own instance of the functions, which are checked when they are used.
- A parameter of an instance that neither its arguments nor its requirements decide (see below) makes a call to it a compile-time error.
- An instance defines each function of the typeclass with the typeclass's signature, with the arguments in place of the parameters. A function with a default implementation can be left out, and the default implementation is used.
- In an instance's block, `Self` is the type the instance is for, the first argument of the typeclass as the instance's header writes it, with the instance's parameters, e.g. `fn hash(path: const(*Self)) -> u64` in `instance Hash(Path)`, or `ArrayList(A)` in `instance(type A: Show) Show(ArrayList(A))`. It is that type exactly as if it were written out, e.g. `Self::init()` or `-> !Self`.
- In an instance for a type constructor, e.g. `instance Mapper(Box)`, `Self` is not a type, and using it is a compile-time error.
- A typeclass's own block has no `Self`, and its functions name its parameters instead, e.g. `fn hash(value: const(*T)) -> u64` in `typeclass Hash(type T)`.
- A default of a parameter of a typeclass's function applies to each instance that writes none for that parameter, so a call through the typeclass or through the instance can leave the argument out, e.g. `fn show(value: T, output: *Writer, options: Options = {})`. An instance that writes a default writes the same value, and a parameter without a default in the typeclass has none in the instance.
- A default whose type is a parameter of the typeclass (see Functions) is the same for every instance as written and is typed against each instance's type, so an instance that writes it writes the value against its own type, e.g. `options: IntegerOptions = {}`, and an instance that writes none takes it as for any default. A call that leaves the argument out, or gives one without a type of its own, e.g. `{ base = ::Base16 }`, chooses the instance by its other arguments and type arguments, and the argument then takes its type from the chosen instance, e.g. `"ff".parse_as(u8, { base = ::Base16 })`. An argument with a type of its own takes part in the choice as usual, e.g. `Parser::parse_as(text, u8, IntegerOptions{})`. Two instances that differ only in that parameter both fit a call that leaves it out, which is then a compile-time error as any use that two instances fit and neither is more specific.
- An instance's function can take `const(*W)` where the typeclass says `*W`, e.g. `fn write(_: const(*Stdout), bytes: const(*[]u8)) -> !void` for `fn write(writer: *W, bytes: const(*[]u8)) -> !void`. An instance whose functions that take such a pointer all take it read-only only reads, and the default implementations it leaves out take a read-only pointer too.
- An instance can only define the typeclass's functions.
- Two instances of a typeclass may both fit a use. One instance is more specific than another when its header is the other's header with the other's parameters filled in, e.g. `instance Show(ArrayList(u8))` is more specific than `instance(type A: Show) Show(ArrayList(A))`, and `instance(type W: Writer) Encode(WallTime, yaml::YamlEncoder(W))` is more specific than `instance(type E: Encoder) Encode(WallTime, E)`. Requirements take no part in the comparison. The instances can be declared in any modules.
- Two instances of a typeclass with the same header, up to the names of their parameters, are a compile-time error at the second, whatever their requirements, e.g. `instance(type A) Show(*[]A)` next to `instance(type B: Eq) Show(*[]B)`.
- Instances are declared at the top level of a module.
- A typeclass's functions can be called only in modules that declare or import the typeclass, e.g. `import shapes::Shape`.
- A typeclass's function is called through the typeclass, e.g. `Show::show(card, output)`, with the instance chosen by the types of the arguments and by a type argument for a parameter of the typeclass. If no instance fits, the call is a compile-time error. An instance whose requirements the types do not meet does not fit.
- If several instances fit, the most specific is chosen, the one more specific than each of the others, e.g. `Show::show(list)` for an `ArrayList(u8)` calls `instance Show(ArrayList(u8))` and for an `ArrayList(u16)` calls `instance(type A: Show) Show(ArrayList(A))`. If two fit and neither is more specific, the use is a compile-time error that names both instances and their modules, e.g. "more than one instance fits and neither is more specific: `Pair(A, u8)` in `main` and `Pair(u8, B)` in `main`" for `Pair::pair(one, two)` with two `u8`s.
- The same choice is made wherever an instance is chosen: for a call through the typeclass or a named instance, for a method call, for a requirement, and for generic code once it is instantiated for concrete types, e.g. `value.show()` in `fn(type T: Show) display(value: T)` calls `instance Show(ArrayList(u8))` in the instance of `display` for an `ArrayList(u8)`. Generic code checked before any instance sees only its requirements.
- An instance is looked up for the exact types first. If none fits, a writable slice or pointer also fits an instance for the read-only form, since read-only access asks for less, e.g. `instance Show(const(*[]u8))` takes a `*[]u8`, and its functions see the `const(*[]u8)`. It applies only to the outermost slice or pointer, e.g. `*[]*[]u8` does not fit `*[]const(*[]u8)`, and not to a parameter of the typeclass chosen by a type argument. A read-only value does not fit an instance for the writable form, e.g. `instance Show(*[]u8)` does not take a `const(*[]u8)`. The most specific instance is chosen within each of these two steps, so an instance that fits the exact types is chosen over a more specific one for the read-only form, e.g. `instance(type A) Show(*[]A)` over `instance Show(const(*[]u8))` for a `*[]u8`.
- A typeclass with its arguments names one instance, e.g. `Default(Card)::value()`. A function whose arguments do not decide the instance is called this way.
- A typeclass's function whose first parameter's type is the typeclass's first parameter, the one `Self` stands for in an instance, or a pointer to it, can also be called as a method, e.g. `card.show(output)` (see Structs). A function whose first parameter is a later parameter of the typeclass is called through the typeclass only, e.g. `Decode(T, D)::decode(&decoder)` for `fn decode(decoder: *D) -> !T` in `typeclass Decode(type T, type D: Decoder)`, so it is never a method of the decoder.
- When no function fits the type of a method call's receiver and a typeclass's function fits a pointer to it, the call takes the receiver's address, e.g. `path.hash()` for a `Path` named `path`, whose instance of `Hash` takes `const(*Path)`. A string literal is static data, so it may be such a receiver when the first parameter is `const(*Self)`, e.g. `try "alpha".clone()`, and the argument of a parameter of type `const(*T)`; the pointer is to the static string and never dangles. `&"alpha"` written out stays a compile-time error, and other temporaries, e.g. struct and array literals and the results of calls, are not addressable.
- A function in a struct's block shadows a typeclass's function with the same name. A method that a type gets from two typeclasses cannot be called as `value.name()`.
- A parameter whose type is a typeclass with one parameter takes a value of any type with an instance, e.g. `fn report(value: Show)` called as `report(card)`. Each different type gets its own instance of the function.
- Code that depends on a parameter that requires `mn::reflection::Tuple` or `mn::iterator::Iterable` is checked in each instance of the function, since the types of its elements are known only there, e.g. `for value in values` in `fn(type T: Iterable(_, C), type C) total(values: T) -> u32`.
- A parameter whose type is a pointer to such a typeclass, `*Class` or `const(*Class)`, takes a pointer to a value of any type with an instance, e.g. `fn allocate(allocator: *Allocator, type T, count: usize)` called as `allocate(&heap, Card, 10)`. Each different type gets its own instance of the function.
- A `*Class` parameter takes a read-only pointer when the chosen instance only reads, e.g. `report(&stdout)` for a constant `stdout`. When the instance writes it is a compile-time error at the call.
- A parameter's type can be a typeclass with several parameters with exactly one of them left unknown, written `_`, e.g. `fn save(value: To(_, *[]u8))` or `value: Convert(u8, _)`. The `_` is the type of the argument. It is chosen at each call, and each different type gets its own instance of the function.
- A pointer to such a typeclass takes a pointer the same way, e.g. `value: *To(_, *[]u8)`.
- A typeclass with several parameters as a parameter's type without exactly one `_` is a compile-time error, e.g. `value: To`, `value: To(u8, *[]u8)` or `value: To(_, _)`. A typeclass with one parameter is written without `_`.
- The other arguments are types known without the function's own `type` parameters, e.g. `value: To(_, T)` with a `type T` is a compile-time error.
- An argument takes part in choosing the instance as it is written, e.g. with `instance To(Path, *[]u8)` a call `save(path)` fits and `save(&path)` is a compile-time error at the call.
- A `type` parameter can require instances, e.g. `fn parse(type T: Parse, text: const(*[]u8)) -> T`.
- A `type` parameter's requirement can name a typeclass with several parameters, written with its arguments and exactly one `_`, which stands for the type being declared, e.g. `fn decode(self: *D, type T: Decode(_, D)) -> !T` or `instance(type A: Encode(_, E), type E: Encoder) Encode(?A, E)`. The other arguments are types the declaration knows: the typeclass's own parameters inside its functions, the other parameters of the same function, instance or typeclass, including later ones, e.g. `fn(type T: Monoid(_, Operation), type Operation) fold(values: const(*[]T), operation: Operation) -> T`, or any other type. It combines with `and` like any requirement, e.g. `type K: Hash and Encode(_, E)`.
- A requirement that names a typeclass with several parameters without arguments, with no `_` or more than one, or with a different number of arguments than the typeclass has parameters is a compile-time error that shows the form to write, e.g. `type A: Encode` gives "a requirement on a typeclass with several parameters gives its arguments, with _ for the type it requires, e.g. Encode(_, E)". A typeclass with one parameter is required without arguments, e.g. `type T: Show`, and `type T: Show(_)` is a compile-time error.
- A function with such parameters is checked once, before any instance, and can use them only through the functions of the typeclasses they require. A requirement with arguments gives the instance of those arguments, e.g. `Decode(T, D)::decode(self)` in a function with `type T: Decode(_, D)`.
- A declared type, or a parameter of an instance, that appears only in a requirement is decided by the single instance that meets the requirement, e.g. `E` in `fn(type I: Iterator(_, E), type E) count(iterator: *I) -> usize`, which a call with a `*SliceIterator(*[]u32)` decides as `*u32`, or in `instance(type I: Iterator(_, E), type E) Iterator(Wrapper(I), [usize, E])`. If no instance meets the requirement, the use is a compile-time error as for any requirement that is not met. If two meet it, the use is a compile-time error that names both instances, e.g. `random.next()` with `instance Iterator(Random, u32)` and `instance Iterator(Random, f64)`, which are both allowed where they are declared and are each reached by the written-out form, e.g. `Iterator(Random, f64)::next(&random)`. A requirement that writes the type out asks for it, e.g. `type I: Iterator(_, u32)` takes only an iterator whose element is `u32`.

## Allocators

- A call followed by `with` and a pointer to a value whose type has an instance of `mn::memory::Allocator` gives that allocator to the call and everything beneath it, e.g. `try load(path) with &heap`. A `with` on an inner call overrides it for that call only.
- `with` followed by such a pointer is also a statement, e.g. `with &arena`, or `with arena` for a pointer named `arena`. It gives that allocator to the calls after it in its block, nested blocks included, and everything beneath them. The pointer is evaluated once, at the statement. A `with` statement that no later call uses is allowed and leaves nothing in the output, except that a pointer with side effects, e.g. a call, is still evaluated once. It ends with its block, and a `with` statement in an inner block ends with that block. A call's own `with` overrides it for that call.
- `mn::memory::allocator()` gives the current allocator, e.g. `memory::allocator().allocate(Card, 10)`. It is a built-in function the compiler provides, reached from every module, and the only way to get the current allocator.
- It is a function that needs an allocator, and it gives the allocator it is given: the one of its own `with`, else the one set by a `with` statement in reach, else the one the function it is called in was given, e.g. `memory::allocator() with &heap` gives `&heap`. Nothing about it appears in the signature.
- Its result is a pointer of the allocator's own type, e.g. `*memory::Heap` after `with memory::Heap`. A call is replaced by that pointer, so it costs nothing at run time.
- A function needs an allocator if its body calls a function that needs one, `memory::allocator()` included, without its own `with` and outside the reach of a `with` statement that sets one. This is worked out for each instance, through recursion, and a block dropped by a condition known at compile time does not count.
- A function that needs an allocator gets its own instance for each allocator type, and allocator calls are direct. Other functions are not affected.
- There is no default allocator outside tests (see Tests). `main` and top-level code are given none, so a program that allocates sets one in `main`, e.g. `with memory::Heap` as its first line.
- `with`, in either form, also takes the name of an allocator type with no fields, e.g. `with memory::Heap` or `try load(path) with memory::Heap`, and the compiler supplies the pointer. An allocator type with fields is a compile-time error there, since its state needs a value to live in.
- `with memory::None`, in either form, clears the allocator: from there on none is set. `memory::None` is a struct with no fields and no instance of `mn::memory::Allocator`, recognized by its name.
- A call that needs an allocator where none is set, in `main`, in top-level code or after `with memory::None`, is a compile-time error, so code with no `with` above it is checked never to allocate. Its message shows each call that led to the code that needs the allocator, from where none was set.
- A deferred statement, of `defer` or `errdefer`, uses the allocator in effect where it is written, not the one in effect when the block ends, e.g. `defer list.deinit()` written after `with memory::Heap` frees through the heap even after a later `with memory::None`. Where it needs one and none is set there, it is the compile-time error above, at the `defer`.
- `with` on a call that does not need an allocator is a compile-time error, as is a `with` operand that is not a pointer to an allocator, an allocator type with no fields or `memory::None`.
- `&name` of a function that needs an allocator is a compile-time error for now.
- `with` followed by a path, `=` and a replacement is a statement that replaces a function, e.g. `with mn::time::WallTime::now = fixed_now` or `with mn::filesystem::read = files.read`. The `=` after the path tells it from the other forms of `with`. It is written only in the block of a test, at any depth, and anywhere else it is a compile-time error that says so.
- The path names a function as a path in code does: a top-level function, a function in a type's block, e.g. `mn::time::WallTime::now`, or an external function. A path that names anything else, e.g. a module, a type or a constant, is a compile-time error that says only a function can be replaced.
- The replacement is a function named by a path, e.g. `fixed_now`, or a function of a local constant or variable of the test in scope at the statement, written `value.name`, e.g. `files.read`. In the second form the value is the function's first argument, taken by pointer or by value as a call `files.read(path)` takes it, and the function's other parameters are the replaced function's. Any other replacement is a compile-time error.
- The replacement has the signature of the replaced function once its first parameter is set aside in the second form: the same parameters, generic in the same way with the same type parameters and requirements, the same parameter types and the same return type, error set included. A difference is a compile-time error that names both and shows the two signatures, e.g. "`fixed_now` cannot replace `WallTime::now`, since their signatures differ: `fn now -> WallTime` and `fn fixed_now -> i64`". The types of a generic function are compared in each instance a call uses.
- A replacement holds as a `with` statement does: for the calls after it in its block, nested blocks included, and everything beneath those calls, in every module, the library and the replaced function's own module included. Calls before it, code outside its block and other tests call the real function. A later replacement of the same function in reach overrides it from its line on.
- The path of a replacement can also name a function of a typeclass's instance, written as the typeclass applied to concrete types followed by the function, e.g. `with stream::Reader(File)::read = files.read` or `with Encode(WallTime, YamlEncoder(File))::encode = fake_encode`. It names the function of the instance that a call with those types chooses, a generic instance's or a blanket instance's included, and replaces it for exactly those types, so the same generic instance used with other types stays real. Its signature is the instance function's for those types, with `Self` and the instance's parameters resolved. This form names an instance function only in a replacement.
- `_` among those types is a compile-time error. So is a typeclass without a function of that name and types without an instance, which name the typeclass and the types, e.g. "there is no instance `Reader(u8)`, so `Reader(u8)::read` names no function to replace".
- Every call that reaches the replaced instance function for those types is replaced, however it is written, e.g. `file.read(buffer)`, `Reader::read(&file, buffer)` or a call in generic code such as `BufferedReader(File)`.
- The calls a `for` loop makes to get its cursor and each next element count as calls written at the loop, so a function they reach is replaced as one reached through a written call is, e.g. `start_count` called in the `iterator` of the loop's `Iterable` instance, and a replaced `iterator` or `next` of the loop's instances is used by the loop, e.g. after `with Iterator(Countdown, i64)::next = fake.next`.
- It does not hold beneath the replacement itself: in the replacement and everything it calls, the path names the real function, so a replacement passes a call through by calling it, e.g. `return filesystem::read(path)` in `fn read(files: *FakeFiles, path: Path) -> !*[]u8`.
- A replacement that needs an allocator is given the allocator that the call it replaces is given. A call it replaces that is given none is then a compile-time error at the replacement.
- A replacement adds nothing to a program, since nothing of a test is part of its executable, and nothing to a test without one.
- The `free` of `mn::memory::Allocator`, `fn(type T) free(allocator: *A, items: const(*[]T))`, frees items the allocator's `allocate` gave, and its `destroy`, `fn(type T) destroy(allocator: *A, pointer: const(*T))`, frees what its `create` gave, by default through `free` of the one element at the pointer. `memory::free(items: const(*[]T))` and `memory::destroy(pointer: const(*T))` do the same through the current allocator, so they need one, e.g. `memory::free(record.name)` or `memory::destroy(node)`.
- Ending a value is a convention: a type that holds memory gives an instance of `mn::memory::Deinit`, and its user calls `deinit` when done with the value, e.g. `defer list.deinit()`.
- `mn::memory::Deinit(type T)` declares `fn deinit(value: *T)`, which frees what the value holds, e.g. `list.deinit()`. These library types have instances: `ArrayList(E)`, `HashMap(K, V)` and `HashSet(T)` of `mn::container`, `memory::Arena(P)`, which holds a pointer to its parent allocator, given to `init`, e.g. `memory::Arena(memory::Heap)::init(&heap)` for a `var heap = memory::Heap::init()`, and frees every block it took from that parent, `filesystem::Path`, which frees its bytes, `codec::binary::BinaryEncoder(W)` and `codec::binary::BinaryDecoder(R)`, `codec::yaml::YamlEncoder(W)` and `codec::yaml::YamlDecoder`, and `test::TrackingAllocator` (see Tests).
- A container's `deinit` frees only its own storage, not what its entries hold: `ArrayList` frees the storage of its elements, `HashMap` the storage of its keys, the storage of its values and its table, and `HashSet` the storage of its values and its table. Entries that hold memory are taken out and ended first, e.g. `while list.pop() as var element` followed by `element.deinit()`, then `list.deinit()`.
- `mn::memory::Clone(type T)` declares `fn clone(value: const(*T)) -> memory::Error!T`, which gives a copy in memory allocated with the current allocator, e.g. `try key.clone()` for a `key: const(*[]u8)`. `const(*[]u8)` and `*[]u8` have instances that copy the bytes into a new slice of the same type, and `filesystem::Path` has one that clones its bytes.
- A type that holds no memory needs no instance of `mn::memory::Deinit` or `mn::memory::Clone`: a requirement of either, alone or joined with others, accepts it, its `deinit` generates nothing, and its `clone` gives the value itself without allocating and never fails, e.g. `fn end(type T: Deinit, value: T)` called as `end(u32, 5)`, or `value.clone()` in `fn copy(type T: Clone, value: const(*T)) -> !T` for a struct of two integers. A type holds memory when it is, or has anywhere inside it through a struct's fields, an array's or a tuple's elements, an optional, a result's value or an enum case's value, a pointer of any kind, including a pointer to a function, a slice, a `type` parameter of generic code checked before its instances, or a type constructor parameter applied to types, e.g. `F(A)` for a `type F(type)`. Such a type needs a written instance, e.g. `*[]u8`, `filesystem::Path` or a struct with a `*[]u8` field. A written instance that fits is used before this rule, e.g. an `instance Deinit(Counter)` for a struct of integers is called. The rule holds only for `Deinit` and `Clone`, e.g. a requirement of `Show` still needs an instance. `mn::memory` writes it as `instance(type T) Deinit(T)` and `instance(type T) Clone(T)`, which are chosen only by this rule and never conflict with a written instance.
- A call that fails has not taken what it was given, so the caller still ends it, e.g. `errdefer record.deinit()` before `try list.append(record)`.
- `memory::swap(one: *T, two: *T)` exchanges the values the two pointers point to. `memory::replace(target: *T, value: T) -> T` writes `value` to the target and gives the value it held before, e.g. `memory::free(memory::replace(&self.storage, storage))`. `memory::take(target: *?T) -> ?T` gives the optional the target held and leaves `null` in it, e.g. `memory::take(&current.next)`. Each copies the values as bytes and leaves a valid value in every place it writes.
- `mn::convert::ToOwned(type T, type U)` declares `fn to_owned(value: *T) -> !U`, which gives a container's storage as a slice of exactly its entries, e.g. `return list.to_owned()` in `text::format`. `ArrayList(E)` gives a `*[]E` and `HashSet(T)` a `*[]T`: the storage cut to the number of entries, in place when the allocator can resize it and otherwise copied into a new allocation. `HashSet` also frees its table, and an empty container frees its storage and gives an empty slice. Afterwards the container refers to memory that is the result or is freed, so it is neither used nor ended again, and the result is freed with `memory::free`. A call that fails leaves the container as it was, so the caller still ends it, e.g. `errdefer list.deinit()` before `return list.to_owned()`.

## Atomics

- Two threads that access the same memory without synchronization, where at least one of them writes, is illegal behavior, and nothing checks it.
- `mn::atomic::Atomic(T)` holds a value of type `T` that threads read and write through atomic operations, e.g. `var count = Atomic(u32)::init(0)`. Accesses through the functions of one `Atomic(T)` are synchronized with each other, so they are never illegal behavior by the rule above.
- `Atomic(T)` is a struct with one private field that holds the value, so other modules reach the value only through its functions. It has the size and alignment of `T`, and each of its functions is the one operation and nothing more.
- `T` is an integer type, `bool` or a pointer, no wider than a machine word of the target, e.g. `Atomic(usize)`, `Atomic(bool)` or `Atomic(*Node)`. Any other `T` is a compile-time error that names the types it takes, e.g. `Atomic(u128)` on a target whose machine word has 64 bits, `Atomic(f32)` or `Atomic(Point)`.
- An atomic operation happens as a whole: no thread sees it half done, and no other operation on the same `Atomic(T)` comes between its read and its write.
- Each operation takes its ordering as a `comptime` argument of the enum `mn::atomic::Ordering`, with no default, e.g. `count.load(::Acquire)`. A call that leaves it out is a compile-time error. The ordering says how the operation orders the thread's other reads and writes around it:
  - `Relaxed` promises only that the operation is atomic, and orders nothing around it.
  - `Acquire` is for an operation that reads: no read or write of the thread that comes after the operation takes place before it. A thread that reads with `Acquire` the value another thread wrote with `Release` sees every write that thread made before its write.
  - `Release` is for an operation that writes: no read or write of the thread that comes before the operation takes place after it.
  - `AcquireRelease` is for an operation that reads and writes: its read is `Acquire` and its write is `Release`.
  - `SequentiallyConsistent` is `Acquire` for a read and `Release` for a write, and in addition every operation with this ordering, on any `Atomic`, takes place in one order that all threads see the same.
- `Atomic(T)::init(value: T) -> Atomic(T)` gives an atomic that holds `value`. It is not an atomic operation, so the atomic is built before another thread can reach it.
- `load(self: const(*Self), comptime ordering: Ordering) -> T` gives the value, e.g. `count.load(::Acquire)`.
- `store(self: *Self, value: T, comptime ordering: Ordering)` writes `value`, e.g. `count.store(0, ::Release)`.
- `exchange(self: *Self, value: T, comptime ordering: Ordering) -> T` writes `value` and gives the value it replaced, e.g. `const was_set = flag.exchange(true, ::AcquireRelease)`.
- `exchange_if_equal(self: *Self, expected: T, value: T, comptime success_ordering: Ordering, comptime failure_ordering: Ordering) -> ?T` writes `value` only if the value equals `expected`, comparing and writing as one indivisible step. It gives `null` when it wrote, and otherwise the value it saw, e.g. `if (owner.exchange_if_equal(0, 1, ::Acquire, ::Relaxed) == null) work()`. `success_ordering` is the ordering of the operation when it writes, and `failure_ordering` the ordering of its read when it does not.
- `exchange_if_equal_weak` takes the same arguments and gives the same result as `exchange_if_equal`, but it may also not write when the value equals `expected`, and then gives that value. It belongs in a loop that retries, where it can be faster, e.g. `while (count.exchange_if_equal_weak(seen, seen + 1, ::Release, ::Relaxed) as current) seen = current`.
- `add`, `subtract`, `bit_and`, `bit_or` and `bit_xor`, each `(self: *Self, value: T, comptime ordering: Ordering) -> T`, combine the value with `value` by `+`, `-`, `&`, `|` and `^`, write the result, and give the value before, e.g. `const ticket = next.add(1, ::Relaxed)`. They are for an integer `T` only, and on any other `T` a call to one is a compile-time error, e.g. `flag.bit_xor(true, ::Relaxed)` on an `Atomic(bool)`.
- The operations are built-in functions the compiler provides, e.g. `mn::atomic::load(&self.value, ordering)`, which only the module `mn::atomic` reaches: in any other module they are unknown names, so a program uses them only through `Atomic(T)`.

## Threads

- `mn::thread` starts threads and synchronizes them. It is for hosted programs only, as `mn::filesystem` is: it reaches the system through the runtime, and nothing else in the library or the compiler depends on it.
- `mn::thread::Thread` is the handle of a started thread. Its one field is private.
- `Thread::start(function, argument, options = {})` starts a thread that runs `function(argument)` and gives its handle, e.g. `const worker = try Thread::start(&count, &shared)`. It is declared `fn(type A) start(comptime function: *fn(*A), argument: *A, options: Options = {}) -> Error!Self`.
- `function` is a pointer to a function, known at compile time, that takes one parameter and returns nothing, so it cannot return an error. A function of another signature is a compile-time error at the argument, e.g. `&parse` for `fn parse(shared: *Shared) -> ParseError!void`.
- `argument` is a pointer, `*A` for any `A`, and `function` takes that `*A`, e.g. `&count` for `fn count(shared: *Shared)` with `&shared` for a `var shared: Shared`. `A` is taken from `argument`, so a `function` whose parameter is another type is a compile-time error at `function`. No cast appears: state shared with the thread and anything it produces go through the pointer, which stays valid until the thread is joined.
- `start` allocates nothing through an allocator. When the system cannot start the thread it returns an error of `mn::thread::Error`: `SystemLimit` when the system lacks the resources or has reached its limit of threads, `InvalidStack` when it does not accept the stack the options give, e.g. one that is too small, and `SystemFailure` otherwise.
- `Thread::Options` has `stack_size: ?usize = null`, the size in bytes of the thread's stack, where `null` takes the system's default, and `stack: ?*[]u8 = null`, memory the caller supplies as the thread's stack, where `null` has the system provide it, e.g. `try Thread::start(&count, &shared, { stack_size = 65536 })` or `try Thread::start(&count, &shared, { stack = buffer[..] })`. With `stack`, the stack is the whole slice and `stack_size` is not used. The memory stays valid until the thread is joined.
- A started thread is given no allocator, as `main` is given none, and the allocator in effect at the call to `start` does not reach it. A `function` that allocates sets its own, e.g. `with memory::Heap` as its first line. A `function` that needs an allocator and sets none is a compile-time error at `function`, since `&` before a function that needs an allocator is (see Allocators).
- `thread.join()` waits until the thread's function has returned. Joining a thread twice, or never, is the caller's responsibility, and nothing checks it. A thread cannot be detached.
- `mn::thread::processor_count() -> usize` gives the number of processors available to the program, at least 1.
- `mn::thread::Mutex` is held by at most one thread at a time. `Mutex::init()` gives a mutex that no thread holds. `lock(self: *Self)` waits until no thread holds it and then holds it, sleeping while it waits, and `unlock(self: *Self)` releases it, e.g. `mutex.lock()` followed by `defer mutex.unlock()`. The writes a thread makes before `unlock` are seen by the thread that holds the mutex next.
- A `Mutex` does not hold the data it protects. Unlocking a mutex that no thread holds, or from a thread that does not hold it, is illegal behavior, and nothing checks it.
- `mn::thread::Condition` lets threads sleep until another thread wakes them. `Condition::init()` gives a condition. `wait(self: *Self, mutex: *Mutex)` releases the mutex, which the calling thread holds, sleeps, and holds the mutex again when it returns. `wake_one(self: *Self)` wakes one thread waiting on the condition and `wake_all(self: *Self)` wakes every one, and neither does anything when no thread waits.
- `wait` may return without a wake, so a thread waits in a loop that tests its own condition while it holds the mutex, e.g. `while (mailbox.value == null) mailbox.condition.wait(&mailbox.mutex)`. There are no timeouts.
- `Mutex` and `Condition` are written in `mn::thread` on `mn::atomic::Atomic(u32)` and on the runtime's waiting and waking on the address of a 32-bit value, which are private to the module.

## Compile-Time Evaluation

- Everything a type depends on is evaluated at compile time, e.g. an array's length, a tuple's index or a struct field's default.
- A value is known at compile time when it is a literal, a constant or parameter known at compile time, or computed from these at compile time.
- `type` is the type of types. Types are values known at compile time, e.g. `const Number = i32`. A value whose type contains `type` exists only at compile time.
- Top-level constants are evaluated at compile time.
- A parameter written `type T` takes a type, e.g. `fn ArrayList(type T) -> type`. A parameter marked `comptime` takes a value known at compile time, e.g. `comptime format: const(*[]u8)`. Their arguments are evaluated at compile time.
- A parameter whose type is `any` takes a value of any type, e.g. `fn equal(one: any, two: any) -> bool`. `any` can only be the type of a parameter.
- A function can declare types in parentheses after `fn`, written like an instance's parameters, e.g. `fn(type Item) free(allocator: *Allocator, items: const(*[]Item))`. They are not passed: each is taken from the types of the arguments, e.g. `free(&heap, cards)` for a `*[]Card` `cards` gives `Item` as `Card`. Arguments convert implicitly as for any parameter, so a `*[4]Card` also gives `Card`.
- Each declared type must appear in a parameter's type or in a requirement of another `type` parameter or declared type, e.g. `E` in `fn(type I: Iterator(_, E), type E) count(iterator: *I) -> usize` (see Typeclasses). Arguments that give a declared type two different types, or that do not fit the parameter's type, are a compile-time error.
- The type of a `comptime` parameter can name a declared type, e.g. `fn(type A) start(comptime function: *fn(*A), argument: *A)`. The declared types are taken from the other arguments first, and the `comptime` argument is checked against the type they give, e.g. `&work` against `*fn(*u32)` when `argument` is a `*u32`.
- The arguments of a function that gives a type can be left out before `::` and a call of a function in the block of the struct it gives, when that call's arguments decide them, e.g. `binary::BinaryDecoder::init(&source)` for `var source = contents.iterator()` with a `const(*[]u8)` named `contents` is `binary::BinaryDecoder(SliceIterator(const(*[]u8)))::init(&source)`, since `init` takes `*R`. The name reaches the function through any module path, e.g. `BinaryDecoder::init`, `binary::BinaryDecoder::init` or `mn::codec::binary::BinaryDecoder::init`, and the call gives exactly the type and value of the written-out form, which stays valid.
- Each left-out argument is taken from the types of the call's arguments against the called function's parameter types, as the types a function declares are, with `Self` standing for the type with the left-out arguments, e.g. `Arena::init(&heap)` for a `Heap` named `heap` gives `Arena(Heap)`, since `init` takes `*P`, and `ArrayList::length(&list)` for an `ArrayList(u8)` named `list` takes `T` from `const(*Self)`. Arguments convert implicitly the same way, e.g. a `*[2]u8` for a parameter of type `const(*[]A)` gives `A` as `u8`. What the surrounding code expects takes no part, and a leading `::` is written to use it instead, e.g. `const list: ArrayList(u8) = ::init()`.
- A parameter that the call's arguments do not decide is a compile-time error at the name written for the function that gives the type, whose message names the parameter and shows the written-out form, e.g. `ArrayList::init()` names `T` and shows `ArrayList(T)::init()`. A parameter that is not a `type` parameter is never decided this way, e.g. `comptime size: usize`, so the same error names it.
- Requirements on the left-out arguments are checked once they are decided, with the error the written-out form gives, e.g. `binary::BinaryDecoder::init(&count)` for a `u32` named `count` fails because `u32` has no instance of `mn::stream::Reader`.
- The called function's parameter types are seen without the arguments only when the function that gives the type gives, in its last line and with no other `return`, a `struct` written there or a call of another such function whose arguments are types written from its parameters, e.g. `fn List(type T) -> type = ArrayList(T)`, and when those parameter types name no declaration in the block of that struct, e.g. a nested `struct Slot`. Otherwise leaving out the arguments is a compile-time error that asks for the written-out form, e.g. for a function that returns one of two structs from an `if`.
- A function gets its own instance for each different set of arguments to its `type` and `comptime` parameters, for each different set of types of the arguments to its `any` parameters, and for each different set of its declared types.
- A function with `type`, `comptime` or `any` parameters or declared types is checked for everything that does not depend on them, even if it is never called.
- `struct` followed by an indented block, written like a struct's, is a struct without a name, e.g. `return struct` followed by `items: *[]T`.
- A call evaluated at compile time gives the same result for the same arguments, e.g. `ArrayList(i32)` is the same type everywhere.
- A value is known at compile time when the compiler can compute it, and a computation that reaches an external function gives a value that is not known. Where a known value is required, e.g. an array's length or a top-level constant, reaching one is the compile-time error "external functions cannot run at compile time"; where it is optional, e.g. the value of `mn::convert`, the value is computed at run time instead. A function that calls an external function only on a branch the evaluation does not take can be evaluated.
- Illegal behavior during compile-time evaluation is a compile-time error.
- Evaluation that does not end within a limit of steps, or nests calls beyond a limit, is a compile-time error.

## Tests

- A test is declared at the top level of a module with `test`, a text literal and an indented block, e.g. `test "swap_remove: puts the last element in the gap"` followed by `with memory::Heap`, `var list = ArrayList(u32)::init()`, `defer list.deinit()`, `try list.append(1)`, `try list.append(2)` and `try expect(list.swap_remove(0) == 1)`, after `import mn::test::expect`. A test anywhere else, or `test` without a text or without a block, is a compile-time error.
- Any module can have any number of tests, the program's and the library's alike, and two tests can have the same text.
- A test is not a function. It has no name, cannot be called and cannot be referred to.
- A test can use everything its module can: the module's own declarations, private ones included, and its imports.
- The block of a test is checked as the body of a function without parameters whose return type is `!void`, with an inferred error set: `try`, `return` of an error, `defer`, `errdefer` and `with` work as in such a function.
- A test that needs an allocator, by the rule for functions (see Allocators), is given one: a `mn::test::TrackingAllocator` created for that test alone. So a test allocates without a `with`, e.g. a test whose block is `var list: ArrayList(u8) = ::init()`, `defer list.deinit()` and `try list.append(1)`.
- A test whose own `with` covers everything it allocates, e.g. one that starts with `with memory::Heap`, needs no allocator and is given none. `with memory::None` in a test clears the allocator as anywhere, so allocating after it is a compile-time error, and `memory::allocator()` gives the given `TrackingAllocator`.
- A test passes when it reaches the end of its block and fails when it returns an error.
- `mn::test::expect(condition: bool) -> mn::test::Error!void` returns `mn::test::Error::Failed` when the condition is false, so `try expect(condition)` fails the test, e.g. `try expect(list.length() == 2)`.
- `mn::test::TrackingAllocator` is an allocator that finds memory a test leaks or frees wrongly. It is a struct whose private fields hold a table of the allocations it handed out, with each address, its length in bytes and whether it is still live, and the first fault it recorded. `TrackingAllocator::init()` gives one with an empty table. `check()` returns `TrackingAllocator::Error`: the recorded fault, or else `Leaked` when an allocation is still live. Its instance of `mn::memory::Deinit` releases the table and the memory still live.
- It takes memory from the system as `memory::Heap` does, for what it hands out and for its table, and takes no parent. An allocation of zero bytes is not recorded, as with `memory::Heap`. `allocate` returns `memory::Error::OutOfMemory` when the system gives no memory for the allocation or for the table.
- Its `free` of a live allocation with the length it was given releases it. A free of memory it already freed records the fault `FreedTwice`, of memory it never handed out the fault `FreedUnknown`, e.g. memory from `memory::Heap`, and of a live allocation with a different length the fault `FreedWithWrongLength`, and each passes nothing to the system. Only the first fault is kept. A freed address stays known as freed until the system hands it out again.
- Its `resize` succeeds as `memory::Heap`'s does and then records the new length. On memory that is not live it returns `false` and records nothing.
- The compiler is run as `monolith init`, `monolith build [<command>]`, `monolith build <file.mn> [--output <path>] [--library <name>]...` or `monolith test [<directory>] [--source <directory>] [--library <name>]...`, with the parts in brackets optional. The options follow the file or directory, in any order among themselves; `--output` and `--source` are given at most once and `--library` any number of times. Any other form, an option without its value or an unknown option is an error that shows these four.
- `monolith init` starts a project in the directory the compiler is run in: it creates the directory `source` holding `main.mn` with an empty `main`, `fn main = noop`, and nothing else. It takes no arguments. When `source` already exists, as a directory or as anything else, it changes nothing and is an error that names it.
- `monolith build <file.mn>` builds a program: the file is its main module and its directory is the program's directory. The executable is named after the main module, e.g. `build/main` for `main.mn`.
- `--output <path>` gives the path of the executable of a program, relative to the directory the compiler is run in, e.g. `monolith build source/main.mn --output bin/cards`. The generated code stays in `build`.
- `--library <name>` links the executable with the system library of that name, e.g. `monolith build source/main.mn --library SDL3 --library vulkan`. The libraries are passed to the linker after the program's own code, in the order given, as `-l<name>`. `monolith test` takes it the same way for its executable.
- In a build of a program every test of every module of the program is checked like any other declaration, so a test with a compile-time error fails the build, and nothing of a test is part of the executable.
- `monolith test` builds an executable that runs tests and runs it. It takes two directories: the source directory, which is the directory after `--source`, or else the directory named, or else `source`, and the test directory, which is the directory named, or else `tests`. So `monolith test` takes `source` and `tests`, `monolith test checks --source program` takes `program` and `checks`, `monolith test tests` takes `tests` as both, and `monolith test --source program` takes `program` and `tests`.
- Every `.mn` file under the source directory, in any subdirectory, is a module of the test build, whether or not another module imports it, and its path is its location under the directory, as for a program. The directory need not have a `main.mn`, and a `main` in it is not called. Library modules are part of it when a module names them, as for a program.
- When the test directory is not the source directory, every `.mn` file under it is a module as well, whose path is the name of the test directory, the last part of its path, followed by its location under it, e.g. `tests/fixtures.mn` is `tests::fixtures` and `tests/parsing/numbers.mn` is `tests::parsing::numbers`, and `checks/unit/numbers.mn` for the test directory `checks/unit` is `unit::numbers`. Such a module imports the program's modules as the program does, e.g. `import index::Index` for `source/index.mn`, and the other files of the test directory by their path, e.g. `import tests::fixtures::build_index`. It is another module to them, so a private declaration needs `private` at the use (see Privacy). When the test directory is the source directory, each file is one module, as for the source directory alone.
- A module or directory at the top of the source directory with the name of the test directory is a compile-time error that names it, e.g. `source/tests.mn` or `source/tests` for the test directory `tests`. So is a test directory whose name cannot be the name of a module.
- A directory named on the command line that does not exist is an error that names it, as is `source` when no source directory is named. `tests` when no directory is named may be absent, and then only the tests of the source directory run.
- A test build runs the tests of the files under the source directory and the test directory and not those of the library, unless the source directory is the library's own.
- Everything a test build generates is in `build/tests`, and its executable is `build/tests/test`. A program build leaves `build/tests` in place, and a test build leaves the rest of `build` in place.
- When the build has no errors, the compiler runs the executable, with the executable's standard output and standard error being the compiler's, and exits with the executable's exit status. A build with errors reports them and runs nothing. An executable that cannot be started or that is ended by a signal is an error that names it.
- The test executable runs every test to its end, one after the other, in the order of the module paths of their files and in each file in the order they are written. A failing test does not stop the others.
- The executable writes every test to the standard error stream as it runs, grouped under its file. Before the first test of a file it writes a line with the file's path, and a file without tests writes nothing. An empty line separates the tests of one file from the path of the next.
- For each test it writes four spaces and the test's text, without quotation marks, before the test runs, so a test that ends the process leaves its text as the last thing written. When the test returns, a passing test ends the line, and a failing test adds two spaces, `failed:` and the name of the error it returned before ending the line.
- The executable asks the `TrackingAllocator` given to a test after the test has returned, its deferred statements included, so `defer list.deinit()` counts as a free. A test that returned an error fails with that error. Otherwise a test during which the allocator recorded a fault fails with the fault's name, e.g. `  failed: FreedTwice`, and otherwise a test that left memory from it live fails with `  failed: Leaked`. Then the allocator is ended, which releases its table and the memory still live.
- This is as if the executable ran `var tracking: TrackingAllocator = ::init()`, `defer tracking.deinit()`, the test with `with &tracking` and `try tracking.check()`. Each test has its own allocator and nothing is shared between tests, so a leak fails only the test that made it. A test that is given no allocator runs as before.
- After the tests it writes an empty line and the number that passed and the number that failed. Without any test it writes only the numbers. For example:

  ```
  tests/index.mn
      index: finds a duplicate
      index: rejects a missing file  failed: NotFound

  tests/list.mn
      swap_remove: puts the last element in the gap

  2 passed, 1 failed
  ```

- What a test writes itself is not captured and appears where it is written. The executable exits with status 1 if a test failed and 0 otherwise.

## Build Script

- A project can describe what is built in a build script, the file `build.mn` at the top of the project, the directory the compiler is run in. It is a module with one function, `fn build(build: *mn::build::Build) -> !void`, which only describes the build into the `Build` it is given; the compiler does the work afterwards. The script starts no process and invokes no tool.
- `mn::build::Build` is a container that holds memory: `Build::init() -> Build` gives an empty one, its functions take memory from the allocator `with` gives, and `build.deinit()` ends everything it holds. Nothing it gives is a pointer into it.
- `mn::build::Executable::init(options: Executable::Options = {}) -> Executable` creates an executable, e.g. `var engine = Executable::init({ name = "engine" })`. `Executable::Options` has `main: const(*[]u8) = "source/main.mn"`, the path of the main module relative to the top of the project, and `name: ?const(*[]u8) = null`, and the executable is written to `build/<name>`. Without a name the executable is named after its main module, as `monolith build <file.mn>` names it: the last part of the path without `.mn`, e.g. `Executable::init()` builds `source/main.mn` into `build/main` and `Executable::init({ main = "tools/editor/start.mn" })` into `build/start`. The executable's `name` field holds the name that is used, given or taken from `main`. A `main` that names no module, e.g. one that does not end in `.mn`, is an error of the build, as for `monolith build`, and its executable gets the last part of the path as it is. It allocates nothing.
- `mn::build::TestSuite::init(options: TestSuite::Options = {}) -> TestSuite` creates a test suite, e.g. `var suite = TestSuite::init()`. `TestSuite::Options` has `source_directory: const(*[]u8) = "source"` and `tests_directory: const(*[]u8) = "tests"`, the source directory and the test directory of `monolith test`, relative to the top of the project. The test directory may be absent, and then only the tests of the source directory run. It allocates nothing.
- `link_system_library(self: *Self, name: const(*[]u8)) -> memory::Error!void` on an `Executable` or a `TestSuite` links its executable with a system library, as `--library` does, e.g. `try engine.link_system_library("SDL3")`. The libraries are passed in the order they were added.
- `build.add_executable(executable: Executable) -> memory::Error!void` and `build.add_test_suite(suite: TestSuite) -> memory::Error!void` add a value to the build, e.g. `try build.add_executable(engine)`. From then on the build holds it and ends it in its own `deinit`, so the script does not end it. A call that fails has not taken the value.
- `build.add_command(name: const(*[]u8), program: const(*[]u8), arguments: const(*[]const(*[]u8))) -> memory::Error!void` adds a command under a name: the program to run, found as the shell finds it, and the arguments it is given, e.g. `try build.add_command("shaders", "glslc", { "shaders/triangle.vert", "-o", "build/triangle.spv" })`. A command without arguments is given `{}`, e.g. `try build.add_command("clean", "true", {})`. A build never runs a command; only `monolith build <command>` does.
- The texts given to these functions are kept as given, not copied, so they must stay valid while the values that hold them are used; a string literal and memory from the allocator `with` gives always do. Each value owns the lists of texts it builds, which its `deinit` frees.
- `Build`, `Executable` and `TestSuite` keep what was added in their fields, `executables`, `test_suites` and `commands`, `name`, `main` and `libraries`, and `source_directory`, `tests_directory` and `libraries`, and a `Command` has `name`, `program` and `arguments`. Each type has an instance of `mn::memory::Deinit`, and an `Executable` or a `TestSuite` can be created, given libraries and ended on its own.
- Running the script has two phases. First the compiler builds a program from `build.mn` and a runner that comes with the library, runs it, and reads back what the script described: the runner creates a `Build`, calls `build` with an arena allocator, `mn::memory::Arena(mn::memory::Heap)` over a heap value it points to, given through `with`, writes the result out, and then releases the arena. A script therefore needs no `errdefer` and no `deinit`. Then the compiler builds, links, runs tests and runs commands from that description.
- The program of the script is made of `build.mn`, whose module is `build`, the runner and the library modules they name. No other file of the project is a module of it, so the project's `source` modules cannot be imported from the script, and the directory `build` beside `build.mn`, which holds what the compiler generates, is not the directory of the module `build`: `build/module.mn` and the files under `build` are not modules, and `build.mn` next to `build` is not an error.
- Everything the first phase generates is in `build/script`. A program build and a test build leave `build/script` in place.
- A script that fails to compile is reported as any program that fails to compile, at its place in `build.mn`, and a `build` that returns an error is an error that names `build.mn`, e.g. `build in 'build.mn' returned an error`, after the name of the error the runner writes to the standard error stream. Then nothing is built, tested or run.
- `monolith build` without an argument runs the script and builds every executable it added, in the order added, each as `monolith build <main> --output build/<name>` with a `--library` for each of its libraries would, except that the executables built before it in the same run stay in `build`. The first that fails stops the build. No command runs. Without `build.mn` it is an error that says so.
- `monolith build <command>`, with an argument that does not end in `.mn`, runs the script and then the command it added under that name, from the directory the compiler is run in and with its standard streams, and exits with the command's exit status. A name the script did not add is an error that names it. A command that cannot be started or is ended by a signal is an error that names it. Without `build.mn` it is an error that says so.
- An argument that ends in `.mn` is always a file to build, and `monolith build <file.mn>` never reads `build.mn`.
- `monolith test` without arguments, when `build.mn` exists, runs the script and then builds and runs every test suite it added, in the order added, each as `monolith test <tests_directory> --source <source_directory>` with a `--library` for each of its libraries would. A suite that fails to build is reported and the next one still runs. It exits with status 1 if a suite failed to build or a test failed, and 0 otherwise. A script that added no test suite is an error that says so. Without `build.mn`, or with a directory or an option given, `monolith test` does not read `build.mn`.
